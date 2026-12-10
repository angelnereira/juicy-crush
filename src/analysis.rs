//! Análisis de audio **real** y offline (ADR-005).
//!
//! `ffmpeg` decodifica a mono 22050 Hz f32le y el DSP se hace en Rust puro:
//! picos min/max por bucket, onset/BPM por energía y autocorrelación, energía
//! RMS y estimación de tónica/escala por cromagrama + Krumhansl. No se usa
//! ninguna forma de onda sintética como resultado: la señal siempre viene del
//! archivo del usuario. Sin crates nuevos y sin llamadas remotas.

use anyhow::{bail, Context, Result};
use serde::{Deserialize, Serialize};
use std::fs;
use std::io::Read;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

// Contrato v1. Se declara aquí con `#[path]` para no tocar `src/http.rs`
// (propiedad del agente 6) ni `src/lib.rs` (propiedad del integrador). La ruta
// pública es `juicy_crush::http::analysis::contract::*`; si el integrador mueve
// la declaración de `analysis` a `lib.rs`, queda `juicy_crush::analysis::contract::*`.
#[path = "analysis_contract.rs"]
pub mod contract;

/// Versión del analizador. Toda salida la lleva para poder comparar resultados
/// de equipo en equipo y saber cuándo hay que recomputar.
/// **Cambio de valor respecto a `juicy-analysis-rust-v1`** (no de firma): la
/// nueva semántica `energy=1..10` invalida sidecars y claves de idempotencia
/// antiguas. Fuente única: `contract::ANALYZER_VERSION`.
pub const ANALYZER_VERSION: &str = contract::ANALYZER_VERSION;
pub const DEFAULT_SAMPLE_RATE: u32 = 22_050;
pub const DEFAULT_BUCKETS: usize = 200;
/// Tope de 90 minutos a 22,05 kHz mono (~119 MB) para no agotar memoria.
const MAX_SAMPLES: usize = (DEFAULT_SAMPLE_RATE as usize) * 90 * 60;
pub const CANCELLED: &str = "análisis cancelado";

#[derive(Debug, Clone, Default, Serialize, Deserialize, PartialEq)]
#[serde(default)]
pub struct Peak {
    pub index: usize,
    pub start_secs: f64,
    pub end_secs: f64,
    pub min: f32,
    pub max: f32,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(default)]
pub struct AnalysisResult {
    pub track_id: String,
    pub analyzer_version: String,
    pub analyzed_at: u64,
    pub duration_secs: f64,
    pub sample_rate: u32,
    pub peak_buckets: usize,
    pub peaks: Vec<Peak>,
    pub bpm: Option<f64>,
    pub bpm_confidence: f64,
    pub onsets: Vec<f64>,
    /// RMS en dBFS; `null` si la señal está vacía.
    pub energy_rms_db: Option<f64>,
    /// Energía normalizada 0..1 derivada de RMS; `null` si no hay señal.
    pub energy: Option<f64>,
    pub musical_key: Option<String>,
    pub scale: Option<String>,
    pub key_confidence: f64,
    pub confidence: f64,
    /// `true` si el archivo excedía el tope y se analizó sólo el inicio.
    pub truncated: bool,
}

impl Default for AnalysisResult {
    fn default() -> Self {
        Self {
            track_id: String::new(),
            analyzer_version: ANALYZER_VERSION.to_string(),
            analyzed_at: 0,
            duration_secs: 0.0,
            sample_rate: DEFAULT_SAMPLE_RATE,
            peak_buckets: DEFAULT_BUCKETS,
            peaks: Vec::new(),
            bpm: None,
            bpm_confidence: 0.0,
            onsets: Vec::new(),
            energy_rms_db: None,
            energy: None,
            musical_key: None,
            scale: None,
            key_confidence: 0.0,
            confidence: 0.0,
            truncated: false,
        }
    }
}

