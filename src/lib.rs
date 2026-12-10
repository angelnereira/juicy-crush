//! Biblioteca pública de juicy-crush: permite reutilizar el CLI y la API HTTP
//! desde tests de integración o desde otros binarios.

pub mod acquisition;
pub mod cli;
pub mod config;
pub mod downloader;
pub mod export;
pub mod extractor;
pub mod http;
pub mod integrity;
pub mod lake_migration;
pub mod metrics;
pub mod model;
pub mod music_lake;
pub mod feature_flags;
pub mod media_format;
pub mod output;
pub mod range_transport;
pub mod session_cache;
pub mod pacing;
pub mod store;
pub mod util;
