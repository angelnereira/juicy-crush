use anyhow::Result;
use clap::Parser;

#[tokio::main]
async fn main() -> Result<()> {
    juicy_crush::cli::run(juicy_crush::cli::Cli::parse()).await
}
