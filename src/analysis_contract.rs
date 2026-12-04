//! `analysis-contract/v1` — contrato de análisis puro y reutilizable.
//!
//! Módulo sin ffmpeg, sin ficheros, sin SQLite y sin red: sólo tipos, reglas y
//! transformaciones deterministas. Lo usa el DSP de `analysis.rs` para publicar
//! su resultado y lo usará el endpoint `POST /tracks/{id}/analyze` (agente 6).
//!
//! Fuentes verificadas: `docs/f1/05-contrato-analisis.md` §§1–3 y §6,
//! `DECISIONS.md` D-F1-13 / D-F2-03 (rueda canónica Am=1A, C=1B),
//! `src/db.rs:268-294` (anclas `src/db.rs:2344-2345`).
//! Bajo puerta humana D8 quedan el significado musical del salto +7 y la
//! ratificación de la escala de energía: este módulo **codifica** la propuesta
//! con `policy_version`, pero no la activa en ningún consumidor.
//!
//! Regla dura: `origin=user` nunca se sobrescribe (`set_analysis_field`).

use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::collections::BTreeMap;

/// Identificador del contrato. Viaja en cada respuesta.
pub const CONTRACT: &str = "analysis-contract/v1";
/// Versión del analizador que emite el contrato v1. Cambia respecto a
/// `juicy-analysis-rust-v1` porque `energy` pasa a ser 1–10 (antes 0–1):
/// invalida sidecars y claves de idempotencia antiguas. **Cambio de valor de
/// constante, no de firma pública**; documentado en
/// `docs/f2/wave1-05-analisis.md`.
pub const ANALYZER_VERSION: &str = "juicy-analysis-rust-v2";
/// Política de la rueda canónica única (D-F1-13).
pub const CAMELOT_POLICY: &str = "camelot-v1";
/// Escala de energía propuesta, pendiente de ratificación D8.
pub const ENERGY_SCALE: &str = "1-10";
pub const DEFAULT_BUCKETS: usize = 200;

/// Códigos de razón. `value=null` siempre va acompañado de al menos uno.
pub mod reason {
    pub const SILENCE: &str = "SILENCE";
    pub const KEY_UNDETERMINED: &str = "KEY_UNDETERMINED";
    pub const KEY_MARGIN_LOW: &str = "KEY_MARGIN_LOW";
    pub const BPM_LOW_CONFIDENCE: &str = "BPM_LOW_CONFIDENCE";
    pub const BPM_OCTAVE_UNCERTAIN: &str = "BPM_OCTAVE_UNCERTAIN";
    pub const AUTOCORR_WEAK: &str = "AUTOCORR_WEAK";
    pub const LUFS_UNAVAILABLE: &str = "LUFS_UNAVAILABLE";
    pub const ENERGY_FLOOR: &str = "ENERGY_FLOOR";
    pub const TRUNCATED_90MIN: &str = "TRUNCATED_90MIN";
    pub const TRUE_PEAK_HIGH: &str = "TRUE_PEAK_HIGH";
    pub const GAIN_CLAMPED: &str = "GAIN_CLAMPED";
    pub const MARKER_LOW_CONFIDENCE: &str = "MARKER_LOW_CONFIDENCE";
    pub const MANUAL_OVERRIDE_PRESENT: &str = "MANUAL_OVERRIDE_PRESENT";
    pub const DEGRADED_TRUE_PEAK: &str = "DEGRADED_TRUE_PEAK";
    pub const DEGRADED_KEY: &str = "DEGRADED_KEY";
    pub const DEGRADED_TIER_3: &str = "DEGRADED_TIER_3";
    pub const CAMELOT_UNKNOWN_NOTE: &str = "CAMELOT_UNKNOWN_NOTE";
    pub const CAMELOT_AMBIGUOUS_SCALE: &str = "CAMELOT_AMBIGUOUS_SCALE";
}

fn push_once(codes: &mut Vec<String>, code: &str) {
    if !codes.iter().any(|c| c == code) {
        codes.push(code.to_string());
    }
}

