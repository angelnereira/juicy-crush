//! Recomendaciones locales, deterministas y explicables (ADR-006).
//!
//! No hay modelo remoto, LLM ni inferencias prohibidas (§4): no se infiere
//! género por el título, «calidad = visualizaciones» ni métricas fabricadas.
//! Cada recomendación lleva `reason_codes`, `explanation` y `evidence_refs`
//! que apuntan a ids reales de snapshot, análisis o eventos de reproducción.

use serde::{Deserialize, Serialize};
#[cfg(test)]
use serde_json::json;
use serde_json::Value;
use std::collections::HashMap;

use crate::http::analysis::AnalysisResult;
use crate::store::{Metrics, StoreData, StoredTrack};

pub const MODEL_VERSION: &str = "deterministic-signals-v1";

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct Recommendation {
    pub track_id: String,
    pub score: f64,
    pub reason_codes: Vec<String>,
    pub explanation: String,
    pub evidence_refs: Vec<String>,
    pub model_version: String,
}

/// Índice de análisis por track_id. El último sidecar encontrado gana.
pub fn analysis_index(analyses: &[AnalysisResult]) -> HashMap<String, &AnalysisResult> {
    let mut index = HashMap::new();
    for analysis in analyses {
        if analysis.track_id.is_empty() {
            continue;
        }
        index.insert(analysis.track_id.clone(), analysis);
    }
    index
}

fn camelot(key: &str, scale: Option<&str>) -> Option<(u8, char)> {
    let key = key.trim();
    if key.len() == 2 {
        let number = key[0..1].parse::<u8>().ok()?;
        let letter = key[1..2].to_ascii_uppercase().chars().next()?;
        if (1..=12).contains(&number) && (letter == 'A' || letter == 'B') {
            return Some((number, letter));
        }
    }
    let pc = match key.to_ascii_lowercase().as_str() {
        "c" => 0,
        "c#" | "db" => 1,
        "d" => 2,
        "d#" | "eb" => 3,
        "e" => 4,
        "f" => 5,
        "f#" | "gb" => 6,
        "g" => 7,
        "g#" | "ab" => 8,
        "a" => 9,
        "a#" | "bb" => 10,
        "b" => 11,
        _ => return None,
    };
    let minor =
        scale.is_some_and(|s| s.eq_ignore_ascii_case("minor") || s.eq_ignore_ascii_case("min"));
    // Mapeo canónico por clase de tónica: C=8B / A=8A (nunca por fórmula
    // inventada, para no desplazar el círculo de quintas).
    const MAJOR_BY_PC: [u8; 12] = [8, 3, 10, 5, 12, 7, 2, 9, 4, 11, 6, 1];
    const MINOR_BY_PC: [u8; 12] = [5, 12, 7, 2, 9, 4, 11, 6, 1, 8, 3, 10];
    if minor {
        Some((MINOR_BY_PC[pc], 'A'))
    } else {
        Some((MAJOR_BY_PC[pc], 'B'))
    }
}

fn camelot_compatibility(a: (u8, char), b: (u8, char)) -> f64 {
    if a == b {
        return 1.0;
    }
    let delta = (a.0 as i16 - b.0 as i16).unsigned_abs();
    if a.1 == b.1 {
        if delta == 1 || delta == 11 {
            0.75
        } else {
            0.0
        }
    } else if a.0 == b.0 {
        0.6 // relativo mayor/menor
    } else {
        0.0
    }
}

fn effective_bpm(track: &StoredTrack, analysis: Option<&AnalysisResult>) -> Option<f64> {
    // La edición del DJ gana siempre (§3 de decisiones).
    track
        .bpm
        .filter(|b| b.is_finite() && *b > 0.0)
        .or_else(|| analysis.and_then(|a| a.bpm).filter(|b| *b > 0.0))
}

fn effective_camelot(track: &StoredTrack, analysis: Option<&AnalysisResult>) -> Option<(u8, char)> {
    if let Some(key) = track.musical_key.as_deref() {
        if let Some(value) = camelot(key, None) {
            return Some(value);
        }
    }
    let analysis = analysis?;
    camelot(analysis.musical_key.as_deref()?, analysis.scale.as_deref())
}

fn metrics_refs(id: &str, metrics: &Metrics) -> String {
    format!("metrics:{id}@{}", metrics.fetched_at)
}

