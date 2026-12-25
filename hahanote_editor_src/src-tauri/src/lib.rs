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

#[tauri::command]
fn open_text_file(
    file_path: String,
    config_path: Option<String>,
) -> Result<(), String> {
    let executable = std::env::current_exe()
        .map_err(|e| e.to_string())?;

    let mut command = std::process::Command::new(executable);

    command.arg("-f").arg(file_path);

    if let Some(config_path) = config_path {
        command.arg("-c").arg(config_path);
    }

    command.spawn()
        .map(|_| ())
        .map_err(|e| e.to_string())
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run(args: Args) {
    tauri::Builder::default()
        .manage(args)
        .invoke_handler(tauri::generate_handler![
            get_launch_args,
            open_text_file
        ])
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_fs::init())
        .plugin(tauri_plugin_shell::init())
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
