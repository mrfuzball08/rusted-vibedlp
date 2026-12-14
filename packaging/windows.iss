#define AppName "VibeDLP"

[Setup]
AppId=io.github.mrfuzball08.VibeDLP
AppName={#AppName}
AppVersion={#Version}
AppPublisher=VibeDLP
AppPublisherURL=https://github.com/mrfuzball08/rusted-vibedlp
DefaultDirName={localappdata}\Programs\VibeDLP
DefaultGroupName=VibeDLP
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64
MinVersion=10.0
LicenseFile=..\LICENSE
SetupIconFile={#Stage}\vibedlp.ico
UninstallDisplayIcon={app}\vibedlp.ico
OutputDir=..\dist\packages
OutputBaseFilename=VibeDLP-{#Version}-windows-x64-setup
Compression=lzma2
SolidCompression=yes
#ifdef Signed
SignTool=release
SignedUninstaller=yes
#endif

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Files]
Source: "{#Stage}\bin\vibedlp.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "install-tools.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\vibedlp.ico"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}\licenses"; Flags: ignoreversion

[Icons]
Name: "{group}\VibeDLP"; Filename: "{app}\vibedlp.exe"; IconFilename: "{app}\vibedlp.ico"

[Run]
Filename: "{app}\vibedlp.exe"; Description: "Abrir VibeDLP"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: files; Name: "{app}\tools\yt-dlp.exe"
Type: files; Name: "{app}\tools\node.exe"
Type: files; Name: "{app}\tools\node-license.txt"
Type: files; Name: "{app}\tools\ffmpeg\ffmpeg.exe"
Type: files; Name: "{app}\tools\ffmpeg\ffprobe.exe"
Type: files; Name: "{app}\tools\.install.lock"
Type: dirifempty; Name: "{app}\tools\ffmpeg"
Type: dirifempty; Name: "{app}\tools"