/// Publica el resultado del DSP como `analysis-contract/v1` sin tocar la
/// señal ni escribir ficheros.
///
/// `lufs_i` y `true_peak_dbtp` son `Option` porque el DSP actual mide RMS, no
/// LUFS: con `None`, `energy` y `loudness` quedan `null` +
/// `LUFS_UNAVAILABLE`. El RMS 0..1 permanece como `rms_dbfs` auxiliar y
/// **nunca** se convierte en energía 1–10. Los marcadores aún no los produce
/// el DSP y se publican como `null` + `MARKER_LOW_CONFIDENCE`.
///
/// Esta función es nueva; las firmas públicas preexistentes
/// (`analyze_file`, `compute_peaks`, `detect_onsets_and_bpm`, `energy_levels`,
/// `estimate_key`, `write_sidecar`, `read_sidecars`, `find_local_audio`)
/// permanecen intactas.
pub fn analysis_result_to_contract(
    dsp: &AnalysisResult,
    input_sha256: &str,
    analysis_id: &str,
    computed_at: u64,
    lufs_i: Option<f64>,
    true_peak_dbtp: Option<f64>,
    degraded_tier: u8,
) -> contract::AnalysisResult {
    use contract::reason;

    let silent = dsp.peaks.iter().all(|p| p.min == 0.0 && p.max == 0.0);

    let mut bpm = contract::FieldValue::analysis(dsp.bpm, dsp.bpm_confidence, "novelty+autocorr");
    if dsp.bpm.is_none() || dsp.bpm_confidence < 0.60 {
        bpm = bpm.with_reason(reason::BPM_LOW_CONFIDENCE);
    }
    if silent {
        bpm = bpm.with_reason(reason::SILENCE);
    }
    if dsp.truncated {
        bpm = bpm.with_reason(reason::TRUNCATED_90MIN);
    }

    let resolved = match dsp.musical_key.as_deref() {
        Some(note) => contract::camelot_of(note, dsp.scale.as_deref()),
        None => contract::CamelotResolution {
            reason_codes: vec![reason::KEY_UNDETERMINED.to_string()],
            ..Default::default()
        },
    };
    let key_value = match (
        resolved.musical.as_deref(),
        resolved.camelot.as_deref(),
        resolved.scale.as_deref(),
    ) {
        (Some(musical), Some(camelot), Some(scale)) => Some(contract::KeyValue {
            musical: musical.to_string(),
            camelot: camelot.to_string(),
            scale: scale.to_string(),
        }),
        _ => None,
    };
    let key_confidence = if key_value.is_some() {
        dsp.key_confidence.min(resolved.confidence)
    } else {
        0.0
    };
    let mut key = contract::FieldValue::analysis(key_value, key_confidence, "cromagrama+krumhansl");
    for code in &resolved.reason_codes {
        key = key.with_reason(code);
    }
    if key.value.is_none() {
        key = key.with_reason(reason::KEY_UNDETERMINED);
    }
    if dsp.key_confidence > 0.0 && dsp.key_confidence < 0.02 {
        key = key.with_reason(reason::KEY_MARGIN_LOW);
    }
    if silent {
        key = key.with_reason(reason::SILENCE);
    }
    if dsp.truncated {
        key = key.with_reason(reason::TRUNCATED_90MIN);
    }

    let energy_res = contract::energy_from_lufs(lufs_i);
    let mut energy =
        contract::FieldValue::analysis(energy_res.value, energy_res.confidence, "lufs_i→escala")
            .with_scale(contract::ENERGY_SCALE);
    for code in &energy_res.reason_codes {
        energy = energy.with_reason(code);
    }
    if dsp.truncated {
        energy = energy.with_reason(reason::TRUNCATED_90MIN);
    }

    let loudness_value = lufs_i.filter(|v| v.is_finite()).map(|lufs| {
        let (gain, _) = contract::suggested_gain_db(Some(lufs), true_peak_dbtp);
        contract::LoudnessValue {
            lufs_i: Some(lufs),
            true_peak_dbtp,
            rms_dbfs: dsp.energy_rms_db,
            suggested_gain_db: gain,
        }
    });
    let (_, loudness_codes) = contract::suggested_gain_db(lufs_i, true_peak_dbtp);
    let loudness_present = loudness_value.is_some();
    let mut loudness = contract::FieldValue::analysis(
        loudness_value,
        if loudness_present { 0.8 } else { 0.0 },
        "ebur128/lufs+true_peak",
    );
    if loudness.value.is_none() {
        loudness = loudness.with_reason(reason::LUFS_UNAVAILABLE);
    }
    for code in &loudness_codes {
        loudness = loudness.with_reason(code);
    }

    let waveform_value = if dsp.peaks.is_empty() {
        None
    } else {
        Some(contract::WaveformValue {
            peaks: dsp
                .peaks
                .iter()
                .map(|p| [p.min as f64, p.max as f64])
                .collect(),
            buckets: dsp.peak_buckets,
            sample_rate: dsp.sample_rate,
        })
    };
    let mut waveform = contract::FieldValue::analysis(
        waveform_value,
        if dsp.peaks.is_empty() { 0.0 } else { 1.0 },
        "min/max por bucket",
    );
    if silent {
        waveform = waveform.with_reason(reason::SILENCE);
    }
    if dsp.truncated {
        waveform = waveform.with_reason(reason::TRUNCATED_90MIN);
    }

    // El DSP actual no produce marcadores: null + código, nunca un valor inventado.
    let markers =
        contract::FieldValue::<Vec<contract::MarkerValue>>::analysis(None, 0.0, "energia/onsets")
            .with_reason(reason::MARKER_LOW_CONFIDENCE);

    let mut out = contract::AnalysisResult {
        contract: contract::CONTRACT.to_string(),
        analysis_id: analysis_id.to_string(),
        track_id: dsp.track_id.clone(),
        input_sha256: input_sha256.to_string(),
        analyzer_version: ANALYZER_VERSION.to_string(),
        computed_at,
        degraded_tier: degraded_tier.min(3),
        fields: contract::AnalysisFields {
            bpm,
            key,
            energy,
            waveform,
            loudness,
            markers,
        },
        ..Default::default()
    };
    out.provenance.input_sha256 = input_sha256.to_string();
    contract::finalize(&mut out);
    out
}

