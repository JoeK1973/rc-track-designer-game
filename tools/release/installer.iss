; Makes the installer (Setup.exe) from a built release, with Inno Setup 6 on Windows:
;
;   ISCC.exe /DVersion=0.31.0 /DGame=<the game's unzipped folder> /O<output folder> tools\release\installer.iss
;
; GitHub Actions runs this (.github/workflows/release.yml). It writes
; <The-Game's-Name>-Setup.exe.
;
; Installs for one person, with no administrator password. It has to go somewhere the
; game can write to: scripts/program_update.gd replaces the program in its own folder.

#ifndef Version
  #error Give the version: /DVersion=0.31.0
#endif
#ifndef Game
  #error Give the folder holding the game: /DGame=...
#endif

#define Root AddBackslash(SourcePath) + "..\..\"
; The name players see, and the game's settings folder in %APPDATA%\Godot\app_userdata.
#define Name ReadIni(Root + "export_presets.cfg", "preset.0.options", "application/product_name")
#define UserFolder ReadIni(Root + "project.godot", "application", "config/name")
#if Name == "" || UserFolder == ""
  #error The name is missing from export_presets.cfg or project.godot
#endif
; As in tools/release/build_release.py: updates look for it, so it never changes.
#define Exe "RC Track Sim.exe"

[Setup]
; Windows knows the game by this: never change it, or a new installer would put a second copy beside the old one.
#ifdef Test
AppId=RCTrackDesignerInstallerTest
#else
AppId=RCTrackDesigner
#endif
AppName={#Name}
AppVersion={#Version}
; Without the version, which goes out of date when the game updates itself.
AppVerName={#Name}
AppPublisher={#Name}
AppPublisherURL=https://github.com/JoeK1973/rc-track-sim-godot
PrivilegesRequired=lowest
DefaultDirName={autopf}\{#Name}
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\{#Exe}
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
Compression=lzma2/normal
WizardStyle=modern
OutputBaseFilename={#StringChange(Name, " ", "-")}-Setup

[Tasks]
Name: desktopicon; Description: "{cm:CreateDesktopIcon}"

[InstallDelete]
; An update downloaded earlier would be used instead of what's installed here (scripts/boot.gd).
Type: files; Name: "{userappdata}\Godot\app_userdata\{#UserFolder}\updates\game.pck"
Type: files; Name: "{userappdata}\Godot\app_userdata\{#UserFolder}\updates\tracks.pck"
Type: files; Name: "{userappdata}\Godot\app_userdata\{#UserFolder}\updates\state.json"

[Files]
Source: "{#Game}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{autoprograms}\{#Name}"; Filename: "{app}\{#Exe}"
Name: "{autodesktop}\{#Name}"; Filename: "{app}\{#Exe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#Exe}"; Description: "{cm:LaunchProgram,{#StringChange(Name, '&', '&&')}}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; Files a later update brought, which this installer doesn't know about. The player's
; settings, replays and liveries are elsewhere, and stay.
Type: files; Name: "{app}\*.pck"
Type: files; Name: "{app}\*.dll"
Type: files; Name: "{app}\*.new"
Type: files; Name: "{app}\*.old"
Type: files; Name: "{app}\licences\*"
Type: dirifempty; Name: "{app}\licences"
Type: dirifempty; Name: "{app}"

[Code]
// Windows can't delete a program that's running, and Inno Setup would say nothing about what
// it had to leave. (Installing over a running game is dealt with: it offers to close it.)
function GameIsOpen: Boolean;
var
  F: TFileStream;
begin
  Result := False;
  if not FileExists(ExpandConstant('{app}\{#Exe}')) then
    Exit;
  try
    F := TFileStream.Create(ExpandConstant('{app}\{#Exe}'), fmOpenReadWrite or fmShareExclusive);
    F.Free;
  except
    Result := True;
  end;
end;

function InitializeUninstall: Boolean;
begin
  Result := True;
  while Result and GameIsOpen do
    Result := SuppressibleMsgBox('{#Name} is still open. Close it, then click Retry.', mbError, MB_RETRYCANCEL, IDCANCEL) = IDRETRY;
end;
