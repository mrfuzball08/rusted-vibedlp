use std::{env, os::windows::process::CommandExt, path::PathBuf, process::Command, thread};

use crate::{AppWindow, download::Tools, show_tools};
use slint::ComponentHandle;

fn helper_path() -> Option<PathBuf> {
    let executable = env::current_exe().ok()?;
    let helper = executable.parent()?.join("install-tools.ps1");
    helper.is_file().then_some(helper)
}

pub fn show_status(ui: &AppWindow, tools: &Tools) {
    let helper = helper_path();
    let managed = helper.is_some();
    let javascript_ready = managed && tools.javascript_ready();
    ui.set_managed_tools(managed);
    ui.set_javascript_ready(javascript_ready);
    ui.set_can_update_engine(
        managed
            && tools.yt_dlp.as_ref().is_some_and(|engine| {
                let root = helper.as_ref().and_then(|path| path.parent());
                root.is_some_and(|root| {
                    engine == &root.join("tools/yt-dlp.exe") || engine == &root.join("yt-dlp.exe")
                })
            }),
    );
}

pub fn bind(ui: &AppWindow) {
    ui.on_manage_tools({
        let weak = ui.as_weak();
        move |update| {
            let (Some(ui), Some(helper)) = (weak.upgrade(), helper_path()) else {
                return;
            };
            if ui.get_busy() || ui.get_tools_busy() || update && !ui.get_can_update_engine() {
                return;
            }
            let Some(system_root) = env::var_os("SystemRoot") else {
                ui.set_tools_error(true);
                ui.set_tools_message("No se encontró Windows PowerShell.".into());
                return;
            };
            let powershell =
                PathBuf::from(system_root).join("System32/WindowsPowerShell/v1.0/powershell.exe");
            let mut args = Vec::new();
            if update || !ui.get_engine_ready() {
                args.push("-YtDlp");
            }
            if !update && !ui.get_ffmpeg_ready() {
                args.push("-FFmpeg");
            }
            if !update && !ui.get_javascript_ready() {
                args.push("-Node");
            }
            if args.is_empty() {
                return;
            }

            ui.set_tools_busy(true);
            ui.set_tools_error(false);
            ui.set_tools_message(if update {
                "Buscando una actualización de yt-dlp…".into()
            } else {
                "Descargando las herramientas que faltan…".into()
            });

            let weak = weak.clone();
            let worker = thread::Builder::new()
                .name("windows-tools".into())
                .spawn(move || {
                    let result = Command::new(powershell)
                        .args([
                            "-NoLogo",
                            "-NoProfile",
                            "-NonInteractive",
                            "-ExecutionPolicy",
                            "Bypass",
                            "-File",
                        ])
                        .arg(helper)
                        .args(args)
                        .creation_flags(0x0800_0000)
                        .output();
                    let (success, message) = match result {
                        Ok(output) if output.status.success() => (
                            true,
                            if update {
                                "yt-dlp está al día.".to_owned()
                            } else {
                                "Las herramientas están listas.".to_owned()
                            },
                        ),
                        Ok(output) => {
                            let stderr = String::from_utf8_lossy(&output.stderr);
                            let detail = stderr
                                .lines()
                                .find(|line| !line.trim().is_empty())
                                .unwrap_or("Intenta de nuevo.");
                            (
                                false,
                                format!("No se pudieron preparar las herramientas. {detail}"),
                            )
                        }
                        Err(error) => (false, format!("No se pudo iniciar PowerShell. {error}")),
                    };
                    let _ = weak.upgrade_in_event_loop(move |ui| {
                        ui.set_tools_busy(false);
                        show_tools(&ui, &Tools::detect());
                        ui.set_tools_error(!success);
                        ui.set_tools_message(message.into());
                        if success && ui.get_javascript_ready() {
                            ui.set_youtube_setup(false);
                        }
                    });
                });
            if let Err(error) = worker {
                ui.set_tools_busy(false);
                ui.set_tools_error(true);
                ui.set_tools_message(format!("No se pudo preparar la instalación. {error}").into());
            }
        }
    });
}