pub fn is_cancelled(err: &anyhow::Error) -> bool {
    err.to_string() == CANCELLED
}

/// Analiza un archivo local. No crea ni modifica el archivo de audio.
/// `progress` recibe `(porcentaje 0..100, etapa)`; `cancelled` se consulta
/// entre etapas para que el job pueda detenerse pronto.
pub fn analyze_file<F, C>(
    ffmpeg: &Path,
    audio: &Path,
    track_id: &str,
    buckets: usize,
    progress: Option<&F>,
    cancelled: Option<&C>,
) -> Result<AnalysisResult>
where
    F: Fn(u8, &str) + Send + Sync,
    C: Fn() -> bool + Send + Sync,
{
    let report = |pct: u8, stage: &str| {
        if let Some(cb) = progress {
            cb(pct, stage);
        }
    };
    let check = || -> Result<()> {
        if cancelled.map(|c| c()).unwrap_or(false) {
            bail!("{CANCELLED}");
        }
        Ok(())
    };

    check()?;
    report(5, "decodificando");
    let (samples, truncated) = decode_mono_f32le(ffmpeg, audio)?;
    check()?;
    report(35, "picos");
    let peaks = compute_peaks(&samples, buckets.max(1));
    check()?;
    report(55, "onset y tempo");
    let (onsets, bpm, bpm_confidence) = detect_onsets_and_bpm(&samples, DEFAULT_SAMPLE_RATE);
    check()?;
    report(75, "tonalidad");
    let (musical_key, scale, key_confidence) = estimate_key(&samples, DEFAULT_SAMPLE_RATE);
    check()?;
    report(90, "energía");
    let (energy_rms_db, energy) = energy_levels(&samples);
    report(100, "listo");

    let confidence = (bpm_confidence
        + key_confidence
        + energy.map(|_| 1.0).unwrap_or(0.0)
        + if truncated { 0.0 } else { 0.25 })
        / 3.25
        * if bpm.is_some() && musical_key.is_some() {
            1.0
        } else {
            0.75
        };

    Ok(AnalysisResult {
        track_id: track_id.to_string(),
        analyzer_version: ANALYZER_VERSION.to_string(),
        analyzed_at: crate::store::now(),
        duration_secs: samples.len() as f64 / DEFAULT_SAMPLE_RATE as f64,
        sample_rate: DEFAULT_SAMPLE_RATE,
        peak_buckets: peaks.len(),
        peaks,
        bpm,
        bpm_confidence,
        onsets,
        energy_rms_db,
        energy,
        musical_key,
        scale,
        key_confidence,
        confidence: confidence.clamp(0.0, 1.0),
        truncated,
    })
}

