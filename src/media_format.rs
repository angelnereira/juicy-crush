//! Contrato tipado de formato/calidad (patrón `R` de C04/C08; B-05 de
//! `docs/auditoria-v0.1/ADAPTACION_RUST.md`, B-4 de `ADAPTACION_FLUTTER.md`).
//!
//! FR-004 / NFR-007. **Sin red, sin sockets, sin ejecución del APK, sin
//! endpoints de terceros y sin crates nuevos** (sólo `serde`/`serde_json`).
//!
//! Frontera: este módulo es un **contrato de datos local**. No descarga, importa,
//! respalda ni cachea audio de YouTube (ADR-00Y), no interpreta firmas ni tokens,
//! y no contiene tablas de correspondencias entre identificadores numéricos y
//! calidad: los valores de la investigación externa quedan `pending`. Ante datos
//! ausentes se declara `unknown`, nunca se rellenan valores por defecto
//! inventados. El identificador se conserva como **texto opaco**; `0` valores
//! numéricos de identificador son fabricados por este módulo.
//!
//! Marcaje de honestidad: el esquema, la denylist, el orden y el criterio del
//! clasificador son decisiones de diseño **`[inferido]`** de este repositorio;
//! no se presentan como comportamiento verificado de ningún servicio.

use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::collections::BTreeSet;

/// Versión del contrato propio (no una versión de servicio de tercero).
pub const CONTRACT_VERSION: u32 = 1;

fn contract_version() -> u32 {
    CONTRACT_VERSION
}

/// Procedencia del conjunto de calidades. `Unknown` es el valor por defecto:
/// sin catálogo declarado no hay opciones de calidad.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FormatCatalog {
    /// Sin catálogo: `unknown` explícito.
    #[default]
    Unknown,
    /// Catálogo propio y declarado por el llamador (fixture o biblioteca local).
    Local,
}

/// Campos que jamás forman parte de este contrato. Se detectan para rechazarlos
/// de forma determinista, no para transportarlos.
pub const DENIED_FIELDS: &[&str] = &[
    "url",
    "signatureCipher",
    "s",
    "sp",
    "n",
    "pot",
    "sig",
    "sts",
    "poToken",
];

/// Descriptor de un formato, tal como se declara en un payload propio.
///
/// Todos los campos de contenido son opcionales: su ausencia se reporta como
/// `unknown`, no se sustituye por un valor deducido. El campo `id` es opaco:
/// puede venir del alias `itag`, pero jamás se interpreta ni se convierte en
/// resolución, bitrate o codec.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Format {
    #[serde(default = "contract_version")]
    pub version: u32,
    #[serde(default, alias = "itag")]
    pub id: Option<String>,
    #[serde(default, alias = "mimeType")]
    pub mime_type: Option<String>,
    #[serde(default, alias = "contentLength")]
    pub content_length: Option<u64>,
    #[serde(default)]
    pub bitrate: Option<u64>,
    #[serde(default, alias = "qualityLabel")]
    pub quality_label: Option<String>,
    #[serde(default, alias = "audioQuality")]
    pub audio_quality: Option<String>,
    #[serde(default, alias = "audioChannels")]
    pub audio_channels: Option<u32>,
    #[serde(default)]
    pub width: Option<u32>,
    #[serde(default)]
    pub height: Option<u32>,
    #[serde(default)]
    pub fps: Option<u32>,
    /// Procedencia declarada por quien aporta el descriptor (p. ej. un fixture).
    /// Sin declaración no se atribuye a ningún servicio.
    #[serde(default)]
    pub origin: Option<String>,
    #[serde(default)]
    pub catalog: FormatCatalog,
    /// Anotaciones `x-unknown` de campos ausentes; sobreviven al roundtrip.
    #[serde(default, rename = "x-unknown", alias = "x_unknown")]
    pub unknown: Vec<String>,
}

impl Default for Format {
    fn default() -> Self {
        Self {
            version: CONTRACT_VERSION,
            id: None,
            mime_type: None,
            content_length: None,
            bitrate: None,
            quality_label: None,
            audio_quality: None,
            audio_channels: None,
            width: None,
            height: None,
            fps: None,
            origin: None,
            catalog: FormatCatalog::Unknown,
            unknown: Vec::new(),
        }
    }
}

