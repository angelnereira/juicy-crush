//! Transporte por rangos y reanudación (patrón `R` de C06/C10, RFC 9110, CE-07).
//!
//! Capa **HTTP genérica** y completamente sintética: `Range`/`Content-Range`
//! se modelan en proceso, con 0 sockets salientes y 0 servidores reales. Esto
//! no prueba ni habilita la pipa de YouTube (ADR-00Y); el tamaño de chunk es
//! decisión propia del proyecto, no un valor observado en el APK.

use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::collections::HashMap;
use std::error::Error;
use std::fmt;

/// Chunk por defecto: decisión propia, documentada como tal (CE-R01.1).
pub const DEFAULT_CHUNK_SIZE: u64 = 4096;
pub const HEADER_STORE_VERSION: u8 = 1;
pub const OK: u16 = 200;
pub const PARTIAL_CONTENT: u16 = 206;
pub const RANGE_NOT_SATISFIABLE: u16 = 416;
pub const ACCEPT_RANGES_BYTES: &str = "bytes";

/// Rango inclusivo `(start, end)` en bytes.
pub type ByteRange = (u64, u64);

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum TransportError {
    /// Argumento, catálogo u offset inválido: no se escribe nada.
    Invalid(String),
    /// Condición HTTP no recuperable: abortar sin corromper el destino.
    Abort(String),
}

impl TransportError {
    pub fn reason(&self) -> &str {
        match self {
            TransportError::Invalid(reason) | TransportError::Abort(reason) => reason,
        }
    }
}

impl fmt::Display for TransportError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            TransportError::Invalid(reason) => write!(f, "inválido: {reason}"),
            TransportError::Abort(reason) => write!(f, "abortado: {reason}"),
        }
    }
}

impl Error for TransportError {}

fn sha256_hex(bytes: &[u8]) -> String {
    let mut hasher = Sha256::new();
    hasher.update(bytes);
    format!("{:x}", hasher.finalize())
}

// ---------------------------------------------------------------------------
// RangePlanner (puro, determinista)
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct RangePlanner {
    content_length: u64,
    chunk_size: u64,
}

impl RangePlanner {
    pub fn new(content_length: u64, chunk_size: u64) -> Result<Self, TransportError> {
        if chunk_size == 0 {
            return Err(TransportError::Invalid(
                "chunk_size debe ser mayor que 0".into(),
            ));
        }
        Ok(Self {
            content_length,
            chunk_size,
        })
    }

    pub fn with_default_chunk(content_length: u64) -> Self {
        Self::new(content_length, DEFAULT_CHUNK_SIZE).expect("DEFAULT_CHUNK_SIZE es mayor que 0")
    }

    pub fn content_length(&self) -> u64 {
        self.content_length
    }

    pub fn chunk_size(&self) -> u64 {
        self.chunk_size
    }

    /// Secuencia completa de rangos: sin solapes ni huecos.
    pub fn plan(&self) -> Vec<ByteRange> {
        self.plan_from(0).unwrap_or_default()
    }

    /// Secuencia que cubre `[offset, content_length)`; el primer rango siempre
    /// empieza en `offset` (CE-R01.4). Un offset fuera de rango es `Invalid`.
    pub fn plan_from(&self, offset: u64) -> Result<Vec<ByteRange>, TransportError> {
        if offset > self.content_length {
            return Err(TransportError::Invalid(format!(
                "offset {offset} fuera de rango (content_length {})",
                self.content_length
            )));
        }
        let mut ranges = Vec::new();
        let mut start = offset;
        while start < self.content_length {
            let size = self.chunk_size.min(self.content_length - start);
            let end = start + size - 1;
            ranges.push((start, end));
            start += size; // nunca desborda: siempre <= content_length
        }
        Ok(ranges)
    }
}

// ---------------------------------------------------------------------------
// Content-Range (RFC 9110, literales sintéticos propios)
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ContentRange {
    Bytes { start: u64, end: u64, total: u64 },
    Unsatisfied { total: u64 },
}

