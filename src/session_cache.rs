//! Cache de sesion, permisos, jobs auditables e indice con corte (patrones `R`
//! de C02/C05/C10/C13).
//!
//! Cubre B-03, B-04, B-07, B-08 y B-09 de
//! `docs/auditoria-v0.1/ADAPTACION_RUST.md`, solo con datos sinteticos propios:
//! **0 sockets, 0 I/O de red, 0 tokens reales, 0 `visitorData`/`poToken`**.
//! El reloj es inyectable para que TTL, expiracion e invalidacion sean
//! deterministas; las decisiones no verificables se declaran como `unknown`
//! y nunca se promueven a `verificado`.

use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::collections::{BTreeMap, BTreeSet};
use std::fmt;
use std::sync::{Arc, Mutex};
use std::time::{SystemTime, UNIX_EPOCH};

/// Segundos sinteticos desde un epoch arbitrario. Unidad comun de todos los relojes.
pub type Timestamp = u64;

pub const DEFAULT_TTL_SECS: u64 = 120;
/// Tope de timeout: ninguna entrada puede vivir mas; excederlo produce `Miss`.
pub const MAX_TIMEOUT_SECS: u64 = 3_600;
pub const DECISION_CONTRACT: &str = "decision-trace/v1";
pub const INVENTORY_CONTRACT: &str = "inventory-index/v1";
/// Categoria prohibida: el indice es de la biblioteca local, no trafico observado.
pub const TRAFFIC_CATEGORY: &str = "trafico_observado";
pub const SCOPED_ROOT: &str = "library";

// ---------------------------------------------------------------------------
// Reloj inyectable (B-04 / CE-R04.1)
// ---------------------------------------------------------------------------

/// Fuente de tiempo inyectable. La produccion usa [`SystemClock`]; los tests,
/// [`FakeClock`]. Ninguna implementacion hace I/O de red.
pub trait Clock: Send + Sync {
    fn now(&self) -> Timestamp;
}

/// Reloj de produccion: `SystemTime` local, sin red y sin dependencias nuevas.
#[derive(Debug, Clone, Copy, Default)]
pub struct SystemClock;

impl Clock for SystemClock {
    fn now(&self) -> Timestamp {
        SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_secs()
    }
}

/// Reloj sintetico compartible: se avanza a voluntad desde el test.
#[derive(Debug, Clone, Default)]
pub struct FakeClock {
    inner: Arc<Mutex<Timestamp>>,
}

impl FakeClock {
    pub fn new(t: Timestamp) -> Self {
        Self {
            inner: Arc::new(Mutex::new(t)),
        }
    }

    pub fn get(&self) -> Timestamp {
        *self.inner.lock().unwrap_or_else(|e| e.into_inner())
    }

    pub fn set(&self, t: Timestamp) {
        *self.inner.lock().unwrap_or_else(|e| e.into_inner()) = t;
    }

    pub fn advance(&self, delta: Timestamp) {
        let mut guard = self.inner.lock().unwrap_or_else(|e| e.into_inner());
        *guard = guard.saturating_add(delta);
    }
}

impl Clock for FakeClock {
    fn now(&self) -> Timestamp {
        self.get()
    }
}

// ---------------------------------------------------------------------------
// Marcaje de confianza y traza de decisiones (B-09 / CE-R09.1..3)
// ---------------------------------------------------------------------------

/// Marcaje adoptado por `ADAPTACION_RUST.md` §0. `VerifiedLocal` solo se usa
/// para salidas reproducibles de este modulo con datos sinteticos propios.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub enum Confidence {
    /// Salida literal y reproducible de un calculo local; nunca una llamada HTTP.
    VerifiedLocal,
    Inferred,
    /// No verificable: se declara el productor, no se silencia ni se promueve.
    Unknown {
        producer: String,
    },
}

impl Confidence {
    pub fn unknown(producer: &str) -> Self {
        Confidence::Unknown {
            producer: producer.to_string(),
        }
    }

    pub fn is_verified(&self) -> bool {
        matches!(self, Confidence::VerifiedLocal)
    }