/// Extrae eventos de reproducción del snapshot (campo opcional que la capa DB
/// puede añadir) o de una fuente explícita inyectada por el integrador.
fn play_events(data: &StoreData, extra: &[Value]) -> Vec<(String, u64, Option<String>)> {
    let mut values: Vec<Value> = extra.to_vec();
    if let Ok(root) = serde_json::to_value(data) {
        if let Some(events) = root.get("play_events") {
            match events {
                Value::Array(items) => values.extend(items.iter().cloned()),
                Value::Object(map) => values.extend(map.values().cloned()),
                _ => {}
            }
        }
    }
    let now = crate::store::now();
    let window = 30 * 24 * 3600u64;
    values
        .into_iter()
        .filter_map(|event| {
            let track_id = event.get("track_id").and_then(Value::as_str)?;
            let played_at = event
                .get("played_at")
                .or_else(|| event.get("observed_at"))
                .and_then(Value::as_u64)?;
            if now.saturating_sub(played_at) > window {
                return None;
            }
            let id = event
                .get("id")
                .and_then(Value::as_str)
                .map(str::to_string)
                .unwrap_or_else(|| format!("{track_id}@{played_at}"));
            Some((track_id.to_string(), played_at, Some(id)))
        })
        .collect()
}

fn view_velocity(metrics: &Metrics, history: &[Metrics]) -> Option<f64> {
    let current = metrics.view_count?;
    let oldest = history
        .iter()
        .filter(|m| m.fetched_at < metrics.fetched_at && m.view_count.is_some())
        .min_by_key(|m| m.fetched_at)?;
    let before = oldest.view_count?;
    let seconds = metrics.fetched_at.saturating_sub(oldest.fetched_at);
    if seconds == 0 || current < before {
        return None;
    }
    Some((current - before) as f64 / seconds as f64)
}

fn like_velocity(metrics: &Metrics, history: &[Metrics]) -> Option<f64> {
    let current = metrics.like_count?;
    let oldest = history
        .iter()
        .filter(|m| m.fetched_at < metrics.fetched_at && m.like_count.is_some())
        .min_by_key(|m| m.fetched_at)?;
    let before = oldest.like_count?;
    let seconds = metrics.fetched_at.saturating_sub(oldest.fetched_at);
    if seconds == 0 || current < before {
        return None;
    }
    Some((current - before) as f64 / seconds as f64)
}

fn chart_delta(metrics: &Metrics, history: &[Metrics]) -> Option<i64> {
    let rank = metrics.chart_rank? as i64;
    let previous = history
        .iter()
        .filter(|m| m.fetched_at < metrics.fetched_at)
        .max_by_key(|m| m.fetched_at)
        .and_then(|m| m.chart_rank)
        .map(|r| r as i64)?;
    Some(previous - rank) // positivo = subió en la lista configurada
}

