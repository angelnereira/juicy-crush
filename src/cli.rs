use anyhow::{bail, Result};
use clap::{Args, Parser, Subcommand};
use std::path::PathBuf;
use std::sync::Arc;

use crate::config::Config;
use crate::downloader::{download_all, DownloadOptions, QualityProfile, Summary};
use crate::extractor::{dedupe, extract, merge, ExtractOptions};
use crate::http::paths::{self, LibraryRoot};
use crate::http::{auth, AppState, JobManager};
use crate::model::Playlist;
use crate::output::{print_list, write_manifest, ListFormat};
use crate::util::{read_url_file, resolve_binary};

/// juicy-crush: lista y descarga audio de YouTube / YouTube Music a MP3.
#[derive(Debug, Parser)]
#[command(name = "juicy-crush", version, about, long_about = None)]
pub struct Cli {
    #[command(subcommand)]
    pub command: Command,

    /// Ruta al binario yt-dlp (o variable YTDLP_BIN)
    #[arg(long, global = true, value_name = "PATH", env = "YTDLP_BIN")]
    pub yt_dlp: Option<PathBuf>,

    /// Ruta al binario ffmpeg (o variable FFMPEG_BIN)
    #[arg(long, global = true, value_name = "PATH", env = "FFMPEG_BIN")]
    pub ffmpeg: Option<PathBuf>,

    /// Mas detalle (-v, -vv)
    #[arg(short, long, global = true, action = clap::ArgAction::Count)]
    pub verbose: u8,
}

#[derive(Debug, Subcommand)]
pub enum Command {
    /// Lista las pistas/enlaces de una o varias URLs sin descargar nada
    List(ListArgs),
    /// Descarga y convierte las pistas a MP3 de maxima calidad
    Download(DownloadArgs),
    /// Verifica que yt-dlp y ffmpeg esten disponibles
    Check,
    /// Expone la API HTTP para curl / Flutter (Android y Linux)
    Serve(ServeArgs),
    /// Calcula SHA-256 de los MP3 descargados usando el manifiesto
    Verify(VerifyArgs),
}

#[derive(Debug, Args)]
pub struct ServeArgs {
    /// Direccion de escucha (default: config / 127.0.0.1)
    #[arg(long)]
    pub host: Option<String>,

    /// Puerto (default: config / 8080)
    #[arg(short, long)]
    pub port: Option<u16>,

    /// Directorio de salida por defecto (default: config / music)
    #[arg(short, long)]
    pub out_dir: Option<PathBuf>,

    /// Certificado PEM para HTTPS (requiere --tls-key)
    #[arg(long, value_name = "FILE")]
    pub tls_cert: Option<PathBuf>,

    /// Clave privada PEM para HTTPS (requiere --tls-cert)
    #[arg(long, value_name = "FILE")]
    pub tls_key: Option<PathBuf>,

    /// Puerto HTTPS cuando se usa TLS
    #[arg(long, default_value = "8443")]
    pub tls_port: u16,

    /// Lee el token del FD 3 (o, si no existe, de stdin). Nunca por entorno/CLI.
    #[arg(long)]
    pub token_from_stdin: bool,

    /// Sólo depuración: permite loopback sin token. Prohibido en release.
    #[arg(long)]
    pub allow_anonymous_loopback: bool,
}

#[derive(Debug, Args)]
pub struct VerifyArgs {
    /// Manifiesto JSON generado con `list --manifest`
    #[arg(long, value_name = "FILE")]
    pub manifest: PathBuf,

    /// Directorio con los MP3 (ej. /mixes/Dancehall Planet)
    #[arg(short, long, value_name = "DIR")]
    pub dir: PathBuf,
}

#[derive(Debug, Args)]
pub struct Sources {
    /// Uno o mas enlaces (video, playlist, album de YouTube Music, charts...)
    #[arg(value_name = "URL")]
    pub urls: Vec<String>,

    /// Archivo con una URL por linea (admite comentarios # y .m3u/.m3u8)
    #[arg(long, value_name = "FILE")]
    pub from_file: Option<PathBuf>,
}

impl Sources {
    fn collect(&self) -> Result<Vec<String>> {
        let mut urls = self.urls.clone();
        if let Some(path) = &self.from_file {
            urls.extend(read_url_file(path)?);
        }
        if urls.is_empty() {
            bail!("Debes proporcionar al menos una URL o usar --from-file.");
        }
        Ok(urls)
    }
}