    pub fn is_unknown(&self) -> bool {
        matches!(self, Confidence::Unknown { .. })
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DecisionEntry {
    pub seq: u64,
    pub at: Timestamp,
    pub decision: String,
    pub confidence: Confidence,
    /// Razon humana: sin rutas del servidor, IPs, claves ni tokens.
    pub reason: String,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DecisionTrace {
    pub contract: String,
    pub entries: Vec<DecisionEntry>,
}

impl Default for DecisionTrace {
    fn default() -> Self {
        Self {
            contract: DECISION_CONTRACT.to_string(),
            entries: Vec::new(),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum TraceError {
    NonMonotonicSeq,
    EmptyReason,
    UnknownPromotedToVerified,
}

impl fmt::Display for TraceError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            TraceError::NonMonotonicSeq => write!(f, "La traza de decisiones no es monotona"),
            TraceError::EmptyReason => write!(f, "Falta la razon humana de la decision"),
            TraceError::UnknownPromotedToVerified => {
                write!(f, "Una decision desconocida se marco como verificada")
            }
        }
    }
}

impl std::error::Error for TraceError {}

/// Registro explicito de `unknown`: no existe ninguna operacion de promocion.
#[derive(Debug, Clone, Default)]
pub struct DecisionRecorder {
    inner: Arc<Mutex<DecisionTrace>>,
}

impl DecisionRecorder {
    fn record(&self, at: Timestamp, decision: &str, confidence: Confidence, reason: &str) -> u64 {
        let mut trace = self.inner.lock().unwrap_or_else(|e| e.into_inner());
        let seq = trace.entries.len() as u64 + 1;
        trace.entries.push(DecisionEntry {
            seq,
            at,
            decision: decision.to_string(),
            confidence,
            reason: reason.to_string(),
        });
        seq
    }

    /// Toda bifurcacion no verificable entra por aqui y queda como `Unknown`.
    pub fn record_unknown(&self, at: Timestamp, decision: &str, producer: &str) -> u64 {
        self.record(
            at,
            decision,
            Confidence::unknown(producer),
            "No verificable con datos locales; se declara el productor y se mantiene unknown",
        )
    }

    pub fn record_verified_local(&self, at: Timestamp, decision: &str, reason: &str) -> u64 {
        self.record(at, decision, Confidence::VerifiedLocal, reason)
    }

    pub fn record_inferred(&self, at: Timestamp, decision: &str, reason: &str) -> u64 {
        self.record(at, decision, Confidence::Inferred, reason)
    }

    pub fn trace(&self) -> DecisionTrace {
        self.inner.lock().unwrap_or_else(|e| e.into_inner()).clone()
    }

    pub fn len(&self) -> usize {
        self.trace().entries.len()
    }

    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }

    pub fn unknown_count(&self) -> usize {
        self.trace()
            .entries
            .iter()
            .filter(|e| e.confidence.is_unknown())
            .count()
    }

    pub fn verified_count(&self) -> usize {
        self.trace()
            .entries
            .iter()
            .filter(|e| e.confidence.is_verified())
            .count()
    }

    /// Invariantes: `seq` creciente sin duplicados; 0 `unknown` promovidos.
    pub fn verify_invariants(&self) -> Result<(), TraceError> {
        for (i, entry) in self.trace().entries.iter().enumerate() {
            if entry.seq != i as u64 + 1 {
                return Err(TraceError::NonMonotonicSeq);
            }
            if entry.reason.is_empty() {
                return Err(TraceError::EmptyReason);
            }
            if entry.confidence.is_unknown() && entry.confidence.is_verified() {
                return Err(TraceError::UnknownPromotedToVerified);
            }
        }
        Ok(())
    }
}

// ---------------------------------------------------------------------------
// Cache con TTL (B-04 / CE-R04.1..3)
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum MissReason {
    NotFound,
    Expired,
    Invalidated,
    /// TTL pedido por encima del timeout maximo: nunca se almacena.
    TimeoutExceeded,
}

/// Resultado de una consulta, tipado para no confundir ausencia con expiracion.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum CacheLookup {
    Hit,
    Miss(MissReason),
}

impl CacheLookup {
    pub fn is_hit(&self) -> bool {
        matches!(self, CacheLookup::Hit)
    }

