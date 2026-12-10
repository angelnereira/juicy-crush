//! Métricas en tiempo real y generación semántica de etiquetas.

use anyhow::Result;
use serde_json::Value;
use std::path::Path;
use std::sync::Arc;

use crate::downloader::pacing;
use crate::extractor::extract;
use crate::store::{Metrics, Store};

/// Snapshot puntual permitido por H-2: cifras actuales, chart y fecha de
/// consulta. Sin serie histórica ni tendencia derivada (ver `refresh_metrics`).
fn frozen_metrics(
    entry: &Value,
    ranks: &std::collections::HashMap<String, (String, u64)>,
    track_id: &str,
    now: u64,
) -> Metrics {
    let (chart_title, chart_rank) = match ranks.get(track_id) {
        Some((title, rank)) => (Some(title.clone()), Some(*rank)),
        None => (None, None),
    };
    Metrics {
        view_count: entry.get("view_count").and_then(Value::as_u64),
        like_count: entry.get("like_count").and_then(Value::as_u64),
        // Sólo si la fuente lo declara: el conteo público de «no me gusta»
        // no se expone nunca y aquí no se inventa ningún valor.
        comment_count: entry.get("comment_count").and_then(Value::as_u64),
        chart_title,
        chart_rank,
        // Frecuencia y tipo de señal sin declarar por la fuente => unknown.
        chart_frequency: None,
        chart_metric_kind: None,
        trend_score: None,
        source: Some("youtube_metadata".to_string()),
        fetched_at: now,
    }
}

/// Actualiza visualizaciones, likes, fecha original y posiciones en charts.
pub async fn refresh_metrics(
    yt: &Path,
    store: &Arc<Store>,
    chart_urls: &[String],
    ids: Option<&[String]>,
) -> Result<usize> {
    let snapshot = store.snapshot().await;
    let mut tracks: Vec<(String, String)> = Vec::new();
    for playlist in snapshot.playlists.values() {
        for track in &playlist.tracks {
            if track.url.starts_with("file://") {
                continue;
            }
            if let Some(wanted) = ids {
                if !wanted.contains(&track.id) {
                    continue;
                }
            }
            if !tracks.iter().any(|(id, _)| id == &track.id) {
                tracks.push((track.id.clone(), track.url.clone()));
            }
        }
    }
    drop(snapshot);
    if tracks.is_empty() {
        return Ok(0);
    }

    let mut live: std::collections::HashMap<String, Value> = std::collections::HashMap::new();
    for chunk in tracks.chunks(20) {
        pacing().wait().await;
        let mut args = vec![
            "--flat-playlist".to_string(),
            "--dump-single-json".to_string(),
            "--no-warnings".to_string(),
            "--user-agent".to_string(),
            pacing().user_agent().to_string(),
        ];
        args.extend(chunk.iter().map(|(_, url)| url.clone()));
        let output = std::process::Command::new(yt).args(&args).output()?;
        if !output.status.success() {
            continue;
        }
        let json: Value = serde_json::from_slice(&output.stdout)?;
        if let Some(entries) = json.get("entries").and_then(Value::as_array) {
            for entry in entries {
                if let Some(id) = entry.get("id").and_then(Value::as_str) {
                    live.insert(id.to_string(), entry.clone());
                }
            }
        } else if let Some(id) = json.get("id").and_then(Value::as_str) {
            // Una sola URL devuelve el objeto del vídeo, sin array `entries`.
            live.insert(id.to_string(), json.clone());
        }
    }

    // Charts: posición de cada canción en las playlists configuradas.
    let mut ranks: std::collections::HashMap<String, (String, u64)> =
        std::collections::HashMap::new();
    for url in chart_urls {
        let opts = crate::extractor::ExtractOptions {
            cookies: None,
            cookies_from_browser: None,
            socket_timeout: 25,
            verbose: false,
        };
        if let Ok(chart) = tokio::task::spawn_blocking({
            let yt = yt.to_path_buf();
            let u = url.clone();
            move || extract(&yt, &u, &opts)
        })
        .await
        .map_err(|_| ())
        .and_then(|r| r.map_err(|_| ()))
        {
            let title = chart.title.clone().unwrap_or_else(|| "Chart".into());
            for (i, track) in chart.tracks.iter().enumerate() {
                ranks.insert(track.id.clone(), (title.clone(), (i + 1) as u64));
            }
        }
    }

    let now = crate::store::now();
    let mut updated = 0usize;
    let mut data = store.data.write().await;
    for playlist in data.playlists.values_mut() {
        for track in playlist.tracks.iter_mut() {
            if let Some(wanted) = ids {
                if !wanted.contains(&track.id) {
                    continue;
                }
            }
            let Some(entry) = live.get(&track.id) else {
                continue;
            };
            let published = entry
                .get("upload_date")
                .and_then(Value::as_str)
                .and_then(|raw| {
                    let d: String = raw.chars().filter(|c| c.is_ascii_digit()).collect();
                    if d.len() == 8 {
                        Some(format!("{}-{}-{}", &d[0..4], &d[4..6], &d[6..8]))
                    } else {
                        None
                    }
                });
            if track.published_at.is_none() {
                track.published_at = published;
            }
            // H-2 — puerta aprobada el 2026-12-07 (`CONSOLIDACION.md` §7 y §8,
            // lote 6; ADR-006 "IA/recomendación con métricas"): se conserva el
            // snapshot puntual —cifras actuales y `fetched_at`— y se congela
            // la serie. No se calcula `trend_score` ni se acumula
            // `metrics_history`. Los campos siguen en el modelo con `None`/[]
            // para no romper la serialización de `StoredTrack`/`Metrics`; los
            // datos ya persistidos no se borran.
            let metric = frozen_metrics(entry, &ranks, &track.id, now);
            track.metrics = Some(metric);
            updated += 1;
        }
    }
    drop(data);
    store.save().await?;
    Ok(updated)
}