/// Genera recomendaciones para `track_id` a partir del estado local y de los
/// sidecars de análisis. El orden es estable: score descendente, depois id.
pub fn recommend(
    data: &StoreData,
    analyses: &[AnalysisResult],
    track_id: &str,
    limit: usize,
    extra_play_events: &[Value],
) -> Vec<Recommendation> {
    let analysis = analysis_index(analyses);
    let mut tracks: HashMap<&str, (&StoredTrack, u64)> = HashMap::new();
    for playlist in data.playlists.values() {
        for track in &playlist.tracks {
            tracks
                .entry(track.id.as_str())
                .or_insert((track, playlist.updated_at));
        }
    }
    let Some((target, _)) = tracks.get(track_id) else {
        return Vec::new();
    };

    let target_analysis = analysis.get(track_id).copied();
    let target_bpm = effective_bpm(target, target_analysis);
    let target_key = effective_camelot(target, target_analysis);
    let target_energy = target_analysis.and_then(|a| a.energy);

    let events = play_events(data, extra_play_events);
    // Referencias reales a eventos, agrupadas por pista (determinista).
    let mut plays: HashMap<String, Vec<String>> = HashMap::new();
    for (id, _, event_ref) in &events {
        if let Some(reference) = event_ref {
            plays.entry(id.clone()).or_default().push(reference.clone());
        }
    }

    let mut out: Vec<Recommendation> = Vec::new();
    for (candidate_id, (candidate, updated_at)) in &tracks {
        if *candidate_id == track_id {
            continue;
        }
        let candidate_analysis = analysis.get(*candidate_id).copied();
        let mut reasons: Vec<(f64, f64, String, String)> = Vec::new(); // (peso, señal, código, detalle)
        let mut refs: Vec<String> = Vec::new();
        refs.push(format!("snapshot:{candidate_id}@{updated_at}"));
        if let Some(a) = candidate_analysis {
            refs.push(format!("analysis:{candidate_id}@{}", a.analyzer_version));
        }

        // Posición en lista configurada y su variación: nunca "YouTube Charts".
        if let Some(metrics) = &candidate.metrics {
            refs.push(metrics_refs(candidate_id, metrics));
            if let Some(rank) = metrics.chart_rank {
                if rank <= 10 {
                    reasons.push((
                        0.10,
                        1.0,
                        "CHART_POSITION_IN_CONFIGURED_LIST".into(),
                        format!("posición {rank} en la lista configurada"),
                    ));
                }
            }
            if let Some(delta) = chart_delta(metrics, &candidate.metrics_history) {
                if delta > 0 {
                    for previous in &candidate.metrics_history {
                        if previous.fetched_at < metrics.fetched_at {
                            refs.push(metrics_refs(candidate_id, previous));
                        }
                    }
                    reasons.push((
                        0.10,
                        (delta as f64 / 10.0).clamp(0.0, 1.0),
                        "CHART_POSITION_IMPROVED".into(),
                        format!("subió {delta} puestos en la lista configurada"),
                    ));
                }
            }
            if let Some(trend) = metrics.trend_score {
                if trend > 0.0 {
                    reasons.push((
                        0.10,
                        trend.clamp(0.0, 1.0),
                        "TREND_SCORE_POSITIVE".into(),
                        format!("tendencia {trend:.2} (snapshot con fecha)"),
                    ));
                }
            }
            if let Some(velocity) = view_velocity(metrics, &candidate.metrics_history) {
                if velocity > 0.0 {
                    reasons.push((
                        0.08,
                        (velocity / 5.0).clamp(0.0, 1.0),
                        "VIEW_VELOCITY_LOCAL_SNAPSHOT".into(),
                        format!("{velocity:.2} visualizaciones/s entre snapshots (tendencia, no calidad)"),
                    ));
                }
            }
            if let Some(velocity) = like_velocity(metrics, &candidate.metrics_history) {
                if velocity > 0.0 {
                    reasons.push((
                        0.06,
                        (velocity / 1.0).clamp(0.0, 1.0),
                        "LIKE_VELOCITY_LOCAL_SNAPSHOT".into(),
                        format!("{velocity:.2} me gusta/s entre snapshots (tendencia, no calidad)"),
                    ));
                }
            }
        }

        if let Some(count) = plays.get(*candidate_id).map(Vec::len) {
            if count > 0 {
                if let Some(event_refs) = plays.get(*candidate_id) {
                    refs.extend(event_refs.iter().map(|r| format!("play_event:{r}")));
                }
                reasons.push((
                    0.14,
                    (count as f64 / 10.0).clamp(0.0, 1.0),
                    "LOCAL_PLAY_HISTORY".into(),
                    format!("{count} escuchas locales en los últimos 30 días"),
                ));
            }
        }

        let candidate_bpm = effective_bpm(candidate, candidate_analysis);
        if let (Some(a), Some(b)) = (target_bpm, candidate_bpm) {
            let distance = (a - b).abs() / a;
            if distance <= 0.03 {
                reasons.push((
                    0.22,
                    1.0 - distance / 0.03,
                    "BPM_WITHIN_3_PERCENT".into(),
                    format!("BPM {b:.1} frente a {a:.1} del track actual (≤3%)"),
                ));
            }
        }

        if let (Some(a), Some(b)) = (target_key, effective_camelot(candidate, candidate_analysis)) {
            let compatibility = camelot_compatibility(a, b);
            if compatibility > 0.0 {
                reasons.push((
                    0.18,
                    compatibility,
                    "KEY_CAMELOT_COMPATIBLE".into(),
                    format!(
                        "Camelot {}{} frente a {}{} del track actual",
                        b.0, b.1, a.0, a.1
                    ),
                ));
            }
        }

        if let (Some(a), Some(b)) = (target_energy, candidate_analysis.and_then(|x| x.energy)) {
            let distance = (a - b).abs();
            if distance <= 0.15 {
                reasons.push((
                    0.12,
                    1.0 - distance / 0.15,
                    "ENERGY_SIMILAR".into(),
                    format!("energía {b:.2} frente a {a:.2} del track actual"),
                ));
            }
        }

        if reasons.is_empty() {
            continue;
        }
        let total_weight: f64 = reasons.iter().map(|r| r.0).sum();
        let score = reasons.iter().map(|r| r.0 * r.1).sum::<f64>() / total_weight;
        let mut reason_codes: Vec<String> = reasons.iter().map(|r| r.2.clone()).collect();
        reason_codes.sort();
        reason_codes.dedup();
        let explanation = reasons
            .iter()
            .map(|r| format!("{}: {}", r.2, r.3))
            .collect::<Vec<_>>()
            .join("; ");
        refs.sort();
        refs.dedup();
        out.push(Recommendation {
            track_id: (*candidate_id).to_string(),
            score: (score * 1000.0).round() / 1000.0,
            reason_codes,
            explanation,
            evidence_refs: refs,
            model_version: MODEL_VERSION.to_string(),
        });
    }
    out.sort_by(|a, b| {
        b.score
            .partial_cmp(&a.score)
            .unwrap_or(std::cmp::Ordering::Equal)
            .then_with(|| a.track_id.cmp(&b.track_id))
    });
    out.truncate(limit);
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::store::{Metrics, StoredPlaylist};

    fn track(id: &str, bpm: Option<f64>, metrics: Option<Metrics>) -> StoredTrack {
        StoredTrack {
            id: id.into(),
            title: id.into(),
            bpm,
            musical_key: Some("8A".into()),
            metrics,
            ..Default::default()
        }
    }

    #[test]
    fn camelot_mapping_and_compatibility() {
        assert_eq!(camelot("8A", None), Some((8, 'A')));
        assert_eq!(camelot("A", Some("minor")), Some((8, 'A')));
        assert_eq!(camelot("C", Some("major")), Some((8, 'B')));
        assert_eq!(camelot("no-es-una-nota", None), None);
        assert_eq!(camelot_compatibility((8, 'A'), (8, 'A')), 1.0);
        assert_eq!(camelot_compatibility((8, 'A'), (9, 'A')), 0.75);
        assert_eq!(camelot_compatibility((8, 'A'), (3, 'B')), 0.0);
    }

    #[test]
    fn recommendations_are_deterministic_and_evidence_backed() {
        let mut data = StoreData::default();
        let target = track("target", Some(120.0), None);
        let mut metrics = Metrics {
            chart_rank: Some(3),
            trend_score: Some(0.5),
            fetched_at: 2_000,
            ..Default::default()
        };
        metrics.view_count = Some(200);
        let mut previous = Metrics {
            chart_rank: Some(6),
            fetched_at: 1_000,
            ..Default::default()
        };
        previous.view_count = Some(100);
        let mut candidate = track("candidate", Some(121.0), Some(metrics));
        candidate.metrics_history = vec![previous];
        data.playlists.insert(
            "p".into(),
            StoredPlaylist {
                id: "p".into(),
                url: "file:///tmp/p".into(),
                title: "p".into(),
                tracks: vec![target, candidate],
                updated_at: 1_500,
                original_ids: vec![],
            },
        );
        let analysis = AnalysisResult {
            track_id: "candidate".into(),
            energy: Some(0.6),
            musical_key: Some("A".into()),
            scale: Some("minor".into()),
            key_confidence: 0.7,
            ..Default::default()
        };
        let event = json!({
            "id": "evt-1",
            "track_id": "candidate",
            "played_at": crate::store::now() - 10
        });
        let events = [event];
        let first = recommend(
            &data,
            std::slice::from_ref(&analysis),
            "target",
            10,
            &events,
        );
        let second = recommend(&data, &[analysis], "target", 10, &events);
        assert_eq!(first, second);
        assert_eq!(first.len(), 1);
        let rec = &first[0];
        assert_eq!(rec.track_id, "candidate");
        assert!(rec
            .reason_codes
            .contains(&"BPM_WITHIN_3_PERCENT".to_string()));
        assert!(rec.reason_codes.contains(&"LOCAL_PLAY_HISTORY".to_string()));
        assert!(rec.evidence_refs.contains(&"play_event:evt-1".to_string()));
        assert!(rec.evidence_refs.iter().any(|r| r.starts_with("snapshot:")));
        assert!(rec.evidence_refs.iter().any(|r| r.starts_with("analysis:")));
        assert!(rec.evidence_refs.iter().any(|r| r.starts_with("metrics:")));
        assert!(!rec.explanation.is_empty());
        assert_eq!(rec.model_version, MODEL_VERSION);
    }
}