    pub fn is_miss(&self) -> bool {
        matches!(self, CacheLookup::Miss(_))
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum CacheError {
    EmptyKey,
    TimeoutExceeded { requested: u64, max: u64 },
}

impl fmt::Display for CacheError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            CacheError::EmptyKey => write!(f, "La clave de cache no puede estar vacia"),
            CacheError::TimeoutExceeded { requested, max } => write!(
                f,
                "El tiempo de vida pedido ({requested} s) supera el maximo permitido ({max} s); no se almacena nada"
            ),
        }
    }
}

impl std::error::Error for CacheError {}

/// Entrada opaca: **no** contiene tokens, credenciales, `visitorData` ni `poToken`.
/// Solo una clave logica sintetica y marcas de tiempo.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CacheEntry {
    pub key: String,
    pub issued_at: Timestamp,
    pub expires_at: Timestamp,
    pub confidence: Confidence,
}

/// Cache TTL determinista con reloj inyectable, expiracion, invalidacion y
/// timeout maximo. Sin lecturas de red ni escritura en disco.
#[derive(Clone)]
pub struct TtlCache {
    clock: Arc<dyn Clock>,
    ttl_secs: u64,
    entries: BTreeMap<String, CacheEntry>,
    invalidated: BTreeSet<String>,
    rejected_timeouts: BTreeSet<String>,
    trace: DecisionRecorder,
}

impl TtlCache {
    pub fn new(clock: Arc<dyn Clock>) -> Self {
        Self::with_clock(clock, DEFAULT_TTL_SECS).expect("TTL por defecto dentro del maximo")
    }

    pub fn with_clock(clock: Arc<dyn Clock>, ttl_secs: u64) -> Result<Self, CacheError> {
        if ttl_secs == 0 || ttl_secs > MAX_TIMEOUT_SECS {
            return Err(CacheError::TimeoutExceeded {
                requested: ttl_secs,
                max: MAX_TIMEOUT_SECS,
            });
        }
        Ok(Self {
            clock,
            ttl_secs,
            entries: BTreeMap::new(),
            invalidated: BTreeSet::new(),
            rejected_timeouts: BTreeSet::new(),
            trace: DecisionRecorder::default(),
        })
    }

    pub fn ttl(&self) -> u64 {
        self.ttl_secs
    }

    pub fn now(&self) -> Timestamp {
        self.clock.now()
    }

    /// Almacena una marca opaca. No acepta valores de token ni cadenas de credencial.
    pub fn put(&mut self, key: &str) -> Result<CacheEntry, CacheError> {
        if key.is_empty() {
            return Err(CacheError::EmptyKey);
        }
        if self.ttl_secs > MAX_TIMEOUT_SECS {
            return Err(CacheError::TimeoutExceeded {
                requested: self.ttl_secs,
                max: MAX_TIMEOUT_SECS,
            });
        }
        let at = self.now();
        let entry = CacheEntry {
            key: key.to_string(),
            issued_at: at,
            expires_at: at.saturating_add(self.ttl_secs),
            // La procedencia de una sesion externa no es verificable aqui.
            confidence: Confidence::unknown("session-origin"),
        };
        self.trace
            .record_unknown(at, &format!("put:{key}"), "session-origin");
        self.entries.insert(key.to_string(), entry.clone());
        self.invalidated.remove(key);
        self.rejected_timeouts.remove(key);
        Ok(entry)
    }

    /// `t < issued_at + ttl` => `Hit`; `t >= expires_at` => `Miss(Expired)`.
    pub fn lookup(&self, key: &str) -> CacheLookup {
        if self.rejected_timeouts.contains(key) {
            return CacheLookup::Miss(MissReason::TimeoutExceeded);
        }
        if self.invalidated.contains(key) {
            return CacheLookup::Miss(MissReason::Invalidated);
        }
        match self.entries.get(key) {
            None => CacheLookup::Miss(MissReason::NotFound),
            Some(entry) if self.now() >= entry.expires_at => CacheLookup::Miss(MissReason::Expired),
            Some(_) => CacheLookup::Hit,
        }
    }

