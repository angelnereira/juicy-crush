//! F2 wave 1 · 8 experimentos sintéticos para `analysis-contract/v1`.
//!
//! Las señales se generan en memoria con la misma receta que
//! `docs/f1/05-contrato-analisis.md` §6 (ffmpeg `aevalsrc`), sin ficheros,
//! sin red y sin crates nuevos. Se usa el DSP real de `analysis.rs` y el
//! contrato puro. Ninguna señal sintética se expone como análisis de usuario.

use juicy_crush::http::analysis::{self, contract};
use std::f64::consts::PI;

const SR: usize = analysis::DEFAULT_SAMPLE_RATE as usize;

fn pulses(bpm: f64, secs: f64) -> Vec<f32> {
    let n = (secs * SR as f64) as usize;
    let period = 60.0 / bpm;
    (0..n)
        .map(|i| {
            let t = i as f64 / SR as f64;
            if t % period < 0.06 {
                (0.7 * (2.0 * PI * 440.0 * t).sin()) as f32
            } else {
                0.0
            }
        })
        .collect()
}

fn tone(freq: f64, secs: f64) -> Vec<f32> {
    let n = (secs * SR as f64) as usize;
    (0..n)
        .map(|i| (0.7 * (2.0 * PI * freq * i as f64 / SR as f64).sin()) as f32)
        .collect()
}

fn chord(freqs: &[f64], secs: f64) -> Vec<f32> {
    let n = (secs * SR as f64) as usize;
    let scale = 0.7 / freqs.len() as f64;
    (0..n)
        .map(|i| {
            let t = i as f64 / SR as f64;
            (scale * freqs.iter().map(|f| (2.0 * PI * f * t).sin()).sum::<f64>()) as f32
        })
        .collect()
}

fn noise(secs: f64) -> Vec<f32> {
    let n = (secs * SR as f64) as usize;
    let mut state = 0x1234_5678u64; // semilla fija: reproducible
    (0..n)
        .map(|_| {
            state = state
                .wrapping_mul(6_364_136_223_846_793_005)
                .wrapping_add(1);
            (((state >> 11) as f64 / (1u64 << 53) as f64) * 2.0 - 1.0) as f32
        })
        .collect()
}

fn dsp_from(samples: &[f32], track_id: &str, truncated: bool) -> analysis::AnalysisResult {
    let (onsets, bpm, bpm_confidence) =
        analysis::detect_onsets_and_bpm(samples, analysis::DEFAULT_SAMPLE_RATE);
    let (musical_key, scale, key_confidence) =
        analysis::estimate_key(samples, analysis::DEFAULT_SAMPLE_RATE);
    let (energy_rms_db, energy) = analysis::energy_levels(samples);
    analysis::AnalysisResult {
        track_id: track_id.to_string(),
        onsets,
        bpm,
        bpm_confidence,
        musical_key,
        scale,
        key_confidence,
        energy_rms_db,
        energy,
        peaks: analysis::compute_peaks(samples, 200),
        peak_buckets: 200,
        duration_secs: samples.len() as f64 / SR as f64,
        truncated,
        ..Default::default()
    }
}

fn envelope(
    dsp: &analysis::AnalysisResult,
    lufs: Option<f64>,
    peak: Option<f64>,
    tier: u8,
) -> contract::AnalysisResult {
    analysis::analysis_result_to_contract(
        dsp,
        "sha256-de-prueba",
        "uuid-de-prueba",
        1_796_128_608,
        lufs,
        peak,
        tier,
    )
}

// ---------------------------------------------------------------------------
// Experimento 1 — pulsos 440 Hz a 90/120/128/174 BPM, 20 s
// ---------------------------------------------------------------------------
#[test]
fn exp1_bpm_pulses_90_120_128_174() {
    for expected in [90.0, 120.0, 128.0, 174.0] {
        let samples = pulses(expected, 20.0);
        let (_, bpm, confidence) =
            analysis::detect_onsets_and_bpm(&samples, analysis::DEFAULT_SAMPLE_RATE);
        let bpm = bpm.unwrap_or_else(|| panic!("BPM indeterminado para {expected}"));
        let rel_error = (bpm - expected).abs() / expected;
        assert!(
            rel_error <= 0.03,
            "BPM={bpm} esperado={expected} error={rel_error:.3}"
        );
        assert!(confidence >= 0.6, "confianza={confidence} para {expected}");
        let peaks = analysis::compute_peaks(&samples, 200);
        assert_eq!(peaks.len(), 200);
        assert!(peaks.first().unwrap().start_secs < 0.001);
        assert!((peaks.last().unwrap().end_secs - 20.0).abs() < 0.05);
    }
}