/// Nombres de los campos observables del descriptor, en orden fijo: se usan
/// para producir anotaciones `unknown` deterministas. Los campos `Option` que
/// falten no se rellenan.
pub const DESCRIPTOR_FIELDS: &[&str] = &[
    "id",
    "mime_type",
    "content_length",
    "bitrate",
    "quality_label",
    "audio_quality",
    "audio_channels",
    "width",
    "height",
    "fps",
    "origin",
    "catalog",
];

fn absent_fields(f: &Format) -> Vec<String> {
    let present = [
        f.id.is_some(),
        f.mime_type.is_some(),
        f.content_length.is_some(),
        f.bitrate.is_some(),
        f.quality_label.is_some(),
        f.audio_quality.is_some(),
        f.audio_channels.is_some(),
        f.width.is_some(),
        f.height.is_some(),
        f.fps.is_some(),
        f.origin.is_some(),
        f.catalog != FormatCatalog::Unknown,
    ];
    DESCRIPTOR_FIELDS
        .iter()
        .zip(present)
        .filter(|(_, is_present)| !*is_present)
        .map(|(name, _)| (*name).to_string())
        .collect()
}

/// Forma del payload sintético: dos listas ordenadas de descriptores.
/// El orden de salida siempre es `formats` seguido de `adaptiveFormats`.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct StreamingData {
    #[serde(default)]
    pub formats: Vec<Format>,
    #[serde(default, rename = "adaptiveFormats", alias = "adaptive_formats")]
    pub adaptive_formats: Vec<Format>,
}

impl StreamingData {
    pub fn from_json(raw: &str) -> serde_json::Result<Self> {
        serde_json::from_str(raw)
    }

    /// Concatenación determinista de ambas listas.
    pub fn all(&self) -> Vec<Format> {
        self.formats
            .iter()
            .chain(self.adaptive_formats.iter())
            .cloned()
            .collect()
    }
}

/// Clase de pista inferida a partir del descriptor.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FormatClass {
    #[default]
    Unknown,
    Audio,
    Video,
    /// Hay indicios de pista de audio y de vídeo en el mismo descriptor.
    AudioVideo,
}

/// Indicios de pista presentes en el descriptor.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct TrackPresence {
    pub audio: bool,
    pub video: bool,
}

/// Clasificador puro por prefijo `audio/` / `video/` y presencia de pistas.
///
/// **`[inferido]` — decisión de diseño propia:** el prefijo MIME (`audio/`,
/// `video/`) y la presencia de campos de pista (`audioQuality`, `audioChannels`
/// para audio; `width`, `height`, `fps`, `qualityLabel` para vídeo) son indicios
/// declarados por este contrato. No afirman el significado de esos campos en
/// ningún servicio externo, y nunca inventan un mime_type ausente.
#[derive(Debug, Clone, Copy, Default)]
pub struct FormatClassifier;

impl FormatClassifier {
    pub fn new() -> Self {
        Self
    }

    pub fn tracks(&self, f: &Format) -> TrackPresence {
        let mime = f.mime_type.as_deref().unwrap_or("");
        let audio_hint = f.audio_quality.is_some() || f.audio_channels.is_some();
        let video_hint =
            f.width.is_some() || f.height.is_some() || f.fps.is_some() || f.quality_label.is_some();
        TrackPresence {
            audio: mime.starts_with("audio/") || audio_hint,
            video: mime.starts_with("video/") || video_hint,
        }
    }

    pub fn classify(&self, f: &Format) -> FormatClass {
        let tracks = self.tracks(f);
        match (tracks.audio, tracks.video) {
            (false, false) => FormatClass::Unknown,
            (true, false) => FormatClass::Audio,
            (false, true) => FormatClass::Video,
            (true, true) => FormatClass::AudioVideo,
        }
    }
}

/// Estado de un descriptor validado. `Unknown` no es un error: declara la
/// ausencia de información sin fabricarla.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum DescriptorStatus {
    #[default]
    Unknown,
    Declared,
    Duplicate(String),
    Denied(String),
    Invalid(String),
}

