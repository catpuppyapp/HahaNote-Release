import { LogicalSize } from "@tauri-apps/api/dpi";
import { getCurrentWindow } from "@tauri-apps/api/window";
import { initLanguage } from "../i18n.js"
import config from '../config/config.js';

export async function initAfterConfigReady() {
  await restoreWindow();
  await initLanguage();
}

// call after config ready
async function restoreWindow() {
  if (config.maximized) {
    await getCurrentWindow().maximize();
  } else if (config.width && config.height) {
    await getCurrentWindow().setSize(
      new LogicalSize(config.width, config.height)
    );
  }
}
