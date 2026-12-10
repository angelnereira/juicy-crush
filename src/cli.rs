use anyhow::{bail, Result};
use clap::{Args, Parser, Subcommand};
use serde_json::{json, Value};
use std::path::PathBuf;
use std::sync::Arc;

use crate::config::Config;
// ADR-00Y: el descargador de audio quedó retirado; la CLI mantiene list/verify.

use crate::extractor::{dedupe, extract, merge, ExtractOptions};
use crate::http::paths::{self, LibraryRoot};
use crate::http::{auth, AppState, JobManager};
use crate::model::Playlist;
use crate::output::{print_list, write_manifest, ListFormat};
use crate::util::{read_url_file, resolve_binary, resolve_binary_optional};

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
    /// Migra la biblioteca a la carpeta común (Music Lake)
    MigrateLake(MigrateLakeArgs),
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
pub struct MigrateLakeArgs {
    /// Directorio de salida / raíz de la biblioteca (default: config / music)
    #[arg(short, long, value_name = "DIR")]
    pub out_dir: Option<PathBuf>,

    /// Archivo de estado persistente (default: store::default_state_path())
    #[arg(long, value_name = "FILE")]
    pub state: Option<PathBuf>,

    /// Sólo calcula el inventario: no copia ni escribe nada
    #[arg(long, conflicts_with = "rollback")]
    pub dry_run: bool,

    /// Revierte la migración usando el manifiesto guardado
    #[arg(long, conflicts_with = "dry_run")]
    pub rollback: bool,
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
            // Degradado honesto: sin yt-dlp/ffmpeg la API local arranca y
            // cada extracción/importación reporta la limitación; sin esto el
            // motor embebido en Android no llegaba ni a escuchar.
            let yt = resolve_binary_optional(cli.yt_dlp.as_deref(), "yt-dlp", "YTDLP_BIN")
                .unwrap_or_else(|| std::path::PathBuf::from("yt-dlp"));
            let ffmpeg = resolve_binary_optional(cli.ffmpeg.as_deref(), "ffmpeg", "FFMPEG_BIN")
                .unwrap_or_else(|| std::path::PathBuf::from("ffmpeg"));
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
        Command::Download(_args) => {
            // ADR-00Y / H-1: descarga de audio retirada. Se mantiene el
            // subcomando para dar un mensaje claro a scripts antiguos; no
            // consulta YouTube ni escribe archivos.
            eprintln!(
                "Descarga de audio retirada (ADR-00Y). Importa archivos del usuario con `library import` o la app."
            );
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
        Command::MigrateLake(args) => run_migrate_lake(&cfg, &args),
    }
}

/// Expone la migración a Music Lake por CLI. Imprime un único JSON legible y
/// portable: ni rutas absolutas, ni IPs, ni tokens.
///
/// Elección de `library_root`: `LibraryRoot::new(out_dir)?.path()`, es decir la
/// raíz canonicalizada de la biblioteca (G4), NO el padre de `out_dir`.
/// `Config::out_dir` ya es la raíz de la biblioteca y `Serve` construye
/// `AppState.library_root` exactamente con esa misma ruta; `MusicLake` crea
/// `MusicLake/` dentro de ella. Tomar el padre inventaría otra raíz y dejaría
/// el lago fuera del confinamiento. `out_dir` se pasa además a
/// inventario/apply/rollback para respetar el contrato del módulo, que lo usa
/// para localizar manifiestos y sidecars dentro de la propia biblioteca.
fn run_migrate_lake(cfg: &Config, args: &MigrateLakeArgs) -> Result<()> {
    let out_dir = args.out_dir.clone().unwrap_or_else(|| cfg.out_dir.clone());
    let state_path = args
        .state
        .clone()
        .unwrap_or_else(crate::store::default_state_path);
    let library_root = LibraryRoot::new(&out_dir)?.path().to_path_buf();

    let outcome = (|| -> Result<Value> {
        if args.rollback {
            crate::lake_migration::rollback(&library_root, &out_dir)?;
            return Ok(json!({ "ok": true, "rollback": true }));
        }
        let plan = crate::lake_migration::inventory(&library_root, &out_dir)?;
        if args.dry_run {
            let mut plan_value = serde_json::to_value(&plan)?;
            // Los snapshots capturan el contenido original de índices/sidecars:
            // en la salida se listan sus rutas relativas, nunca datos crudos
            // del usuario (que podrían contener URIs o rutas absolutas).
            if let Some(files) = plan_value.get_mut("files").and_then(Value::as_array_mut) {
                for file in files.iter_mut() {
                    if let Some(map) = file.as_object_mut() {
                        map.remove("content");
                    }
                }
            }
            return Ok(json!({
                "ok": true,
                "dry_run": true,
                "plan": plan_value
            }));
        }
        let lake = crate::music_lake::MusicLake::new(&library_root);
        let report = crate::lake_migration::apply(
            &plan,
            &lake,
            &library_root,
            &out_dir,
            Some(state_path.as_path()),
        )?;
        Ok(serde_json::to_value(&report)?)
    })();

    match outcome {
        Ok(value) => println!("{}", serde_json::to_string_pretty(&portable_json(value))?),
        Err(e) => {
            // El detalle técnico se redacta; el mensaje al humano es estable.
            eprintln!("# migración: {}", auth::redact(&format!("{e:#}")));
            bail!(
                "No pudimos completar la migración a la carpeta común. \
                 Comprueba la biblioteca y vuelve a intentarlo."
            );
        }
    }
    Ok(())
}

/// Defensa en profundidad sobre el JSON impreso: `auth::redact` elimina rutas
/// absolutas, IPs y tokens conocidos de cada cadena (claves incluidas).
fn portable_json(value: Value) -> Value {
    match value {
        Value::String(s) => Value::String(auth::redact(&s)),
        Value::Array(items) => Value::Array(items.into_iter().map(portable_json).collect()),
        Value::Object(map) => Value::Object(
            map.into_iter()
                .map(|(k, v)| (auth::redact(&k), portable_json(v)))
                .collect(),
        ),
        other => other,
    }
}

/// Guarda el token autogenerado con permisos 0600 fuera del repo. Sólo se
/// imprime la ruta, nunca el valor; la app embebida usa directamente stdin/FD.
fn write_token_file(state_path: &std::path::Path, token: &str) -> Result<()> {
    // El token vive JUNTO al archivo de estado, nunca dentro de una carpeta
    // con su nombre (eso convertía `state.json` en directorio y el arranque
    // moría al leer el estado).
    let dir = state_path
        .parent()
        .filter(|p| !p.as_os_str().is_empty())
        .unwrap_or(std::path::Path::new("."));
    std::fs::create_dir_all(dir)?;
    let path = dir.join("token");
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

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn write_token_file_queda_junto_al_estado() {
        let dir = std::env::temp_dir().join(format!("juicy-token-test-{}", uuid::Uuid::new_v4()));
        let state = dir.join("sub").join("state.json");
        write_token_file(&state, "secreto-de-prueba").unwrap();
        assert!(dir.join("sub").join("token").exists());
        assert!(
            !state.exists(),
            "state.json no debe convertirse en directorio"
        );
        std::fs::remove_dir_all(&dir).ok();
    }

    #[test]
    fn resolve_optional_devuelve_none_si_falta() {
        assert!(resolve_binary_optional(
            None,
            "juicy-binario-que-no-existe-xyz",
            "JUICY_TEST_BIN_INEXISTENTE"
        )
        .is_none());
    }
}
