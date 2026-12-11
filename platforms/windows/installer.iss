; Inno Setup Script for Zalvik Voice (Windows 10/11 x64) — GNU AGPL-3.0
#define AppName "Zalvik Voice"
#define AppVersion "1.0.0"
#define AppPublisher "Zalvik"
#define AppURL "https://zalvik-voice.vercel.app"
#define AppExeName "ZalvikVoice.exe"

[Setup]
AppId={{8E2C741A-9F3B-4A61-B9C4-2DD4BF60A5FA}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL={#AppURL}
DefaultDirName={autopf}\Zalvik Voice
DefaultGroupName={#AppName}
LicenseFile=..\..\LICENSE
OutputDir=..\..\dist
OutputBaseFilename=Zalvik-Voice-{#AppVersion}-win64-setup
SetupIconFile=..\..\assets\branding\windows\zalvik-voice.ico
WizardImageFile=..\..\assets\branding\installer\win-wizard-sidebar-164x314.bmp
WizardSmallImageFile=..\..\assets\branding\installer\win-wizard-header-150x57.bmp
Compression=lzma2
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\{#AppExeName}

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\..\dist\ZalvikVoice\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExeName}"; IconFilename: "{app}\assets\branding\windows\zalvik-voice.ico"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"; Tasks: desktopicon; IconFilename: "{app}\assets\branding\windows\zalvik-voice.ico"

[Run]
Filename: "{app}\{#AppExeName}"; Description: "Launch {#AppName}"; Flags: nowait postinstall skipifsilent