    pub fn invalidate(&mut self, key: &str) {
        self.entries.remove(key);
        self.invalidated.insert(key.to_string());
        self.trace.record_verified_local(
            self.now(),
            &format!("invalidate:{key}"),
            "Invalidacion explicita solicitada por el usuario",
        );
    }

    /// Un timeout que excede el maximo deja la clave en `Miss`, sin almacenar.
    pub fn request_timeout(&mut self, key: &str, requested: u64) -> CacheLookup {
        if requested == 0 || requested > MAX_TIMEOUT_SECS {
            self.entries.remove(key);
            self.rejected_timeouts.insert(key.to_string());
            self.trace
                .record_unknown(self.now(), &format!("timeout:{key}"), "timeout-policy");
            return CacheLookup::Miss(MissReason::TimeoutExceeded);
        }
        self.lookup(key)
    }

    pub fn entry(&self, key: &str) -> Option<&CacheEntry> {
        self.entries.get(key)
    }

    pub fn len(&self) -> usize {
        self.entries.len()
    }

    pub fn is_empty(&self) -> bool {
        self.entries.is_empty()
    }

    pub fn trace(&self) -> DecisionTrace {
        self.trace.trace()
    }
}

/// Cache de contexto de sesion **local** (C02 en su parte `R`). No representa
/// identidad de ningun servicio de tercero.
#[derive(Clone)]
pub struct SessionCache {
    inner: TtlCache,
}

/// Andamiaje de diseno de C05: TTL y reloj sintetico, **0 algoritmos y 0 tokens**.
#[derive(Clone)]
pub struct TokenCache {
    inner: TtlCache,
}

macro_rules! delegate_cache {
    ($ty:ident) => {
        impl $ty {
            pub fn new(clock: Arc<dyn Clock>) -> Self {
                Self {
                    inner: TtlCache::new(clock),
                }
            }

            pub fn with_clock(clock: Arc<dyn Clock>, ttl_secs: u64) -> Result<Self, CacheError> {
                Ok(Self {
                    inner: TtlCache::with_clock(clock, ttl_secs)?,
                })
            }

            pub fn put(&mut self, key: &str) -> Result<CacheEntry, CacheError> {
                self.inner.put(key)
            }

            pub fn lookup(&self, key: &str) -> CacheLookup {
                self.inner.lookup(key)
            }

            pub fn invalidate(&mut self, key: &str) {
                self.inner.invalidate(key)
            }

            pub fn request_timeout(&mut self, key: &str, requested: u64) -> CacheLookup {
                self.inner.request_timeout(key, requested)
            }

            pub fn ttl(&self) -> u64 {
                self.inner.ttl()
            }

            pub fn now(&self) -> Timestamp {
                self.inner.now()
            }

            pub fn entry(&self, key: &str) -> Option<&CacheEntry> {
                self.inner.entry(key)
            }

            pub fn trace(&self) -> DecisionTrace {
                self.inner.trace()
            }
        }
    };
}

delegate_cache!(SessionCache);
delegate_cache!(TokenCache);