#[derive(Debug, Args, Clone)]
pub struct ExtractArgs {
    /// Archivo de cookies de Netscape (sólo CLI local, con autorización;
    /// nunca se expone por HTTP). `--cookies-from-browser` está prohibido.
    #[arg(long, value_name = "FILE")]
    pub cookies: Option<PathBuf>,

    /// Timeout de red en segundos (default: config / 25)
    #[arg(long, value_name = "SECONDS")]
    pub socket_timeout: Option<u64>,
}

impl ExtractArgs {
    fn to_options(&self, verbose: bool, default_timeout: u64) -> ExtractOptions {
        if self.cookies.is_some() {
            eprintln!("# cookies CLI: úsalas sólo con autorización del titular; nunca por HTTP");
        }
        ExtractOptions {
            cookies: self.cookies.clone(),
            cookies_from_browser: None,
            socket_timeout: self.socket_timeout.unwrap_or(default_timeout),
            verbose,
        }
    }
}

#[derive(Debug, Args)]
pub struct ListArgs {
    #[command(flatten)]
    pub sources: Sources,

    #[command(flatten)]
    pub extract: ExtractArgs,

    /// Formato de salida
    #[arg(long, default_value = "table", value_parser = ["table", "json", "csv", "m3u", "txt"])]
    pub format: String,

    /// Guarda el manifiesto completo (JSON) en esta ruta
    #[arg(long, value_name = "FILE")]
    pub manifest: Option<PathBuf>,
}

#[derive(Debug, Args)]
pub struct DownloadArgs {
    #[command(flatten)]
    pub sources: Sources,

    #[command(flatten)]
    pub extract: ExtractArgs,

    /// Directorio de salida (default: config / music)
    #[arg(short, long, value_name = "DIR")]
    pub out_dir: Option<PathBuf>,

    /// Descargas concurrentes (default: config / 4)
    #[arg(short, long, value_name = "N")]
    pub jobs: Option<usize>,

    /// Calidad: max, optimized, both o un bitrate (default: config / max)
    #[arg(long, value_name = "PROFILE")]
    pub quality: Option<String>,

    /// Reintentos adicionales por pista (default: config / 3)
    #[arg(long, value_name = "N")]
    pub max_retries: Option<u32>,

    /// Crear una subcarpeta con el nombre de la playlist dentro de --out-dir
    #[arg(long)]
    pub playlist_subdir: Option<bool>,

    /// Sobrescribir archivos ya existentes
    #[arg(long)]
    pub overwrite: bool,

    /// Solo mostrar que se descargaria, sin ejecutar
    #[arg(long)]
    pub dry_run: bool,

    /// No incrustar la caratula en el MP3
    #[arg(long)]
    pub no_thumbnail: bool,
}

