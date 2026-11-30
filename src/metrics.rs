//! Métricas en tiempo real y generación semántica de etiquetas.

use anyhow::Result;
use serde_json::Value;
use std::path::Path;
use std::sync::Arc;

use crate::downloader::pacing;
use crate::extractor::extract;
use crate::store::{Metrics, Store};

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
            let views = entry.get("view_count").and_then(Value::as_u64);
            let likes = entry.get("like_count").and_then(Value::as_u64);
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
            let previous_views = track.metrics.as_ref().and_then(|m| m.view_count);
            let trend = match (previous_views, views) {
                (Some(old), Some(cur)) if old > 0 => {
                    Some(((cur as f64 - old as f64) / old as f64) * 100.0)
                }
                _ => Some(0.0),
            };
            let (chart_title, chart_rank) = match ranks.get(&track.id) {
                Some((title, rank)) => (Some(title.clone()), Some(*rank)),
                None => (None, None),
            };
            let metric = Metrics {
                view_count: views,
                like_count: likes,
                chart_title,
                chart_rank,
                trend_score: trend,
                fetched_at: now,
            };
            if let Some(old) = track.metrics.take() {
                track.metrics_history.push(old);
                if track.metrics_history.len() > 20 {
                    let excess = track.metrics_history.len() - 20;
                    track.metrics_history.drain(..excess);
                }
            }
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
