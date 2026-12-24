use clap::Parser;
use tauri::Manager;

#[derive(Parser, Debug, Clone, serde::Serialize)]
pub struct Args {
    #[arg(short, long)]
    pub file: Option<String>,

    #[arg(short, long)]
    pub config: Option<String>,
}

#[tauri::command]
fn get_launch_args(args: tauri::State<'_, Args>) -> Args {
    args.inner().clone()
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run(args: Args) {
    tauri::Builder::default()
        .manage(args)
        .invoke_handler(tauri::generate_handler![
            get_launch_args
        ])
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_fs::init())
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