/// `ffmpeg -ac 1 -ar 22050 -f f32le`: decode real, sin síntesis ni remuestreo
/// en la UI. Los errores de ffmpeg se resumen sin exponer rutas al cliente.
fn decode_mono_f32le(ffmpeg: &Path, audio: &Path) -> Result<(Vec<f32>, bool)> {
    if !audio.is_file() {
        bail!("El archivo de audio no existe");
    }
    let mut child = Command::new(ffmpeg)
        .arg("-v")
        .arg("error")
        .arg("-nostdin")
        .arg("-i")
        .arg(audio)
        .arg("-ac")
        .arg("1")
        .arg("-ar")
        .arg(DEFAULT_SAMPLE_RATE.to_string())
        .arg("-f")
        .arg("f32le")
        .arg("pipe:1")
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .context("No se pudo iniciar ffmpeg")?;

    let max_bytes = MAX_SAMPLES * std::mem::size_of::<f32>();
    let mut bytes = Vec::new();
    if let Some(stdout) = child.stdout.take() {
        stdout
            .take(max_bytes as u64)
            .read_to_end(&mut bytes)
            .context("No se pudo leer el audio decodificado")?;
    }
    let status = child.wait().context("ffmpeg terminó de forma inesperada")?;
    if !status.success() {
        bail!("ffmpeg no pudo decodificar el archivo");
    }
    let truncated = bytes.len() >= max_bytes;
    let samples: Vec<f32> = bytes
        .as_chunks::<4>()
        .0
        .iter()
        .map(|chunk| f32::from_le_bytes(*chunk))
        .collect();
    if samples.is_empty() {
        bail!("El archivo no contiene muestras de audio");
    }
    Ok((samples, truncated))
}

/// Picos min/max por bucket, en orden temporal. Sirven para la onda real y
/// son independientes del reproductor.
pub fn compute_peaks(samples: &[f32], buckets: usize) -> Vec<Peak> {
    if samples.is_empty() || buckets == 0 {
        return Vec::new();
    }
    let buckets = buckets.min(samples.len());
    let per = samples.len() / buckets;
    let mut out = Vec::with_capacity(buckets);
    for index in 0..buckets {
        let start = index * per;
        let end = if index + 1 == buckets {
            samples.len()
        } else {
            start + per
        };
        let slice = &samples[start..end];
        let mut min = f32::INFINITY;
        let mut max = f32::NEG_INFINITY;
        for &sample in slice {
            if sample < min {
                min = sample;
            }
            if sample > max {
                max = sample;
            }
        }
        out.push(Peak {
            index,
            start_secs: start as f64 / DEFAULT_SAMPLE_RATE as f64,
            end_secs: end as f64 / DEFAULT_SAMPLE_RATE as f64,
            min,
            max,
        });
    }
    out
}

