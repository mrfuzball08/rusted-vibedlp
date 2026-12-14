param([switch]$YtDlp, [switch]$FFmpeg, [switch]$Node)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Receive-VerifiedFile($Uri, $Hash, $Destination) {
    if ($Hash -notmatch '\A[0-9a-f]{64}\z') { throw 'No se encontro un SHA-256 valido.' }
    Invoke-WebRequest -UseBasicParsing -Uri $Uri -OutFile $Destination -TimeoutSec 180
    if ((Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash -ne $Hash) {
        throw "SHA-256 incorrecto: $Uri"
    }
}

function Install-File($Source, $Destination) {
    if ([IO.File]::Exists($Destination)) {
        [IO.File]::Replace($Source, $Destination, ($Source + '.previous'))
    } else {
        [IO.File]::Move($Source, $Destination)
    }
}

function Copy-ZipMember($Archive, $Pattern, $Destination) {
    $members = @($Archive.Entries | Where-Object { $_.FullName -like $Pattern })
    if ($members.Count -ne 1) { throw "Archivo ausente o duplicado: $Pattern" }
    [IO.Compression.ZipFileExtensions]::ExtractToFile($members[0], $Destination)
}

if (!$YtDlp -and !$FFmpeg -and !$Node) { exit 0 }

$tools = Join-Path $PSScriptRoot 'tools'
$null = New-Item -ItemType Directory -Force -Path $tools
$lock = $null
$work = $null
try {
    try {
        $lock = [IO.File]::Open((Join-Path $tools '.install.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
    } catch [IO.IOException] {
        throw 'Ya hay una instalacion de herramientas en curso o no se puede abrir su carpeta.'
    }
    $work = Join-Path $tools ([Guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $work

    if ($YtDlp) {
        $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/yt-dlp/yt-dlp/releases/latest' -Headers @{
            'User-Agent' = 'VibeDLP'
            'Accept' = 'application/vnd.github+json'
        } -TimeoutSec 30
        $tag = $release.tag_name
        $assets = @($release.assets | Where-Object { $_.name -ceq 'yt-dlp.exe' })
        if ($tag -notmatch '\A\d{4}\.\d{2}\.\d{2}\z' -or $assets.Count -ne 1 -or
            $assets[0].digest -notmatch '\Asha256:([0-9a-f]{64})\z') {
            throw 'GitHub no proporciono una version estable de yt-dlp con SHA-256.'
        }
        $hash = $assets[0].digest.Substring(7)
        $target = Join-Path $tools 'yt-dlp.exe'
        if (!(Test-Path -LiteralPath $target -PathType Leaf) -or
            (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne $hash) {
            $file = Join-Path $work 'yt-dlp.exe'
            Receive-VerifiedFile "https://github.com/yt-dlp/yt-dlp/releases/download/$tag/yt-dlp.exe" $hash $file
            Install-File $file $target
        }
    }

    $target = Join-Path $tools 'ffmpeg'
    $haveFFmpeg = [IO.File]::Exists((Join-Path $target 'ffmpeg.exe')) -and
        [IO.File]::Exists((Join-Path $target 'ffprobe.exe'))
    if ($FFmpeg -and !$haveFFmpeg) {
        $uri = 'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip'
        $hash = (Invoke-WebRequest -UseBasicParsing -Uri ($uri + '.sha256') -TimeoutSec 30).Content.Trim()
        $zip = Join-Path $work 'ffmpeg.zip'
        Receive-VerifiedFile $uri $hash $zip
        $incoming = Join-Path $work 'ffmpeg'
        $null = New-Item -ItemType Directory -Path $incoming
        $archive = [IO.Compression.ZipFile]::OpenRead($zip)
        try {
            foreach ($program in 'ffmpeg.exe', 'ffprobe.exe') {
                Copy-ZipMember $archive "ffmpeg-*-essentials_build/bin/$program" (Join-Path $incoming $program)
            }
        } finally {
            $archive.Dispose()
        }
        $backup = Join-Path $work 'previous-ffmpeg'
        if ([IO.Directory]::Exists($target)) { [IO.Directory]::Move($target, $backup) }
        try {
            [IO.Directory]::Move($incoming, $target)
        } catch {
            if ([IO.Directory]::Exists($backup)) {
                try {
                    [IO.Directory]::Move($backup, $target)
                } catch {
                    $work = $null
                    throw "No se pudo restaurar FFmpeg. La copia anterior se conserva en $backup."
                }
            }
            throw
        }
    }

    if ($Node) {
        $name = 'node-v24.24.0-win-x64'
        $zip = Join-Path $work 'node.zip'
        Receive-VerifiedFile "https://nodejs.org/dist/v24.24.0/$name.zip" `
            '97cde0e6f2bfc44422cdb37ea507ca06f257b8bd70852ee532d44684e46561fc' $zip
        $file = Join-Path $work 'node.exe'
        $license = Join-Path $work 'node-license.txt'
        $archive = [IO.Compression.ZipFile]::OpenRead($zip)
        try {
            Copy-ZipMember $archive "$name/node.exe" $file
            Copy-ZipMember $archive "$name/LICENSE" $license
        } finally {
            $archive.Dispose()
        }
        Install-File $license (Join-Path $tools 'node-license.txt')
        Install-File $file (Join-Path $tools 'node.exe')
    }
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
} finally {
    if ($work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
    if ($lock) { $lock.Dispose() }
}
exit 0
