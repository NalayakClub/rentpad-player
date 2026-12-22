; Installer for RentPad Player. Build with: iscc /DMyAppVersion=0.1.0 scripts\rentpad-player.iss
; Needs the app folder made by scripts/deploy-windows-msys2.sh at ..\app

#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif
#define MyAppName "RentPad Player"
#define MyAppExe "RentPadPlayer.exe"

[Setup]
AppId={{6E0B4C52-0F0E-4B7B-9B57-2C7F3A1D9E84}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher=RentPad
AppPublisherURL=https://rentpad.in
AppSupportURL=https://rentpad.in
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
DisableDirPage=no
; Installs for the current user, so Windows asks for no administrator password
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
ChangesAssociations=yes
CloseApplications=yes
LicenseFile=..\LICENSES\AGPL-3.0-only-OpenSSL.txt
OutputBaseFilename=RentPad-Player-Setup
OutputDir=..\installer
SetupIconFile=..\gui\rentpad.ico
UninstallDisplayIcon={app}\{#MyAppExe}
UninstallDisplayName={#MyAppName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[InstallDelete]
; Files from the version before, so an update never mixes the two
Type: filesandordirs; Name: "{app}\qml"

[Files]
Source: "..\app\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Registry]
; rentpad:// links: the Play button on rentpad.in opens the app through these
Root: HKA; Subkey: "Software\Classes\rentpad"; ValueType: string; ValueData: "URL:RentPad Player"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\rentpad"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKA; Subkey: "Software\Classes\rentpad\DefaultIcon"; ValueType: string; ValueData: "{app}\{#MyAppExe},0"
Root: HKA; Subkey: "Software\Classes\rentpad\shell\open\command"; ValueType: string; ValueData: """{app}\{#MyAppExe}"" ""%1"""

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExe}"
; For PCs where the normal renderer shows a blank window
Name: "{group}\{#MyAppName} (safe graphics)"; Filename: "{app}\{#MyAppExe}"; Parameters: "--opengl"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExe}"; Description: "{cm:LaunchProgram,{#MyAppName}}"; Flags: nowait postinstall skipifsilent
