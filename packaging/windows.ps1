$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Set-Location (Join-Path $PSScriptRoot '..')
$version = python packaging/package.py version
$stage = Join-Path $PWD 'dist/windows'
New-Item -ItemType Directory -Force "$stage/bin", 'dist/packages' | Out-Null
# Avoid requiring a separate Visual C++ redistributable for the Rust executable.
$env:RUSTFLAGS = "$env:RUSTFLAGS -C target-feature=+crt-static"
cargo test --release --locked
cargo build --locked --release
Copy-Item target/release/vibedlp.exe "$stage/bin"
magick -background none ui/icons/brand.svg -define icon:auto-resize=256,128,64,48,32,16 "$stage/vibedlp.ico"

$iscc = Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'
$arguments = @("/DVersion=$version", "/DStage=$stage")
if ($env:VIBEDLP_WINDOWS_SIGN -eq 'true') {
    # Artifact Signing authenticates with the Azure federated identity from the workflow.
    foreach ($name in @('WINDOWS_SIGNTOOL', 'WINDOWS_SIGN_DLL', 'WINDOWS_SIGN_METADATA')) {
        if (-not [Environment]::GetEnvironmentVariable($name)) { throw "Falta $name." }
    }
    $sign = @('sign', '/fd', 'SHA256', '/tr', 'http://timestamp.acs.microsoft.com', '/td', 'SHA256',
              '/dlib', $env:WINDOWS_SIGN_DLL, '/dmdf', $env:WINDOWS_SIGN_METADATA)
    & $env:WINDOWS_SIGNTOOL @sign "$stage/bin/vibedlp.exe"
    & $env:WINDOWS_SIGNTOOL verify /pa "$stage/bin/vibedlp.exe"
    # Inno replaces $q with a quote and $f with the file to sign.
    $command = '/Srelease=$q' + $env:WINDOWS_SIGNTOOL + '$q sign /fd SHA256 /tr http://timestamp.acs.microsoft.com /td SHA256 /dlib $q' +
        $env:WINDOWS_SIGN_DLL + '$q /dmdf $q' + $env:WINDOWS_SIGN_METADATA + '$q $f'
    $arguments += @('/DSigned', $command)
}
& $iscc @arguments packaging/windows.iss
if ($env:VIBEDLP_WINDOWS_SIGN -eq 'true') {
    & $env:WINDOWS_SIGNTOOL verify /pa "dist/packages/VibeDLP-$version-windows-x64-setup.exe"
}