/// Envolvente de novedad (diferencia positiva de energía logarítmica),
/// autocorrelación para estimar el periodo y picos locales como onsets.
pub fn detect_onsets_and_bpm(samples: &[f32], sample_rate: u32) -> (Vec<f64>, Option<f64>, f64) {
    const FRAME: usize = 1024;
    const HOP: usize = 512;
    if samples.len() < FRAME + HOP {
        return (Vec::new(), None, 0.0);
    }
    let frame_count = (samples.len() - FRAME) / HOP;
    let mut novelty = Vec::with_capacity(frame_count);
    let mut previous: f64 = 0.0;
    for i in 0..frame_count {
        let start = i * HOP;
        let mut sum = 0.0f64;
        for &s in &samples[start..start + FRAME] {
            sum += (s as f64) * (s as f64);
        }
        let level = (1.0 + sum / FRAME as f64).ln();
        novelty.push(if i == 0 {
            0.0
        } else {
            (level - previous).max(0.0)
        });
        previous = level;
    }
    // Suavizado de 3 muestras para no contar ruido como onset.
    let smooth: Vec<f64> = novelty
        .iter()
        .enumerate()
        .map(|(i, _)| {
            let a = novelty[i.saturating_sub(1)];
            let b = novelty[i];
            let c = novelty[(i + 1).min(novelty.len() - 1)];
            (a + 2.0 * b + c) / 4.0
        })
        .collect();

    let mean = smooth.iter().sum::<f64>() / smooth.len() as f64;
    let variance =
        smooth.iter().map(|v| (v - mean) * (v - mean)).sum::<f64>() / smooth.len() as f64;
    let threshold = mean + 0.8 * variance.sqrt();
    let frame_secs = HOP as f64 / sample_rate as f64;
    let min_gap = (0.12 / frame_secs).round().max(1.0) as usize;
    let mut onsets: Vec<f64> = Vec::new();
    let mut last = usize::MAX;
    for i in 1..smooth.len().saturating_sub(1) {
        if smooth[i] < threshold || smooth[i] < smooth[i - 1] || smooth[i] < smooth[i + 1] {
            continue;
        }
        if last == usize::MAX || i - last >= min_gap {
            onsets.push(i as f64 * frame_secs);
            last = i;
        }
    }

    // BPM: autocorrelación normalizada de la novedad en el rango 60..180.
    let lag_min = ((60.0 / 180.0) / frame_secs).round().max(2.0) as usize;
    // Periodo a 60 BPM = 1 s; el lag mayor corresponde al BPM minimo.
    let lag_max = (1.0 / frame_secs)
        .round()
        .min((smooth.len() / 2).max(2) as f64) as usize;
    let mut correlations = vec![0.0f64; lag_max + 1];
    for lag in lag_min..=lag_max {
        let mut cross = 0.0;
        let mut aa = 0.0;
        let mut bb = 0.0;
        for i in 0..(smooth.len() - lag) {
            cross += smooth[i] * smooth[i + lag];
            aa += smooth[i] * smooth[i];
            bb += smooth[i + lag] * smooth[i + lag];
        }
        let denom = (aa * bb).sqrt();
        if denom > f64::EPSILON {
            correlations[lag] = cross / denom;
        }
    }
    let mut best_lag = lag_min;
    for (offset, corr) in correlations[lag_min..=lag_max].iter().enumerate() {
        if *corr > correlations[best_lag] {
            best_lag = lag_min + offset;
        }
    }
    let best_corr = correlations[best_lag];
    // Evita bajar de octava (120 -> 60 BPM): entre correlations casi iguales
    // se prefiere el periodo más corto. Es determinista y reproducible.
    let mut chosen_lag = best_lag;
    for (offset, corr) in correlations[lag_min..best_lag].iter().enumerate() {
        if *corr >= best_corr * 0.90 {
            chosen_lag = lag_min + offset;
            break;
        }
    }
    let mut bpm = None;
    let mut confidence = 0.0;
    if chosen_lag > 0 && best_corr >= 0.18 {
        let raw = 60.0 / (chosen_lag as f64 * frame_secs);
        if (55.0..=190.0).contains(&raw) {
            bpm = Some((raw * 10.0).round() / 10.0);
            confidence = best_corr.clamp(0.0, 1.0);
        }
    }
    (onsets, bpm, confidence)
}

/// Energía: RMS en dBFS y una versión normalizada 0..1 (no LUFS: no se
/// presenta como medición de loudness normalizada).
pub fn energy_levels(samples: &[f32]) -> (Option<f64>, Option<f64>) {
    if samples.is_empty() {
        return (None, None);
    }
    let mean_square = samples
        .iter()
        .map(|s| (*s as f64) * (*s as f64))
        .sum::<f64>()
        / samples.len() as f64;
    let rms = mean_square.sqrt();
    let db = 20.0 * (rms + 1e-12).log10();
    let normalized = ((db + 60.0) / 60.0).clamp(0.0, 1.0);
    (Some(db), Some(normalized))
}