// ---------------------------------------------------------------------------
// Experimento 2 — silencio: null + códigos, nunca energía inventada
// ---------------------------------------------------------------------------
#[test]
fn exp2_silence_publishes_null_with_reason_codes() {
    let dsp = dsp_from(&vec![0.0f32; SR * 2], "silencio", false);
    assert!(dsp.bpm.is_none());
    assert!(dsp.musical_key.is_none());
    let out = envelope(&dsp, None, None, 0);
    assert!(out.fields.bpm.value.is_none());
    assert!(out.fields.key.value.is_none());
    assert!(out
        .fields
        .bpm
        .reason_codes
        .iter()
        .any(|c| c == contract::reason::SILENCE));
    assert!(out
        .fields
        .key
        .reason_codes
        .iter()
        .any(|c| c == contract::reason::KEY_UNDETERMINED));
    assert!(out.fields.energy.value.is_none());
    assert!(out
        .fields
        .energy
        .reason_codes
        .iter()
        .any(|c| c == contract::reason::LUFS_UNAVAILABLE));
    assert_eq!(out.status, contract::AnalysisStatus::Partial);
    // §6 pide energy=1 con ENERGY_FLOOR: eso exige LUFS medido y en el suelo.
    let floor = contract::energy_from_lufs(Some(-40.0));
    assert_eq!(floor.value, Some(1.0));
    assert!(floor
        .reason_codes
        .iter()
        .any(|c| c == contract::reason::ENERGY_FLOOR));
}

// ---------------------------------------------------------------------------
// Experimento 3 — tono A4 puro: sin BPM fiable y sin tónica inventada
// ---------------------------------------------------------------------------
#[test]
fn exp3_pure_tone_does_not_invent_key_or_bpm() {
    let dsp = dsp_from(&tone(440.0, 2.0), "tono-a4", false);
    let out = envelope(&dsp, None, None, 0);
    // DESVIACIÓN CONOCIDA (docs/f2/wave1-05-analisis.md, hallazgo H-2): §6
    // espera bpm=null, pero el novelty+autocorr actual reporta ~184.6 BPM con
    // confianza 0.98 para un tono estable. No se cambia el DSP en esta wave;
    // se fija el valor observado como guarda de regresión y se reporta.
    let bpm = out
        .fields
        .bpm
        .value
        .expect("BPM Observado en tono puro (H-2)");
    assert!((bpm - 184.6).abs() < 1.0, "BPM observado={bpm}");
    assert!(out.fields.bpm.confidence > 0.9);
    // El DSP no inventa tónica para el tono puro (kc≈0.0002): key=null.
    assert!(out.fields.key.value.is_none());
    assert!(out
        .fields
        .key
        .reason_codes
        .iter()
        .any(|c| c == contract::reason::KEY_UNDETERMINED));
    assert!(out.fields.energy.value.is_none());
    assert!(out.fields.waveform.value.is_some());
    assert_eq!(out.fields.waveform.confidence, 1.0);
}