/// Descriptor validado: conserva los campos opcionales originales y añade el
/// estado, las razones legibles y las anotaciones `x-unknown`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct FormatDescriptor {
    #[serde(default = "contract_version")]
    pub version: u32,
    #[serde(default, alias = "itag")]
    pub id: Option<String>,
    #[serde(default, alias = "mimeType")]
    pub mime_type: Option<String>,
    #[serde(default, alias = "contentLength")]
    pub content_length: Option<u64>,
    #[serde(default)]
    pub bitrate: Option<u64>,
    #[serde(default, alias = "qualityLabel")]
    pub quality_label: Option<String>,
    #[serde(default, alias = "audioQuality")]
    pub audio_quality: Option<String>,
    #[serde(default, alias = "audioChannels")]
    pub audio_channels: Option<u32>,
    #[serde(default)]
    pub width: Option<u32>,
    #[serde(default)]
    pub height: Option<u32>,
    #[serde(default)]
    pub fps: Option<u32>,
    #[serde(default)]
    pub origin: Option<String>,
    #[serde(default)]
    pub catalog: FormatCatalog,
    #[serde(default)]
    pub status: DescriptorStatus,
    #[serde(default)]
    pub reasons: Vec<String>,
    #[serde(default, rename = "x-unknown", alias = "x_unknown")]
    pub unknown: Vec<String>,
}

impl FormatDescriptor {
    /// Copia sin inventar: los campos ausentes quedan ausentes y se anotan.
    pub fn from_format(f: &Format) -> Self {
        Self {
            version: f.version,
            id: f.id.clone(),
            mime_type: f.mime_type.clone(),
            content_length: f.content_length,
            bitrate: f.bitrate,
            quality_label: f.quality_label.clone(),
            audio_quality: f.audio_quality.clone(),
            audio_channels: f.audio_channels,
            width: f.width,
            height: f.height,
            fps: f.fps,
            origin: f.origin.clone(),
            catalog: f.catalog,
            status: DescriptorStatus::Unknown,
            reasons: Vec::new(),
            unknown: absent_fields(f),
        }
    }
}

/// Salida determinista de la validación. Los conjuntos se ordenan
/// lexicográficamente (`BTreeSet`) para que dos corridas idénticas coincidan.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ValidationReport {
    #[serde(default = "contract_version")]
    pub version: u32,
    pub catalog: FormatCatalog,
    #[serde(default)]
    pub descriptors: Vec<FormatDescriptor>,
    #[serde(default)]
    pub reasons: Vec<String>,
    /// Rutas de campos prohibidos detectados en el payload, ordenadas.
    #[serde(default)]
    pub denied_fields: Vec<String>,
}

impl Default for ValidationReport {
    fn default() -> Self {
        Self {
            version: CONTRACT_VERSION,
            catalog: FormatCatalog::Unknown,
            descriptors: Vec::new(),
            reasons: Vec::new(),
            denied_fields: Vec::new(),
        }
    }
}

/// Recorrido determinista del payload para localizar campos prohibidos.
/// Devuelve rutas como `formats[1].url`, ordenadas y sin duplicados.
pub fn scan_denied_fields(value: &Value) -> Vec<String> {
    fn walk(value: &Value, path: &str, out: &mut BTreeSet<String>) {
        match value {
            Value::Object(map) => {
                for (key, child) in map {
                    let child_path = if path.is_empty() {
                        key.clone()
                    } else {
                        format!("{path}.{key}")
                    };
                    if DENIED_FIELDS.contains(&key.as_str()) {
                        out.insert(child_path.clone());
                    }
                    walk(child, &child_path, out);
                }
            }
            Value::Array(items) => {
                for (index, item) in items.iter().enumerate() {
                    walk(item, &format!("{path}[{index}]"), out);
                }
            }
            _ => {}
        }
    }

    let mut found = BTreeSet::new();
    walk(value, "", &mut found);
    found.into_iter().collect()
}

/// Valida descriptores: identificadores duplicados, denylist y campos ausentes.
///
/// **`[inferido]` — decisión de diseño propia:** primera aparición de un `id`
/// conserva su descriptor; las siguientes se marcan `Duplicate`. La denylist
/// es explícita del llamador y gana sobre cualquier otro estado. Los campos
/// ausentes producen `Unknown` con anotaciones, no valores por defecto.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DescriptorValidator {
    #[serde(default = "contract_version")]
    pub version: u32,
    #[serde(default)]
    pub denylist: BTreeSet<String>,
}