impl ContentRange {
    pub fn parse(raw: &str) -> Result<Self, TransportError> {
        let invalid = |detail: &str| {
            TransportError::Invalid(format!("Content-Range '{raw}' no interpretable: {detail}"))
        };
        let spec = raw
            .strip_prefix("bytes ")
            .ok_or_else(|| invalid("falta la unidad 'bytes'"))?;
        let (range, total_text) = spec
            .split_once('/')
            .ok_or_else(|| invalid("falta el total"))?;
        let total: u64 = total_text
            .parse()
            .map_err(|_| invalid("total no numérico"))?;
        if range == "*" {
            return Ok(ContentRange::Unsatisfied { total });
        }
        let (start_text, end_text) = range
            .split_once('-')
            .ok_or_else(|| invalid("falta start-end"))?;
        let start: u64 = start_text
            .parse()
            .map_err(|_| invalid("start no numérico"))?;
        let end: u64 = end_text.parse().map_err(|_| invalid("end no numérico"))?;
        if start > end || end >= total {
            return Err(invalid("start/end fuera del total"));
        }
        Ok(ContentRange::Bytes { start, end, total })
    }

    pub fn total(&self) -> u64 {
        match self {
            ContentRange::Bytes { total, .. } | ContentRange::Unsatisfied { total } => *total,
        }
    }

    pub fn start(&self) -> Option<u64> {
        match self {
            ContentRange::Bytes { start, .. } => Some(*start),
            ContentRange::Unsatisfied { .. } => None,
        }
    }

    pub fn format(&self) -> String {
        match self {
            ContentRange::Bytes { start, end, total } => format!("bytes {start}-{end}/{total}"),
            ContentRange::Unsatisfied { total } => format!("bytes */{total}"),
        }
    }
}

// ---------------------------------------------------------------------------
// LocalHttpFixture: fuente en proceso (0 sockets, 0 servidores)
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RangeResponse {
    pub status: u16,
    pub content_range: Option<String>,
    pub accept_ranges: Option<String>,
    pub body: Vec<u8>,
}

/// Fallos sintéticos inyectables para probar las ramas del downloader.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct FixtureBehavior {
    /// El servidor ignora `Range` y responde `200` con el cuerpo completo.
    pub ignore_range: bool,
    /// Fuerza `416` incluso ante un rango válido.
    pub force_unsatisfiable: bool,
    /// Sustituye el `Content-Range` del `206` (cabecera incoherente).
    pub content_range_override: Option<String>,
    /// Omite `Accept-Ranges`.
    pub omit_accept_ranges: bool,
}

fn synthetic_bytes(content_length: u64) -> Vec<u8> {
    (0..content_length)
        .map(|i| {
            (i as u8)
                .wrapping_mul(37)
                .wrapping_add(11)
                .wrapping_add((i >> 8) as u8)
        })
        .collect()
}

#[derive(Debug, Clone)]
pub struct LocalHttpFixture {
    bytes: Vec<u8>,
    mime: String,
    behavior: FixtureBehavior,
    /// Bitácora de peticiones en proceso; no hay ninguna conexión detrás.
    requests: Vec<Option<ByteRange>>,
}

impl LocalHttpFixture {
    pub fn new(content_length: u64) -> Self {
        Self::from_bytes(synthetic_bytes(content_length))
    }

    pub fn from_bytes(bytes: Vec<u8>) -> Self {
        Self {
            bytes,
            mime: "application/octet-stream".into(),
            behavior: FixtureBehavior::default(),
            requests: Vec::new(),
        }
    }

    pub fn with_behavior(bytes: Vec<u8>, behavior: FixtureBehavior) -> Self {
        let mut fixture = Self::from_bytes(bytes);
        fixture.behavior = behavior;
        fixture
    }

    pub fn with_mime(mut self, mime: impl Into<String>) -> Self {
        self.mime = mime.into();
        self
    }

