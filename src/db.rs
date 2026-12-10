//! SQLite canónico local-first — modo SHADOW MIRROR (sin cutover).
//!
//! La DB es un ÍNDICE; el archivo MP3 y el snapshot JSON siguen siendo la
//! fuente de verdad. Ninguna función de este módulo activa el cutover, borra
//! archivos de biblioteca, escribe hacia YouTube ni aplica retención:
//! esas decisiones son humanas (D5, §6 de `DECISIONES_INTEGRACION_2026-11-29.md`).
//!
//! Fuentes de diseño verificadas en el repo (datos locales, no normativos):
//! `docs/ADR_PROPUESTAS_2026-11-29.md` (ADR-001),
//! `docs/MODELO_DATOS_PROPUESTO_2026-11-29.md`,
//! `docs/DECISIONES_INTEGRACION_2026-11-29.md` (§1, §2, §3, §7.3).

use anyhow::{anyhow, Context, Result};
use serde::{Deserialize, Serialize};
use serde_json::{json, Map, Value};
use sha2::{Digest, Sha256};
use sqlx::sqlite::{SqliteConnectOptions, SqliteJournalMode, SqlitePoolOptions};
use sqlx::{query, query_scalar, raw_sql, Row, SqlitePool};
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use uuid::Uuid;

use super::{now, CuePoint, Metrics, StoreData, StoredTrack};

/// Umbral a partir del cual el análisis local compete en la precedencia (§3).
pub const ANALYSIS_CONFIDENCE_THRESHOLD: f64 = 0.8;
/// Versión del esquema tras aplicar todas las migraciones incluidas.
pub const CURRENT_SCHEMA_VERSION: i64 = 2;

// ---------------------------------------------------------------------------
// Migraciones versionadas (up/down). SQL embebido, sin DATABASE_URL en build.
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, Copy)]
pub struct Migration {
    pub version: i64,
    pub name: &'static str,
    pub up: &'static str,
    pub down: &'static str,
}

pub const MIGRATIONS: &[Migration] = &[
    Migration {
        version: 1,
        name: "init",
        up: include_str!("migrations/0001_init.up.sql"),
        down: include_str!("migrations/0001_init.down.sql"),
    },
    Migration {
        version: 2,
        name: "fts",
        up: include_str!("migrations/0002_fts.up.sql"),
        down: include_str!("migrations/0002_fts.down.sql"),
    },
];

/// Ruta DE LA APP, nunca del repo: `<library_root>/.juicy-crush/index.sqlite3`.
pub fn default_db_path(library_root: &Path) -> PathBuf {
    library_root.join(".juicy-crush").join("index.sqlite3")
}

/// Abre (o crea) la DB en el root de biblioteca de la app con WAL y FK activas.
/// Crea los directorios padre; no toca ningún archivo de biblioteca del usuario.
pub async fn init_db(library_root: &Path) -> Result<SqlitePool> {
    open_db(&default_db_path(library_root)).await
}

/// Igual que `init_db` pero con ruta explícita (útil para tests en /tmp/opencode).
pub async fn open_db(db_path: &Path) -> Result<SqlitePool> {
    if let Some(parent) = db_path.parent() {
        tokio::fs::create_dir_all(parent)
            .await
            .with_context(|| format!("No se pudo crear {}", parent.display()))?;
    }
    let opts = SqliteConnectOptions::new()
        .filename(db_path)
        .create_if_missing(true)
        .journal_mode(SqliteJournalMode::Wal)
        .foreign_keys(true);
    let pool = SqlitePoolOptions::new()
        .max_connections(4)
        .connect_with(opts)
        .await
        .with_context(|| format!("No se pudo abrir {}", db_path.display()))?;
    migrate_up(&pool).await?;
    // Refuerzo explícito: algunas compilaciones de SQLite ignoran PRAGMA en connect.
    query("PRAGMA journal_mode=WAL").execute(&pool).await?;
    query("PRAGMA foreign_keys=ON").execute(&pool).await?;
    Ok(pool)
}

/// Última versión aplicada (0 si no se aplicó ninguna).
pub async fn schema_version(pool: &SqlitePool) -> Result<i64> {
    let mut tx = pool.begin().await?;
    raw_sql(
        "CREATE TABLE IF NOT EXISTS schema_migrations (
             version    INTEGER PRIMARY KEY,
             name       TEXT NOT NULL,
             applied_at INTEGER NOT NULL
         )",
    )
    .execute(&mut *tx)
    .await?;
    let v: i64 = query_scalar("SELECT COALESCE(MAX(version), 0) FROM schema_migrations")
        .fetch_one(&mut *tx)
        .await?;
    tx.commit().await?;
    Ok(v)
}

/// Aplica todas las migraciones pendientes en orden. Devuelve las versiones aplicadas.
pub async fn migrate_up(pool: &SqlitePool) -> Result<Vec<i64>> {
    let mut tx = pool.begin().await?;
    raw_sql(
        "CREATE TABLE IF NOT EXISTS schema_migrations (
             version    INTEGER PRIMARY KEY,
             name       TEXT NOT NULL,
             applied_at INTEGER NOT NULL
         )",
    )
    .execute(&mut *tx)
    .await?;
    let applied: Vec<i64> = query_scalar("SELECT version FROM schema_migrations")
        .fetch_all(&mut *tx)
        .await?;
    let mut out = Vec::new();
    for m in MIGRATIONS {
        if applied.contains(&m.version) {
            continue;
        }
        raw_sql(m.up)
            .execute(&mut *tx)
            .await
            .with_context(|| format!("Fallo migration {} ({}) — up", m.version, m.name))?;
        query("INSERT INTO schema_migrations(version, name, applied_at) VALUES (?, ?, ?)")
            .bind(m.version)
            .bind(m.name)
            .bind(now() as i64)
            .execute(&mut *tx)
            .await?;
        out.push(m.version);
    }
    tx.commit().await?;
    Ok(out)
}

/// Revierte migraciones con `version > target_version`, en orden inverso.
/// La bajada a 1 elimina sólo índices derivados (FTS): no pierde datos canónicos.
pub async fn migrate_down(pool: &SqlitePool, target_version: i64) -> Result<Vec<i64>> {
    let mut tx = pool.begin().await?;
    raw_sql(
        "CREATE TABLE IF NOT EXISTS schema_migrations (
             version    INTEGER PRIMARY KEY,
             name       TEXT NOT NULL,
             applied_at INTEGER NOT NULL
         )",
    )
    .execute(&mut *tx)
    .await?;
    let applied: Vec<(i64, String)> = {
        let rows = query("SELECT version, name FROM schema_migrations ORDER BY version DESC")
            .fetch_all(&mut *tx)
            .await?;
        rows.iter()
            .map(|r| {
                Ok((
                    r.try_get::<i64, _>("version")?,
                    r.try_get::<String, _>("name")?,
                ))
            })
            .collect::<Result<Vec<_>>>()?
    };
    let mut out = Vec::new();
    for (version, name) in applied {
        if version <= target_version {
            continue;
        }
        let m = MIGRATIONS
            .iter()
            .find(|m| m.version == version && m.name == name)
            .ok_or_else(|| {
                anyhow!(
                    "No existe la migración {} ({}) para revertir",
                    version,
                    name
                )
            })?;
        raw_sql(m.down)
            .execute(&mut *tx)
            .await
            .with_context(|| format!("Fallo migration {} ({}) — down", m.version, m.name))?;
        query("DELETE FROM schema_migrations WHERE version = ?")
            .bind(version)
            .execute(&mut *tx)
            .await?;
        out.push(version);
    }
    tx.commit().await?;
    Ok(out)
}

// ---------------------------------------------------------------------------
// Reglas de calidad de datos (funciones puras)
// ---------------------------------------------------------------------------

/// BPM canonizado al rango 70–180; `bpm_multiplier` ∈ {0.5, 1, 2}.
/// `None` si el valor no puede canonizarse sin inventar un multiplicador.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct BpmCanonical {
    pub bpm: f64,
    pub bpm_raw: f64,
    pub bpm_multiplier: f64,
}

pub fn canonicalize_bpm(raw: f64) -> Option<BpmCanonical> {
    if !raw.is_finite() || raw <= 0.0 {
        return None;
    }
    // Preferimos el menor cambio: ×1, luego ÷2, luego ×2.
    for m in [1.0_f64, 0.5, 2.0] {
        let candidate = raw * m;
        if (70.0..=180.0).contains(&candidate) {
            return Some(BpmCanonical {
                bpm: candidate,
                bpm_raw: raw,
                bpm_multiplier: m,
            });
        }
    }
    None
}

/// Key musical con Camelot + Open Key. `None` (NULL en DB) si es indeterminada.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct MusicalKey {
    pub camelot: String,
    /// Convención del proyecto: mismo número, `m`=menor / `d`=mayor.
    pub open_key: String,
    pub original: String,
}

/// Normaliza `Am`, `C major`, `8A`, `8m`, ... a (número, es_menor).
fn key_root(raw: &str) -> Option<(u8, bool)> {
    let s: String = raw
        .trim()
        .to_lowercase()
        .chars()
        .filter(|c| c.is_alphanumeric() || *c == '#')
        .collect();
    // Notación directa Camelot / Open Key: 1A, 12B, 8m, 10d, ...
    let digit_end = s.find(|c: char| !c.is_ascii_digit()).unwrap_or(s.len());
    if digit_end > 0 {
        if let Ok(n) = s[..digit_end].parse::<u8>() {
            if (1..=12).contains(&n) {
                return match &s[digit_end..] {
                    "a" | "m" => Some((n, true)),
                    "b" | "d" => Some((n, false)),
                    _ => None,
                };
            }
        }
    }
    // Nota con sufijo: quitar SOLO el sufijo, nunca la raíz de una letra.
    let (root, minor) = if let Some(r) = s.strip_suffix("minor") {
        (r, true)
    } else if let Some(r) = s.strip_suffix("min") {
        (r, true)
    } else if s.len() > 1 && s.ends_with('m') {
        (&s[..s.len() - 1], true)
    } else if let Some(r) = s.strip_suffix("major") {
        (r, false)
    } else if let Some(r) = s.strip_suffix("maj") {
        (r, false)
    } else {
        (s.as_str(), false)
    };
    let root = root.trim();
    let number = match (root, minor) {
        ("a", true) => 1,
        ("e", true) => 2,
        ("b", true) => 3,
        ("f#", true) => 4,
        ("c#", true) => 5,
        ("g#", true) => 6,
        ("d#", true) => 7,
        ("a#", true) => 8,
        ("f", true) => 9,
        ("c", true) => 10,
        ("g", true) => 11,
        ("d", true) => 12,
        ("c", false) => 1,
        ("g", false) => 2,
        ("d", false) => 3,
        ("a", false) => 4,
        ("e", false) => 5,
        ("b", false) => 6,
        ("f#", false) => 7,
        ("c#", false) => 8,
        ("g#", false) => 9,
        ("d#", false) => 10,
        ("f", false) => 11,
        ("a#", false) => 12,
        _ => return None,
    };
    Some((number, minor))
}

pub fn parse_key(raw: &str) -> Option<MusicalKey> {
    let (n, minor) = key_root(raw)?;
    let suffix = if minor { 'A' } else { 'B' };
    let open_suffix = if minor { 'm' } else { 'd' };
    Some(MusicalKey {
        camelot: format!("{}{}", n, suffix),
        open_key: format!("{}{}", n, open_suffix),
        original: raw.trim().to_string(),
    })
}

/// Segundos -> milisegundos enteros. Nunca inventa duración si no hay dato.
pub fn duration_to_ms(secs: Option<u64>) -> Option<i64> {
    secs.and_then(|s| s.checked_mul(1000))
        .and_then(|ms| i64::try_from(ms).ok())
}

