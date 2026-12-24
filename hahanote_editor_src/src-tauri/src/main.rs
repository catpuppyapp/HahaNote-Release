// Prevents additional console window on Windows in release, DO NOT REMOVE!!
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use clap::Parser;

fn main() {
    let args = hahanote_editor_lib::Args::parse();

    hahanote_editor_lib::run(args);
}