impl Default for DescriptorValidator {
    fn default() -> Self {
        Self {
            version: CONTRACT_VERSION,
            denylist: BTreeSet::new(),
        }
    }
}

impl DescriptorValidator {
    pub fn new(denylist: &[&str]) -> Self {
        Self {
            version: CONTRACT_VERSION,
            denylist: denylist.iter().map(|s| (*s).to_string()).collect(),
        }
    }

    pub fn validate(&self, formats: &[Format]) -> ValidationReport {
        let mut report = ValidationReport::default();
        let mut seen: BTreeSet<String> = BTreeSet::new();
        let mut reasons: BTreeSet<String> = BTreeSet::new();

        for f in formats {
            let mut d = FormatDescriptor::from_format(f);
            if let Some(id) = &f.id {
                if self.denylist.contains(id) {
                    let reason = format!("denylist(id={id})");
                    d.status = DescriptorStatus::Denied(reason.clone());
                    d.reasons.push(reason);
                } else if !seen.insert(id.clone()) {
                    let reason = format!("duplicate(id={id})");
                    d.status = DescriptorStatus::Duplicate(reason.clone());
                    d.reasons.push(reason);
                }
            }

            if matches!(d.status, DescriptorStatus::Unknown) {
                for field in &d.unknown {
                    let reason = format!("unknown(field={field})");
                    d.reasons.push(reason);
                }
                if d.unknown.is_empty() && f.id.is_some() {
                    d.status = DescriptorStatus::Declared;
                }
            }

            for reason in &d.reasons {
                reasons.insert(reason.clone());
            }
            report.descriptors.push(d);
        }

        if report
            .descriptors
            .iter()
            .all(|d| d.catalog == FormatCatalog::Unknown)
        {
            reasons.insert("unknown(catalog)".to_string());
        }
        report.reasons = reasons.into_iter().collect();
        report
    }

    /// Atajo para payloads sintéticos: parsea, valida y reporta los campos
    /// prohibidos que el contrato no admite.
    pub fn validate_payload(&self, value: &Value) -> ValidationReport {
        let denied_fields = scan_denied_fields(value);
        let mut report = match serde_json::from_value::<StreamingData>(value.clone()) {
            Ok(data) => self.validate(&data.all()),
            Err(_) => {
                let mut report = ValidationReport::default();
                report
                    .reasons
                    .push("invalid(payload=streaming_data)".to_string());
                report
            }
        };
        for field in &denied_fields {
            report.reasons.push(format!("denylist(field={field})"));
        }
        report.reasons.sort();
        report.reasons.dedup();
        report.denied_fields = denied_fields;
        report
    }
}

/// Opción de calidad derivada **exclusivamente** de un `Format` aportado.
/// Sin `id` no hay opción: no se fabrican opciones a partir de valores por
/// defecto, de etiquetas ni de catálogos de servicio.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct QualityOption {
    #[serde(default = "contract_version")]
    pub version: u32,
    /// Identificador opaco heredado del descriptor.
    pub id: String,
    #[serde(default)]
    pub mime_type: Option<String>,
    #[serde(default)]
    pub bitrate: Option<u64>,
    #[serde(default)]
    pub quality_label: Option<String>,
    #[serde(default)]
    pub class: FormatClass,
    #[serde(default)]
    pub catalog: FormatCatalog,
    /// Procedencia declarada, conservada para el roundtrip.
    #[serde(default)]
    pub origin: Option<String>,
    #[serde(default, rename = "x-unknown", alias = "x_unknown")]
    pub unknown: Vec<String>,
}

impl QualityOption {
    pub fn from_format(f: &Format) -> Option<Self> {
        let id = f.id.clone()?;
        Some(Self {
            version: f.version,
            id,
            mime_type: f.mime_type.clone(),
            bitrate: f.bitrate,
            quality_label: f.quality_label.clone(),
            class: FormatClassifier::new().classify(f),
            catalog: f.catalog,
            origin: f.origin.clone(),
            unknown: absent_fields(f),
        })
    }
}

