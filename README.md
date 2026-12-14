# VibeDLP

Aplicación de escritorio en Rust y Slint para descargar video, audio y listas de reproducción con yt-dlp. La interfaz está en español y admite Linux, macOS y Windows.

## Requisitos

- Rust 1.92 o posterior para compilar. En Windows usa la cadena de herramientas de Rust para MSVC con las herramientas de compilación de Visual Studio. En macOS, instala las herramientas de línea de comandos de Xcode.
- En Linux necesitas un enlazador de C para compilar. La interfaz usa la biblioteca Fontconfig del sistema en tiempo de ejecución. El selector de carpetas usa XDG Desktop Portal con un backend de escritorio o Zenity.
- Instala una versión actual de [yt-dlp](https://github.com/yt-dlp/yt-dlp/wiki/Installation) y coloca el ejecutable en el `PATH` o junto al binario de VibeDLP.
- Instala [FFmpeg y FFprobe](https://ffmpeg.org/download.html) en el mismo directorio, en el `PATH` o junto al binario de VibeDLP. FFmpeg es necesario para extraer audio, elegir el contenedor de video y combinar pistas. Si falta, el modo de video automático busca un formato que ya incluya audio.
- Para usar una compilación manual con enlaces de YouTube, instala EJS y un motor JavaScript compatible. VibeDLP admite el Deno que usa yt-dlp por defecto y habilita Node.js si lo detecta. Consulta las opciones en la [guía de yt-dlp para YouTube](https://github.com/yt-dlp/yt-dlp/wiki/EJS).

## Ejecutar

```sh
cargo run --locked
```

Para generar un binario optimizado en el sistema donde lo vas a usar, ejecuta `cargo build --release --locked`. El binario queda en `target/release/vibedlp` en Linux y macOS, o `target\release\vibedlp.exe` en Windows.

Si especificas una plataforma con `--target`, Cargo guarda el binario en `target/<plataforma>/release/`. Usa `dist/` para los paquetes e instaladores que prepares para distribuir. Git ignora ambos directorios. Si personalizas la salida de Cargo, colócala dentro de uno de ellos o fuera del repositorio.

## Uso

1. Pega el enlace y elige **Video** o **Audio** en **Tipo de descarga**. En **Formato y calidad**, selecciona el perfil de salida. Las resoluciones de video limitan la altura de las pistas disponibles. Las tasas de MP3 se aplican cuando yt-dlp convierte el audio.
2. Activa **Descargar lista completa** para procesar todos los elementos con el formato elegido. Si pegas un enlace directo a una lista con la casilla desactivada, se procesa solo el primer elemento.
3. Pulsa **Descargar**. Durante la transferencia verás el progreso del archivo en curso. Al terminar puedes abrir la carpeta de destino.

El icono de la esquina superior derecha abre **Configuración**, donde puedes seleccionar otra carpeta o restaurar la carpeta de descargas del sistema. También puedes cambiar entre Ayu Dark · Gris, Catppuccin Mocha, Nord y Dracula. La carpeta y el tema se conservan al cerrar la aplicación.

## Instalar una versión publicada

Descarga el instalador de tu plataforma en [GitHub Releases](https://github.com/mrfuzball08/rusted-vibedlp/releases). Cada versión incluye `SHA256SUMS` para verificar las descargas.

| Sistema | Instalación |
| --- | --- |
| Windows 10/11 x64 | Abre el instalador `.exe` y sigue el asistente. VibeDLP aparecerá en Inicio. Al abrirlo, usa **Descargar herramientas faltantes** si la app detecta que necesita alguna. |
| macOS 13 o posterior | Abre el `.dmg` de Intel (`x86_64`) o Apple Silicon (`arm64`) y arrastra VibeDLP a Aplicaciones. |
| Ubuntu 24.04 o 26.04 LTS x64 | `sudo apt install ./vibedlp_VERSION-1_amd64.deb` |
| Fedora 44 o 45 x64 | `sudo dnf install ./vibedlp-VERSION-1.fc44.x86_64.rpm` |
| Arch Linux x64 | `sudo pacman -U ./vibedlp-VERSION-1-x86_64.pkg.tar.zst` en un sistema actualizado. |
| Flatpak x64 | `flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo`, seguido de `flatpak install --user ./VibeDLP-VERSION-linux-x86_64.flatpak`. |

Sustituye `VERSION` por la versión del archivo descargado. APT, DNF y pacman resuelven las dependencias de sus repositorios. En Ubuntu, comprueba que Universe está habilitado. Los paquetes nativos usan el yt-dlp de la distribución, por lo que la compatibilidad con sitios concretos depende de su versión. macOS y Flatpak incluyen sus propias herramientas.

En Windows, VibeDLP detecta las herramientas que ya tienes. Si falta alguna, puede descargar el yt-dlp oficial con EJS, FFmpeg y FFprobe de Gyan, y Node.js de su sitio oficial. VibeDLP guarda estas herramientas en su carpeta y verifica su SHA-256 antes de instalarlas. En **Configuración → Herramientas** puedes actualizar el yt-dlp administrado por VibeDLP de forma independiente.

Abre VibeDLP desde el menú de aplicaciones o ejecuta `flatpak run io.github.mrfuzball08.VibeDLP`. Para actualizar, instala la versión nueva con el mismo gestor. El tema y la carpeta configurada se conservan. Para desinstalar usa el gestor con el que instalaste el paquete, el desinstalador de Windows o elimina `VibeDLP.app` en macOS. Las descargas quedan en su carpeta.

### Soporte opcional de YouTube

Para los formatos que requieren resolver desafíos de YouTube, yt-dlp usa [EJS y un motor JavaScript compatible](https://github.com/yt-dlp/yt-dlp/wiki/EJS). El Flatpak incluye EJS y Node.js. El instalador de macOS incluye EJS. VibeDLP permite que yt-dlp encuentre Deno si está disponible y habilita Node.js cuando lo detecta y el yt-dlp instalado admite esa opción. Arch resuelve los componentes transitivos de su paquete de yt-dlp.

## Construir instaladores

Usa [Build installers](https://github.com/mrfuzball08/rusted-vibedlp/actions/workflows/release.yml) para probar los siete instaladores en una ejecución manual. Selecciona `windows` o `macos` para probar solo esa plataforma. Los artefactos aparecen en el resumen de la ejecución.

Para publicar una versión, actualiza la versión en `Cargo.toml` y `Cargo.lock`, integra el cambio en `main` y publica la etiqueta correspondiente, por ejemplo `v0.1.0`. GitHub Actions valida la etiqueta, compila y prueba los paquetes, y publica la release con los instaladores, las fuentes y `SHA256SUMS` cuando todos los trabajos pasan.

Para compilar localmente, usa Rust 1.98 o posterior, Python 3.11 o posterior y las herramientas indicadas. Las recetas escriben en `dist/packages/`.

- **Linux nativo** con Docker o Podman. Ejecuta `bash packaging/linux/container.sh deb ubuntu:24.04`, `bash packaging/linux/container.sh rpm fedora:44` o `bash packaging/linux/container.sh arch archlinux:base-devel`. Con Podman, prefija el comando con `CONTAINER_ENGINE=podman`. Para reconstruir el paquete de Arch desde la release, coloca `PKGBUILD` y `vibedlp.tar.gz` en el mismo directorio y ejecuta `makepkg -s` como usuario normal.
- **Flatpak**. Instala Flatpak Builder y agrega Flathub. Instala `org.freedesktop.Platform//26.08`, `org.freedesktop.Sdk//26.08` y `org.freedesktop.Sdk.Extension.rust-stable//26.08` desde Flathub con `flatpak install --user`. Luego ejecuta `bash packaging/linux/flatpak.sh`.
- **Windows**. Instala Rust MSVC x64, Python 3.11 o posterior, ImageMagick e Inno Setup 6. Ejecuta `./packaging/windows.ps1` en PowerShell.
- **macOS**. Usa un Mac de la arquitectura de destino con herramientas de Xcode, Python 3.13.13, pkgconf e ImageMagick. Ejecuta `python3 packaging/package.py fetch ffmpeg lame opus`, `bash packaging/build-ffmpeg.sh dist/media/bin dist/media/licenses` y `bash packaging/macos.sh`.

### Firma de distribución

La compilación manual de GitHub Actions genera instaladores de prueba para ambas plataformas. Las releases indican el estado de firma. Windows puede mostrar un aviso de SmartScreen y macOS puede bloquear un paquete con firma ad hoc.

- **Windows**. Configura una identidad federada para [Azure Artifact Signing](https://learn.microsoft.com/en-us/azure/trusted-signing/how-to-signing-integrations). Define las variables `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `WINDOWS_SIGN_ENDPOINT`, `WINDOWS_SIGN_ACCOUNT` y `WINDOWS_SIGN_PROFILE`, y activa `WINDOWS_SIGN=true`.
- **macOS**. Define `APPLE_SIGN_IDENTITY`, `APPLE_NOTARY_KEY_ID` y `APPLE_NOTARY_ISSUER`. Guarda el certificado Developer ID Application en formato PKCS#12 y la clave de notarización codificados en Base64 como `APPLE_CERTIFICATE` y `APPLE_NOTARY_KEY`, y la contraseña como `APPLE_CERTIFICATE_PASSWORD`. Activa `MACOS_SIGN=true`. [Notarización de Apple](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

El código de VibeDLP se distribuye bajo [GPL-3.0-or-later](LICENSE). Los ejecutables incluidos tienen sus propios avisos de licencia. Cada release incluye un archivo con las fuentes correspondientes y las recetas de compilación.