/// Normaliza títulos para dedupe y FTS: minúsculas, sin diacríticos, espacios colapsados.
pub fn normalize_title(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    let mut pending_space = false;
    for ch in s.chars() {
        if ch.is_whitespace() {
            pending_space = true;
            continue;
        }
        let deaccented = match ch {
            'á' | 'à' | 'â' | 'ä' | 'ã' | 'å' => 'a',
            'é' | 'è' | 'ê' | 'ë' => 'e',
            'í' | 'ì' | 'î' | 'ï' => 'i',
            'ó' | 'ò' | 'ô' | 'ö' | 'õ' => 'o',
            'ú' | 'ù' | 'û' | 'ü' => 'u',
            'ý' | 'ÿ' => 'y',
            'ñ' => 'n',
            'ç' => 'c',
            'Á' | 'À' | 'Â' | 'Ä' | 'Ã' | 'Å' => 'A',
            'É' | 'È' | 'Ê' | 'Ë' => 'E',
            'Í' | 'Ì' | 'Î' | 'Ï' => 'I',
            'Ó' | 'Ò' | 'Ô' | 'Ö' | 'Õ' => 'O',
            'Ú' | 'Ù' | 'Û' | 'Ü' => 'U',
            'Ý' => 'Y',
            'Ñ' => 'N',
            'Ç' => 'C',
            other => other,
        };
        for c in deaccented.to_lowercase() {
            if pending_space && !out.is_empty() {
                out.push(' ');
            }
            pending_space = false;
            out.push(c);
        }
    }
    out
}

fn is_secret_key(key: &str) -> bool {
    let k = key.to_ascii_lowercase();
    [
        "secret",
        "password",
        "token",
        "api_key",
        "apikey",
        "authorization",
        "credential",
        "cookie",
        "private_key",
        "access_key",
        "bearer",
    ]
    .iter()
    .any(|needle| k.contains(needle))
}

/// Sanea `raw_json` antes de persistir: nunca guarda secretos (S-1/S-2).
pub fn sanitize_raw_json(value: &Value) -> Value {
    match value {
        Value::Object(map) => {
            let mut out = Map::new();
            for (k, v) in map {
                if is_secret_key(k) {
                    out.insert(k.clone(), Value::String("[REDACTED]".into()));
                } else {
                    out.insert(k.clone(), sanitize_raw_json(v));
                }
            }
            Value::Object(out)
        }
        Value::Array(items) => Value::Array(items.iter().map(sanitize_raw_json).collect()),
        Value::String(s) => {
            let lower = s.to_ascii_lowercase();
            let redacted = [
                "password=",
                "token=",
                "api_key=",
                "authorization:",
                "bearer ",
            ]
            .iter()
            .fold(s.clone(), |acc, needle| {
                if lower.contains(needle) {
                    "[REDACTED]".to_string()
                } else {
                    acc
                }
            });
            Value::String(redacted)
        }
        other => other.clone(),
    }
}

fn json_to_db(value: &Value) -> Result<Option<String>> {
    if value.is_null() {
        Ok(None)
    } else {
        Ok(Some(serde_json::to_string(value)?))
    }
}

fn db_to_json(raw: Option<&str>) -> Value {
    match raw {
        Some(s) => serde_json::from_str(s).unwrap_or(Value::Null),
        None => Value::Null,
    }
}

// ---------------------------------------------------------------------------
// Proveniencia y precedencia por campo
// ---------------------------------------------------------------------------

/// Origen de una aserción. El orden del enum NO define precedencia: la
/// función `effective_priority` es la única fuente de esa regla (§3).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Origin {
    User,
    SourceCanonical,
    Analysis,
    Id3,
    Youtube,
    Heuristic,
}

/// Prioridad efectiva: menor gana. El análisis con baja confianza se degrada
/// por debajo de la heurística: nunca desplaza a ID3/YouTube/heurística.
pub fn effective_priority(origin: Origin, confidence: f64) -> i32 {
    match origin {
        Origin::User => 1,
        Origin::SourceCanonical => 2,
        Origin::Analysis if confidence >= ANALYSIS_CONFIDENCE_THRESHOLD => 3,
        Origin::Analysis => 7,
        Origin::Id3 => 4,
        Origin::Youtube => 5,
        Origin::Heuristic => 6,
    }
}

#[derive(Debug, Clone)]
pub struct AssertionInput {
    pub track_id: String,
    pub field: String,
    pub value: Value,
    pub origin: Origin,
    pub observed_at: i64,
    pub confidence: f64,
}