/// Procedencia de un valor. `User` gana siempre; el orden del enum NO define
/// precedencia (coherente con `src/db.rs:412-437`).
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FieldOrigin {
    #[default]
    Analysis,
    User,
    Id3,
    SourceCanonical,
    Heuristic,
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AnalysisStatus {
    #[default]
    Ok,
    Partial,
    Unsupported,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AnalysisField {
    Bpm,
    Key,
    Energy,
    Waveform,
    Loudness,
    Markers,
}

impl AnalysisField {
    pub fn all() -> [Self; 6] {
        [
            Self::Bpm,
            Self::Key,
            Self::Energy,
            Self::Waveform,
            Self::Loudness,
            Self::Markers,
        ]
    }

    pub fn as_str(self) -> &'static str {
        match self {
            Self::Bpm => "bpm",
            Self::Key => "key",
            Self::Energy => "energy",
            Self::Waveform => "waveform",
            Self::Loudness => "loudness",
            Self::Markers => "markers",
        }
    }
}

/// Un campo del contrato. `value=null` + `confidence=0` + `reason_codes` es
/// obligatorio cuando el dato no es fiable; nunca se inventa un número.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct FieldValue<T> {
    pub value: Option<T>,
    pub confidence: f64,
    pub origin: FieldOrigin,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub method: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub scale: Option<String>,
    pub reason_codes: Vec<String>,
}

impl<T> Default for FieldValue<T> {
    fn default() -> Self {
        Self {
            value: None,
            confidence: 0.0,
            origin: FieldOrigin::Analysis,
            method: String::new(),
            scale: None,
            reason_codes: Vec::new(),
        }
    }
}

impl<T> FieldValue<T> {
    /// Campo derivado del análisis. La confianza la fija el productor del dato.
    pub fn analysis(value: Option<T>, confidence: f64, method: &str) -> Self {
        Self {
            value,
            confidence: confidence.clamp(0.0, 1.0),
            origin: FieldOrigin::Analysis,
            method: method.to_string(),
            scale: None,
            reason_codes: Vec::new(),
        }
    }

    pub fn with_reason(mut self, code: &str) -> Self {
        push_once(&mut self.reason_codes, code);
        self
    }

    pub fn with_scale(mut self, scale: &str) -> Self {
        self.scale = Some(scale.to_string());
        self
    }

