; The Windows installer; package.py calls it with /DVersion, /DPrograms and /DLicenses.
; It has its own AppId, folder and name, so it never touches the Rust ams-term. The folder and the
; shortcut are those of install.ps1. Settings (%APPDATA%\ams-term-blood) stay when it is removed.
#define Name "ams-term (Blood)"

[Setup]
AppId={{6E0D3C52-1B7F-4E9A-9C35-2A7D84F1B6C0}
AppName={#Name}
AppVersion={#Version}
AppPublisher=msalexms
AppPublisherURL=https://github.com/msalexms/ams-term-blood
DefaultDirName={localappdata}\Programs\ams-term-blood
PrivilegesRequired=lowest
DisableDirPage=yes
DisableProgramGroupPage=yes
SetupIconFile=..\icon.ico
UninstallDisplayIcon={app}\ams-term.exe
UninstallDisplayName={#Name}
Compression=lzma2/ultra64
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
WizardStyle=modern
; Asks the windows that use these files, and only those, to close before replacing them.
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[Files]
Source: "{#Programs}\ams-term.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Programs}\ams-term-ssh.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Programs}\ams-term-mcp.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Programs}\ams-term-edit.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\assets\OpenMono-Regular.ttf"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\assets\ams-term-oblique.ttf"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Licenses}\*"; DestDir: "{app}\licenses"; Flags: ignoreversion

[Icons]
Name: "{userprograms}\{#Name}"; Filename: "{app}\ams-term.exe"; WorkingDir: "{%USERPROFILE}"
Name: "{userdesktop}\{#Name}"; Filename: "{app}\ams-term.exe"; WorkingDir: "{%USERPROFILE}"; Tasks: desktopicon

[Run]
Filename: "{app}\ams-term.exe"; Description: "{cm:LaunchProgram,{#Name}}"; Flags: nowait postinstall skipifsilent