impl AssertionInput {
    pub fn new(
        track_id: impl Into<String>,
        field: impl Into<String>,
        value: Value,
        origin: Origin,
        observed_at: i64,
        confidence: f64,
    ) -> Self {
        Self {
            track_id: track_id.into(),
            field: field.into(),
            value,
            origin,
            observed_at,
            confidence,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct EffectiveValue {
    pub value: Value,
    pub origin: Origin,
    pub observed_at: i64,
    pub confidence: f64,
    pub assertion_id: String,
    /// `true` cuando existen aserciones perdedoras para el mismo campo.
    pub contested: bool,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct AssertionView {
    pub value: Value,
    pub origin: Origin,
    pub observed_at: i64,
    pub confidence: f64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ConflictEvent {
    pub conflict_id: String,
    pub track_id: String,
    pub field: String,
    pub winner_assertion_id: Option<String>,
    /// Todas las aserciones perdedoras siguen vivas en `field_assertion`.
    pub loser_assertion_ids: Vec<String>,
    pub loser_values: Vec<AssertionView>,
    pub reason: String,
    pub resolved: bool,
    pub created_at: i64,
}

#[derive(Debug, Clone)]
pub struct AssertionOutcome {
    pub effective: EffectiveValue,
    pub conflict: Option<ConflictEvent>,
}

fn origin_str(o: Origin) -> &'static str {
    match o {
        Origin::User => "user",
        Origin::SourceCanonical => "source_canonical",
        Origin::Analysis => "analysis",
        Origin::Id3 => "id3",
        Origin::Youtube => "youtube",
        Origin::Heuristic => "heuristic",
    }
}

fn parse_origin(s: &str) -> Origin {
    match s {
        "user" => Origin::User,
        "source_canonical" => Origin::SourceCanonical,
        "analysis" => Origin::Analysis,
        "id3" => Origin::Id3,
        "youtube" => Origin::Youtube,
        _ => Origin::Heuristic,
    }
}

/// Calcula el valor efectivo de `(track_id, field)` sin insertar nada.
/// Desempate: prioridad ASC, observed_at DESC, assertion_id ASC (determinista).
pub async fn effective_value(
    pool: &SqlitePool,
    track_id: &str,
    field: &str,
) -> Result<Option<EffectiveValue>> {
    let rows = query(
        "SELECT assertion_id, value, origin, observed_at, confidence, priority
         FROM field_assertion
         WHERE track_id = ? AND field = ?
         ORDER BY priority ASC, observed_at DESC, assertion_id ASC",
    )
    .bind(track_id)
    .bind(field)
    .fetch_all(pool)
    .await?;
    let first = match rows.first() {
        Some(r) => r,
        None => return Ok(None),
    };
    let winner_value_raw: Option<String> = first.try_get("value")?;
    Ok(Some(EffectiveValue {
        value: db_to_json(winner_value_raw.as_deref()),
        origin: parse_origin(&first.try_get::<String, _>("origin")?),
        observed_at: first.try_get("observed_at")?,
        confidence: first.try_get("confidence")?,
        assertion_id: first.try_get("assertion_id")?,
        contested: rows.len() > 1,
    }))
}

/// Registra una aserción, recalcula el valor efectivo y emite `conflict_event`
/// conservando TODAS las aserciones perdedoras. Operación atómica.
pub async fn record_assertion(
    pool: &SqlitePool,
    input: &AssertionInput,
) -> Result<AssertionOutcome> {
    let mut tx = pool.begin().await?;
    let assertion_id = Uuid::new_v4().to_string();
    let priority = effective_priority(input.origin, input.confidence);
    query(
        "INSERT INTO field_assertion
         (assertion_id, track_id, field, value, origin, observed_at, confidence, priority, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
    )
    .bind(&assertion_id)
    .bind(&input.track_id)
    .bind(&input.field)
    .bind(json_to_db(&input.value)?)
    .bind(origin_str(input.origin))
    .bind(input.observed_at)
    .bind(input.confidence)
    .bind(priority)
    .bind(now() as i64)
    .execute(&mut *tx)
    .await?;

    let rows = query(
        "SELECT assertion_id, value, origin, observed_at, confidence
         FROM field_assertion
         WHERE track_id = ? AND field = ?
         ORDER BY priority ASC, observed_at DESC, assertion_id ASC",
    )
    .bind(&input.track_id)
    .bind(&input.field)
    .fetch_all(&mut *tx)
    .await?;
    if rows.is_empty() {
        return Err(anyhow!(
            "Aserción insertada pero no encontrada al recalcular"
        ));
    }

    let mut effective = EffectiveValue {
        value: Value::Null,
        origin: input.origin,
        observed_at: input.observed_at,
        confidence: input.confidence,
        assertion_id: assertion_id.clone(),
        contested: false,
    };
    let mut loser_ids = Vec::new();
    let mut loser_values = Vec::new();
    for (index, row) in rows.iter().enumerate() {
        let id: String = row.try_get("assertion_id")?;
        let raw: Option<String> = row.try_get("value")?;
        let value = db_to_json(raw.as_deref());
        let view = AssertionView {
            value: value.clone(),
            origin: parse_origin(&row.try_get::<String, _>("origin")?),
            observed_at: row.try_get("observed_at")?,
            confidence: row.try_get("confidence")?,
        };
        if index == 0 {
            effective = EffectiveValue {
                value,
                origin: view.origin,
                observed_at: view.observed_at,
                confidence: view.confidence,
                assertion_id: id.clone(),
                contested: false,
            };
            query("UPDATE field_assertion SET superseded = 0 WHERE assertion_id = ?")
                .bind(&id)
                .execute(&mut *tx)
                .await?;
        } else {
            effective.contested = true;
            loser_ids.push(id.clone());
            loser_values.push(view);
            query("UPDATE field_assertion SET superseded = 1 WHERE assertion_id = ?")
                .bind(&id)
                .execute(&mut *tx)
                .await?;
        }
    }

    let mut conflict = None;
    let has_different_value = loser_values.iter().any(|v| v.value != effective.value);
    if effective.contested && has_different_value {
        let conflict_id = Uuid::new_v4().to_string();
        let reason = format!(
            "Precedencia resuelta para '{}': gana {} (priority {}, observed_at {}); se conservan {} aserción(es) perdedora(s)",
            input.field,
            origin_str(effective.origin),
            effective_priority(effective.origin, effective.confidence),
            effective.observed_at,
            loser_ids.len()
        );
        query(
            "INSERT INTO conflict_event
             (conflict_id, track_id, field, winner_assertion_id, loser_assertion_ids,
              loser_values, reason, created_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
        )
        .bind(&conflict_id)
        .bind(&input.track_id)
        .bind(&input.field)
        .bind(&effective.assertion_id)
        .bind(serde_json::to_string(&loser_ids)?)
        .bind(serde_json::to_string(&loser_values)?)
        .bind(&reason)
        .bind(now() as i64)
        .execute(&mut *tx)
        .await?;
        conflict = Some(ConflictEvent {
            conflict_id,
            track_id: input.track_id.clone(),
            field: input.field.clone(),
            winner_assertion_id: Some(effective.assertion_id.clone()),
            loser_assertion_ids: loser_ids,
            loser_values,
            reason,
            resolved: false,
            created_at: now() as i64,
        });
    }
    tx.commit().await?;
    Ok(AssertionOutcome {
        effective,
        conflict,
    })
}

/// Lee todos los conflictos de un track (incluye los valores perdedores).
pub async fn conflicts_for(pool: &SqlitePool, track_id: &str) -> Result<Vec<ConflictEvent>> {
    let rows = query(
        "SELECT conflict_id, track_id, field, winner_assertion_id,
                loser_assertion_ids, loser_values, reason, resolved, created_at
         FROM conflict_event WHERE track_id = ? ORDER BY created_at DESC, conflict_id ASC",
    )
    .bind(track_id)
    .fetch_all(pool)
    .await?;
    rows.iter()
        .map(|r| {
            Ok(ConflictEvent {
                conflict_id: r.try_get("conflict_id")?,
                track_id: r.try_get("track_id")?,
                field: r.try_get("field")?,
                winner_assertion_id: r.try_get("winner_assertion_id")?,
                loser_assertion_ids: serde_json::from_str(
                    &r.try_get::<String, _>("loser_assertion_ids")?,
                )?,
                loser_values: serde_json::from_str(&r.try_get::<String, _>("loser_values")?)?,
                reason: r.try_get("reason")?,
                resolved: r.try_get::<i64, _>("resolved")? != 0,
                created_at: r.try_get("created_at")?,
            })
        })
        .collect()
}

// ---------------------------------------------------------------------------
// Migración del snapshot JSON -> espejo SQLite (shadow mirror)
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct MigrationCounts {
    pub playlists: usize,
    pub tracks: usize,
    pub source_refs: usize,
    pub cues: usize,
    pub metrics: usize,
    pub tags: usize,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct MigrationReport {
    pub expected: MigrationCounts,
    pub actual: MigrationCounts,
    pub ok: bool,
}

fn count_snapshot(snapshot: &StoreData) -> MigrationCounts {
    let mut track_ids = std::collections::HashSet::new();
    let mut cue_slots = std::collections::HashSet::new();
    let mut sources = std::collections::HashSet::new();
    let mut metrics = std::collections::HashSet::new();
    let mut tags = std::collections::HashSet::new();
    for playlist in snapshot.playlists.values() {
        for t in &playlist.tracks {
            track_ids.insert(t.id.clone());
            sources.insert(format!("youtube\0{}", t.id));
            for cue in &t.cue_points {
                if (1..=4).contains(&cue.slot) {
                    cue_slots.insert(format!("{}\0{}", t.id, cue.slot));
                }
            }
            if let Some(m) = &t.metrics {
                metrics.insert(format!("{}\0{}\0{}", t.id, m.fetched_at, "current"));
            }
            for m in &t.metrics_history {
                metrics.insert(format!("{}\0{}\0{}", t.id, m.fetched_at, "history"));
            }
            for label in t.tags.iter().flatten() {
                tags.insert(format!("user\0{}\0{}", t.id, label));
            }
            for label in &t.auto_tags {
                tags.insert(format!("auto\0{}\0{}", t.id, label));
            }
        }
    }
    for (track_id, labels) in &snapshot.tags {
        for label in labels {
            tags.insert(format!("user\0{}\0{}", track_id, label));
        }
    }
    MigrationCounts {
        playlists: snapshot.playlists.len(),
        tracks: track_ids.len(),
        source_refs: sources.len(),
        cues: cue_slots.len(),
        metrics: metrics.len(),
        tags: tags.len(),
    }
}

async fn actual_counts(tx: &mut sqlx::SqliteConnection) -> Result<MigrationCounts> {
    async fn count(tx: &mut sqlx::SqliteConnection, sql: &str) -> Result<usize> {
        Ok(query_scalar::<_, i64>(sql).fetch_one(&mut *tx).await? as usize)
    }
    Ok(MigrationCounts {
        playlists: count(tx, "SELECT COUNT(*) FROM playlist").await?,
        tracks: count(tx, "SELECT COUNT(*) FROM track").await?,
        source_refs: count(tx, "SELECT COUNT(*) FROM source_ref").await?,
        cues: count(tx, "SELECT COUNT(*) FROM cue_point").await?,
        metrics: count(tx, "SELECT COUNT(*) FROM metrics_snapshot").await?,
        tags: count(tx, "SELECT COUNT(*) FROM track_tag").await?,
    })
}

/// Verifica los conteos del espejo contra los esperados. No modifica datos.
pub async fn verify_counts(
    pool: &SqlitePool,
    expected: &MigrationCounts,
) -> Result<MigrationReport> {
    let mut tx = pool.begin().await?;
    let actual = actual_counts(&mut tx).await?;
    tx.commit().await?;
    Ok(MigrationReport {
        expected: *expected,
        actual,
        ok: *expected == actual,
    })
}

async fn insert_metrics(
    tx: &mut sqlx::SqliteConnection,
    track_id: &str,
    source_id: &str,
    metrics: &Metrics,
) -> Result<()> {
    let fetched_at = metrics.fetched_at as i64;
    let raw = serde_json::to_string(&sanitize_raw_json(&serde_json::to_value(metrics)?))?;
    query(
        "INSERT OR IGNORE INTO metrics_snapshot
         (snapshot_id, track_id, source_ref_id, fetched_at, view_count, like_count,
          chart_title, chart_rank, trend_score, raw_json)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
    )
    .bind(Uuid::new_v4().to_string())
    .bind(track_id)
    .bind(source_id)
    .bind(fetched_at)
    .bind(metrics.view_count.map(|v| v as i64))
    .bind(metrics.like_count.map(|v| v as i64))
    .bind(&metrics.chart_title)
    .bind(metrics.chart_rank.map(|v| v as i64))
    .bind(metrics.trend_score)
    .bind(raw)
    .execute(&mut *tx)
    .await?;
    Ok(())
}

async fn insert_tag(
    tx: &mut sqlx::SqliteConnection,
    track_id: &str,
    namespace: &str,
    label: &str,
    confidence: f64,
    origin: &str,
) -> Result<()> {
    let tag_id = format!("{}:{}", namespace, label);
    query("INSERT OR IGNORE INTO tag(tag_id, namespace, label) VALUES (?, ?, ?)")
        .bind(&tag_id)
        .bind(namespace)
        .bind(label)
        .execute(&mut *tx)
        .await?;
    query(
        "INSERT OR IGNORE INTO track_tag(track_id, tag_id, confidence, origin)
         VALUES (?, ?, ?, ?)",
    )
    .bind(track_id)
    .bind(&tag_id)
    .bind(confidence)
    .bind(origin)
    .execute(&mut *tx)
    .await?;
    Ok(())
}

async fn insert_assertion(
    tx: &mut sqlx::SqliteConnection,
    track_id: &str,
    field: &str,
    value: Value,
    origin: Origin,
    observed_at: i64,
    confidence: f64,
) -> Result<()> {
    query(
        "INSERT INTO field_assertion
         (assertion_id, track_id, field, value, origin, observed_at, confidence, priority, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
    )
    .bind(Uuid::new_v4().to_string())
    .bind(track_id)
    .bind(field)
    .bind(json_to_db(&value)?)
    .bind(origin_str(origin))
    .bind(observed_at)
    .bind(confidence)
    .bind(effective_priority(origin, confidence))
    .bind(now() as i64)
    .execute(&mut *tx)
    .await?;
    Ok(())
}

/// Migra un snapshot ya cargado en memoria al espejo. Transaccional: si el
/// conteo no cuadra, se revierte todo. El JSON de origen NO se toca.
pub async fn migrate_snapshot(
    pool: &SqlitePool,
    snapshot: &StoreData,
    source_path: &Path,
    source_sha256: &str,
) -> Result<MigrationReport> {
    let expected = count_snapshot(snapshot);
    let migrated_at = now() as i64;
    let mut tx = pool.begin().await?;

    let mut playlists: Vec<_> = snapshot.playlists.iter().collect();
    playlists.sort_by(|a, b| a.0.cmp(b.0));
    for (playlist_id, playlist) in playlists {
        query(
            "INSERT OR IGNORE INTO playlist
             (playlist_id, source_url, title, kind, channel, updated_at)
             VALUES (?, ?, ?, 'playlist', NULL, ?)",
        )
        .bind(playlist_id)
        .bind(&playlist.url)
        .bind(&playlist.title)
        .bind(playlist.updated_at as i64)
        .execute(&mut *tx)
        .await?;

        if let Some(watch) = snapshot.watch.get(playlist_id) {
            query(
                "INSERT OR IGNORE INTO sync_state
                 (playlist_id, last_sync_at, watch_enabled, known_ids, version_token)
                 VALUES (?, ?, ?, ?, NULL)",
            )
            .bind(playlist_id)
            .bind(watch.last_check as i64)
            .bind(if watch.enabled { 1 } else { 0 })
            .bind(serde_json::to_string(&watch.known_ids)?)
            .execute(&mut *tx)
            .await?;
        }

        for (index, track) in playlist.tracks.iter().enumerate() {
            insert_track_from_snapshot(
                &mut tx,
                track,
                playlist_id,
                index,
                playlist.updated_at as i64,
            )
            .await?;
        }
    }

    // Tags globales del snapshot (dominio usuario).
    let mut global_tags: Vec<_> = snapshot.tags.iter().collect();
    global_tags.sort_by(|a, b| a.0.cmp(b.0));
    for (track_id, labels) in global_tags {
        for label in labels {
            insert_tag(&mut tx, track_id, "user", label, 1.0, "user").await?;
        }
    }

    // El flag es informativo: queda en 'shadow' hasta decisión humana (D5).
    query(
        "INSERT INTO mirror_state
         (id, source_json_path, source_sha256, mode, migrated_at, note)
         VALUES (1, ?, ?, 'shadow', ?, 'shadow mirror: JSON sigue siendo fuente de verdad')
         ON CONFLICT(id) DO UPDATE SET
             source_json_path = excluded.source_json_path,
             source_sha256 = excluded.source_sha256,
             migrated_at = excluded.migrated_at,
             mode = 'shadow'",
    )
    .bind(source_path.to_string_lossy().as_ref())
    .bind(source_sha256)
    .bind(migrated_at)
    .execute(&mut *tx)
    .await?;

    let actual = actual_counts(&mut tx).await?;
    let report = MigrationReport {
        expected,
        actual,
        ok: expected == actual,
    };
    if !report.ok {
        // Rollback implícito al salir con Err: el JSON permanece intacto.
        return Err(anyhow!(
            "Verificación de conteo fallida; espejo no confirmado: {:?}",
            report
        ));
    }
    tx.commit().await?;
    fts_reindex(pool).await?;
    Ok(report)
}

async fn insert_track_from_snapshot(
    tx: &mut sqlx::SqliteConnection,
    track: &StoredTrack,
    playlist_id: &str,
    index: usize,
    observed_at: i64,
) -> Result<()> {
    let duration_ms = duration_to_ms(track.duration_secs);
    let title = if track.title.trim().is_empty() {
        track.id.clone()
    } else {
        track.title.clone()
    };
    query(
        "INSERT OR IGNORE INTO track
         (track_id, title, title_norm, channel, duration_ms, created_at, updated_at,
          user_edited_at, deleted_at, published_at, notes, fts_dirty)
         VALUES (?, ?, ?, ?, ?, ?, ?, NULL, NULL, ?, ?, 1)",
    )
    .bind(&track.id)
    .bind(&title)
    .bind(normalize_title(&title))
    .bind(&track.channel)
    .bind(duration_ms)
    .bind(observed_at)
    .bind(observed_at)
    .bind(&track.published_at)
    .bind(&track.notes)
    .execute(&mut *tx)
    .await?;

    // Identidad != procedencia: dedupe estricto por (kind, native_id).
    let source_id = format!("youtube:{}", track.id);
    let raw = sanitize_raw_json(&serde_json::to_value(track)?);
    let raw_text = truncate_raw_json(raw);
    query(
        "INSERT OR IGNORE INTO source_ref
         (source_id, track_id, kind, native_id, url, path_rel, channel, duration_ms,
          published_at, observed_at, priority, is_canonical, raw_json)
         VALUES (?, ?, 'youtube', ?, ?, NULL, ?, ?, ?, ?, 5, 0, ?)",
    )
    .bind(&source_id)
    .bind(&track.id)
    .bind(&track.id)
    .bind(&track.url)
    .bind(&track.channel)
    .bind(duration_ms)
    .bind(&track.published_at)
    .bind(observed_at)
    .bind(raw_text)
    .execute(&mut *tx)
    .await?;

    let original_position = 1_i64; // se ajusta abajo desde original_ids cuando aplica
    query(
        "INSERT OR IGNORE INTO playlist_track
         (playlist_id, track_id, position, original_position)
         VALUES (?, ?, ?, ?)",
    )
    .bind(playlist_id)
    .bind(&track.id)
    .bind((index + 1) as i64)
    .bind(original_position)
    .execute(&mut *tx)
    .await?;

    for cue in &track.cue_points {
        insert_cue(tx, &track.id, cue).await?;
    }
    if let Some(metrics) = &track.metrics {
        insert_metrics(tx, &track.id, &source_id, metrics).await?;
    }
    for metrics in &track.metrics_history {
        insert_metrics(tx, &track.id, &source_id, metrics).await?;
    }
    for label in track.tags.iter().flatten() {
        insert_tag(tx, &track.id, "user", label, 1.0, "user").await?;
    }
    for label in &track.auto_tags {
        insert_tag(tx, &track.id, "auto", label, 0.3, "youtube").await?;
    }

    // Aserciones de procedencia: los campos editables del snapshot son edición
    // de usuario; la metadata de la fuente es YouTube.
    insert_assertion(
        tx,
        &track.id,
        "title",
        Value::String(title),
        Origin::Youtube,
        observed_at,
        0.6,
    )
    .await?;
    insert_assertion(
        tx,
        &track.id,
        "channel",
        serde_json::to_value(&track.channel)?,
        Origin::Youtube,
        observed_at,
        0.6,
    )
    .await?;
    insert_assertion(
        tx,
        &track.id,
        "duration_ms",
        serde_json::to_value(duration_ms)?,
        Origin::Youtube,
        observed_at,
        0.6,
    )
    .await?;
    if let Some(bpm) = track.bpm {
        insert_assertion(
            tx,
            &track.id,
            "bpm",
            serde_json::to_value(bpm)?,
            Origin::User,
            observed_at,
            1.0,
        )
        .await?;
    }
    if let Some(key) = &track.musical_key {
        insert_assertion(
            tx,
            &track.id,
            "musical_key",
            serde_json::to_value(key)?,
            Origin::User,
            observed_at,
            1.0,
        )
        .await?;
    }
    if let Some(genre) = &track.genre {
        insert_assertion(
            tx,
            &track.id,
            "genre",
            serde_json::to_value(genre)?,
            Origin::User,
            observed_at,
            1.0,
        )
        .await?;
    }
    if let Some(notes) = &track.notes {
        insert_assertion(
            tx,
            &track.id,
            "notes",
            serde_json::to_value(notes)?,
            Origin::User,
            observed_at,
            1.0,
        )
        .await?;
    }
    if let Some(lyrics) = &track.lyrics {
        insert_assertion(
            tx,
            &track.id,
            "lyrics",
            serde_json::to_value(lyrics)?,
            Origin::User,
            observed_at,
            1.0,
        )
        .await?;
    }
    Ok(())
}

async fn insert_cue(tx: &mut sqlx::SqliteConnection, track_id: &str, cue: &CuePoint) -> Result<()> {
    query(
        "INSERT OR REPLACE INTO cue_point
         (track_id, slot, position_ms, label, hot_cue, color, origin)
         VALUES (?, ?, ?, ?, ?, ?, 'user')",
    )
    .bind(track_id)
    .bind(cue.slot as i64)
    .bind((cue.position_secs * 1000.0).round() as i64)
    .bind(&cue.label)
    .bind(if cue.hot_cue { 1 } else { 0 })
    .bind(&cue.color)
    .execute(&mut *tx)
    .await?;
    Ok(())
}

fn truncate_raw_json(value: Value) -> String {
    let mut s = serde_json::to_string(&value).unwrap_or_else(|_| "{}".to_string());
    if s.len() > 8192 {
        s.truncate(8192);
        s.push_str("\"...[TRUNCATED]");
    }
    s
}

/// Lee un archivo snapshot, calcula su SHA-256 y lo migra al espejo.
/// Devuelve `(report, sha256_hex)`. Nunca escribe en el repo ni en la biblioteca.
pub async fn migrate_snapshot_from_file(
    pool: &SqlitePool,
    json_path: &Path,
) -> Result<(MigrationReport, String)> {
    let bytes = tokio::fs::read(json_path)
        .await
        .with_context(|| format!("No se pudo leer {}", json_path.display()))?;
    let mut hasher = Sha256::new();
    hasher.update(&bytes);
    let sha256 = format!("{:x}", hasher.finalize());
    let snapshot: StoreData = serde_json::from_slice(&bytes)
        .with_context(|| format!("Snapshot JSON inválido en {}", json_path.display()))?;
    let report = migrate_snapshot(pool, &snapshot, json_path, &sha256).await?;
    Ok((report, sha256))
}

// ---------------------------------------------------------------------------
// Importación / vinculación permanente de MP3 (requisito 2026-11-29)
//
// Todas las operaciones son locales: sin red, sin credenciales y sin escribir
// en YouTube. Ninguna borra ni mueve archivos del usuario.
// ---------------------------------------------------------------------------

///.native_id canónico para un MP3 identificado por su hash verificado.
pub fn mp3_native_id_from_hash(sha256: &str) -> String {
    format!("sha256:{}", sha256.to_ascii_lowercase())
}

/// native_id para un MP3 identificado por su ruta relativa a la biblioteca.
pub fn mp3_native_id_from_path(path_rel: &str) -> Result<String> {
    Ok(format!(
        "path:{}",
        validate_library_relative_path(path_rel)?
    ))
}

fn is_sha256_hex(sha256: &str) -> bool {
    sha256.len() == 64 && sha256.bytes().all(|b| b.is_ascii_hexdigit())
}

/// Acepta sólo rutas relativas al root de la app: rechaza absolutas, `..`,
/// barras invertidas y rutas vacías. Devuelve la ruta normalizada con `/`.
pub fn validate_library_relative_path(path: &str) -> Result<String> {
    if path.trim().is_empty() {
        return Err(anyhow!("La ruta de biblioteca está vacía"));
    }
    if path.starts_with('/') || path.contains('\\') {
        return Err(anyhow!(
            "La ruta debe ser relativa al root de la biblioteca"
        ));
    }
    let mut parts = Vec::new();
    for component in Path::new(path).components() {
        match component {
            std::path::Component::Normal(s) => parts.push(s.to_string_lossy().to_string()),
            std::path::Component::CurDir => {}
            std::path::Component::ParentDir => {
                return Err(anyhow!("La ruta sale del root de la biblioteca (..)"));
            }
            _ => {
                return Err(anyhow!(
                    "La ruta debe ser relativa al root de la biblioteca"
                ))
            }
        }
    }
    if parts.is_empty() {
        Err(anyhow!("La ruta de biblioteca no es válida"))
    } else {
        Ok(parts.join("/"))
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct LinkResult {
    pub track_id: String,
    pub source_id: String,
    pub native_id: String,
    pub path_rel: String,
    pub sha256: String,
    /// `false` en reimportación: el vínculo ya existía y se conserva.
    pub created: bool,
}

/// Vincula un MP3 ya copiado a la biblioteca con un `track_id` PREEXISTENTE.
///
/// * No crea tracks nuevos: si el `track_id` no existe, falla.
/// * `native_id` identifica al archivo (hash o ruta relativa). Un mismo
///   `native_id` jamás se mueve a otra pista: el vínculo es permanente.
/// * Reimportar el mismo MP3 es idempotente: actualiza `path_rel`/SHA-256 en
///   `downloaded_file` sin duplicar `source_ref` ni la pista.
/// * `max` y `optimized` no se usan aquí: el MP3 vinculado es `user_import`.
pub async fn link_mp3_to_track(
    pool: &SqlitePool,
    track_id: &str,
    native_id: &str,
    path_rel: &str,
    sha256: &str,
    size_bytes: Option<i64>,
    observed_at: i64,
) -> Result<LinkResult> {
    let path_rel = validate_library_relative_path(path_rel)?;
    if !is_sha256_hex(sha256) {
        return Err(anyhow!(
            "El SHA-256 del MP3 debe tener 64 caracteres hexadecimales"
        ));
    }
    if native_id.trim().is_empty() {
        return Err(anyhow!("El native_id del MP3 está vacío"));
    }
    let mut tx = pool.begin().await?;
    let exists: Option<i64> = query_scalar("SELECT 1 FROM track WHERE track_id = ?")
        .bind(track_id)
        .fetch_optional(&mut *tx)
        .await?;
    if exists.is_none() {
        return Err(anyhow!(
            "No existe la pista '{}': vincular un MP3 nunca crea una pista nueva",
            track_id
        ));
    }

    let source_id = format!("mp3_file:{}", native_id);
    let inserted = query(
        "INSERT OR IGNORE INTO source_ref
         (source_id, track_id, kind, native_id, url, path_rel, channel, duration_ms,
          published_at, observed_at, priority, is_canonical, raw_json)
         VALUES (?, ?, 'mp3_file', ?, NULL, ?, NULL, NULL, NULL, ?, 6, 0, NULL)",
    )
    .bind(&source_id)
    .bind(track_id)
    .bind(native_id)
    .bind(&path_rel)
    .bind(observed_at)
    .execute(&mut *tx)
    .await?
    .rows_affected()
        > 0;

    // Permanencia: si el native_id ya pertenecía a otra pista, NO se mueve.
    let owner: String =
        query_scalar("SELECT track_id FROM source_ref WHERE kind = 'mp3_file' AND native_id = ?")
            .bind(native_id)
            .fetch_one(&mut *tx)
            .await
            .with_context(|| format!("No se pudo verificar el vínculo de '{}'", native_id))?;
    if owner != track_id {
        return Err(anyhow!(
            "El MP3 ya está vinculado permanentemente a otra pista; no se moverá"
        ));
    }

    query(
        "INSERT INTO downloaded_file
         (file_id, track_id, kind, path_rel, sha256, present, size_bytes, observed_at)
         VALUES (?, ?, 'user_import', ?, ?, 1, ?, ?)
         ON CONFLICT(track_id, kind) DO UPDATE SET
             path_rel = excluded.path_rel,
             sha256 = excluded.sha256,
             present = 1,
             size_bytes = excluded.size_bytes,
             observed_at = excluded.observed_at",
    )
    .bind(format!("user_import:{}", track_id))
    .bind(track_id)
    .bind(&path_rel)
    .bind(sha256)
    .bind(size_bytes)
    .bind(observed_at)
    .execute(&mut *tx)
    .await?;
    tx.commit().await?;
    Ok(LinkResult {
        track_id: track_id.to_string(),
        source_id,
        native_id: native_id.to_string(),
        path_rel,
        sha256: sha256.to_string(),
        created: inserted,
    })
}

/// Encuentra la pista por el `native_id` del MP3 (hash/ruta) sin crearla.
/// Este índice evita duplicados al reimportar el mismo archivo.
pub async fn find_track_by_mp3_native_id(
    pool: &SqlitePool,
    native_id: &str,
) -> Result<Option<String>> {
    Ok(query_scalar(
        "SELECT track_id FROM source_ref
         WHERE kind = 'mp3_file' AND native_id = ? LIMIT 1",
    )
    .bind(native_id)
    .fetch_optional(pool)
    .await?)
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SourceLinkView {
    pub source_id: String,
    pub kind: String,
    pub native_id: String,
    pub url: Option<String>,
    pub path_rel: Option<String>,
    pub observed_at: i64,
    pub is_canonical: bool,
}

/// Todas las fuentes de una pista: YouTube + MP3 + import, sin colapsarlas
/// (identidad ≠ procedencia).
pub async fn sources_for_track(pool: &SqlitePool, track_id: &str) -> Result<Vec<SourceLinkView>> {
    let rows = query(
        "SELECT source_id, kind, native_id, url, path_rel, observed_at, is_canonical
         FROM source_ref WHERE track_id = ? ORDER BY priority ASC, observed_at DESC",
    )
    .bind(track_id)
    .fetch_all(pool)
    .await?;
    rows.iter()
        .map(|r| {
            Ok(SourceLinkView {
                source_id: r.try_get("source_id")?,
                kind: r.try_get("kind")?,
                native_id: r.try_get("native_id")?,
                url: r.try_get("url")?,
                path_rel: r.try_get("path_rel")?,
                observed_at: r.try_get("observed_at")?,
                is_canonical: r.try_get::<i64, _>("is_canonical")? != 0,
            })
        })
        .collect()
}

/// Metadatos ID3 leídos LOCALMENTE del MP3. `None` = campo ausente en el
/// archivo; nunca se inventa un valor.
#[derive(Debug, Clone, Default)]
pub struct Id3Metadata {
    pub title: Option<String>,
    pub artist: Option<String>,
    pub album: Option<String>,
    pub year: Option<i64>,
    pub genre: Option<String>,
    pub bpm: Option<f64>,
    /// Clave textual del MP3; se canoniza o se guarda como NULL.
    pub key: Option<String>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum CoverSource {
    /// Carátula incrustada en el MP3, copiada a la biblioteca de la app.
    Mp3Embedded,
    /// Marca de placeholder; la UI decide el dibujo del tema.
    Placeholder,
}

impl CoverSource {
    fn as_str(self) -> &'static str {
        match self {
            CoverSource::Mp3Embedded => "mp3_embedded",
            CoverSource::Placeholder => "placeholder",
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct LocalCover {
    pub path_rel: String,
    pub sha256: String,
    pub source: CoverSource,
    pub mime: Option<String>,
    pub width: Option<i64>,
    pub height: Option<i64>,
    pub observed_at: i64,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct Id3ImportReport {
    pub asserted_fields: Vec<String>,
    /// Campos donde ya existía una edición del usuario: se inserta la aserción
    /// ID3 para auditoría, pero el valor efectivo SIGUE siendo del usuario.
    pub protected_fields: Vec<String>,
    pub skipped_fields: Vec<String>,
    pub conflicts: usize,
    pub cover_stored: bool,
}

async fn upsert_id3_analysis(
    tx: &mut sqlx::SqliteConnection,
    track_id: &str,
    bpm: Option<BpmCanonical>,
    key: Option<&MusicalKey>,
    confidence: f64,
    observed_at: i64,
) -> Result<()> {
    query(
        "INSERT INTO analysis_result
         (analysis_id, track_id, analyzer, version, bpm, bpm_raw, bpm_multiplier,
          key_camelot, key_open, key_original, energy, confidence, peaks_json, computed_at)
         VALUES (?, ?, 'id3', 'id3v2', ?, ?, ?, ?, ?, ?, NULL, ?, NULL, ?)
         ON CONFLICT(track_id, analyzer, version) DO UPDATE SET
             bpm = excluded.bpm, bpm_raw = excluded.bpm_raw,
             bpm_multiplier = excluded.bpm_multiplier,
             key_camelot = excluded.key_camelot, key_open = excluded.key_open,
             key_original = excluded.key_original,
             confidence = excluded.confidence, computed_at = excluded.computed_at",
    )
    .bind(Uuid::new_v4().to_string())
    .bind(track_id)
    .bind(bpm.map(|b| b.bpm))
    .bind(bpm.map(|b| b.bpm_raw))
    .bind(bpm.map(|b| b.bpm_multiplier))
    .bind(key.map(|k| k.camelot.clone()))
    .bind(key.map(|k| k.open_key.clone()))
    .bind(key.map(|k| k.original.clone()))
    .bind(confidence)
    .bind(observed_at)
    .execute(tx)
    .await?;
    Ok(())
}

/// Guarda una carátula local derivada del MP3. No descarga nada de la red.
pub async fn upsert_local_cover(
    pool: &SqlitePool,
    track_id: &str,
    cover: &LocalCover,
) -> Result<()> {
    if !is_sha256_hex(&cover.sha256) {
        return Err(anyhow!("El SHA-256 de la carátula no es válido"));
    }
    let path_rel = validate_library_relative_path(&cover.path_rel)?;
    let mut tx = pool.begin().await?;
    let exists: Option<i64> = query_scalar("SELECT 1 FROM track WHERE track_id = ?")
        .bind(track_id)
        .fetch_optional(&mut *tx)
        .await?;
    if exists.is_none() {
        return Err(anyhow!(
            "No existe la pista '{}' para guardar su carátula",
            track_id
        ));
    }
    query(
        "INSERT INTO cover_art
         (track_id, path_rel, sha256, source, mime, width, height, observed_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(track_id) DO UPDATE SET
             path_rel = excluded.path_rel, sha256 = excluded.sha256,
             source = excluded.source, mime = excluded.mime,
             width = excluded.width, height = excluded.height,
             observed_at = excluded.observed_at",
    )
    .bind(track_id)
    .bind(&path_rel)
    .bind(&cover.sha256)
    .bind(cover.source.as_str())
    .bind(&cover.mime)
    .bind(cover.width)
    .bind(cover.height)
    .bind(cover.observed_at)
    .execute(&mut *tx)
    .await?;
    tx.commit().await?;
    Ok(())
}

/// Carátula local de la pista. `None` significa «sin carátula en el MP3»:
/// la UI debe usar el placeholder del tema (no se hace fetch remoto).
pub async fn cover_for_track(pool: &SqlitePool, track_id: &str) -> Result<Option<LocalCover>> {
    let row = query(
        "SELECT path_rel, sha256, source, mime, width, height, observed_at
         FROM cover_art WHERE track_id = ?",
    )
    .bind(track_id)
    .fetch_optional(pool)
    .await?;
    Ok(row.map(|r| LocalCover {
        path_rel: r.try_get("path_rel").unwrap_or_default(),
        sha256: r.try_get("sha256").unwrap_or_default(),
        source: match r
            .try_get::<String, _>("source")
            .unwrap_or_default()
            .as_str()
        {
            "placeholder" => CoverSource::Placeholder,
            _ => CoverSource::Mp3Embedded,
        },
        mime: r.try_get("mime").ok().flatten(),
        width: r.try_get("width").ok().flatten(),
        height: r.try_get("height").ok().flatten(),
        observed_at: r.try_get("observed_at").unwrap_or_default(),
    }))
}

/// Importa metadatos ID3 como aserciones con `origin=id3` y su `confidence`.
/// La precedencia garantiza que BPM/key editados por el usuario siguen
/// ganando; los cues NUNCA se tocan (dominio usuario).
pub async fn import_id3_metadata(
    pool: &SqlitePool,
    track_id: &str,
    id3: &Id3Metadata,
    cover: Option<&LocalCover>,
    observed_at: i64,
) -> Result<Id3ImportReport> {
    let mut tx = pool.begin().await?;
    let exists: Option<i64> = query_scalar("SELECT 1 FROM track WHERE track_id = ?")
        .bind(track_id)
        .fetch_optional(&mut *tx)
        .await?;
    if exists.is_none() {
        return Err(anyhow!(
            "No existe la pista '{}' para importar ID3",
            track_id
        ));
    }

    let mut report = Id3ImportReport::default();
    let mut text_fields: Vec<(&str, &Option<String>, f64)> = vec![
        ("title", &id3.title, 0.5),
        ("artist", &id3.artist, 0.5),
        ("album", &id3.album, 0.5),
        ("genre", &id3.genre, 0.5),
    ];
    for (field, value, confidence) in text_fields.drain(..) {
        if let Some(value) = value {
            insert_assertion(
                &mut tx,
                track_id,
                field,
                Value::String(value.clone()),
                Origin::Id3,
                observed_at,
                confidence,
            )
            .await?;
            report.asserted_fields.push(field.to_string());
        }
    }
    if let Some(year) = id3.year {
        insert_assertion(
            &mut tx,
            track_id,
            "year",
            json!(year),
            Origin::Id3,
            observed_at,
            0.6,
        )
        .await?;
        report.asserted_fields.push("year".into());
    }

    let canonical_bpm = id3.bpm.and_then(canonicalize_bpm);
    if id3.bpm.is_some() {
        match canonical_bpm {
            Some(bpm) => {
                insert_assertion(
                    &mut tx,
                    track_id,
                    "bpm",
                    json!(bpm.bpm),
                    Origin::Id3,
                    observed_at,
                    0.5,
                )
                .await?;
                report.asserted_fields.push("bpm".into());
            }
            None => report
                .skipped_fields
                .push("bpm (fuera de rango 70-180)".into()),
        }
    }
    let parsed_key = id3.key.as_deref().and_then(parse_key);
    if let Some(key) = &parsed_key {
        insert_assertion(
            &mut tx,
            track_id,
            "musical_key",
            Value::String(key.camelot.clone()),
            Origin::Id3,
            observed_at,
            0.5,
        )
        .await?;
        report.asserted_fields.push("musical_key".into());
    } else if id3.key.is_some() {
        report
            .skipped_fields
            .push("musical_key (indeterminada)".into());
    }
    if canonical_bpm.is_some() || parsed_key.is_some() {
        upsert_id3_analysis(
            &mut tx,
            track_id,
            canonical_bpm,
            parsed_key.as_ref(),
            0.5,
            observed_at,
        )
        .await?;
    }

    for field in ["bpm", "musical_key"] {
        let user_wins: Option<i64> = query_scalar(
            "SELECT 1 FROM field_assertion
             WHERE track_id = ? AND field = ? AND priority = 1 LIMIT 1",
        )
        .bind(track_id)
        .bind(field)
        .fetch_optional(&mut *tx)
        .await?;
        if user_wins.is_some() {
            report.protected_fields.push(field.to_string());
        }
        let total: i64 =
            query_scalar("SELECT COUNT(*) FROM field_assertion WHERE track_id = ? AND field = ?")
                .bind(track_id)
                .bind(field)
                .fetch_one(&mut *tx)
                .await?;
        if total > 1 {
            report.conflicts += 1;
        }
    }

    if let Some(cover) = cover {
        if !is_sha256_hex(&cover.sha256) {
            return Err(anyhow!("El SHA-256 de la carátula no es válido"));
        }
        let path_rel = validate_library_relative_path(&cover.path_rel)?;
        query(
            "INSERT INTO cover_art
             (track_id, path_rel, sha256, source, mime, width, height, observed_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT(track_id) DO UPDATE SET
                 path_rel = excluded.path_rel, sha256 = excluded.sha256,
                 source = excluded.source, mime = excluded.mime,
                 width = excluded.width, height = excluded.height,
                 observed_at = excluded.observed_at",
        )
        .bind(track_id)
        .bind(&path_rel)
        .bind(&cover.sha256)
        .bind(cover.source.as_str())
        .bind(&cover.mime)
        .bind(cover.width)
        .bind(cover.height)
        .bind(cover.observed_at)
        .execute(&mut *tx)
        .await?;
        report.cover_stored = true;
    }
    // Nunca se escribe en cue_point.
    tx.commit().await?;
    Ok(report)
}

/// Valores efectivos listos para escribir ID3 en el MP3 (local, sin red).
/// La edición del usuario gana por la precedencia de aserciones.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct ExportMetadata {
    pub title: Option<String>,
    pub artist: Option<String>,
    pub album: Option<String>,
    pub year: Option<i64>,
    pub genre: Option<String>,
    pub bpm: Option<f64>,
    pub key: Option<String>,
}

fn as_string(value: Option<Value>) -> Option<String> {
    match value {
        Some(Value::String(s)) => Some(s),
        Some(Value::Number(n)) => Some(n.to_string()),
        _ => None,
    }
}

fn as_f64(value: Option<Value>) -> Option<f64> {
    match value {
        Some(Value::Number(n)) => n.as_f64(),
        Some(Value::String(s)) => s.parse().ok(),
        _ => None,
    }
}

fn as_i64(value: Option<Value>) -> Option<i64> {
    match value {
        Some(Value::Number(n)) => n.as_i64(),
        Some(Value::String(s)) => s.parse().ok(),
        _ => None,
    }
}

pub async fn export_metadata_for(pool: &SqlitePool, track_id: &str) -> Result<ExportMetadata> {
    let mut out = ExportMetadata::default();
    for field in [
        "title",
        "artist",
        "album",
        "year",
        "genre",
        "bpm",
        "musical_key",
    ] {
        let value = effective_value(pool, track_id, field)
            .await?
            .map(|e| e.value);
        match field {
            "title" => out.title = as_string(value),
            "artist" => out.artist = as_string(value),
            "album" => out.album = as_string(value),
            "year" => out.year = as_i64(value),
            "genre" => out.genre = as_string(value),
            "bpm" => out.bpm = as_f64(value),
            "musical_key" => out.key = as_string(value),
            _ => {}
        }
    }
    Ok(out)
}

// ---------------------------------------------------------------------------
// FTS5 (unicode61 + trigram) — utilidades de búsqueda local
// ---------------------------------------------------------------------------

/// Reconstruye AMBOS índices desde las tablas canónicas. Seguro ante bajadas
/// de la migración 2: si las tablas FTS no existen, no hace nada.
pub async fn fts_reindex(pool: &SqlitePool) -> Result<usize> {
    let exists: Option<i64> = query_scalar(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'fts_track' LIMIT 1",
    )
    .fetch_optional(pool)
    .await?;
    if exists.is_none() {
        return Ok(0);
    }
    let mut tx = pool.begin().await?;
    query("DELETE FROM fts_track").execute(&mut *tx).await?;
    query("DELETE FROM fts_track_trigram")
        .execute(&mut *tx)
        .await?;
    let rows = query(
        "SELECT t.rowid AS rid, t.title AS title, t.channel AS channel,
                COALESCE((SELECT group_concat(g.label, ' ') FROM track_tag tt
                          JOIN tag g ON g.tag_id = tt.tag_id
                          WHERE tt.track_id = t.track_id), '') AS tags,
                COALESCE(t.notes, '') AS lyrics
         FROM track t WHERE t.deleted_at IS NULL",
    )
    .fetch_all(&mut *tx)
    .await?;
    for row in &rows {
        let rid: i64 = row.try_get("rid")?;
        let title: String = row.try_get("title")?;
        let channel: String = row.try_get("channel")?;
        let tags: String = row.try_get("tags")?;
        let lyrics: String = row.try_get("lyrics")?;
        for table in ["fts_track", "fts_track_trigram"] {
            let sql = format!(
                "INSERT INTO {}(rowid, title, channel, tags, lyrics) VALUES (?, ?, ?, ?, ?)",
                table
            );
            query(&sql)
                .bind(rid)
                .bind(&title)
                .bind(&channel)
                .bind(&tags)
                .bind(&lyrics)
                .execute(&mut *tx)
                .await?;
        }
    }
    query("UPDATE track SET fts_dirty = 0")
        .execute(&mut *tx)
        .await?;
    tx.commit().await?;
    Ok(rows.len())
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FtsHit {
    pub track_id: String,
    pub title: String,
    pub channel: Option<String>,
    /// BM25 (negativo; menor es mejor) combinado de ambos índices.
    pub score: f64,
    /// `unicode` (acentos), `trigram` (substring) o `both`.
    pub matched_via: String,
}

fn fts_expr(text: &str, min_len: usize) -> Option<String> {
    let tokens: Vec<String> = text
        .split(|c: char| !c.is_alphanumeric())
        .filter(|t| t.chars().count() >= min_len)
        .map(|t| format!("\"{}\"*", t.replace('"', "\"\"")))
        .collect();
    if tokens.is_empty() {
        None
    } else {
        Some(tokens.join(" AND "))
    }
}

/// Busca en ambos tokenizadores y fusiona resultados. Consultas con <3 chars
/// sólo usan `unicode61`; el trigram requiere términos de ≥3 caracteres.
pub async fn fts_search(pool: &SqlitePool, text: &str, limit: i64) -> Result<Vec<FtsHit>> {
    let unicode_expr = match fts_expr(text, 1) {
        Some(e) => e,
        None => return Ok(Vec::new()),
    };
    let mut hits: HashMap<String, (FtsHit, bool, bool)> = HashMap::new();
    let unicode_sql = "SELECT f.rowid AS rid, bm25(fts_track, 8.0, 4.0, 2.0, 1.0) AS score
                       FROM fts_track f WHERE fts_track MATCH ? ORDER BY score LIMIT ?";
    let rows = query(unicode_sql)
        .bind(&unicode_expr)
        .bind(limit)
        .fetch_all(pool)
        .await?;
    for r in rows {
        let rid: i64 = r.try_get("rid")?;
        if let Some((tid, title, channel)) = track_by_rowid(pool, rid).await? {
            let score: f64 = r.try_get("score")?;
            hits.insert(
                tid.clone(),
                (
                    FtsHit {
                        track_id: tid,
                        title,
                        channel,
                        score,
                        matched_via: "unicode".into(),
                    },
                    true,
                    false,
                ),
            );
        }
    }
    if let Some(trigram_expr) = fts_expr(text, 3) {
        let trigram_sql =
            "SELECT f.rowid AS rid, bm25(fts_track_trigram, 8.0, 4.0, 2.0, 1.0) AS score
                           FROM fts_track_trigram f WHERE fts_track_trigram MATCH ?
                           ORDER BY score LIMIT ?";
        let rows = query(trigram_sql)
            .bind(&trigram_expr)
            .bind(limit)
            .fetch_all(pool)
            .await?;
        for r in rows {
            let rid: i64 = r.try_get("rid")?;
            if let Some((tid, title, channel)) = track_by_rowid(pool, rid).await? {
                let score: f64 = r.try_get("score")?;
                match hits.get_mut(&tid) {
                    Some((hit, _, trig)) => {
                        *trig = true;
                        if score < hit.score {
                            hit.score = score;
                        }
                    }
                    None => {
                        hits.insert(
                            tid.clone(),
                            (
                                FtsHit {
                                    track_id: tid,
                                    title,
                                    channel,
                                    score,
                                    matched_via: "trigram".into(),
                                },
                                false,
                                true,
                            ),
                        );
                    }
                }
            }
        }
    }
    let mut out: Vec<FtsHit> = hits
        .into_values()
        .map(|(mut hit, unicode, trigram)| {
            hit.matched_via = match (unicode, trigram) {
                (true, true) => "both".into(),
                (true, false) => "unicode".into(),
                _ => "trigram".into(),
            };
            hit
        })
        .collect();
    out.sort_by(|a, b| {
        a.score
            .partial_cmp(&b.score)
            .unwrap_or(std::cmp::Ordering::Equal)
    });
    out.truncate(limit.max(0) as usize);
    Ok(out)
}

async fn track_by_rowid(
    pool: &SqlitePool,
    rid: i64,
) -> Result<Option<(String, String, Option<String>)>> {
    let row = query("SELECT track_id, title, channel FROM track WHERE rowid = ?")
        .bind(rid)
        .fetch_optional(pool)
        .await?;
    Ok(row.map(|r| {
        (
            r.try_get::<String, _>("track_id").unwrap_or_default(),
            r.try_get::<String, _>("title").unwrap_or_default(),
            r.try_get::<Option<String>, _>("channel").unwrap_or(None),
        )
    }))
}

// ---------------------------------------------------------------------------
// Espejo: escritura/lectura sin activar cutover
// ---------------------------------------------------------------------------

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MirrorState {
    pub source_json_path: String,
    pub source_sha256: String,
    pub mode: String,
    pub migrated_at: i64,
    pub last_verified_at: Option<i64>,
}

/// Actualiza la metadata del espejo. NO permite cambiar `mode` a cutover
/// (`cutover` queda reservado a una decisión humana, D5).
pub async fn write_mirror_state(
    pool: &SqlitePool,
    source_json_path: &Path,
    source_sha256: &str,
) -> Result<()> {
    query(
        "INSERT INTO mirror_state
         (id, source_json_path, source_sha256, mode, migrated_at, note)
         VALUES (1, ?, ?, 'shadow', ?, 'shadow mirror')
         ON CONFLICT(id) DO UPDATE SET
             source_json_path = excluded.source_json_path,
             source_sha256 = excluded.source_sha256,
             mode = 'shadow'",
    )
    .bind(source_json_path.to_string_lossy().as_ref())
    .bind(source_sha256)
    .bind(now() as i64)
    .execute(pool)
    .await?;
    Ok(())
}

/// Lee el flag del espejo. Nunca dispara cambio de fuente de verdad.
pub async fn read_mirror_state(pool: &SqlitePool) -> Result<Option<MirrorState>> {
    let row = query(
        "SELECT source_json_path, source_sha256, mode, migrated_at, last_verified_at
         FROM mirror_state WHERE id = 1",
    )
    .fetch_optional(pool)
    .await?;
    Ok(row.map(|r| MirrorState {
        source_json_path: r.try_get("source_json_path").unwrap_or_default(),
        source_sha256: r.try_get("source_sha256").unwrap_or_default(),
        mode: r.try_get("mode").unwrap_or_else(|_| "shadow".into()),
        migrated_at: r.try_get("migrated_at").unwrap_or_default(),
        last_verified_at: r.try_get("last_verified_at").ok().flatten(),
    }))
}

/// Marca la última verificación del espejo (no cambia el modo).
pub async fn mark_mirror_verified(pool: &SqlitePool) -> Result<()> {
    query("UPDATE mirror_state SET last_verified_at = ? WHERE id = 1")
        .bind(now() as i64)
        .execute(pool)
        .await?;
    Ok(())
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MirrorTrack {
    pub track_id: String,
    pub title: String,
    pub bpm_effective: Option<Value>,
    pub key_effective: Option<Value>,
    pub cues: Vec<MirrorCue>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MirrorCue {
    pub slot: i64,
    pub position_ms: i64,
    pub label: Option<String>,
    pub hot_cue: bool,
}

/// Vista de sólo lectura del espejo (no es fuente de verdad).
pub async fn read_mirror(pool: &SqlitePool) -> Result<Vec<MirrorTrack>> {
    let rows = query("SELECT track_id, title FROM track ORDER BY track_id")
        .fetch_all(pool)
        .await?;
    let mut out = Vec::new();
    for r in rows {
        let track_id: String = r.try_get("track_id")?;
        let title: String = r.try_get("title")?;
        let bpm_effective = effective_value(pool, &track_id, "bpm")
            .await?
            .map(|e| e.value);
        let key_effective = effective_value(pool, &track_id, "musical_key")
            .await?
            .map(|e| e.value);
        let cue_rows = query(
            "SELECT slot, position_ms, label, hot_cue FROM cue_point
             WHERE track_id = ? ORDER BY slot",
        )
        .bind(&track_id)
        .fetch_all(pool)
        .await?;
        let cues = cue_rows
            .iter()
            .map(|c| {
                Ok(MirrorCue {
                    slot: c.try_get("slot")?,
                    position_ms: c.try_get("position_ms")?,
                    label: c.try_get("label")?,
                    hot_cue: c.try_get::<i64, _>("hot_cue")? != 0,
                })
            })
            .collect::<Result<Vec<_>>>()?;
        out.push(MirrorTrack {
            track_id,
            title,
            bpm_effective,
            key_effective,
            cues,
        });
    }
    Ok(out)
}

// ---------------------------------------------------------------------------
// Tests unitarios (DB temporal bajo /tmp/opencode; nunca en el repo)
// ---------------------------------------------------------------------------

#[cfg(test)]
mod tests {
    use super::*;
    use crate::store::{Job, StoredPlaylist, WatchEntry};
    use serde_json::json;
    use std::sync::atomic::{AtomicU64, Ordering};

    static NEXT: AtomicU64 = AtomicU64::new(0);

    struct TempDb {
        dir: PathBuf,
        db_path: PathBuf,
        pool: SqlitePool,
    }

    impl TempDb {
        async fn new(tag: &str) -> Self {
            let n = NEXT.fetch_add(1, Ordering::Relaxed);
            let base = PathBuf::from("/tmp/opencode");
            let base = if base.is_dir() {
                base
            } else {
                std::env::temp_dir()
            };
            let dir = base.join(format!("juicy-db-{}-{}-{}", tag, std::process::id(), n));
            std::fs::create_dir_all(&dir).unwrap();
            let db_path = dir.join("index.sqlite3");
            let pool = open_db(&db_path).await.unwrap();
            Self { dir, db_path, pool }
        }

        fn cleanup(self) {
            let _ = std::fs::remove_dir_all(&self.dir);
        }
    }

    fn cue(slot: u8, secs: f64, label: &str) -> CuePoint {
        CuePoint {
            slot,
            position_secs: secs,
            label: label.into(),
            hot_cue: true,
            color: None,
        }
    }

    fn track(id: &str, title: &str, cues: Vec<CuePoint>) -> StoredTrack {
        StoredTrack {
            id: id.into(),
            title: title.into(),
            url: format!("https://example.com/watch?v={}", id),
            channel: Some("Canal".into()),
            duration_secs: Some(180),
            bpm: Some(126.0),
            musical_key: Some("Am".into()),
            genre: Some("house".into()),
            notes: Some("nota".into()),
            tags: Some(vec!["favorito".into()]),
            cue_points: cues,
            lyrics: Some("la la".into()),
            published_at: Some("2026-01-01".into()),
            auto_tags: vec!["energico".into()],
            metrics: Some(Metrics {
                view_count: Some(10),
                like_count: Some(1),
                chart_title: Some("Top Panamá".into()),
                chart_rank: Some(3),
                trend_score: Some(0.5),
                fetched_at: 100,
                ..Default::default()
            }),
            metrics_history: vec![Metrics {
                fetched_at: 90,
                view_count: Some(9),
                ..Default::default()
            }],
            provenance: Default::default(),
        }
    }

    fn sample_snapshot() -> StoreData {
        let mut playlists = HashMap::new();
        playlists.insert(
            "pl1".to_string(),
            StoredPlaylist {
                id: "pl1".into(),
                url: "https://example.com/pl?list=pl1".into(),
                title: "Set A".into(),
                tracks: vec![
                    track(
                        "t1",
                        "Café Vertigo",
                        vec![cue(1, 12.5, "intro"), cue(3, 95.0, "drop")],
                    ),
                    track("t2", "Otra", vec![cue(2, 30.0, "b")]),
                ],
                updated_at: 1000,
                original_ids: vec!["t1".into(), "t2".into()],
            },
        );
        // t1 repetido en otra playlist: no debe duplicar track ni source_ref.
        playlists.insert(
            "pl2".to_string(),
            StoredPlaylist {
                id: "pl2".into(),
                url: "https://example.com/pl?list=pl2".into(),
                title: "Set B".into(),
                tracks: vec![track("t1", "Café Vertigo", vec![cue(1, 12.5, "intro")])],
                updated_at: 1001,
                original_ids: vec!["t1".into()],
            },
        );
        let mut watch = HashMap::new();
        watch.insert(
            "pl1".to_string(),
            WatchEntry {
                id: "pl1".into(),
                url: "https://example.com/pl?list=pl1".into(),
                title: "Set A".into(),
                known_ids: vec!["t1".into(), "t2".into()],
                last_check: 1001,
                enabled: true,
            },
        );
        let mut tags = HashMap::new();
        tags.insert("t2".to_string(), vec!["dj".to_string()]);
        StoreData {
            playlists,
            tags,
            watch,
            jobs: HashMap::<String, Job>::new(),
            chart_snapshots: Vec::new(),
        }
    }

    #[tokio::test]
    async fn schema_has_wal_foreign_keys_and_expected_version() {
        let db = TempDb::new("schema").await;
        assert_eq!(
            schema_version(&db.pool).await.unwrap(),
            CURRENT_SCHEMA_VERSION
        );
        let journal: String = query_scalar("PRAGMA journal_mode")
            .fetch_one(&db.pool)
            .await
            .unwrap();
        assert_eq!(journal.to_lowercase(), "wal");
        let fk: i64 = query_scalar("PRAGMA foreign_keys")
            .fetch_one(&db.pool)
            .await
            .unwrap();
        assert_eq!(fk, 1);
        db.cleanup();
    }

    #[tokio::test]
    async fn migration_preserves_counts_and_cues() {
        let db = TempDb::new("migrate").await;
        let snapshot = sample_snapshot();
        let json_path = db.dir.join("state.json");
        tokio::fs::write(&json_path, serde_json::to_vec(&snapshot).unwrap())
            .await
            .unwrap();
        let (report, sha) = migrate_snapshot_from_file(&db.pool, &json_path)
            .await
            .unwrap();
        assert!(report.ok, "report: {:?}", report);
        assert_eq!(report.expected.tracks, 2);
        assert_eq!(report.actual.tracks, 2);
        assert_eq!(report.actual.source_refs, 2, "dedupe (kind,native_id)");
        assert_eq!(report.actual.cues, 3);
        assert_eq!(report.actual.metrics, 4);
        assert_eq!(sha.len(), 64);
        let mirror = read_mirror(&db.pool).await.unwrap();
        let t1 = mirror.iter().find(|t| t.track_id == "t1").unwrap();
        assert_eq!(t1.cues.len(), 2);
        assert_eq!(t1.cues[0].position_ms, 12_500);
        assert_eq!(t1.cues[0].label.as_deref(), Some("intro"));
        assert_eq!(t1.cues[1].position_ms, 95_000);
        assert_eq!(t1.bpm_effective, Some(Value::from(126.0)));
        let state = read_mirror_state(&db.pool).await.unwrap().unwrap();
        assert_eq!(state.mode, "shadow");
        assert_eq!(state.source_sha256, sha);
        db.cleanup();
    }

    #[tokio::test]
    async fn provenance_precedence_user_wins_and_low_confidence_analysis_demoted() {
        let db = TempDb::new("precedence").await;
        insert_dummy_track(&db.pool, "t1").await;
        // Llega primero YouTube, luego análisis de alta confianza, gana usuario.
        record_assertion(
            &db.pool,
            &AssertionInput::new("t1", "bpm", json!(120.0), Origin::Youtube, 100, 0.6),
        )
        .await
        .unwrap();
        record_assertion(
            &db.pool,
            &AssertionInput::new("t1", "bpm", json!(128.0), Origin::Analysis, 200, 0.9),
        )
        .await
        .unwrap();
        let outcome = record_assertion(
            &db.pool,
            &AssertionInput::new("t1", "bpm", json!(126.0), Origin::User, 50, 1.0),
        )
        .await
        .unwrap();
        assert_eq!(outcome.effective.value, json!(126.0));
        assert_eq!(outcome.effective.origin, Origin::User);
        assert!(outcome.effective.contested);

        // ID3 gana al análisis con confidence < 0.8 aunque sea más reciente.
        record_assertion(
            &db.pool,
            &AssertionInput::new("t1", "musical_key", json!("Am"), Origin::Analysis, 900, 0.5),
        )
        .await
        .unwrap();
        let id3 = record_assertion(
            &db.pool,
            &AssertionInput::new("t1", "musical_key", json!("8A"), Origin::Id3, 100, 0.7),
        )
        .await
        .unwrap();
        assert_eq!(id3.effective.origin, Origin::Id3);
        assert_eq!(id3.effective.value, json!("8A"));
        assert!(
            effective_priority(Origin::Analysis, 0.5) > effective_priority(Origin::Heuristic, 0.0)
        );
        db.cleanup();
    }

    #[tokio::test]
    async fn conflict_preserves_all_losing_assertions_and_values() {
        let db = TempDb::new("conflict").await;
        insert_dummy_track(&db.pool, "t1").await;
        let first = record_assertion(
            &db.pool,
            &AssertionInput::new(
                "t1",
                "title",
                json!("Valor fuente"),
                Origin::Youtube,
                100,
                0.6,
            ),
        )
        .await
        .unwrap();
        let second = record_assertion(
            &db.pool,
            &AssertionInput::new("t1", "title", json!("Valor usuario"), Origin::User, 50, 1.0),
        )
        .await
        .unwrap();
        let conflict = second.conflict.expect("debe emitirse conflict_event");
        assert_eq!(
            conflict.winner_assertion_id,
            Some(second.effective.assertion_id.clone())
        );
        assert_eq!(
            conflict.loser_assertion_ids,
            vec![first.effective.assertion_id.clone()]
        );
        assert_eq!(conflict.loser_values[0].value, json!("Valor fuente"));
        assert_eq!(conflict.loser_values[0].origin, Origin::Youtube);
        // Ninguna aserción se descarta.
        let stored: Vec<String> = query_scalar(
            "SELECT value FROM field_assertion WHERE track_id='t1' AND field='title' ORDER BY priority",
        ).fetch_all(&db.pool).await.unwrap();
        assert_eq!(stored.len(), 2);
        assert!(stored.iter().any(|v| v.contains("Valor fuente")));
        let events = conflicts_for(&db.pool, "t1").await.unwrap();
        assert_eq!(events.len(), 1);
        assert_eq!(events[0].loser_values[0].value, json!("Valor fuente"));
        db.cleanup();
    }

    #[tokio::test]
    async fn fts_matches_accents_and_substrings() {
        let db = TempDb::new("fts").await;
        insert_fts_track(&db.pool, "a", "Café Vertigo", Some("Canal"), "house").await;
        insert_fts_track(&db.pool, "b", "Bécause", Some("Otro"), "pop").await;
        let indexed = fts_reindex(&db.pool).await.unwrap();
        assert_eq!(indexed, 2);
        // unicode61 remove_diacritics=2: "cafe" encuentra "Café".
        let by_accent = fts_search(&db.pool, "cafe", 10).await.unwrap();
        assert!(
            by_accent.iter().any(|h| h.track_id == "a"),
            "{:?}",
            by_accent
        );
        // trigram: substring "vert" dentro de "Vertigo".
        let by_substring = fts_search(&db.pool, "vert", 10).await.unwrap();
        assert!(
            by_substring.iter().any(|h| h.track_id == "a"),
            "{:?}",
            by_substring
        );
        assert_eq!(
            by_substring
                .iter()
                .find(|h| h.track_id == "a")
                .unwrap()
                .matched_via,
            "both"
        );
        // "bec" también debe encontrar "Bécause" por acento + trigram.
        let other = fts_search(&db.pool, "bec", 10).await.unwrap();
        assert!(other.iter().any(|h| h.track_id == "b"));
        db.cleanup();
    }

    #[tokio::test]
    async fn migration_down_up_is_lossless_for_canonical_data() {
        let db = TempDb::new("rollback").await;
        let snapshot = sample_snapshot();
        let report = migrate_snapshot(
            &db.pool,
            &snapshot,
            Path::new("/tmp/opencode/state.json"),
            &"0".repeat(64),
        )
        .await
        .unwrap();
        assert!(report.ok);

        // DOWN de la migración 2 elimina sólo índices derivados.
        let reverted = migrate_down(&db.pool, 1).await.unwrap();
        assert_eq!(reverted, vec![2]);
        assert_eq!(schema_version(&db.pool).await.unwrap(), 1);
        let tracks: i64 = query_scalar("SELECT COUNT(*) FROM track")
            .fetch_one(&db.pool)
            .await
            .unwrap();
        let cues: i64 = query_scalar("SELECT COUNT(*) FROM cue_point")
            .fetch_one(&db.pool)
            .await
            .unwrap();
        assert_eq!(tracks, 2);
        assert_eq!(cues, 3, "rollback no pierde cues");
        let fts_exists: Option<i64> =
            query_scalar("SELECT 1 FROM sqlite_master WHERE type='table' AND name='fts_track'")
                .fetch_optional(&db.pool)
                .await
                .unwrap();
        assert!(fts_exists.is_none());

        // UP restaura el índice sin tocar los datos canónicos.
        let applied = migrate_up(&db.pool).await.unwrap();
        assert_eq!(applied, vec![2]);
        assert_eq!(
            schema_version(&db.pool).await.unwrap(),
            CURRENT_SCHEMA_VERSION
        );
        assert_eq!(fts_reindex(&db.pool).await.unwrap(), 2);
        let hits = fts_search(&db.pool, "vert", 10).await.unwrap();
        assert!(hits.iter().any(|h| h.track_id == "t1"));
        assert_eq!(
            verify_counts(&db.pool, &report.expected)
                .await
                .unwrap()
                .actual,
            report.actual
        );
        db.cleanup();
    }

    #[tokio::test]
    async fn quality_rules_bpm_key_duration_sha_and_dedupe() {
        // BPM canonizado conservando raw y multiplicador.
        let fast = canonicalize_bpm(256.0).unwrap();
        assert_eq!(fast.bpm, 128.0);
        assert_eq!(fast.bpm_raw, 256.0);
        assert_eq!(fast.bpm_multiplier, 0.5);
        let slow = canonicalize_bpm(60.0).unwrap();
        assert_eq!(slow.bpm, 120.0);
        assert_eq!(slow.bpm_multiplier, 2.0);
        assert!(canonicalize_bpm(500.0).is_none());
        assert_eq!(duration_to_ms(Some(180)), Some(180_000));
        assert_eq!(duration_to_ms(None), None);
        // Key indeterminada => None (NULL).
        assert_eq!(parse_key(""), None);
        assert_eq!(parse_key("unknown-noise").map(|k| k.camelot), None);
        assert_eq!(parse_key("Am").unwrap().camelot, "1A");
        assert_eq!(parse_key("C major").unwrap().camelot, "1B");
        assert_eq!(parse_key("8m").unwrap().open_key, "8m");

        let db = TempDb::new("quality").await;
        insert_dummy_track(&db.pool, "t1").await;
        // SHA-256 obligatorio si present=1.
        let bad = query(
            "INSERT INTO downloaded_file(file_id, track_id, kind, path_rel, sha256, present)
             VALUES ('f1','t1','max','max/a.mp3', NULL, 1)",
        )
        .execute(&db.pool)
        .await;
        assert!(bad.is_err(), "present=1 sin sha256 debe fallar");
        for kind in ["max", "optimized"] {
            query(
                "INSERT INTO downloaded_file(file_id, track_id, kind, path_rel, sha256, present)
                 VALUES (?, 't1', ?, ?, ?, 1)",
            )
            .bind(format!("f-{}", kind))
            .bind(kind)
            .bind(format!("{}/a.mp3", kind))
            .bind("a".repeat(64))
            .execute(&db.pool)
            .await
            .unwrap();
        }
        // max y optimized NO son duplicados lógicos: conviven.
        let files: i64 = query_scalar("SELECT COUNT(*) FROM downloaded_file WHERE track_id='t1'")
            .fetch_one(&db.pool)
            .await
            .unwrap();
        assert_eq!(files, 2);
        db.cleanup();
    }

    #[tokio::test]
    async fn raw_json_is_sanitized_before_persistence() {
        let db = TempDb::new("secrets").await;
        insert_dummy_track(&db.pool, "t1").await;
        let dirty = json!({
            "title": "Canción",
            "api_key": "super-secreto",
            "nested": { "token": "abc", "channel": "Canal" },
            "note": "authorization: Bearer xyz"
        });
        let clean = sanitize_raw_json(&dirty);
        assert_eq!(clean["api_key"], "[REDACTED]");
        assert_eq!(clean["nested"]["token"], "[REDACTED]");
        assert_eq!(clean["nested"]["channel"], "Canal");
        assert_eq!(clean["note"], "[REDACTED]");
        query(
            "INSERT INTO source_ref(source_id, track_id, kind, native_id, observed_at, priority)
               VALUES ('youtube:t1', 't1', 'youtube', 't1', 1, 5)",
        )
        .execute(&db.pool)
        .await
        .unwrap();
        query("UPDATE source_ref SET raw_json=? WHERE track_id='t1'")
            .bind(serde_json::to_string(&clean).unwrap())
            .execute(&db.pool)
            .await
            .unwrap();
        let stored: String = query_scalar("SELECT raw_json FROM source_ref WHERE track_id='t1'")
            .fetch_one(&db.pool)
            .await
            .unwrap();
        assert!(!stored.contains("super-secreto"));
        assert!(!stored.contains("Bearer"));
        db.cleanup();
    }

    #[tokio::test]
    async fn normalized_title_folds_accents() {
        assert_eq!(normalize_title("  Café  VERTIGO "), "cafe vertigo");
        assert_eq!(normalize_title("Bécause"), "because");
    }

    async fn insert_dummy_track(pool: &SqlitePool, track_id: &str) {
        query(
            "INSERT OR IGNORE INTO track(track_id, title, title_norm, created_at, updated_at)
             VALUES (?, ?, ?, 1, 1)",
        )
        .bind(track_id)
        .bind("Demo")
        .bind("demo")
        .execute(pool)
        .await
        .unwrap();
    }

    async fn insert_fts_track(
        pool: &SqlitePool,
        track_id: &str,
        title: &str,
        channel: Option<&str>,
        tag: &str,
    ) {
        insert_dummy_track(pool, track_id).await;
        query("UPDATE track SET title=?, title_norm=?, channel=? WHERE track_id=?")
            .bind(title)
            .bind(normalize_title(title))
            .bind(channel)
            .bind(track_id)
            .execute(pool)
            .await
            .unwrap();
        insert_tag_for_test(pool, track_id, tag).await;
    }

    async fn insert_tag_for_test(pool: &SqlitePool, track_id: &str, label: &str) {
        let tag_id = format!("user:{}", label);
        query("INSERT OR IGNORE INTO tag(tag_id, namespace, label) VALUES (?, 'user', ?)")
            .bind(&tag_id)
            .bind(label)
            .execute(pool)
            .await
            .unwrap();
        query("INSERT OR IGNORE INTO track_tag(track_id, tag_id) VALUES (?, ?)")
            .bind(track_id)
            .bind(&tag_id)
            .execute(pool)
            .await
            .unwrap();
    }

    // --- Requisito añadido: vinculación/importación de MP3 (2026-11-29) ---

    #[tokio::test]
    async fn mp3_link_is_permanent_across_reopen_and_reimport() {
        let db = TempDb::new("link").await;
        insert_dummy_track(&db.pool, "t1").await;
        insert_dummy_track(&db.pool, "t2").await;
        let sha = "a".repeat(64);
        let native = mp3_native_id_from_hash(&sha);
        let link = link_mp3_to_track(
            &db.pool,
            "t1",
            &native,
            "Set A/01 tema.mp3",
            &sha,
            Some(1234),
            100,
        )
        .await
        .unwrap();
        assert!(link.created);
        assert_eq!(
            find_track_by_mp3_native_id(&db.pool, &native)
                .await
                .unwrap()
                .as_deref(),
            Some("t1")
        );
        let sources = sources_for_track(&db.pool, "t1").await.unwrap();
        assert!(sources.iter().any(|s| s.kind == "mp3_file"));

        // Simula cierre y reapertura de la app.
        let reopened = open_db(&db.db_path).await.unwrap();
        assert_eq!(
            find_track_by_mp3_native_id(&reopened, &native)
                .await
                .unwrap()
                .as_deref(),
            Some("t1")
        );
        // Reimportar el mismo archivo no duplica ni mueve el vínculo.
        let again = link_mp3_to_track(
            &reopened,
            "t1",
            &native,
            "Set A/01 tema.mp3",
            &sha,
            Some(1234),
            200,
        )
        .await
        .unwrap();
        assert!(!again.created, "la reimportación debe ser idempotente");
        let n_sources: i64 =
            query_scalar("SELECT COUNT(*) FROM source_ref WHERE track_id='t1' AND kind='mp3_file'")
                .fetch_one(&reopened)
                .await
                .unwrap();
        assert_eq!(n_sources, 1);
        let n_files: i64 = query_scalar("SELECT COUNT(*) FROM downloaded_file WHERE track_id='t1'")
            .fetch_one(&reopened)
            .await
            .unwrap();
        assert_eq!(n_files, 1);
        // El vínculo permanente impide adscribir el MP3 a otra pista.
        assert!(link_mp3_to_track(
            &reopened,
            "t2",
            &native,
            "Set A/01 tema.mp3",
            &sha,
            None,
            300
        )
        .await
        .is_err());

        // Varias fuentes en la MISMA pista sin duplicar la pista.
        query(
            "INSERT INTO source_ref(source_id, track_id, kind, native_id, observed_at, priority)
             VALUES ('youtube:t1','t1','youtube','t1',50,5)",
        )
        .execute(&reopened)
        .await
        .unwrap();
        let other = link_mp3_to_track(
            &reopened,
            "t1",
            "path:Set A/otro.mp3",
            "Set A/otro.mp3",
            &"b".repeat(64),
            None,
            300,
        )
        .await
        .unwrap();
        assert!(other.created);
        let kinds: Vec<String> = query_scalar("SELECT kind FROM source_ref WHERE track_id='t1'")
            .fetch_all(&reopened)
            .await
            .unwrap();
        assert!(kinds.contains(&"youtube".to_string()));
        assert_eq!(kinds.iter().filter(|k| k.as_str() == "mp3_file").count(), 2);
        let tracks: i64 = query_scalar("SELECT COUNT(*) FROM track")
            .fetch_one(&reopened)
            .await
            .unwrap();
        assert_eq!(tracks, 2, "no se crearon pistas duplicadas");
        drop(reopened);
        db.cleanup();
    }

    #[tokio::test]
    async fn id3_import_never_overwrites_user_bpm_key_or_cues() {
        let db = TempDb::new("id3").await;
        insert_dummy_track(&db.pool, "t1").await;
        record_assertion(
            &db.pool,
            &AssertionInput::new("t1", "bpm", json!(126.0), Origin::User, 50, 1.0),
        )
        .await
        .unwrap();
        record_assertion(
            &db.pool,
            &AssertionInput::new("t1", "musical_key", json!("Am"), Origin::User, 50, 1.0),
        )
        .await
        .unwrap();
        query(
            "INSERT INTO cue_point(track_id, slot, position_ms, label, hot_cue, origin)
             VALUES ('t1', 1, 1000, 'DROP', 1, 'user')",
        )
        .execute(&db.pool)
        .await
        .unwrap();

        let id3 = Id3Metadata {
            title: Some("Título ID3".into()),
            genre: Some("pop".into()),
            bpm: Some(256.0),
            key: Some("8A".into()),
            ..Default::default()
        };
        let report = import_id3_metadata(&db.pool, "t1", &id3, None, 200)
            .await
            .unwrap();
        assert!(report.protected_fields.contains(&"bpm".to_string()));
        assert!(report.protected_fields.contains(&"musical_key".to_string()));
        assert_eq!(
            effective_value(&db.pool, "t1", "bpm")
                .await
                .unwrap()
                .unwrap()
                .value,
            json!(126.0)
        );
        let key = effective_value(&db.pool, "t1", "musical_key")
            .await
            .unwrap()
            .unwrap();
        assert_eq!(key.value, json!("Am"));
        assert_eq!(key.origin, Origin::User);
        // ID3 sí gana donde no hay edición del usuario.
        assert_eq!(
            effective_value(&db.pool, "t1", "title")
                .await
                .unwrap()
                .unwrap()
                .value,
            json!("Título ID3")
        );
        // Cues intactos: jamás se escriben desde ID3.
        let cues: Vec<String> = query_scalar("SELECT label FROM cue_point WHERE track_id='t1'")
            .fetch_all(&db.pool)
            .await
            .unwrap();
        assert_eq!(cues, vec!["DROP".to_string()]);
        // bpm_raw y multiplicador conservados en analysis_result.
        let raw: Option<f64> = query_scalar(
            "SELECT bpm_raw FROM analysis_result WHERE track_id='t1' AND analyzer='id3'",
        )
        .fetch_optional(&db.pool)
        .await
        .unwrap();
        assert_eq!(raw, Some(256.0));
        let mult: Option<f64> = query_scalar(
            "SELECT bpm_multiplier FROM analysis_result WHERE track_id='t1' AND analyzer='id3'",
        )
        .fetch_optional(&db.pool)
        .await
        .unwrap();
        assert_eq!(mult, Some(0.5));
        db.cleanup();
    }

    #[tokio::test]
    async fn mp3_native_id_lookup_and_relative_path_validation() {
        let sha = "F".repeat(64);
        assert_eq!(
            mp3_native_id_from_hash(&sha),
            format!("sha256:{}", sha.to_ascii_lowercase())
        );
        assert_eq!(
            validate_library_relative_path("Set A/01 - tema.mp3").unwrap(),
            "Set A/01 - tema.mp3"
        );
        assert_eq!(
            validate_library_relative_path("./Set A//tema.mp3").unwrap(),
            "Set A/tema.mp3"
        );
        assert!(validate_library_relative_path("/etc/passwd").is_err());
        assert!(validate_library_relative_path("../fuera.mp3").is_err());
        assert!(validate_library_relative_path("C:\\x.mp3").is_err());
        assert!(validate_library_relative_path("").is_err());
    }

    #[tokio::test]
    async fn cover_is_local_and_absent_means_placeholder() {
        let db = TempDb::new("cover").await;
        insert_dummy_track(&db.pool, "t1").await;
        assert!(cover_for_track(&db.pool, "t1").await.unwrap().is_none());
        let cover = LocalCover {
            path_rel: "Set A/artwork.jpg".into(),
            sha256: "c".repeat(64),
            source: CoverSource::Mp3Embedded,
            mime: Some("image/jpeg".into()),
            width: Some(500),
            height: Some(500),
            observed_at: 100,
        };
        upsert_local_cover(&db.pool, "t1", &cover).await.unwrap();
        let stored = cover_for_track(&db.pool, "t1").await.unwrap().unwrap();
        assert_eq!(stored.path_rel, "Set A/artwork.jpg");
        assert_eq!(stored.source, CoverSource::Mp3Embedded);
        assert_eq!(stored.sha256.len(), 64);
        // Reimportar ID3 sin carátula no borra la portada local.
        import_id3_metadata(&db.pool, "t1", &Id3Metadata::default(), None, 200)
            .await
            .unwrap();
        assert!(cover_for_track(&db.pool, "t1").await.unwrap().is_some());
        db.cleanup();
    }

    #[tokio::test]
    async fn export_metadata_uses_effective_user_values() {
        let db = TempDb::new("export").await;
        insert_dummy_track(&db.pool, "t1").await;
        for (field, value, origin, conf) in [
            ("title", "Título ID3", Origin::Id3, 0.5),
            ("genre", "pop", Origin::Id3, 0.5),
            ("bpm", "128", Origin::Id3, 0.5),
            ("musical_key", "8A", Origin::Id3, 0.5),
            ("title", "Título usuario", Origin::User, 1.0),
            ("bpm", "126", Origin::User, 1.0),
        ] {
            record_assertion(
                &db.pool,
                &AssertionInput::new(
                    "t1",
                    field,
                    serde_json::to_value(value).unwrap(),
                    origin,
                    50,
                    conf,
                ),
            )
            .await
            .unwrap();
        }
        let meta = export_metadata_for(&db.pool, "t1").await.unwrap();
        assert_eq!(meta.title.as_deref(), Some("Título usuario"));
        assert_eq!(meta.bpm, Some(126.0));
        assert_eq!(
            meta.key.as_deref(),
            Some("8A"),
            "ID3 gana sin edición de usuario"
        );
        assert_eq!(meta.genre.as_deref(), Some("pop"));
        db.cleanup();
    }
}