/// Puerto del catálogo de calidades. `NoOp` es la implementación por defecto:
/// `unknown` y lista vacía; ninguna implementación de red forma parte de este
/// contrato.
pub trait QualityCatalogPort: Send + Sync {
    fn catalog(&self) -> FormatCatalog;
    fn options(&self) -> Vec<QualityOption>;
}

/// Catálogo ausente: `unknown` y **0** opciones.
#[derive(Debug, Clone, Copy, Default)]
pub struct NoOpQualityCatalog;

impl QualityCatalogPort for NoOpQualityCatalog {
    fn catalog(&self) -> FormatCatalog {
        FormatCatalog::Unknown
    }

    fn options(&self) -> Vec<QualityOption> {
        Vec::new()
    }
}

/// Catálogo en memoria construido sólo con `Format`s que aporta el llamador.
/// Sirve para verificar la política sobre fixtures propios; no contiene tablas
/// de correspondencias ni valores de servicios externos.
#[derive(Debug, Clone, Default)]
pub struct MemoryQualityCatalog {
    catalog: FormatCatalog,
    formats: Vec<Format>,
}

impl MemoryQualityCatalog {
    pub fn new(catalog: FormatCatalog, formats: Vec<Format>) -> Self {
        Self { catalog, formats }
    }
}

impl QualityCatalogPort for MemoryQualityCatalog {
    fn catalog(&self) -> FormatCatalog {
        self.catalog
    }

    fn options(&self) -> Vec<QualityOption> {
        self.formats
            .iter()
            .filter_map(QualityOption::from_format)
            .collect()
    }
}

/// Resultado de aplicar la política: nunca opciones cuando el catálogo es
/// `unknown`.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct QualitySelection {
    #[serde(default = "contract_version")]
    pub version: u32,
    pub catalog: FormatCatalog,
    #[serde(default)]
    pub options: Vec<QualityOption>,
    #[serde(default)]
    pub reasons: Vec<String>,
}

/// Política de calidad versionada y determinista.
///
/// **`[inferido]` — decisión de diseño propia:** bitrate descendente (`None`
/// al final, sin convertirlo en cero), y ante igualdad se desempata por `id`,
/// etiqueta, MIME y clase en orden lexicográfico. La denylist se aplica antes
/// de ordenar. Ningún criterio procede de un catálogo de servicio.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct QualityPolicy {
    #[serde(default = "contract_version")]
    pub version: u32,
    #[serde(default)]
    pub denylist: BTreeSet<String>,
}

impl Default for QualityPolicy {
    fn default() -> Self {
        Self {
            version: CONTRACT_VERSION,
            denylist: BTreeSet::new(),
        }
    }
}

impl QualityPolicy {
    pub fn new(denylist: &[&str]) -> Self {
        Self {
            version: CONTRACT_VERSION,
            denylist: denylist.iter().map(|s| (*s).to_string()).collect(),
        }
    }

    pub fn allows(&self, id: &str) -> bool {
        !self.denylist.contains(id)
    }

    #[allow(clippy::unnecessary_sort_by)]
    pub fn rank(&self, options: Vec<QualityOption>) -> Vec<QualityOption> {
        let mut ranked: Vec<QualityOption> = options
            .into_iter()
            .filter(|option| self.allows(&option.id))
            .collect();
        ranked.sort_by(|a, b| {
            b.bitrate
                .cmp(&a.bitrate)
                .then_with(|| a.id.cmp(&b.id))
                .then_with(|| a.quality_label.cmp(&b.quality_label))
                .then_with(|| a.mime_type.cmp(&b.mime_type))
                .then_with(|| a.class.cmp(&b.class))
        });
        ranked
    }

    pub fn select(&self, port: &dyn QualityCatalogPort) -> QualitySelection {
        let catalog = port.catalog();
        if catalog == FormatCatalog::Unknown {
            return QualitySelection {
                version: CONTRACT_VERSION,
                catalog,
                options: Vec::new(),
                reasons: vec!["unknown(catalog)".to_string()],
            };
        }
        QualitySelection {
            version: CONTRACT_VERSION,
            catalog,
            options: self.rank(port.options()),
            reasons: Vec::new(),
        }
    }
}