// ---------------------------------------------------------------------------
// Puerto de permiso de almacenamiento (B-07 / CE-R07.1..3)
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum PermissionState {
    Granted,
    Scoped,
    Denied,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PortablePath {
    /// Ruta relativa y portable: separadores `/`, sin `..` ni prefijo de unidad.
    pub relative: String,
}

impl PortablePath {
    pub fn as_str(&self) -> &str {
        &self.relative
    }

    pub fn is_portable(&self) -> bool {
        !self.relative.is_empty()
            && !self.relative.starts_with('/')
            && !self.relative.contains('\\')
            && !self.relative.contains(':')
            && self
                .relative
                .split('/')
                .all(|c| !c.is_empty() && c != "." && c != "..")
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum StorageError {
    /// Fallo limpio: error humano con accion, sin excepcion sin traducir.
    Denied,
    InvalidPath,
    OutsideLibrary,
}

impl StorageError {
    pub fn action(&self) -> &'static str {
        match self {
            StorageError::Denied => {
                "Concede acceso a la carpeta de la biblioteca y vuelve a intentarlo."
            }
            StorageError::InvalidPath => "Elige un nombre de archivo valido y vuelve a intentarlo.",
            StorageError::OutsideLibrary => {
                "Selecciona un archivo dentro de la biblioteca y vuelve a intentarlo."
            }
        }
    }
}

impl fmt::Display for StorageError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let reason = match self {
            StorageError::Denied => "Permiso de almacenamiento denegado",
            StorageError::InvalidPath => "La ruta indicada no es valida",
            StorageError::OutsideLibrary => "La ruta sale de la biblioteca",
        };
        write!(f, "{reason}. {}", self.action())
    }
}

impl std::error::Error for StorageError {}

/// Puerto `granted|scoped|denied`. El "sink" es un contador en memoria: permite
/// demostrar `denied => 0 escrituras` sin tocar disco ni red.
#[derive(Debug, Clone)]
pub struct StoragePermissionPort {
    state: PermissionState,
    writes: Arc<Mutex<Vec<(String, usize)>>>,
}

impl StoragePermissionPort {
    pub fn new(state: PermissionState) -> Self {
        Self {
            state,
            writes: Arc::new(Mutex::new(Vec::new())),
        }
    }

    pub fn state(&self) -> PermissionState {
        self.state
    }

    /// Con `Scoped` toda ruta queda confinada bajo `library/`; con `Denied`
    /// falla antes de cualquier escritura.
    pub fn resolve(&self, requested: &str) -> Result<PortablePath, StorageError> {
        if self.state == PermissionState::Denied {
            return Err(StorageError::Denied);
        }
        let relative = normalize_relative(requested)?;
        let path = PortablePath {
            relative: match self.state {
                PermissionState::Scoped => format!("{SCOPED_ROOT}/{relative}"),
                PermissionState::Granted => relative.clone(),
                PermissionState::Denied => unreachable!("denied ya se devolvio arriba"),
            },
        };
        if !path.is_portable() {
            return Err(StorageError::InvalidPath);
        }
        Ok(path)
    }

    /// Escritura logica atomica (sin temporales): `denied` no llega al sink.
    pub fn write(&self, requested: &str, bytes: &[u8]) -> Result<PortablePath, StorageError> {
        let path = self.resolve(requested)?;
        self.writes
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .push((path.relative.clone(), bytes.len()));
        Ok(path)
    }

    pub fn writes(&self) -> usize {
        self.writes.lock().unwrap_or_else(|e| e.into_inner()).len()
    }

    pub fn written_paths(&self) -> Vec<String> {
        self.writes
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .iter()
            .map(|(p, _)| p.clone())
            .collect()
    }

    /// 0 temporales `.tmp` residuales: el puerto nunca crea temporales.
    pub fn temporary_leftovers(&self) -> usize {
        self.written_paths()
            .iter()
            .filter(|p| p.ends_with(".tmp"))
            .count()
    }
}

fn normalize_relative(requested: &str) -> Result<String, StorageError> {
    let trimmed = requested.trim();
    if trimmed.is_empty() {
        return Err(StorageError::InvalidPath);
    }
    let normalized = trimmed.replace('\\', "/");
    if normalized.starts_with('/') || normalized.contains(':') {
        return Err(StorageError::OutsideLibrary);
    }
    let parts: Vec<&str> = normalized
        .split('/')
        .filter(|c| !c.is_empty() && *c != ".")
        .collect();
    if parts.is_empty() || parts.contains(&"..") {
        return Err(StorageError::OutsideLibrary);
    }
    Ok(parts.join("/"))
}

// ---------------------------------------------------------------------------
// Job auditable y monotonico (B-03 / CE-R03.1..3)
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum JobState {
    Queued,
    Running,
    Partial,
    Done,
    Failed,
    Cancelled,
}

