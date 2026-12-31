; Cloudify installer, by weepingcloud
#define AppName "Cloudify"
#define AppVersion "0.20.0"
#define Publisher "weepingcloud"

[Setup]
AppId={{6B8F6D1E-4C0E-4F5A-9A57-3C1D0C10D0A1}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#Publisher}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
LicenseFile=..\LICENSE
OutputDir=..\dist
OutputBaseFilename=Cloudify-Setup-{#AppVersion}
Compression=lzma2/ultra64
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
UninstallDisplayName={#AppName}
UninstallDisplayIcon={app}\cloudify.exe
WizardStyle=modern
CloseApplications=no
RestartApplications=no
SetupIconFile=..\assets\cloud-music.ico

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; Flags: unchecked

[Files]
Source: "..\stage\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\NOTICE.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\fonts\GoogleSansFlex-OFL.txt"; DestDir: "{app}\fonts"; Flags: ignoreversion
Source: "..\fonts\MaterialIcons-LICENSE.txt"; DestDir: "{app}\fonts"; Flags: ignoreversion

[InstallDelete]
; its name up to 0.19
Type: files; Name: "{app}\cloud-music.exe"

[Registry]
; run on the power-saving (integrated) GPU: on laptops with two GPUs the cursor stutters when a
; light app is drawn on the discrete one and copied across. Windows Settings > Graphics shows it.
Root: HKCU; Subkey: "Software\Microsoft\DirectX\UserGpuPreferences"; ValueType: string; ValueName: "{app}\cloudify.exe"; ValueData: "GpuPreference=1;"; Flags: uninsdeletevalue

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\cloudify.exe"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\cloudify.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\cloudify.exe"; Description: "Launch {#AppName}"; Flags: nowait postinstall skipifsilent
; an update from inside the app opens it again
Filename: "{app}\cloudify.exe"; Flags: nowait; Check: WizardSilent

[UninstallDelete]
Type: filesandordirs; Name: "{localappdata}\Cloud Music\cache"

[Code]
// older versions keep running hidden in the tray and ignore the close request, which hangs the installer
function PrepareToInstall(var NeedsRestart: Boolean): String;
var R: Integer;
begin
  Exec('taskkill.exe', '/F /IM cloudify.exe', '', SW_HIDE, ewWaitUntilTerminated, R);
  Exec('taskkill.exe', '/F /IM cloud-music.exe', '', SW_HIDE, ewWaitUntilTerminated, R); // its name up to 0.19
  Sleep(500);
  Result := '';
end;