    pub fn behavior_mut(&mut self) -> &mut FixtureBehavior {
        &mut self.behavior
    }

    pub fn bytes(&self) -> &[u8] {
        &self.bytes
    }

    pub fn content_length(&self) -> u64 {
        self.bytes.len() as u64
    }

    pub fn mime(&self) -> &str {
        &self.mime
    }

    pub fn sha256_hex(&self) -> String {
        sha256_hex(&self.bytes)
    }

    pub fn requests(&self) -> &[Option<ByteRange>] {
        &self.requests
    }

    /// `None` = petición sin `Range`; `Some(rango)` = petición por rangos.
    pub fn request(&mut self, range: Option<ByteRange>) -> RangeResponse {
        self.requests.push(range);
        let total = self.content_length();
        let accept_ranges = if self.behavior.omit_accept_ranges {
            None
        } else {
            Some(ACCEPT_RANGES_BYTES.to_string())
        };

        if self.behavior.ignore_range || range.is_none() {
            return RangeResponse {
                status: OK,
                content_range: None,
                accept_ranges,
                body: self.bytes.clone(),
            };
        }

        let unsatisfiable = match range {
            Some((start, end)) => start > end || end >= total,
            None => false,
        };
        if self.behavior.force_unsatisfiable || unsatisfiable {
            return RangeResponse {
                status: RANGE_NOT_SATISFIABLE,
                content_range: Some(ContentRange::Unsatisfied { total }.format()),
                accept_ranges,
                body: Vec::new(),
            };
        }

        let (start, end) = range.expect("rango validado arriba");
        let header = ContentRange::Bytes { start, end, total }.format();
        RangeResponse {
            status: PARTIAL_CONTENT,
            content_range: Some(
                self.behavior
                    .content_range_override
                    .clone()
                    .unwrap_or(header),
            ),
            accept_ranges,
            body: self.bytes[start as usize..=end as usize].to_vec(),
        }
    }
}

// ---------------------------------------------------------------------------
// Destino en memoria: mide escrituras sin tocar el filesystem
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct MemoryByteSink {
    data: Vec<u8>,
    writes: u64,
    bytes_written: u64,
}

impl MemoryByteSink {
    /// Estado dejado por una interrupción sintética: el prefijo ya está escrito.
    pub fn with_prefix(prefix: Vec<u8>) -> Self {
        let written = prefix.len() as u64;
        Self {
            data: prefix,
            writes: u64::from(written > 0),
            bytes_written: written,
        }
    }

    pub fn write(&mut self, chunk: &[u8]) {
        if chunk.is_empty() {
            return;
        }
        self.data.extend_from_slice(chunk);
        self.writes += 1;
        self.bytes_written += chunk.len() as u64;
    }

    /// Reinicio controlado desde cero (descarta el `.part` y sus contadores).
    pub fn reset(&mut self) {
        self.data.clear();
        self.writes = 0;
        self.bytes_written = 0;
    }

    pub fn data(&self) -> &[u8] {
        &self.data
    }

    pub fn len(&self) -> u64 {
        self.data.len() as u64
    }

    pub fn is_empty(&self) -> bool {
        self.data.is_empty()
    }

    pub fn writes(&self) -> u64 {
        self.writes
    }

    pub fn bytes_written(&self) -> u64 {
        self.bytes_written
    }

    pub fn sha256_hex(&self) -> String {
        sha256_hex(&self.data)
    }
}

// ---------------------------------------------------------------------------
// HttpRangeDownloader: valida antes de escribir
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum FetchOutcome {
    Completed {
        sha256: String,
        bytes_written: u64,
        last_content_range: Option<String>,
    },
    /// `200` al pedir rango: reinicio controlado, sin mezclar el parcial.
    Restarted {
        reason: String,
        sha256: String,
        bytes_written: u64,
    },
}

impl FetchOutcome {
    pub fn sha256(&self) -> &str {
        match self {
            FetchOutcome::Completed { sha256, .. } | FetchOutcome::Restarted { sha256, .. } => {
                sha256
            }
        }
    }

