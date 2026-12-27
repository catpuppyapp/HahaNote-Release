// Prevents additional console window on Windows in release, DO NOT REMOVE!!
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use clap::Parser;
use std::fs::{self, OpenOptions};
use std::path::Path;

fn ensure_file_exists(path: &str) -> std::io::Result<()> {
    let path = Path::new(path);

    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent)?;
    }

    match OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(path)
    {
        Ok(_) => Ok(()),
        Err(e) if e.kind() == std::io::ErrorKind::AlreadyExists => Ok(()),
        Err(e) => Err(e),
    }
}

fn main() {
    let args = hahanote_editor_lib::Args::parse();

    if let Some(file) = &args.file {
        ensure_file_exists(file).expect("Failed to create file");
    }

    if let Some(config) = &args.config {
        ensure_file_exists(config).expect("Failed to create config file");
    }

    hahanote_editor_lib::run(args);
}