pub async fn run(cli: Cli) -> Result<()> {
    let cfg = Config::load()?;
    match cli.command {
        Command::Check => run_check(&cli),
        Command::Serve(args) => {
            let yt = resolve_binary(cli.yt_dlp.as_deref(), "yt-dlp", "YTDLP_BIN")?;
            let ffmpeg = resolve_binary(cli.ffmpeg.as_deref(), "ffmpeg", "FFMPEG_BIN")?;
            let data_dir = cfg
                .data_dir
                .clone()
                .unwrap_or_else(crate::store::default_state_path);
            let out_dir = args.out_dir.unwrap_or_else(|| cfg.out_dir.clone());
            std::fs::create_dir_all(&out_dir)?;
            let library_root = LibraryRoot::new(&out_dir)?;

            let tls = match (&args.tls_cert, &args.tls_key) {
                (Some(cert), Some(key)) => Some((cert.clone(), key.clone())),
                (None, None) => None,
                _ => bail!("TLS exige --tls-cert y --tls-key juntos"),
            };
            let host = args.host.as_deref().unwrap_or(&cfg.host);

            // V1/V3: token aleatorio por arranque; si la app lo entrega, se lee
            // por FD 3 o stdin. Jamás por entorno, argumento ni config TOML.
            let token = if args.token_from_stdin {
                auth::read_token_from_fd()?
            } else {
                let generated = auth::generate_token();
                write_token_file(&data_dir, &generated)?;
                Some(generated)
            };
            auth::validate_listen(
                host,
                token.is_some(),
                tls.is_some(),
                args.allow_anonymous_loopback,
            )?;
            auth::register_token(token.as_deref().unwrap_or(""));

            let watch_interval_secs = cfg.watch_interval_secs;
            let store = Arc::new(crate::store::Store::open(data_dir).await?);
            let jobs = Arc::new(JobManager::new(Arc::clone(&store)));
            let state = AppState {
                yt_dlp: yt,
                ffmpeg,
                default_out_dir: out_dir,
                default_quality: cfg.quality,
                default_jobs: cfg.jobs,
                default_max_retries: cfg.max_retries,
                default_playlist_subdir: cfg.playlist_subdir,
                token,
                library_root,
                grants: Arc::new(paths::GrantStore::default()),
                allow_anonymous_loopback: args.allow_anonymous_loopback,
                store,
                jobs,
                watch_interval_secs,
                charts: cfg.charts,
            };
            let port = if tls.is_some() {
                args.tls_port
            } else {
                args.port.unwrap_or(cfg.port)
            };
            crate::http::serve(host, port, state, tls).await
        }
        Command::List(args) => {
            let yt = resolve_binary(cli.yt_dlp.as_deref(), "yt-dlp", "YTDLP_BIN")?;
            let urls = args.sources.collect()?;
            let opts = args.extract.to_options(cli.verbose > 0, cfg.socket_timeout);
            let playlist = gather(&yt, &urls, &opts)?;

            let format = match args.format.as_str() {
                "json" => ListFormat::Json,
                "csv" => ListFormat::Csv,
                "m3u" => ListFormat::M3u,
                "txt" => ListFormat::Txt,
                _ => ListFormat::Table,
            };

            if cli.verbose > 0 {
                eprintln!(
                    "# fuentes={} pistas={} tipo={}",
                    urls.len(),
                    playlist.tracks.len(),
                    playlist.kind
                );
            }
            print_list(&playlist, format)?;
            if let Some(path) = &args.manifest {
                write_manifest(path, &playlist)?;
                eprintln!("# manifiesto guardado en {}", path.display());
            }
            Ok(())
        }
        Command::Download(args) => {
            let yt = resolve_binary(cli.yt_dlp.as_deref(), "yt-dlp", "YTDLP_BIN")?;
            let ffmpeg = resolve_binary(cli.ffmpeg.as_deref(), "ffmpeg", "FFMPEG_BIN")?;
            let urls = args.sources.collect()?;
            let opts = args.extract.to_options(cli.verbose > 0, cfg.socket_timeout);
            let mut playlist = gather(&yt, &urls, &opts)?;

            // Conserva el orden guardado por el DJ si la playlist ya existe.
            let store_path = cfg
                .data_dir
                .clone()
                .unwrap_or_else(crate::store::default_state_path);
            let store = crate::store::Store::open(store_path).await?;
            let key = playlist
                .id
                .clone()
                .unwrap_or_else(|| playlist.source_url.clone());
            let ids = store.ordered_track_ids(&key).await;
            if !ids.is_empty() {
                let mut by_id: std::collections::HashMap<String, crate::model::Track> = playlist
                    .tracks
                    .drain(..)
                    .map(|t| (t.id.clone(), t))
                    .collect();
                let mut ordered = Vec::with_capacity(by_id.len());
                for id in ids {
                    if let Some(track) = by_id.remove(&id) {
                        ordered.push(track);
                    }
                }
                ordered.extend(by_id.into_values());
                for (i, track) in ordered.iter_mut().enumerate() {
                    track.index = i + 1;
                }
                playlist.tracks = ordered;
            }

            let out_dir = args.out_dir.unwrap_or(cfg.out_dir);
            let jobs = args.jobs.unwrap_or(cfg.jobs);
            let quality = QualityProfile::parse(args.quality.as_deref().unwrap_or(&cfg.quality));
            let max_retries = args.max_retries.unwrap_or(cfg.max_retries);
            let playlist_subdir = args.playlist_subdir.unwrap_or(cfg.playlist_subdir);

            let dl_opts = DownloadOptions {
                out_dir: out_dir.clone(),
                jobs,
                quality: quality.clone(),
                max_retries,
                progress: None,
                overwrite: args.overwrite,
                dry_run: args.dry_run,
                playlist_subdir,
                embed_thumbnail: !args.no_thumbnail,
                verbose: cli.verbose > 0,
                cancel: None,
            };

            let target = if playlist_subdir {
                match playlist.title.as_ref() {
                    Some(t) => format!("{}/<{}>", out_dir.display(), t.trim()),
                    None => out_dir.display().to_string(),
                }
            } else {
                out_dir.display().to_string()
            };
            eprintln!(
                "# descargando {} pista(s) -> {} (jobs={}, calidad={}, reintentos={})",
                playlist.tracks.len(),
                target,
                dl_opts.jobs,
                quality.label(),
                max_retries
            );

            let summary: Summary = download_all(&yt, &ffmpeg, &playlist, &dl_opts).await?;
            eprintln!(
                "# resumen: {} descargadas, {} optimizadas, {} omitidas, {} fallidas",
                summary.downloaded,
                summary.optimized,
                summary.skipped,
                summary.failed.len()
            );
            for failure in &summary.failed {
                eprintln!("#   fallo [{}]: {}", failure.code, failure.reason);
            }
            if !dl_opts.dry_run {
                let _ = crate::export::write_playlist_files(
                    &store,
                    &playlist,
                    &out_dir,
                    playlist_subdir,
                )
                .await;
            }
            if !summary.failed.is_empty() && !dl_opts.dry_run && !summary.cancelled {
                bail!("{} pista(s) fallaron.", summary.failed.len());
            }
            Ok(())
        }
        Command::Verify(args) => {
            let report = crate::integrity::verify(&args.manifest, &args.dir)?;
            println!(
                "# verificadas={} faltantes={} dir={}",
                report.verified, report.missing, report.dir
            );
            println!("{}", serde_json::to_string_pretty(&report)?);
            Ok(())
        }
    }
}