impl JobState {
    /// Orden de progreso: la transicion nunca puede reducir este rango.
    pub fn rank(self) -> u8 {
        match self {
            JobState::Queued => 0,
            JobState::Running => 1,
            JobState::Partial => 2,
            JobState::Done | JobState::Failed | JobState::Cancelled => 3,
        }
    }

    pub fn is_terminal(self) -> bool {
        matches!(
            self,
            JobState::Done | JobState::Failed | JobState::Cancelled
        )
    }

    pub fn label(self) -> &'static str {
        match self {
            JobState::Queued => "queued",
            JobState::Running => "running",
            JobState::Partial => "partial",
            JobState::Done => "done",
            JobState::Failed => "failed",
            JobState::Cancelled => "cancelled",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum JobEventKind {
    Transition,
    Resumed,
    Unknown,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct JobEvent {
    pub seq: u64,
    pub at: Timestamp,
    pub kind: JobEventKind,
    pub state: JobState,
    pub rank: u8,
    /// Mensaje humano: sin rutas absolutas, IPs, tokens ni URIs.
    pub reason: String,
    pub retry_hint: String,
    pub offset: u64,
    pub attempt: u32,
    pub confidence: Confidence,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum JobError {
    Regression { from: JobState, to: JobState },
    Terminal(JobState),
    MissingReason,
    NotPartial(JobState),
    NonMonotonicTrace,
}

impl fmt::Display for JobError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            JobError::Regression { from, to } => write!(
                f,
                "El trabajo no puede retroceder de {} a {}",
                from.label(),
                to.label()
            ),
            JobError::Terminal(s) => write!(f, "El trabajo ya termino en {}", s.label()),
            JobError::MissingReason => write!(f, "Falta la razon humana del evento"),
            JobError::NotPartial(s) => {
                write!(
                    f,
                    "Solo se reanuda desde partial, estado actual {}",
                    s.label()
                )
            }
            JobError::NonMonotonicTrace => write!(f, "La traza del trabajo no es monotona"),
        }
    }
}

impl std::error::Error for JobError {}

/// Transicion monotonica derivada de contadores, nunca del cierre de una
/// conexion. `seq` creciente sin duplicados, intento y offset consultables.
#[derive(Clone)]
pub struct DownloadJob {
    id: String,
    clock: Arc<dyn Clock>,
    state: JobState,
    rank: u8,
    offset: u64,
    attempt: u32,
    events: Vec<JobEvent>,
    trace: DecisionRecorder,
}

impl DownloadJob {
    pub fn new(id: &str, clock: Arc<dyn Clock>) -> Self {
        let mut job = Self {
            id: id.to_string(),
            clock,
            state: JobState::Queued,
            rank: JobState::Queued.rank(),
            offset: 0,
            attempt: 0,
            events: Vec::new(),
            trace: DecisionRecorder::default(),
        };
        job.push(
            JobEventKind::Transition,
            JobState::Queued,
            "Trabajo en cola",
            "No hace falta reintentar todavia.",
            Confidence::VerifiedLocal,
        );
        job
    }

    fn push(
        &mut self,
        kind: JobEventKind,
        state: JobState,
        reason: &str,
        retry_hint: &str,
        confidence: Confidence,
    ) -> u64 {
        let seq = self.events.len() as u64 + 1;
        self.rank = self.rank.max(state.rank());
        self.events.push(JobEvent {
            seq,
            at: self.clock.now(),
            kind,
            state,
            rank: self.rank,
            reason: reason.to_string(),
            retry_hint: retry_hint.to_string(),
            offset: self.offset,
            attempt: self.attempt,
            confidence,
        });
        seq
    }

    pub fn id(&self) -> &str {
        &self.id
    }

    pub fn state(&self) -> JobState {
        self.state
    }

    pub fn rank(&self) -> u8 {
        self.rank
    }

    pub fn offset(&self) -> u64 {
        self.offset
    }

    pub fn attempt(&self) -> u32 {
        self.attempt
    }

    pub fn events(&self) -> &[JobEvent] {
        &self.events
    }