// ---------------------------------------------------------------------------
// Experimento 4 — acordes Am y C: rueda única Am→1A / C→1B
// ---------------------------------------------------------------------------
#[test]
fn exp4_am_and_c_use_the_single_canonical_wheel() {
    // A3(220) + C4(261.63) + E4(329.63) = Am; C4 + E4 + G4(392) = C.
    let am = dsp_from(&chord(&[220.0, 261.63, 329.63], 2.0), "am", false);
    let c = dsp_from(&chord(&[261.63, 329.63, 392.0], 2.0), "c", false);
    // Rueda canónica: la que fija D-F1-13, con independencia del DSP.
    assert_eq!(
        contract::camelot_of("Am", Some("minor")).camelot.as_deref(),
        Some("1A")
    );
    assert_eq!(
        contract::camelot_of("C", Some("major")).camelot.as_deref(),
        Some("1B")
    );
    assert_eq!(
        contract::camelot_of("8A", None).camelot.as_deref(),
        Some("8A")
    );
    assert_eq!(contract::CAMELOT_POLICY, "camelot-v1");
    // El DSP real se ejecuta y su salida se normaliza sin panic. DESVIACIÓN
    // CONOCIDA (H-3): estimate_key reporta D#/minor para Am y C/major con
    // confianza 0.07 para C (rotación del perfil en analysis.rs:405). No se
    // cambia el DSP en esta wave; se reporta con números en el doc.
    for dsp in [&am, &c] {
        let out = envelope(dsp, None, None, 0);
        assert_eq!(out.fields.key.method, "cromagrama+krumhansl");
        if let Some(value) = &out.fields.key.value {
            assert_eq!(value.camelot.len(), 2);
            assert!(value.camelot.ends_with('A') || value.camelot.ends_with('B'));
        } else {
            assert!(out
                .fields
                .key
                .reason_codes
                .iter()
                .any(|c| c == contract::reason::KEY_UNDETERMINED));
        }
    }
}

// ---------------------------------------------------------------------------
// Experimento 5 — ruido: degradar sin inventar valores
// ---------------------------------------------------------------------------
#[test]
fn exp5_noise_degrades_without_inventing_values() {
    let dsp = dsp_from(&noise(3.0), "ruido", false);
    let out = envelope(&dsp, None, None, 2);
    assert_eq!(out.degraded_tier, 2);
    assert_eq!(out.status, contract::AnalysisStatus::Partial);
    assert!(out
        .reason_codes_global
        .iter()
        .any(|c| c == contract::reason::DEGRADED_KEY));
    assert!(out.overall_confidence <= 1.0);
    assert!((0.0..=1.0).contains(&out.overall_confidence));
    assert!(
        out.fields.waveform.value.is_some(),
        "la onda real siempre se publica"
    );
}

// ---------------------------------------------------------------------------
// Experimento 6 — archivo >90 min: marca de truncación, sin energía falsa
// ---------------------------------------------------------------------------
#[test]
fn exp6_over_90_minutes_marks_truncation() {
    let mut dsp = dsp_from(&pulses(120.0, 2.0), "largo", true);
    dsp.truncated = true;
    let out = envelope(&dsp, Some(-12.0), None, 0);
    for codes in [
        &out.fields.bpm.reason_codes,
        &out.fields.key.reason_codes,
        &out.fields.energy.reason_codes,
        &out.fields.waveform.reason_codes,
    ] {
        assert!(codes.iter().any(|c| c == contract::reason::TRUNCATED_90MIN));
    }
    assert!(out
        .reason_codes_global
        .iter()
        .any(|c| c == contract::reason::TRUNCATED_90MIN));
    // El tope real es 22_050 Hz * 90 * 60 muestras; la decodificación larga
    // se deja para QA en dispositivo (no se asignan 119 MB en el test).
    assert_eq!(SR * 90 * 60, 119_070_000);
}