/// Guarda el token autogenerado con permisos 0600 fuera del repo. Sólo se
/// imprime la ruta, nunca el valor; la app embebida usa directamente stdin/FD.
fn write_token_file(data_dir: &std::path::Path, token: &str) -> Result<()> {
    std::fs::create_dir_all(data_dir)?;
    let path = data_dir.join("token");
    std::fs::write(&path, token)?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        std::fs::set_permissions(&path, std::fs::Permissions::from_mode(0o600))?;
    }
    eprintln!(
        "# token de arranque guardado con permisos restringidos en {}",
        path.display()
    );
    Ok(())
}

fn gather(yt: &std::path::Path, urls: &[String], opts: &ExtractOptions) -> Result<Playlist> {
    let mut playlists = Vec::with_capacity(urls.len());
    for url in urls {
        eprintln!("# extrayendo {}", url);
        let p = extract(yt, url, opts)?;
        eprintln!(
            "#   -> {} pista(s) [{}]{}",
            p.tracks.len(),
            p.kind,
            p.title
                .as_ref()
                .map(|t| format!(": {}", t))
                .unwrap_or_default()
        );
        playlists.push(p);
    }
    let mut result = if playlists.len() == 1 {
        playlists.remove(0)
    } else {
        merge(playlists, urls.to_vec())
    };
    dedupe(&mut result);
    Ok(result)
}

fn run_check(cli: &Cli) -> Result<()> {
    let mut ok = true;
    for (label, explicit, name, env_name) in [
        ("yt-dlp", cli.yt_dlp.as_deref(), "yt-dlp", "YTDLP_BIN"),
        ("ffmpeg", cli.ffmpeg.as_deref(), "ffmpeg", "FFMPEG_BIN"),
    ] {
        match resolve_binary(explicit, name, env_name) {
            Ok(path) => {
                let flag = if label == "ffmpeg" {
                    "-version"
                } else {
                    "--version"
                };
                let version = std::process::Command::new(&path)
                    .arg(flag)
                    .output()
                    .ok()
                    .and_then(|o| {
                        let text = String::from_utf8_lossy(&o.stdout).into_owned();
                        let text = if text.trim().is_empty() {
                            String::from_utf8_lossy(&o.stderr).into_owned()
                        } else {
                            text
                        };
                        text.lines().next().map(str::to_string)
                    })
                    .unwrap_or_else(|| "(version desconocida)".into());
                println!("OK   {}: {} -> {}", label, path.display(), version);
            }
            Err(e) => {
                ok = false;
                println!(
                    "FAIL {}: {}",
                    label,
                    e.to_string().lines().next().unwrap_or("")
                );
            }
        }
    }
    if !ok {
        bail!("Faltan dependencias. Instala yt-dlp y ffmpeg.");
    }
    Ok(())
}