/// Genera etiquetas semánticas a partir de metadata, fecha y métricas.
pub fn auto_tags(track: &crate::store::StoredTrack, playlist_title: Option<&str>) -> Vec<String> {
    let mut tags = Vec::new();
    let mut push = |tag: String| {
        if !tags.contains(&tag) {
            tags.push(tag);
        }
    };

    if let Some(date) = &track.published_at {
        if date.len() >= 4 {
            push(format!("auto:year-{}", &date[0..4]));
            if let Ok(year) = date[0..4].parse::<u32>() {
                push(format!("auto:decade-{}0s", year / 10));
            }
        }
    }
    if let Some(bpm) = track.bpm {
        if bpm < 90.0 {
            push("auto:bpm-slow".into());
        } else if bpm < 120.0 {
            push("auto:bpm-mid".into());
        } else if bpm < 150.0 {
            push("auto:bpm-fast".into());
        } else {
            push("auto:bpm-very-fast".into());
        }
    }
    if let Some(key) = &track.musical_key {
        let k = key.to_lowercase();
        push(if k.contains('m') || k.contains("minor") {
            "auto:key-minor".into()
        } else {
            "auto:key-major".into()
        });
    }
    if let Some(genre) = &track.genre {
        let g = genre.trim().to_lowercase();
        if !g.is_empty() {
            push(format!("auto:genre-{}", g.replace(' ', "-")));
        }
    }
    if let Some(d) = track.duration_secs {
        if d < 150 {
            push("auto:short".into());
        } else if d > 300 {
            push("auto:long".into());
        }
    }
    if let Some(metric) = &track.metrics {
        if let Some(views) = metric.view_count {
            if views >= 1_000_000_000 {
                push("auto:billion-views".into());
            } else if views >= 1_000_000 {
                push("auto:viral".into());
            } else if views >= 100_000 {
                push("auto:popular".into());
            }
        }
        if let Some(rank) = metric.chart_rank {
            if rank == 1 {
                push("auto:chart-number-1".into());
            } else if rank <= 10 {
                push("auto:chart-top10".into());
            } else if rank <= 50 {
                push("auto:chart-top50".into());
            }
        }
        if metric.trend_score.unwrap_or(0.0) > 5.0 {
            push("auto:trending-up".into());
        } else if metric.trend_score.unwrap_or(0.0) < -5.0 {
            push("auto:trending-down".into());
        }
    }
    if let Some(title) = playlist_title {
        let t = title.to_lowercase();
        for word in ["mix", "dancehall", "remix", "live", "acoustic", "chart"] {
            if t.contains(word) || track.title.to_lowercase().contains(word) {
                push(format!("auto:{}", word));
            }
        }
    }

    tags
}

/// Aplica las etiquetas automáticas a las pistas y al índice de búsqueda.
pub async fn generate_auto_tags(
    store: &Arc<Store>,
    playlist_id: Option<&str>,
) -> Result<(usize, Vec<String>)> {
    let snapshot = store.snapshot().await;
    let mut updates: Vec<(String, String, Vec<String>)> = Vec::new();
    for playlist in snapshot.playlists.values() {
        if let Some(wanted) = playlist_id {
            if playlist.id != wanted {
                continue;
            }
        }
        for track in &playlist.tracks {
            let tags = auto_tags(track, Some(&playlist.title));
            if !tags.is_empty() {
                updates.push((track.id.clone(), playlist.title.clone(), tags));
            }
        }
    }
    drop(snapshot);

    let mut all = Vec::new();
    let mut data = store.data.write().await;
    for (track_id, playlist_title, tags) in updates {
        for playlist in data.playlists.values_mut() {
            if let Some(track) = playlist.tracks.iter_mut().find(|t| t.id == track_id) {
                track.auto_tags = tags.clone();
                let _ = &playlist_title;
            }
        }
        let entry = data.tags.entry(track_id).or_default();
        for tag in &tags {
            if !entry.contains(tag) && !all.contains(tag) {
                all.push(tag.clone());
            }
            if !entry.contains(tag) {
                entry.push(tag.clone());
            }
        }
    }
    drop(data);
    store.save().await?;
    Ok((all.len(), all))
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn snapshot_keeps_current_figures_and_date_but_freezes_trend() {
        let entry = json!({"view_count": 200, "like_count": 7});
        let ranks =
            std::collections::HashMap::from([("t1".to_string(), ("Top".to_string(), 3u64))]);
        let m = frozen_metrics(&entry, &ranks, "t1", 9_000);
        assert_eq!(m.view_count, Some(200));
        assert_eq!(m.like_count, Some(7));
        assert_eq!(m.chart_title.as_deref(), Some("Top"));
        assert_eq!(m.chart_rank, Some(3));
        assert_eq!(m.fetched_at, 9_000);
        // H-2: ni tendencia derivada ni serie histórica nueva.
        assert_eq!(m.trend_score, None);
    }

    #[test]
    fn auto_tags_ignore_a_frozen_trend() {
        let mut track = crate::store::StoredTrack {
            id: "t1".into(),
            title: "Song".into(),
            url: String::new(),
            ..Default::default()
        };
        track.metrics = Some(frozen_metrics(
            &json!({"view_count": 1_000_000}),
            &Default::default(),
            "t1",
            1,
        ));
        let tags = auto_tags(&track, None);
        assert!(tags.contains(&"auto:viral".to_string()));
        assert!(!tags.iter().any(|tag| tag.starts_with("auto:trending")));
        assert!(track.metrics_history.is_empty());
    }
}