/// Cromagrama por Goertzel en 3 octavas + correlación con los perfiles de
/// Krumhansl. Si la correlación o el margen son bajos, devuelve `None`
/// (la UI mostrará `null`, nunca una tónica inventada).
pub fn estimate_key(samples: &[f32], sample_rate: u32) -> (Option<String>, Option<String>, f64) {
    const NOTE_NAMES: [&str; 12] = [
        "C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B",
    ];
    const MAJOR: [f64; 12] = [
        6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88,
    ];
    const MINOR: [f64; 12] = [
        6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17,
    ];
    const WINDOW: usize = 4096;
    const MAX_FRAMES: usize = 96;
    if samples.len() < WINDOW {
        return (None, None, 0.0);
    }
    let window: Vec<f64> = (0..WINDOW)
        .map(|i| 0.5 * (1.0 - (2.0 * std::f64::consts::PI * i as f64 / (WINDOW - 1) as f64).cos()))
        .collect();
    let step = ((samples.len() - WINDOW) / MAX_FRAMES).max(1);
    let mut chroma = [0.0f64; 12];
    let mut frames = 0usize;
    for start in (0..=(samples.len() - WINDOW)).step_by(step) {
        let block = &samples[start..start + WINDOW];
        if block.iter().map(|s| s * s).sum::<f32>() < 1e-8 {
            continue;
        }
        for octave in 2u32..=4 {
            for (pc, slot) in chroma.iter_mut().enumerate() {
                // A4 = 440 Hz; MIDI 69 = A4. Octavas 2..4 => C2..B4.
                let midi = 12 * (octave + 1) + pc as u32;
                let freq = 440.0 * 2.0f64.powf((midi as f64 - 69.0) / 12.0);
                *slot += goertzel_magnitude(block, &window, freq, sample_rate as f64);
            }
        }
        frames += 1;
        if frames >= MAX_FRAMES {
            break;
        }
    }
    if frames == 0 {
        return (None, None, 0.0);
    }
    let norm = chroma.iter().sum::<f64>();
    if norm <= f64::EPSILON {
        return (None, None, 0.0);
    }
    let chroma: Vec<f64> = chroma.iter().map(|v| v / norm).collect();

    let mut best = (0.0f64, 0usize, false);
    let mut second = 0.0f64;
    for pc in 0..12 {
        for (profile, is_minor) in [(MAJOR, false), (MINOR, true)] {
            let rotated: Vec<f64> = (0..12).map(|i| profile[(i + pc) % 12]).collect();
            let corr = pearson(&chroma, &rotated);
            if corr > best.0 {
                second = best.0;
                best = (corr, pc, is_minor);
            } else if corr > second {
                second = corr;
            }
        }
    }
    let confidence = (best.0 - second).max(0.0).clamp(0.0, 1.0);
    if best.0 < 0.35 || confidence < 0.02 {
        return (None, None, confidence);
    }
    let scale = if best.2 { "minor" } else { "major" };
    (
        Some(NOTE_NAMES[best.1].to_string()),
        Some(scale.to_string()),
        confidence,
    )
}

fn goertzel_magnitude(samples: &[f32], window: &[f64], freq: f64, sample_rate: f64) -> f64 {
    let omega = 2.0 * std::f64::consts::PI * freq / sample_rate;
    let coeff = 2.0 * omega.cos();
    let mut s1 = 0.0f64;
    let mut s2 = 0.0f64;
    for (i, &sample) in samples.iter().enumerate() {
        let value = window[i] * sample as f64;
        let s = value + coeff * s1 - s2;
        s2 = s1;
        s1 = s;
    }
    (s1 * s1 + s2 * s2 - coeff * s1 * s2).max(0.0).sqrt()
}

fn pearson(a: &[f64], b: &[f64]) -> f64 {
    let n = a.len() as f64;
    let mean_a = a.iter().sum::<f64>() / n;
    let mean_b = b.iter().sum::<f64>() / n;
    let mut num = 0.0;
    let mut da = 0.0;
    let mut db = 0.0;
    for i in 0..a.len() {
        let x = a[i] - mean_a;
        let y = b[i] - mean_b;
        num += x * y;
        da += x * x;
        db += y * y;
    }
    let denom = (da * db).sqrt();
    if denom <= f64::EPSILON {
        0.0
    } else {
        num / denom
    }
}

/// Nombre del sidecar de análisis junto al MP3 ( portable dentro de la
/// biblioteca; nunca se guarda una ruta absoluta en él).
pub fn analysis_sidecar_name(stem: &str) -> String {
    format!("{stem}.analysis.json")
}

pub fn write_sidecar(result: &AnalysisResult, dir: &Path, stem: &str) -> Result<PathBuf> {
    fs::create_dir_all(dir).context("No se pudo crear el directorio de análisis")?;
    let path = dir.join(analysis_sidecar_name(stem));
    let text = serde_json::to_string_pretty(result).context("No se pudo serializar el análisis")?;
    fs::write(&path, text).context("No se pudo escribir el sidecar de análisis")?;
    Ok(path)
}

/// Lee sidecars de análisis de un árbol de biblioteca, indexados por track_id.
pub fn read_sidecars(root: &Path) -> Vec<AnalysisResult> {
    fn walk(dir: &Path, out: &mut Vec<AnalysisResult>) {
        let Ok(entries) = fs::read_dir(dir) else {
            return;
        };
        for entry in entries.flatten() {
            let path = entry.path();
            if path.is_dir() {
                walk(&path, out);
            } else if path
                .file_name()
                .and_then(|n| n.to_str())
                .is_some_and(|n| n.ends_with(".analysis.json"))
            {
                if let Ok(text) = fs::read_to_string(&path) {
                    if let Ok(result) = serde_json::from_str::<AnalysisResult>(&text) {
                        out.push(result);
                    }
                }
            }
        }
    }
    let mut out = Vec::new();
    walk(root, &mut out);
    out
}