    pub fn last_content_range(&self) -> Option<&str> {
        match self {
            FetchOutcome::Completed {
                last_content_range, ..
            } => last_content_range.as_deref(),
            FetchOutcome::Restarted { .. } => None,
        }
    }

    pub fn is_restart(&self) -> bool {
        matches!(self, FetchOutcome::Restarted { .. })
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct HttpRangeDownloader {
    planner: RangePlanner,
}

impl HttpRangeDownloader {
    pub fn new(content_length: u64, chunk_size: u64) -> Result<Self, TransportError> {
        Ok(Self {
            planner: RangePlanner::new(content_length, chunk_size)?,
        })
    }

    pub fn planner(&self) -> RangePlanner {
        self.planner
    }

    /// Ensambla en orden desde `offset`. Todas las respuestas se validan en una
    /// primera fase; sólo después se confirma la escritura, de modo que un
    /// `416` o un `Content-Range` incoherente dejan 0 escrituras nuevas.
    pub fn fetch(
        &self,
        fixture: &mut LocalHttpFixture,
        sink: &mut MemoryByteSink,
        offset: u64,
    ) -> Result<FetchOutcome, TransportError> {
        let total = self.planner.content_length();
        let ranges = self.planner.plan_from(offset)?;
        let mut validated: Vec<RangeResponse> = Vec::with_capacity(ranges.len());

        for &(start, end) in &ranges {
            let response = fixture.request(Some((start, end)));
            match response.status {
                PARTIAL_CONTENT => {
                    self.validate_partial(&response, (start, end))?;
                    validated.push(response);
                }
                RANGE_NOT_SATISFIABLE => {
                    let expected = ContentRange::Unsatisfied { total }.format();
                    match response.content_range.as_deref() {
                        Some(raw) if raw == expected => {}
                        Some(raw) => {
                            return Err(TransportError::Abort(format!(
                                "416 con Content-Range incoherente '{raw}'; se esperaba '{expected}'"
                            )));
                        }
                        None => {
                            return Err(TransportError::Abort(
                                "416 sin Content-Range: rango no satisfacible".into(),
                            ));
                        }
                    }
                    return Err(TransportError::Abort(format!(
                        "416 Range Not Satisfiable en bytes {start}-{end}; no se escribió ningún byte"
                    )));
                }
                OK => {
                    let reason = format!(
                        "200 al pedir bytes {start}-{end}: el origen ignoró Range; reinicio controlado desde 0"
                    );
                    if response.body.len() as u64 != total {
                        return Err(TransportError::Abort(
                            "200 con cuerpo de longitud distinta de content_length".into(),
                        ));
                    }
                    let sha256 = sha256_hex(&response.body);
                    if sha256 != fixture.sha256_hex() {
                        return Err(TransportError::Abort(
                            "SHA-256 del cuerpo 200 distinto del SHA-256 del fixture".into(),
                        ));
                    }
                    sink.reset();
                    sink.write(&response.body);
                    return Ok(FetchOutcome::Restarted {
                        reason,
                        sha256,
                        bytes_written: sink.bytes_written(),
                    });
                }
                other => {
                    return Err(TransportError::Abort(format!(
                        "código HTTP {other} inesperado al pedir bytes {start}-{end}"
                    )));
                }
            }
        }

        let mut last_content_range = None;
        for response in &validated {
            last_content_range = response.content_range.clone();
            sink.write(&response.body);
        }
        let sha256 = sink.sha256_hex();
        if sha256 != fixture.sha256_hex() {
            return Err(TransportError::Abort(
                "SHA-256 del ensamblado distinto del SHA-256 del fixture".into(),
            ));
        }
        Ok(FetchOutcome::Completed {
            sha256,
            bytes_written: sink.bytes_written(),
            last_content_range,
        })
    }

    fn validate_partial(
        &self,
        response: &RangeResponse,
        requested: ByteRange,
    ) -> Result<ContentRange, TransportError> {
        if response.accept_ranges.as_deref() != Some(ACCEPT_RANGES_BYTES) {
            return Err(TransportError::Abort("206 sin Accept-Ranges: bytes".into()));
        }
        let raw = response
            .content_range
            .as_deref()
            .ok_or_else(|| TransportError::Abort("206 sin Content-Range".into()))?;
        let parsed = ContentRange::parse(raw)
            .map_err(|e| TransportError::Abort(format!("Content-Range no interpretable: {e}")))?;
        let (start, end) = requested;
        match parsed {
            ContentRange::Bytes {
                start: actual_start,
                end: actual_end,
                total: actual_total,
            } => {
                if actual_start != start || actual_end != end {
                    return Err(TransportError::Abort(format!(
                        "Content-Range '{raw}' incoherente con el rango pedido bytes {start}-{end}"
                    )));
                }
                if actual_total != self.planner.content_length() {
                    return Err(TransportError::Abort(format!(
                        "Content-Range total {actual_total} distinto de content_length {}",
                        self.planner.content_length()
                    )));
                }
                if response.body.len() as u64 != end - start + 1 {
                    return Err(TransportError::Abort(format!(
                        "206 con {} bytes, se esperaban {}",
                        response.body.len(),
                        end - start + 1
                    )));
                }
                Ok(parsed)
            }
            ContentRange::Unsatisfied { .. } => Err(TransportError::Abort(
                "206 con Content-Range insatisfactorio 'bytes */...'".into(),
            )),
        }
    }
}

// ---------------------------------------------------------------------------
// HeaderStore: equivalente propio de video_http_header_t + offset
// ---------------------------------------------------------------------------

/// Registro propio: 5 campos lógicos (`key`, `mime`, `content_length`, `flag`,
/// `extra`) más `offset` y `content_range`. Ninguna cabecera real de terceros.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct HeaderRecord {
    pub key: String,
    #[serde(default)]
    pub mime: String,
    pub content_length: u64,
    #[serde(default)]
    pub flag: u32,
    #[serde(default)]
    pub extra: String,
    #[serde(default)]
    pub offset: u64,
    #[serde(default)]
    pub content_range: Option<String>,
}

impl HeaderRecord {
    pub fn new(key: impl Into<String>, mime: impl Into<String>, content_length: u64) -> Self {
        Self {
            key: key.into(),
            mime: mime.into(),
            content_length,
            flag: 0,
            extra: String::new(),
            offset: 0,
            content_range: None,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum StoreMutation {
    Inserted,
    Updated,
    Unchanged,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct HeaderStore {
    pub version: u8,
    #[serde(default)]
    pub records: HashMap<String, HeaderRecord>,
    /// Contador de escrituras efectivas (no persistido): permite verificar 0 escrituras.
    #[serde(skip)]
    pub writes: u64,
}

impl Default for HeaderStore {
    fn default() -> Self {
        Self::new()
    }
}

/// Igualdad del estado persistido: el contador de auditoría no cuenta.
impl PartialEq for HeaderStore {
    fn eq(&self, other: &Self) -> bool {
        self.version == other.version && self.records == other.records
    }
}

impl Eq for HeaderStore {}

impl HeaderStore {
    pub fn new() -> Self {
        Self {
            version: HEADER_STORE_VERSION,
            records: HashMap::new(),
            writes: 0,
        }
    }

    pub fn version(&self) -> u8 {
        self.version
    }

    pub fn writes(&self) -> u64 {
        self.writes
    }

    pub fn len(&self) -> usize {
        self.records.len()
    }

    pub fn is_empty(&self) -> bool {
        self.records.is_empty()
    }

    pub fn get(&self, key: &str) -> Option<&HeaderRecord> {
        self.records.get(key)
    }

    pub fn insert(&mut self, record: HeaderRecord) -> Result<StoreMutation, TransportError> {
        Self::validate(&record)?;
        if self.records.get(&record.key) == Some(&record) {
            return Ok(StoreMutation::Unchanged);
        }
        self.records.insert(record.key.clone(), record);
        self.writes += 1;
        Ok(StoreMutation::Inserted)
    }

    pub fn set_offset(&mut self, key: &str, offset: u64) -> Result<StoreMutation, TransportError> {
        let record = self
            .records
            .get(key)
            .cloned()
            .ok_or_else(|| TransportError::Invalid(format!("key '{key}' desconocido")))?;
        if offset > record.content_length {
            return Err(TransportError::Invalid(format!(
                "offset {offset} fuera de rango (content_length {}); 0 escrituras",
                record.content_length
            )));
        }
        if record.offset == offset {
            return Ok(StoreMutation::Unchanged);
        }
        if let Some(current) = self.records.get_mut(key) {
            current.offset = offset;
        }
        self.writes += 1;
        Ok(StoreMutation::Updated)
    }

    pub fn set_content_range(
        &mut self,
        key: &str,
        raw: Option<String>,
    ) -> Result<StoreMutation, TransportError> {
        let current = self
            .records
            .get_mut(key)
            .ok_or_else(|| TransportError::Invalid(format!("key '{key}' desconocido")))?;
        if current.content_range == raw {
            return Ok(StoreMutation::Unchanged);
        }
        current.content_range = raw;
        self.writes += 1;
        Ok(StoreMutation::Updated)
    }

    pub fn to_json(&self) -> Result<String, TransportError> {
        serde_json::to_string_pretty(self)
            .map_err(|e| TransportError::Invalid(format!("no se pudo serializar: {e}")))
    }

    /// Relectura tras un «corte» sintético: corrupto o versión desconocida ⇒
    /// `Invalid` (nunca un offset inventado ni valores por defecto fabricados).
    pub fn from_json(text: &str) -> Result<Self, TransportError> {
        let store: Self = serde_json::from_str(text)
            .map_err(|e| TransportError::Invalid(format!("catálogo corrupto: {e}")))?;
        if store.version != HEADER_STORE_VERSION {
            return Err(TransportError::Invalid(format!(
                "versión {} desconocida; se esperaba {}",
                store.version, HEADER_STORE_VERSION
            )));
        }
        for (key, record) in &store.records {
            if key != &record.key {
                return Err(TransportError::Invalid(format!(
                    "clave '{key}' incoherente con el registro '{}'",
                    record.key
                )));
            }
            Self::validate(record)?;
        }
        Ok(store)
    }

    fn validate(record: &HeaderRecord) -> Result<(), TransportError> {
        if record.key.trim().is_empty() {
            return Err(TransportError::Invalid("key vacío".into()));
        }
        if record.offset > record.content_length {
            return Err(TransportError::Invalid(format!(
                "offset {} fuera de rango (content_length {}); 0 escrituras",
                record.offset, record.content_length
            )));
        }
        Ok(())
    }
}

// ---------------------------------------------------------------------------
// ResumeManager
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ResumeOutcome {
    Completed {
        offset: u64,
        sha256: String,
        bytes_written: u64,
    },
    AlreadyComplete {
        offset: u64,
        sha256: String,
    },
}

#[derive(Debug, Clone)]
pub struct ResumeManager {
    store: HeaderStore,
    chunk_size: u64,
}

impl ResumeManager {
    pub fn new(
        key: &str,
        fixture: &LocalHttpFixture,
        chunk_size: u64,
    ) -> Result<Self, TransportError> {
        RangePlanner::new(fixture.content_length(), chunk_size)?;
        let mut store = HeaderStore::new();
        store.insert(HeaderRecord::new(
            key,
            fixture.mime(),
            fixture.content_length(),
        ))?;
        Ok(Self { store, chunk_size })
    }

    /// Restaura un gestor desde el catálogo serializado (corte sintético).
    pub fn from_store(store: HeaderStore, chunk_size: u64) -> Result<Self, TransportError> {
        RangePlanner::new(0, chunk_size)?;
        if store.version != HEADER_STORE_VERSION {
            return Err(TransportError::Invalid(format!(
                "versión {} desconocida",
                store.version
            )));
        }
        Ok(Self { store, chunk_size })
    }

    pub fn store(&self) -> &HeaderStore {
        &self.store
    }

    pub fn store_mut(&mut self) -> &mut HeaderStore {
        &mut self.store
    }

    pub fn into_store(self) -> HeaderStore {
        self.store
    }

    pub fn offset(&self, key: &str) -> Option<u64> {
        self.store.get(key).map(|r| r.offset)
    }

    /// Interrupción sintética: deja `offset` bytes en el destino y persiste el offset.
    pub fn interrupt(
        &mut self,
        key: &str,
        fixture: &LocalHttpFixture,
        sink: &mut MemoryByteSink,
        offset: u64,
    ) -> Result<(), TransportError> {
        let record = self
            .store
            .get(key)
            .cloned()
            .ok_or_else(|| TransportError::Invalid(format!("key '{key}' desconocido")))?;
        if record.content_length != fixture.content_length() {
            return Err(TransportError::Invalid(
                "content_length del fixture distinto del registro".into(),
            ));
        }
        self.store.set_offset(key, offset)?;
        *sink = MemoryByteSink::with_prefix(fixture.bytes()[..offset as usize].to_vec());
        Ok(())
    }

    /// Reanuda desde el offset persistido, valida `Content-Range`/`Accept-Ranges`
    /// (en `HttpRangeDownloader::fetch`) y comprueba el SHA-256 del ensamblado.
    pub fn resume(
        &mut self,
        key: &str,
        fixture: &mut LocalHttpFixture,
        sink: &mut MemoryByteSink,
    ) -> Result<ResumeOutcome, TransportError> {
        let record = self
            .store
            .get(key)
            .cloned()
            .ok_or_else(|| TransportError::Invalid(format!("key '{key}' desconocido")))?;
        if record.offset > record.content_length {
            return Err(TransportError::Invalid(format!(
                "offset {} fuera de rango; 0 escrituras",
                record.offset
            )));
        }
        if sink.len() != record.offset {
            return Err(TransportError::Invalid(format!(
                "offset persistido {} distinto de los {} bytes del destino",
                record.offset,
                sink.len()
            )));
        }
        if record.offset == record.content_length {
            let sha256 = sink.sha256_hex();
            if sha256 != fixture.sha256_hex() {
                return Err(TransportError::Abort(
                    "SHA-256 del destino completo distinto del fixture".into(),
                ));
            }
            return Ok(ResumeOutcome::AlreadyComplete {
                offset: record.offset,
                sha256,
            });
        }

        // CE-R01.4: la primera respuesta debe empezar exactamente en el offset.
        let planner = RangePlanner::new(record.content_length, self.chunk_size)?;
        let first = planner
            .plan_from(record.offset)?
            .first()
            .copied()
            .ok_or_else(|| TransportError::Abort("plan de reanudación vacío".into()))?;
        if first.0 != record.offset {
            return Err(TransportError::Abort(format!(
                "Content-Range.start {} distinto del offset {}",
                first.0, record.offset
            )));
        }

        let downloader = HttpRangeDownloader::new(record.content_length, self.chunk_size)?;
        let outcome = downloader.fetch(fixture, sink, record.offset)?;
        let sha256 = sink.sha256_hex();
        if sha256 != fixture.sha256_hex() {
            return Err(TransportError::Abort(
                "SHA-256 del ensamblado distinto del SHA-256 del fixture".into(),
            ));
        }
        self.store.set_offset(key, record.content_length)?;
        if let Some(raw) = outcome.last_content_range() {
            self.store.set_content_range(key, Some(raw.to_string()))?;
        }
        Ok(ResumeOutcome::Completed {
            offset: self.offset(key).unwrap_or(record.content_length),
            sha256,
            bytes_written: sink.bytes_written(),
        })
    }
}
