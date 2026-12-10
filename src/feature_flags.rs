//! Registro de flags versionado (patrón `R` de C12), sin red y `off` por defecto.
//!
//! Ningún flag se activa por contenido del APK ni por `onlineConfig` remoto:
//! el estado por defecto es `off` y un snapshot expirado o alterado cae al
//! valor por defecto. Cada evaluación deja una entrada de auditoría.

use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::collections::BTreeMap;
use std::fmt;
use std::sync::{Arc, Mutex};

use crate::session_cache::{Clock, Timestamp};

/// Versión del contrato de flags (no de los valores: éstos son `[unknown]`).
pub const FLAG_CONTRACT: &str = "feature-flags/v1";

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FlagKind {
    Boolean,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct FlagSchema {
    pub name: String,
    pub kind: FlagKind,
    /// Por defecto SIEMPRE apagado: ninguna capacidad se habilita por inferencia.
    pub default_off: bool,
    pub version: u32,
    pub owner: String,
}

impl FlagSchema {
    pub fn new(name: impl Into<String>, owner: impl Into<String>) -> Self {
        Self {
            name: name.into(),
            kind: FlagKind::Boolean,
            default_off: true,
            version: 1,
            owner: owner.into(),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct FlagSnapshot {
    pub contract: String,
    pub as_of: Timestamp,
    pub values: BTreeMap<String, bool>,
    /// SHA-256 de los valores canónicos; se recalcula al verificar.
    pub digest: String,
}

impl FlagSnapshot {
    pub fn new(as_of: Timestamp, values: BTreeMap<String, bool>) -> Self {
        let digest = digest(&values);
        Self {
            contract: FLAG_CONTRACT.to_string(),
            as_of,
            values,
            digest,
        }
    }

    pub fn is_valid(&self) -> bool {
        self.contract == FLAG_CONTRACT && digest(&self.values) == self.digest
    }
}

fn digest(values: &BTreeMap<String, bool>) -> String {
    let canonical = values
        .iter()
        .map(|(k, v)| format!("{k}={v}"))
        .collect::<Vec<_>>()
        .join("\n");
    let mut hasher = Sha256::new();
    hasher.update(canonical.as_bytes());
    format!("{:x}", hasher.finalize())
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum FlagError {
    UnknownFlag(String),
    Expired,
    RejectedSnapshot,
    NonMonotonicVersion,
}

impl fmt::Display for FlagError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            FlagError::UnknownFlag(n) => write!(f, "flag desconocido: {n}"),
            FlagError::Expired => write!(f, "snapshot expirado: se usa el valor por defecto"),
            FlagError::RejectedSnapshot => write!(f, "snapshot alterado: rechazado"),
            FlagError::NonMonotonicVersion => write!(f, "versión de flag no monotónica"),
        }
    }
}
impl std::error::Error for FlagError {}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct FlagAudit {
    pub name: String,
    pub at: Timestamp,
    pub enabled: bool,
    pub from_default: bool,
}

#[derive(Debug, Clone)]
pub struct FeatureFlagRegistry {
    schemas: BTreeMap<String, FlagSchema>,
}

impl Default for FeatureFlagRegistry {
    fn default() -> Self {
        Self::new()
    }
}

impl FeatureFlagRegistry {
    pub fn new() -> Self {
        Self {
            schemas: BTreeMap::new(),
        }
    }

    /// Registra un flag con `default_off = true`. No lo activa.
    pub fn register(&mut self, schema: FlagSchema) -> Result<(), FlagError> {
        if let Some(previous) = self.schemas.get(&schema.name) {
            if schema.version <= previous.version {
                return Err(FlagError::NonMonotonicVersion);
            }
        }
        self.schemas.insert(schema.name.clone(), schema);
        Ok(())
    }

    pub fn names(&self) -> Vec<String> {
        self.schemas.keys().cloned().collect()
    }

    /// Evalúa un flag: sin snapshot, expirado o alterado ⇒ valor por defecto
    /// (`false`). Sólo un snapshot firmado y vigente puede activar una rama.
    pub fn evaluate(
        &self,
        name: &str,
        snapshot: Option<&FlagSnapshot>,
        clock: &dyn Clock,
        ttl: Timestamp,
    ) -> Result<bool, FlagError> {
        let schema = self
            .schemas
            .get(name)
            .ok_or_else(|| FlagError::UnknownFlag(name.to_string()))?;
        let Some(snapshot) = snapshot else {
            return Ok(!schema.default_off);
        };
        if !snapshot.is_valid() {
            return Err(FlagError::RejectedSnapshot);
        }
        if clock.now().saturating_sub(snapshot.as_of) >= ttl {
            return Ok(!schema.default_off);
        }
        Ok(snapshot
            .values
            .get(name)
            .copied()
            .unwrap_or(!schema.default_off))
    }
}

/// Evaluador con auditoría compartible: cada evaluación deja una entrada.
#[derive(Clone)]
pub struct FlagEvaluator {
    registry: FeatureFlagRegistry,
    clock: Arc<dyn Clock>,
    ttl: Timestamp,
    audit: Arc<Mutex<Vec<FlagAudit>>>,
}

impl FlagEvaluator {
    pub fn new(registry: FeatureFlagRegistry, clock: Arc<dyn Clock>, ttl: Timestamp) -> Self {
        Self {
            registry,
            clock,
            ttl,
            audit: Arc::new(Mutex::new(Vec::new())),
        }
    }

    pub fn is_enabled(&self, name: &str, snapshot: Option<&FlagSnapshot>) -> bool {
        let value = self
            .registry
            .evaluate(name, snapshot, self.clock.as_ref(), self.ttl)
            .unwrap_or(false);
        let from_default = snapshot.is_none()
            || snapshot
                .map(|s| !s.is_valid() || self.clock.now().saturating_sub(s.as_of) >= self.ttl)
                .unwrap_or(true);
        let mut audit = self.audit.lock().unwrap_or_else(|e| e.into_inner());
        audit.push(FlagAudit {
            name: name.to_string(),
            at: self.clock.now(),
            enabled: value,
            from_default,
        });
        value
    }

    pub fn audit(&self) -> Vec<FlagAudit> {
        self.audit.lock().unwrap_or_else(|e| e.into_inner()).clone()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::session_cache::FakeClock;

    #[test]
    fn off_by_default_and_expired_snapshot() {
        let clock = Arc::new(FakeClock::new(100));
        let mut registry = FeatureFlagRegistry::new();
        registry
            .register(FlagSchema::new("range_transport", "humano"))
            .unwrap();
        assert!(!registry
            .evaluate("range_transport", None, clock.as_ref(), 10)
            .unwrap());
        let values = BTreeMap::from([("range_transport".to_string(), true)]);
        let snap = FlagSnapshot::new(100, values);
        assert!(registry
            .evaluate("range_transport", Some(&snap), clock.as_ref(), 10)
            .unwrap());
        clock.advance(10);
        assert!(!registry
            .evaluate("range_transport", Some(&snap), clock.as_ref(), 10)
            .unwrap());
    }

    #[test]
    fn altered_snapshot_is_rejected() {
        let clock = Arc::new(FakeClock::new(1));
        let mut registry = FeatureFlagRegistry::new();
        registry.register(FlagSchema::new("f", "humano")).unwrap();
        let mut snap = FlagSnapshot::new(1, BTreeMap::from([("f".into(), false)]));
        snap.values.insert("f".into(), true);
        assert_eq!(
            registry.evaluate("f", Some(&snap), clock.as_ref(), 10),
            Err(FlagError::RejectedSnapshot)
        );
    }
}
