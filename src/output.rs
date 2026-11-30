use anyhow::{Context, Result};
use std::io::{self, Write};
use std::path::Path;

use crate::model::Playlist;
use crate::util::format_duration;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ListFormat {
    Table,
    Json,
    Csv,
    M3u,
    Txt,
}

/// Imprime la lista en el formato solicitado.
pub fn print_list(playlist: &Playlist, format: ListFormat) -> Result<()> {
    let stdout = io::stdout();
    let mut out = stdout.lock();
    match format {
        ListFormat::Table => print_table(&mut out, playlist)?,
        ListFormat::Json => {
            serde_json::to_writer_pretty(&mut out, playlist)?;
            writeln!(out)?;
        }
        ListFormat::Csv => print_csv(&mut out, playlist)?,
        ListFormat::M3u => print_m3u(&mut out, playlist)?,
        ListFormat::Txt => {
            for t in &playlist.tracks {
                writeln!(out, "{}", t.url)?;
            }
        }
    }
    Ok(())
}

fn print_table<W: Write>(out: &mut W, p: &Playlist) -> Result<()> {
    if let Some(title) = &p.title {
        writeln!(out, "# {} ({})", title, p.kind)?;
    }
    writeln!(out, "# fuente: {}", p.source_url)?;
    writeln!(out, "# pistas: {}", p.tracks.len())?;
    writeln!(out)?;

    let idx_w = 3usize;
    let id_w = p
        .tracks
        .iter()
        .map(|t| t.id.len())
        .max()
        .unwrap_or(2)
        .max(2);
    let title_w = p
        .tracks
        .iter()
        .map(|t| t.title.chars().count())
        .max()
        .unwrap_or(5)
        .min(60)
        .max(5);
    let ch_w = p
        .tracks
        .iter()
        .filter_map(|t| t.channel.as_ref().map(|c| c.chars().count()))
        .max()
        .unwrap_or(7)
        .min(30)
        .max(7);

    writeln!(
        out,
        "{:<iw$}  {:<iw2$}  {:<tw$}  {:<cw$}  {:>8}  {}",
        "#",
        "ID",
        "TITULO",
        "CANAL",
        "DURACION",
        "URL",
        iw = idx_w,
        iw2 = id_w.min(16),
        tw = title_w,
        cw = ch_w
    )?;
    writeln!(
        out,
        "{}",
        "-".repeat(idx_w + id_w.min(16) + title_w + ch_w + 8 + 12)
    )?;

    for t in &p.tracks {
        let title: String = t.title.chars().take(title_w).collect();
        let channel: String = t
            .channel
            .as_deref()
            .unwrap_or("-")
            .chars()
            .take(ch_w)
            .collect();
        writeln!(
            out,
            "{:<3}  {:<iw$}  {:<tw$}  {:<cw$}  {:>8}  {}",
            t.index,
            truncate(&t.id, id_w.min(16)),
            title,
            channel,
            format_duration(t.duration_secs),
            t.url,
            iw = id_w.min(16),
            tw = title_w,
            cw = ch_w
        )?;
    }
    Ok(())
}

fn print_csv<W: Write>(out: &mut W, p: &Playlist) -> Result<()> {
    writeln!(out, "index,id,title,channel,duration_seconds,url")?;
    for t in &p.tracks {
        writeln!(
            out,
            "{},{},{},{},{},{}",
            t.index,
            csv(&t.id),
            csv(&t.title),
            csv(t.channel.as_deref().unwrap_or("")),
            t.duration_secs.map(|d| d.to_string()).unwrap_or_default(),
            csv(&t.url)
        )?;
    }
    Ok(())
}

fn print_m3u<W: Write>(out: &mut W, p: &Playlist) -> Result<()> {
    writeln!(out, "#EXTM3U")?;
    if let Some(title) = &p.title {
        writeln!(out, "#PLAYLIST:{}", title)?;
    }
    for t in &p.tracks {
        writeln!(
            out,
            "#EXTINF:{},{}{}",
            t.duration_secs.map(|d| d as i64).unwrap_or(-1),
            t.channel
                .as_deref()
                .map(|c| format!("{} - ", c))
                .unwrap_or_default(),
            t.title
        )?;
        writeln!(out, "{}", t.url)?;
    }
    Ok(())
}

fn csv(s: &str) -> String {
    if s.contains(',') || s.contains('"') || s.contains('\n') {
        format!("\"{}\"", s.replace('"', "\"\""))
    } else {
        s.to_string()
    }
}

fn truncate(s: &str, max: usize) -> String {
    s.chars().take(max).collect()
}

/// Guarda el manifiesto completo (todas las pistas y metadata) en JSON.
pub fn write_manifest(path: &Path, playlist: &Playlist) -> Result<()> {
    let file = std::fs::File::create(path)
        .with_context(|| format!("No se pudo crear {}", path.display()))?;
    serde_json::to_writer_pretty(file, playlist)
        .with_context(|| format!("No se pudo escribir {}", path.display()))?;
    Ok(())
}