    pub fn seqs(&self) -> Vec<u64> {
        self.events.iter().map(|e| e.seq).collect()
    }

    pub fn last_seq(&self) -> u64 {
        self.events.last().map(|e| e.seq).unwrap_or(0)
    }

    pub fn trace(&self) -> DecisionTrace {
        self.trace.trace()
    }

    pub fn transition_to(&mut self, next: JobState, reason: &str) -> Result<u64, JobError> {
        if reason.trim().is_empty() {
            return Err(JobError::MissingReason);
        }
        if self.state.is_terminal() {
            return Err(JobError::Terminal(self.state));
        }
        if next.rank() < self.state.rank() {
            return Err(JobError::Regression {
                from: self.state,
                to: next,
            });
        }
        self.state = next;
        let hint = if next.is_terminal() {
            "No hace falta reintentar."
        } else {
            "Puedes reanudar desde el ultimo punto guardado."
        };
        Ok(self.push(
            JobEventKind::Transition,
            next,
            reason,
            hint,
            Confidence::VerifiedLocal,
        ))
    }

    /// Offset monotonico: una interrupcion sintetica nunca lo rebobina.
    pub fn advance_offset(&mut self, bytes: u64) {
        self.offset = self.offset.saturating_add(bytes);
    }

    /// Reanudacion: no reinicia `seq`, no duplica eventos, mantiene el offset y
    /// declara `unknown` el productor del offset tras la interrupcion.
    pub fn resume(&mut self) -> Result<u64, JobError> {
        if self.state != JobState::Partial {
            return Err(JobError::NotPartial(self.state));
        }
        self.attempt = self.attempt.saturating_add(1);
        let at = self.clock.now();
        self.trace
            .record_unknown(at, "offset-reanudacion", "interrupcion-sintetica");
        Ok(self.push(
            JobEventKind::Resumed,
            self.state,
            "Reanudacion desde el punto guardado",
            "Vuelve a intentarlo cuando quieras.",
            Confidence::unknown("interrupcion-sintetica"),
        ))
    }

    pub fn verify_invariants(&self) -> Result<(), JobError> {
        let mut last_seq = 0u64;
        let mut last_rank = 0u8;
        let mut last_offset = 0u64;
        let mut seen = BTreeSet::new();
        for event in &self.events {
            if event.seq <= last_seq || !seen.insert(event.seq) {
                return Err(JobError::NonMonotonicTrace);
            }
            if event.rank < last_rank || event.offset < last_offset {
                return Err(JobError::NonMonotonicTrace);
            }
            last_seq = event.seq;
            last_rank = event.rank;
            last_offset = event.offset;
        }
        self.trace
            .verify_invariants()
            .map_err(|_| JobError::NonMonotonicTrace)
    }
}

// ---------------------------------------------------------------------------
// Inventario/indice tipado con corte y `unknown` explicito (B-08)
// ---------------------------------------------------------------------------

/// Campo con procedencia ausente: `Unmapped(reason)`, nunca un valor inventado.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub enum IndexField<T> {
    Mapped(T),
    Unmapped(String),
}

impl<T> IndexField<T> {
    pub fn map(value: Option<T>, reason: &str) -> Self {
        match value {
            Some(v) => IndexField::Mapped(v),
            None => IndexField::Unmapped(reason.to_string()),
        }
    }