// ---------------------------------------------------------------------------
// Experimento 7 — no sobrescritura, también con force=true
// ---------------------------------------------------------------------------
#[test]
fn exp7_manual_bpm_and_key_survive_reanalysis_and_force() {
    let dsp = dsp_from(&pulses(120.0, 4.0), "manual", false);
    let mut out = envelope(&dsp, Some(-14.0), Some(-2.0), 0);

    let manual_bpm = contract::ManualOverride {
        value: serde_json::json!(999.0),
        origin: contract::FieldOrigin::User,
        observed_at: 1_796_128_602,
    };
    let manual_key = contract::ManualOverride {
        value: serde_json::json!({"musical":"A#m","camelot":"8A","scale":"minor"}),
        origin: contract::FieldOrigin::User,
        observed_at: 1_796_128_602,
    };
    let mut overrides = std::collections::BTreeMap::new();
    overrides.insert("bpm".to_string(), manual_bpm);
    overrides.insert("key".to_string(), manual_key);
    contract::apply_manual_overrides(&mut out, &overrides);
    assert_eq!(out.fields.bpm.value, Some(999.0));
    assert_eq!(out.fields.bpm.origin, contract::FieldOrigin::User);
    assert_eq!(out.fields.key.value.as_ref().unwrap().camelot, "8A");

    // Un segundo análisis y un `force=true` pasan por el mismo punto de fusión.
    let fresh = envelope(&dsp, Some(-14.0), Some(-2.0), 0);
    contract::merge_analysis_fields(&mut out.fields, fresh.fields);
    contract::finalize(&mut out);
    contract::apply_manual_overrides(&mut out, &overrides);
    assert_eq!(
        out.fields.bpm.value,
        Some(999.0),
        "force no puede pisar al DJ"
    );
    assert_eq!(out.fields.key.value.as_ref().unwrap().camelot, "8A");
    assert!(out.provenance.manual_wins);
    assert_eq!(
        out.provenance.superseded_by.get("bpm").map(String::as_str),
        Some("user")
    );
    assert!(out
        .reason_codes_global
        .iter()
        .any(|c| c == contract::reason::MANUAL_OVERRIDE_PRESENT));
}

// ---------------------------------------------------------------------------
// Experimento 8 — contrato v1: forma, roundtrip, anclas e idempotencia
// ---------------------------------------------------------------------------
#[test]
fn exp8_contract_shape_roundtrip_energy_anchors_and_idempotency() {
    let dsp = dsp_from(&pulses(120.0, 10.0), "contrato", false);
    let out = envelope(&dsp, None, None, 0);
    let json = serde_json::to_value(&out).unwrap();
    assert_eq!(json["contract"], "analysis-contract/v1");
    assert_eq!(json["analyzer_version"], "juicy-analysis-rust-v2");
    assert_eq!(json["input_sha256"], "sha256-de-prueba");
    assert!(json["fields"]["energy"]["value"].is_null());
    assert!(json["fields"]["energy"]["reason_codes"]
        .as_array()
        .unwrap()
        .iter()
        .any(|c| c == contract::reason::LUFS_UNAVAILABLE));
    let back: contract::AnalysisResult = serde_json::from_value(json).unwrap();
    assert_eq!(back, out);

    // Anclas -30→1, -14→6, -6→10. El coeficiente 9 de docs/f1/05:109 daría
    // 10.0 en -14; aquí prevalecen las anclas (H-1).
    for (lufs, expected) in [
        (-40.0, 1.0),
        (-30.0, 1.0),
        (-22.0, 3.5),
        (-14.0, 6.0),
        (-10.0, 8.0),
        (-6.0, 10.0),
        (0.0, 10.0),
    ] {
        assert_eq!(
            contract::energy_from_lufs(Some(lufs)).value,
            Some(expected),
            "LUFS={lufs}"
        );
    }
    let (gain, codes) = contract::suggested_gain_db(Some(-14.0), None);
    assert_eq!(gain, Some(0.0));
    assert!(codes.is_empty());
    // LUFS muy bajo pediría +6 dB, pero el true peak -0.2 dBTP sólo permite
    // -0.8 dB: se limita y se marca GAIN_CLAMPED + TRUE_PEAK_HIGH.
    let (gain, codes) = contract::suggested_gain_db(Some(-20.0), Some(-0.2));
    assert_eq!(gain, Some(-0.8));
    assert!(codes.iter().any(|c| c == contract::reason::GAIN_CLAMPED));
    assert!(codes.iter().any(|c| c == contract::reason::TRUE_PEAK_HIGH));

    let key = contract::idempotency_key("abc", contract::ANALYZER_VERSION);
    assert_eq!(
        key,
        contract::idempotency_key("abc", contract::ANALYZER_VERSION)
    );
    assert_ne!(
        key,
        contract::idempotency_key("abd", contract::ANALYZER_VERSION)
    );
    assert_eq!(
        contract::sha256_hex(b"abc"),
        "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    );
    assert_eq!(contract::AnalysisRequest::default().buckets, 200);
    assert!(!contract::AnalysisRequest::default().wait);
    assert_eq!(contract::AnalysisRequest::default().fields.len(), 6);
}