    pub fn is_null(&self) -> bool {
        self.value.is_none()
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct KeyValue {
    pub musical: String,
    pub camelot: String,
    pub scale: String,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct LoudnessValue {
    pub lufs_i: Option<f64>,
    pub true_peak_dbtp: Option<f64>,
    pub rms_dbfs: Option<f64>,
    pub suggested_gain_db: Option<f64>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct WaveformValue {
    /// Pares `[min, max]` por bucket, en orden temporal.
    pub peaks: Vec<[f64; 2]>,
    pub buckets: usize,
    pub sample_rate: u32,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct MarkerValue {
    pub kind: String,
    pub time_secs: f64,
    pub confidence: f64,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct AnalysisFields {
    pub bpm: FieldValue<f64>,
    pub key: FieldValue<KeyValue>,
    pub energy: FieldValue<f64>,
    pub waveform: FieldValue<WaveformValue>,
    pub loudness: FieldValue<LoudnessValue>,
    pub markers: FieldValue<Vec<MarkerValue>>,
}

/// Entrada del endpoint. `force`, `fields` y `budget_ms` son extensiones v1;
/// con `Default` el comportamiento es el de hoy (`path` opcional, 200 buckets,
/// `wait=false`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct AnalysisRequest {
    pub track_id: String,
    /// Relativa al `out_dir`; `..` rechazado por el endpoint.
    pub path: Option<String>,
    pub buckets: usize,
    pub wait: bool,
    /// Recomputa, pero NUNCA escribe campos manuales.
    pub force: bool,
    pub fields: Vec<AnalysisField>,
    pub budget_ms: Option<u64>,
}

impl Default for AnalysisRequest {
    fn default() -> Self {
        Self {
            track_id: String::new(),
            path: None,
            buckets: DEFAULT_BUCKETS,
            wait: false,
            force: false,
            fields: AnalysisField::all().to_vec(),
            budget_ms: None,
        }
    }
}

/// Aserición manual. `origin` debe ser `User`; otros orígenes se ignoran.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct ManualOverride {
    pub value: Value,
    pub origin: FieldOrigin,
    pub observed_at: u64,
}

impl Default for ManualOverride {
    fn default() -> Self {
        Self {
            value: Value::Null,
            origin: FieldOrigin::User,
            observed_at: 0,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct Provenance {
    pub input_sha256: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub sidecar: Option<String>,
    pub manual_wins: bool,
    /// Campo -> `"user"`. La aserción del análisis queda como referencia.
    pub superseded_by: BTreeMap<String, String>,
}

/// Respuesta `analysis-contract/v1`. Se serialized tal cual en
/// `POST/GET /tracks/{id}/analyze`, `GET /tracks/{id}/analysis` y `/info`.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct AnalysisResult {
    pub contract: String,
    pub analysis_id: String,
    pub track_id: String,
    pub input_sha256: String,
    pub analyzer_version: String,
    pub computed_at: u64,
    pub status: AnalysisStatus,
    pub degraded_tier: u8,
    pub overall_confidence: f64,
    pub fields: AnalysisFields,
    pub manual_overrides: BTreeMap<String, ManualOverride>,
    pub provenance: Provenance,
    pub reason_codes_global: Vec<String>,
}

impl Default for AnalysisResult {
    fn default() -> Self {
        Self {
            contract: CONTRACT.to_string(),
            analysis_id: String::new(),
            track_id: String::new(),
            input_sha256: String::new(),
            analyzer_version: ANALYZER_VERSION.to_string(),
            computed_at: 0,
            status: AnalysisStatus::Unsupported,
            degraded_tier: 0,
            overall_confidence: 0.0,
            fields: AnalysisFields::default(),
            manual_overrides: BTreeMap::new(),
            provenance: Provenance::default(),
            reason_codes_global: Vec::new(),
        }
    }
}

// ---------------------------------------------------------------------------
// Rueda Camelot canónica única (D-F1-13 / D-F2-03)
// ---------------------------------------------------------------------------

/// Resolución de una tónica a la rueda canónica. `None` en los campos de valor
/// significa «no publicar»; la UI muestra `null`, nunca una tónica inventada.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct CamelotResolution {
    pub musical: Option<String>,
    pub camelot: Option<String>,
    pub scale: Option<String>,
    pub confidence: f64,
    pub reason_codes: Vec<String>,
}

// Tablas explícitas por clase de tónica (no fórmula inventada), alineadas con
// docs/f1/05-contrato-analisis.md:99-102 y db.rs:268-294 salvo el discrepancia
// 11B/12B documentada en docs/f2/wave1-05-analisis.md.
const MAJOR_BY_PC: [u8; 12] = [1, 8, 3, 10, 5, 12, 7, 2, 9, 4, 11, 6];
const MINOR_BY_PC: [u8; 12] = [10, 5, 12, 7, 2, 9, 4, 11, 6, 1, 8, 3];
const MAJOR_CANON: [&str; 12] = [
    "C", "G", "D", "A", "E", "B", "F#", "C#", "G#", "D#", "A#", "F",
];
const MINOR_CANON: [&str; 12] = [
    "Am", "Em", "Bm", "F#m", "C#m", "G#m", "D#m", "A#m", "Fm", "Cm", "Gm", "Dm",
];
const NOTE_PC: [(&str, usize); 17] = [
    ("c", 0),
    ("c#", 1),
    ("db", 1),
    ("d", 2),
    ("d#", 3),
    ("eb", 3),
    ("e", 4),
    ("f", 5),
    ("f#", 6),
    ("gb", 6),
    ("g", 7),
    ("g#", 8),
    ("ab", 8),
    ("a", 9),
    ("a#", 10),
    ("bb", 10),
    ("b", 11),
];

fn canonical(n: u8, minor: bool) -> CamelotResolution {
    if !(1..=12).contains(&n) {
        return CamelotResolution {
            reason_codes: vec![reason::CAMELOT_UNKNOWN_NOTE.to_string()],
            ..Default::default()
        };
    }
    let index = (n - 1) as usize;
    CamelotResolution {
        musical: Some(
            if minor {
                MINOR_CANON[index]
            } else {
                MAJOR_CANON[index]
            }
            .to_string(),
        ),
        camelot: Some(format!("{}{}", n, if minor { 'A' } else { 'B' })),
        scale: Some(if minor { "minor" } else { "major" }.to_string()),
        confidence: 1.0, // certeza de la tabla; la confianza del análisis se aplica después
        reason_codes: Vec::new(),
    }
}

/// Única fuente de la rueda canonical. Acepta notas (`Am`, `C`, `F#m`, `Bb`),
/// Camelot (`1A`, `12B`) y Open Key (`8m`, `12d`). Si la escala es ambigua
/// (nota sola sin `scale`) devuelve `null` + `CAMELOT_AMBIGUOUS_SCALE`.
pub fn camelot_of(note: &str, scale: Option<&str>) -> CamelotResolution {
    let raw = note.trim();
    if raw.is_empty() || raw.eq_ignore_ascii_case("unknown") || raw.eq_ignore_ascii_case("n/a") {
        return CamelotResolution {
            reason_codes: vec![reason::CAMELOT_UNKNOWN_NOTE.to_string()],
            ..Default::default()
        };
    }
    let s = raw.to_lowercase().replace('♯', "#").replace(' ', "");

    // Notación directa: Camelot 1A..12B u Open Key 1m..12d.
    let digits = s.len() - s.trim_start_matches(|c: char| c.is_ascii_digit()).len();
    if digits > 0 {
        let number = s[..digits].parse::<u8>().ok();
        if let (Some(n), Some(kind)) = (number, s[digits..].chars().next()) {
            let minor = matches!(kind, 'a' | 'm');
            if matches!(kind, 'a' | 'b' | 'm' | 'd') && (1..=12).contains(&n) {
                return canonical(n, minor);
            }
        }
        return CamelotResolution {
            reason_codes: vec![reason::CAMELOT_UNKNOWN_NOTE.to_string()],
            ..Default::default()
        };
    }

    // Nota con sufijo de escala, o nota + parámetro `scale`.
    let (stem, from_note) = if let Some(r) = s.strip_suffix("minor") {
        (r, Some(true))
    } else if let Some(r) = s.strip_suffix("min") {
        (r, Some(true))
    } else if let Some(r) = s.strip_suffix("major") {
        (r, Some(false))
    } else if let Some(r) = s.strip_suffix("maj") {
        (r, Some(false))
    } else if s.len() > 1 && s.ends_with('m') {
        (&s[..s.len() - 1], Some(true))
    } else {
        (s.as_str(), None)
    };
    let from_param = scale.and_then(|v| {
        let v = v.trim().to_lowercase();
        if v.starts_with("min") {
            Some(true)
        } else if v.starts_with("maj") || v == "major" {
            Some(false)
        } else {
            None
        }
    });
    let minor = match (from_note, from_param) {
        (Some(a), Some(b)) if a != b => {
            return CamelotResolution {
                reason_codes: vec![reason::CAMELOT_AMBIGUOUS_SCALE.to_string()],
                ..Default::default()
            }
        }
        (Some(v), _) | (_, Some(v)) => v,
        (None, None) => {
            return CamelotResolution {
                reason_codes: vec![reason::CAMELOT_AMBIGUOUS_SCALE.to_string()],
                ..Default::default()
            }
        }
    };
    let Some((_, pc)) = NOTE_PC.iter().find(|(name, _)| *name == stem) else {
        return CamelotResolution {
            reason_codes: vec![reason::CAMELOT_UNKNOWN_NOTE.to_string()],
            ..Default::default()
        };
    };
    let n = if minor {
        MINOR_BY_PC[*pc]
    } else {
        MAJOR_BY_PC[*pc]
    };
    canonical(n, minor)
}

// ---------------------------------------------------------------------------
// Energía 1–10 y ganancia (propuesta §3, pendiente de D8)
// ---------------------------------------------------------------------------

/// Resultado del mapeo LUFS → 1–10. Sin LUFS, `value=null` y jamás se usa el
/// suelo para inventar energía (el RMS 0..1 queda como `rms_dbfs` auxiliar).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct EnergyResolution {
    pub value: Option<f64>,
    pub confidence: f64,
    pub reason_codes: Vec<String>,
}

/// Anclas verificadas: -30 LUFS → 1, -14 → 6, -6 → 10; redondeo a 0.1.
pub fn energy_from_lufs(lufs_i: Option<f64>) -> EnergyResolution {
    let Some(lufs) = lufs_i.filter(|v| v.is_finite()) else {
        return EnergyResolution {
            value: None,
            confidence: 0.0,
            reason_codes: vec![reason::LUFS_UNAVAILABLE.to_string()],
        };
    };
    // El tramo -30..-14 usa coeficiente 5, no 9: con 9 se alcanzaría 10.0 en
    // -14 LUFS, contradiciendo el ancla -14→6 de docs/f1/05-contrato-analisis.md:111
    // y de D-F1-13. La fórmula escrita en :109 (`1 + 9·(lufs+30)/16`) tiene un
    // error tipográfico; prevalecen las tres anclas (-30→1, -14→6, -6→10).
    let (value, floor) = if lufs <= -30.0 {
        (1.0, true)
    } else if lufs <= -14.0 {
        (1.0 + 5.0 * (lufs + 30.0) / 16.0, false)
    } else if lufs <= -6.0 {
        (6.0 + 4.0 * (lufs + 14.0) / 8.0, false)
    } else {
        (10.0, false)
    };
    let value = (value * 10.0).round() / 10.0;
    let mut codes = Vec::new();
    if floor {
        codes.push(reason::ENERGY_FLOOR.to_string());
    }
    EnergyResolution {
        value: Some(value.clamp(1.0, 10.0)),
        confidence: 0.8,
        reason_codes: codes,
    }
}

/// `clamp(-14 - lufs, -6, +6)` limitado por el techo (`-1 - true_peak`).
pub fn suggested_gain_db(
    lufs_i: Option<f64>,
    true_peak_dbtp: Option<f64>,
) -> (Option<f64>, Vec<String>) {
    let Some(lufs) = lufs_i.filter(|v| v.is_finite()) else {
        return (None, vec![reason::LUFS_UNAVAILABLE.to_string()]);
    };
    let wanted = -14.0 - lufs;
    let mut gain = wanted.clamp(-6.0, 6.0);
    let mut codes = Vec::new();
    if let Some(peak) = true_peak_dbtp.filter(|v| v.is_finite()) {
        if peak > -1.0 {
            codes.push(reason::TRUE_PEAK_HIGH.to_string());
        }
        let headroom = (-1.0 - peak).max(-6.0);
        if headroom < gain {
            gain = headroom;
            codes.push(reason::GAIN_CLAMPED.to_string());
        }
    }
    if (wanted - gain).abs() > f64::EPSILON && !codes.iter().any(|c| c == reason::GAIN_CLAMPED) {
        codes.push(reason::GAIN_CLAMPED.to_string());
    }
    (Some((gain * 10.0).round() / 10.0), codes)
}

// ---------------------------------------------------------------------------
// Precedencia, finalización e idempotencia
// ---------------------------------------------------------------------------

/// Único punto donde se decide si un valor analizado puede entrar. Devuelve
/// `false` y conserva el valor anterior si el campo es `origin=user`.
/// **`force=true` no puede saltarse esta regla.**
pub fn set_analysis_field<T>(slot: &mut FieldValue<T>, candidate: FieldValue<T>) -> bool {
    if slot.origin == FieldOrigin::User {
        push_once(&mut slot.reason_codes, reason::MANUAL_OVERRIDE_PRESENT);
        return false;
    }
    *slot = candidate;
    true
}

/// Fusiona campos analizados respetando las aserciones manuales ya presentes.
pub fn merge_analysis_fields(base: &mut AnalysisFields, incoming: AnalysisFields) {
    set_analysis_field(&mut base.bpm, incoming.bpm);
    set_analysis_field(&mut base.key, incoming.key);
    set_analysis_field(&mut base.energy, incoming.energy);
    set_analysis_field(&mut base.waveform, incoming.waveform);
    set_analysis_field(&mut base.loudness, incoming.loudness);
    set_analysis_field(&mut base.markers, incoming.markers);
}

fn set_manual<T>(slot: &mut FieldValue<T>, value: T) -> bool {
    if slot.origin == FieldOrigin::User {
        return false;
    }
    // El timestamp de la aserción vive en `manual_overrides`, no en el campo.
    *slot = FieldValue {
        value: Some(value),
        confidence: 1.0,
        origin: FieldOrigin::User,
        method: "manual".to_string(),
        scale: slot.scale.clone(),
        reason_codes: vec![reason::MANUAL_OVERRIDE_PRESENT.to_string()],
    };
    true
}

/// Aplica correcciones del DJ. Sólo acepta `origin=user`; deja la aserción del
/// análisis como referencia en `provenance.superseded_by` y recalcula el
/// sobre el conjunto completo. Nunca llama a `update_track_meta`.
pub fn apply_manual_overrides(
    result: &mut AnalysisResult,
    overrides: &BTreeMap<String, ManualOverride>,
) {
    for (field, ov) in overrides {
        if ov.origin != FieldOrigin::User {
            continue;
        }
        let applied = match field.as_str() {
            "bpm" => serde_json::from_value::<f64>(ov.value.clone())
                .ok()
                .map(|v| set_manual(&mut result.fields.bpm, v)),
            "key" => serde_json::from_value::<KeyValue>(ov.value.clone())
                .ok()
                .map(|v| set_manual(&mut result.fields.key, v)),
            "energy" => serde_json::from_value::<f64>(ov.value.clone())
                .ok()
                .map(|v| set_manual(&mut result.fields.energy, v)),
            "loudness" => serde_json::from_value::<LoudnessValue>(ov.value.clone())
                .ok()
                .map(|v| set_manual(&mut result.fields.loudness, v)),
            "waveform" => serde_json::from_value::<WaveformValue>(ov.value.clone())
                .ok()
                .map(|v| set_manual(&mut result.fields.waveform, v)),
            "markers" => serde_json::from_value::<Vec<MarkerValue>>(ov.value.clone())
                .ok()
                .map(|v| set_manual(&mut result.fields.markers, v)),
            _ => None,
        };
        if applied == Some(true) {
            result.manual_overrides.insert(field.clone(), ov.clone());
            result.provenance.manual_wins = true;
            result
                .provenance
                .superseded_by
                .insert(field.clone(), "user".to_string());
        }
    }
    finalize(result);
}

/// Confianza media ponderada de los campos no nulos, con penalización por
/// degradación. Degradar nunca inventa valores: sólo reduce campos y baja
/// esta cifra (§5 del contrato).
pub fn compute_overall_confidence(fields: &AnalysisFields, degraded_tier: u8) -> f64 {
    let weighted = [
        (fields.bpm.value.is_some(), fields.bpm.confidence, 0.20),
        (fields.key.value.is_some(), fields.key.confidence, 0.20),
        (
            fields.energy.value.is_some(),
            fields.energy.confidence,
            0.20,
        ),
        (
            fields.loudness.value.is_some(),
            fields.loudness.confidence,
            0.15,
        ),
        (
            fields.waveform.value.is_some(),
            fields.waveform.confidence,
            0.15,
        ),
        (
            fields.markers.value.is_some(),
            fields.markers.confidence,
            0.10,
        ),
    ];
    let total: f64 = weighted
        .iter()
        .map(|(has, c, w)| if *has { c.clamp(0.0, 1.0) * w } else { 0.0 })
        .sum();
    let mass: f64 = weighted
        .iter()
        .map(|(has, _, w)| if *has { *w } else { 0.0 })
        .sum();
    let base = if mass > 0.0 { total / mass } else { 0.0 };
    let penalty = 1.0 - 0.1 * (degraded_tier.min(3) as f64);
    ((base * penalty) * 100.0).round() / 100.0
}

fn derive_status(fields: &AnalysisFields, degraded_tier: u8) -> AnalysisStatus {
    let any = fields.bpm.value.is_some()
        || fields.key.value.is_some()
        || fields.energy.value.is_some()
        || fields.loudness.value.is_some()
        || fields.waveform.value.is_some()
        || fields.markers.value.is_some();
    if !any {
        return AnalysisStatus::Unsupported;
    }
    let missing = fields.bpm.value.is_none()
        || fields.key.value.is_none()
        || fields.energy.value.is_none()
        || fields.loudness.value.is_none()
        || fields.waveform.value.is_none();
    if degraded_tier > 0 || missing {
        AnalysisStatus::Partial
    } else {
        AnalysisStatus::Ok
    }
}

/// Recalcula `reason_codes_global`, `overall_confidence` y `status`. Llamar
/// siempre después de montar o fusionar un resultado.
pub fn finalize(result: &mut AnalysisResult) {
    let mut codes = Vec::new();
    for field_codes in [
        &result.fields.bpm.reason_codes,
        &result.fields.key.reason_codes,
        &result.fields.energy.reason_codes,
        &result.fields.waveform.reason_codes,
        &result.fields.loudness.reason_codes,
        &result.fields.markers.reason_codes,
    ] {
        for code in field_codes {
            push_once(&mut codes, code);
        }
    }
    if result.provenance.manual_wins {
        push_once(&mut codes, reason::MANUAL_OVERRIDE_PRESENT);
    }
    match result.degraded_tier {
        1 => push_once(&mut codes, reason::DEGRADED_TRUE_PEAK),
        2 => push_once(&mut codes, reason::DEGRADED_KEY),
        3 => push_once(&mut codes, reason::DEGRADED_TIER_3),
        _ => {}
    }
    result.reason_codes_global = codes;
    result.overall_confidence = compute_overall_confidence(&result.fields, result.degraded_tier);
    result.status = derive_status(&result.fields, result.degraded_tier);
}

/// Clave de idempotencia del job: `(sha256, analyzer_version, contract)`.
pub fn idempotency_key(input_sha256: &str, analyzer_version: &str) -> String {
    format!("{CONTRACT}|{analyzer_version}|{input_sha256}")
}

/// SHA-256 hexadecimal del audio. Para archivos grandes, el endpoint puede
/// pasar el hash calculado en streaming; esta función es la opción simple.
pub fn sha256_hex(bytes: &[u8]) -> String {
    use sha2::{Digest, Sha256};
    let mut digest = Sha256::new();
    digest.update(bytes);
    format!("{:x}", digest.finalize())
}

#[cfg(test)]
mod unit {
    use super::*;

    #[test]
    fn canonical_wheel_anchors() {
        assert_eq!(camelot_of("Am", None).camelot.as_deref(), Some("1A"));
        assert_eq!(
            camelot_of("C", Some("major")).camelot.as_deref(),
            Some("1B")
        );
        assert_eq!(camelot_of("1A", None).musical.as_deref(), Some("Am"));
        assert_eq!(camelot_of("12B", None).musical.as_deref(), Some("F"));
        assert_eq!(
            camelot_of("F", Some("major")).camelot.as_deref(),
            Some("12B")
        );
        assert_eq!(
            camelot_of("Bb", Some("major")).camelot.as_deref(),
            Some("11B")
        );
    }

    #[test]
    fn user_origin_is_never_overwritten() {
        let mut slot = FieldValue::analysis(Some(999.0), 1.0, "manual");
        slot.origin = FieldOrigin::User;
        assert!(!set_analysis_field(
            &mut slot,
            FieldValue::analysis(Some(120.0), 0.9, "novelty+autocorr")
        ));
        assert_eq!(slot.value, Some(999.0));
        assert!(slot
            .reason_codes
            .iter()
            .any(|c| c == reason::MANUAL_OVERRIDE_PRESENT));
    }
}