    pub fn is_unmapped(&self) -> bool {
        matches!(self, IndexField::Unmapped(_))
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct InventoryRow {
    /// Valor sintetico propio (nunca contenido del APK ni trafico observado).
    pub valor: String,
    pub tipo: String,
    /// Ruta relativa del archivo fuente local; 0 rutas absolutas.
    pub source_file: String,
    pub version: u32,
    pub confidence: Confidence,
    pub categoria: String,
}

impl InventoryRow {
    pub fn unknown(valor: &str, source_file: &str, producer: &str) -> Self {
        Self {
            valor: valor.to_string(),
            tipo: "string".to_string(),
            source_file: source_file.to_string(),
            version: 1,
            confidence: Confidence::unknown(producer),
            categoria: "indice_local".to_string(),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum IndexError {
    ForbiddenCategory,
    AbsoluteSource,
    InvalidSource,
}

impl fmt::Display for IndexError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            IndexError::ForbiddenCategory => {
                write!(f, "El indice local no admite filas de trafico observado")
            }
            IndexError::AbsoluteSource => write!(f, "La ruta de origen debe ser relativa"),
            IndexError::InvalidSource => write!(f, "La ruta de origen no es portable"),
        }
    }
}

impl std::error::Error for IndexError {}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct InventoryIndex {
    pub contract: String,
    /// Corte fechado del inventario, con el reloj inyectado por el llamador.
    pub as_of: Timestamp,
    pub rows: Vec<InventoryRow>,
}

impl InventoryIndex {
    pub fn new(as_of: Timestamp) -> Self {
        Self {
            contract: INVENTORY_CONTRACT.to_string(),
            as_of,
            rows: Vec::new(),
        }
    }

    pub fn push(&mut self, row: InventoryRow) -> Result<(), IndexError> {
        if row.categoria == TRAFFIC_CATEGORY {
            return Err(IndexError::ForbiddenCategory);
        }
        let normalized = normalize_relative(&row.source_file).map_err(|e| match e {
            StorageError::OutsideLibrary => IndexError::AbsoluteSource,
            _ => IndexError::InvalidSource,
        })?;
        let mut row = row;
        row.source_file = normalized;
        self.rows.push(row);
        Ok(())
    }

    /// Conjunto ordenado por hash del valor: estable al reabrir el indice.
    pub fn canonical_rows(&self) -> Vec<InventoryRow> {
        let mut rows = self.rows.clone();
        rows.sort_by(|a, b| {
            sha256_hex(a.valor.as_bytes())
                .cmp(&sha256_hex(b.valor.as_bytes()))
                .then_with(|| a.valor.cmp(&b.valor))
        });
        rows
    }

    pub fn digest_hex(&self) -> String {
        let mut hasher = Sha256::new();
        hasher.update(self.contract.as_bytes());
        hasher.update(self.as_of.to_be_bytes());
        for row in self.canonical_rows() {
            hasher.update(row.valor.as_bytes());
            hasher.update(b"|");
            hasher.update(row.source_file.as_bytes());
            hasher.update(b"|");
            hasher.update(row.version.to_be_bytes());
        }
        hex(&hasher.finalize())
    }

    pub fn unknown_count(&self) -> usize {
        self.rows
            .iter()
            .filter(|r| r.confidence.is_unknown())
            .count()
    }

    /// Siempre `false`: 0 filas `trafico_observado`, 0 trafico afirmado.
    pub fn has_observed_traffic(&self) -> bool {
        self.rows.iter().any(|r| r.categoria == TRAFFIC_CATEGORY)
    }
}

/// SHA-256 en hex para fixtures sinteticos (misma receta que el resto del repo).
pub fn sha256_hex(bytes: &[u8]) -> String {
    let mut hasher = Sha256::new();
    hasher.update(bytes);
    hex(&hasher.finalize())
}

fn hex(bytes: &[u8]) -> String {
    let mut out = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        out.push_str(&format!("{b:02x}"));
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ttl_boundary_is_deterministic() {
        let clock = Arc::new(FakeClock::new(0));
        let mut cache = TtlCache::new(clock.clone());
        cache.put("local").unwrap();
        clock.set(119);
        assert_eq!(cache.lookup("local"), CacheLookup::Hit);
        clock.set(120);
        assert_eq!(
            cache.lookup("local"),
            CacheLookup::Miss(MissReason::Expired)
        );
    }

    #[test]
    fn unknown_is_never_promoted() {
        let trace = DecisionRecorder::default();
        trace.record_unknown(0, "bifurcacion", "productor-desconocido");
        trace.record_inferred(1, "interpretacion", "decision propia");
        assert_eq!(trace.unknown_count(), 1);
        assert_eq!(trace.verified_count(), 0);
        assert!(trace.verify_invariants().is_ok());
        assert!(!trace.trace().entries[0].confidence.is_verified());
    }
}