/// Encuentra el MP3 local de una pista leyendo los sidecars de metadata. El
/// campo `file` puede ser relativo (export portable) o absoluto (export
/// antiguo); en ambos casos el resultado es una ruta local existente.
pub fn find_local_audio(out_dir: &Path, track_id: &str) -> Option<PathBuf> {
    fn walk(dir: &Path, id: &str, out: &mut Vec<PathBuf>) {
        let Ok(entries) = fs::read_dir(dir) else {
            return;
        };
        for entry in entries.flatten() {
            let path = entry.path();
            if path.is_dir() {
                walk(&path, id, out);
            } else if path
                .file_name()
                .and_then(|n| n.to_str())
                .is_some_and(|n| n.ends_with(".info.json"))
            {
                let Ok(text) = fs::read_to_string(&path) else {
                    continue;
                };
                let Ok(info) = serde_json::from_str::<serde_json::Value>(&text) else {
                    continue;
                };
                if info.get("id").and_then(serde_json::Value::as_str) != Some(id) {
                    continue;
                }
                let Some(file) = info.get("file").and_then(serde_json::Value::as_str) else {
                    continue;
                };
                let candidate = PathBuf::from(file);
                let resolved = if candidate.is_absolute() {
                    candidate
                } else {
                    path.parent().unwrap_or(dir).join(candidate)
                };
                if resolved.is_file() {
                    out.push(resolved);
                }
            }
        }
    }
    let mut found = Vec::new();
    walk(out_dir, track_id, &mut found);
    found.sort();
    found.into_iter().next()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn peaks_cover_the_whole_signal() {
        let samples = vec![0.0f32, 1.0, -1.0, 0.5, -0.25];
        let peaks = compute_peaks(&samples, 2);
        assert_eq!(peaks.len(), 2);
        assert_eq!((peaks[0].min, peaks[0].max), (0.0, 1.0));
        assert_eq!((peaks[1].min, peaks[1].max), (-1.0, 0.5));
        assert!(peaks[0].end_secs <= peaks[1].start_secs + f64::EPSILON);
    }

    #[test]
    fn onset_detector_recovers_a_regular_pulse() {
        // Señal sintética SOLO en tests unitarios; nunca se expone como análisis
        // de un archivo del usuario.
        let sr = 22_050usize;
        let mut samples = vec![0.0f32; sr * 8];
        for beat in 0..16 {
            let start = beat * sr / 2; // 120 BPM
            for i in 0..(sr / 100) {
                samples[start + i] =
                    0.7 * (2.0 * std::f64::consts::PI * 440.0 * i as f64 / sr as f64).sin() as f32;
            }
        }
        let (onsets, bpm, confidence) = detect_onsets_and_bpm(&samples, sr as u32);
        assert!(!onsets.is_empty(), "no se detectaron onsets");
        let bpm = bpm.expect("BPM indeterminado en pulso regular");
        assert!((bpm - 120.0).abs() <= 6.0, "BPM={bpm}");
        assert!(confidence > 0.18);
    }

    #[test]
    fn energy_and_silence_are_distinguished() {
        let (db, energy) = energy_levels(&[0.0, 0.0]);
        assert!(db.is_some() && energy.is_some());
        let loud = energy_levels(&[0.9, -0.9]).1.unwrap();
        assert!(loud > energy.unwrap());
    }

    #[test]
    fn sidecar_roundtrip_keeps_version_and_confidence() {
        let result = AnalysisResult {
            track_id: "abc".into(),
            bpm: Some(128.0),
            musical_key: Some("A".into()),
            confidence: 0.81,
            ..Default::default()
        };
        let dir = std::env::temp_dir().join(format!("juicy-analysis-test-{}", std::process::id()));
        let path = write_sidecar(&result, &dir, "01 - Prueba").unwrap();
        let loaded =
            serde_json::from_str::<AnalysisResult>(&fs::read_to_string(&path).unwrap()).unwrap();
        assert_eq!(loaded.track_id, "abc");
        assert_eq!(loaded.analyzer_version, ANALYZER_VERSION);
        assert_eq!(loaded.confidence, 0.81);
        fs::remove_dir_all(dir).ok();
    }
}
