#define ModDir "{app}\Tokio\Binaries\Win64\ue4ss\Mods\ObserverTools"
#define LoaderDir "{app}\Tokio\Binaries\Win64\ue4ss"
#define Win64Dir "{app}\Tokio\Binaries\Win64"
#define GameHash "111ef2dbd399e267c713fad398fd68b06ef1537155ca4ed6b8c07fe6fbdcfb49"

[Setup]
AppId={{DE9E588E-0898-495D-9183-2041C93CF72B}
AppName=Observer Xray
AppVersion=0.1.0
AppPublisher=digimbyte
AppPublisherURL=https://github.com/digimbyte/observer_xray
AppSupportURL=https://github.com/digimbyte/observer_xray/issues
AppUpdatesURL=https://github.com/digimbyte/observer_xray/releases
DefaultDirName={code:FindGame}
AppendDefaultDirName=no
DirExistsWarning=no
DisableDirPage=no
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
WizardStyle=modern dark includetitlebar
UninstallFilesDir={#ModDir}\Uninstall
UninstallDisplayName=Observer Xray
OutputDir=dist
OutputBaseFilename=ObserverXraySetup
Compression=lzma2
SolidCompression=yes
CloseApplications=no
RestartApplications=no
SetupMutex=ObserverXrayInstaller
SourceDir=..

[Files]
Source: "Scripts\*.lua"; DestDir: "{#ModDir}\Scripts"; Flags: ignoreversion
Source: "ObserverRender.dll"; DestDir: "{#ModDir}"; Flags: ignoreversion
Source: "ObserverRecovery.dll"; DestDir: "{#ModDir}"; Flags: ignoreversion
Source: "ObserverFireSword.dll"; DestDir: "{#ModDir}"; Flags: ignoreversion
Source: "Import-Quicksave.ps1"; DestDir: "{#ModDir}"; Flags: ignoreversion
Source: "LICENSE"; DestDir: "{#ModDir}"; Flags: ignoreversion
Source: "README.md"; DestDir: "{#ModDir}"; Flags: ignoreversion
; Shared loader files remain on uninstall because other mods can use them.
Source: ".build\ue4ss\dwmapi.dll"; DestDir: "{#Win64Dir}"; Flags: onlyifdoesntexist uninsneveruninstall
Source: ".build\ue4ss\ue4ss\UE4SS.dll"; DestDir: "{#LoaderDir}"; Flags: onlyifdoesntexist uninsneveruninstall
Source: ".build\ue4ss\ue4ss\LICENSE"; DestDir: "{#LoaderDir}"; Flags: onlyifdoesntexist uninsneveruninstall
Source: ".build\ue4ss\ue4ss\Mods\shared\UEHelpers\UEHelpers.lua"; DestDir: "{#LoaderDir}\Mods\shared\UEHelpers"; Flags: onlyifdoesntexist uninsneveruninstall
Source: "Installer\UE4SS-settings.ini"; DestDir: "{#LoaderDir}"; Flags: onlyifdoesntexist uninsneveruninstall
Source: "Installer\mods.txt"; DestDir: "{#LoaderDir}\Mods"; Flags: onlyifdoesntexist uninsneveruninstall

[Dirs]
Name: "{#ModDir}\Diagnostics"; Permissions: users-modify; Flags: uninsneveruninstall

[INI]
Filename: "{#LoaderDir}\UE4SS-settings.ini"; Section: "General"; Key: "EnableHotReloadSystem"; String: "0"
Filename: "{#LoaderDir}\UE4SS-settings.ini"; Section: "General"; Key: "EnableAutoReloadingLuaMods"; String: "0"
Filename: "{#LoaderDir}\UE4SS-settings.ini"; Section: "General"; Key: "bUseUObjectArrayCache"; String: "false"
Filename: "{#LoaderDir}\UE4SS-settings.ini"; Section: "General"; Key: "DefaultExecuteInGameThreadMethod"; String: "EngineTick"

[Messages]
SelectDirLabel3=Select your Observer: System Redux game folder.

[Code]
function IsGameFolder(const Path: String): Boolean;
begin
  Result := FileExists(AddBackslash(Path) + 'Tokio\Binaries\Win64\ObserverSystemRedux.exe');
end;

function FindGame(Param: String): String;
var
  Steam, Candidate, Line: String;
  Lines: TArrayOfString;
  I, P: Integer;
begin
  if not RegQueryStringValue(HKCU, 'Software\Valve\Steam', 'SteamPath', Steam) then
    if not RegQueryStringValue(HKLM32, 'Software\Valve\Steam', 'InstallPath', Steam) then
      Steam := ExpandConstant('{commonpf32}\Steam');
  Result := AddBackslash(Steam) + 'steamapps\common\Observer System Redux';
  if IsGameFolder(Result) then Exit;
  if LoadStringsFromFile(AddBackslash(Steam) + 'steamapps\libraryfolders.vdf', Lines) then
    for I := 0 to GetArrayLength(Lines) - 1 do begin
      Line := Trim(Lines[I]);
      if Pos('"path"', Line) = 1 then begin
        Delete(Line, 1, Length('"path"'));
        Line := Trim(Line);
        if Copy(Line, 1, 1) = '"' then begin
          Delete(Line, 1, 1);
          P := Pos('"', Line);
          if P > 0 then begin
            Candidate := Copy(Line, 1, P - 1);
            StringChangeEx(Candidate, '\\', '\', True);
            Candidate := AddBackslash(Candidate) + 'steamapps\common\Observer System Redux';
            if IsGameFolder(Candidate) then begin Result := Candidate; Exit; end;
          end;
        end;
      end;
    end;
end;

function GameRunning: Boolean;
var
  Locator, Service, Processes: Variant;
begin
  Locator := CreateOleObject('WbemScripting.SWbemLocator');
  Service := Locator.ConnectServer('.', 'root\cimv2');
  Processes := Service.ExecQuery('SELECT ProcessId FROM Win32_Process WHERE Name="ObserverSystemRedux.exe"');
  Result := Processes.Count > 0;
end;

function Conflict(const Path, ExpectedHash: String): Boolean;
begin
  Result := False;
  if FileExists(Path) then Result := CompareText(GetSHA256OfFile(Path), ExpectedHash) <> 0;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Base, Settings: String;
begin
  Result := '';
  try
    if GameRunning then begin Result := 'Close Observer: System Redux before installing.'; Exit; end;
    if not IsGameFolder(ExpandConstant('{app}')) then begin
      Result := 'Select the game folder containing Tokio\Binaries\Win64\ObserverSystemRedux.exe.'; Exit;
    end;
    Base := ExpandConstant('{#Win64Dir}');
    if Conflict(Base + '\ObserverSystemRedux.exe', '{#GameHash}') then begin
      Result := 'Unsupported game executable. This release supports the Windows Steam build 7368691.'; Exit;
    end;
    if Conflict(Base + '\dwmapi.dll', '{#ProxyHash}') or
       Conflict(Base + '\ue4ss\UE4SS.dll', '{#LoaderHash}') or
       FileExists(Base + '\UE4SS.dll') then begin
      Result := 'A different mod loader is installed. Resolve the loader conflict before installing Observer Xray.'; Exit;
    end;
    Settings := Base + '\ue4ss\UE4SS-settings.ini';
    if (Trim(GetIniString('Overrides', 'ModsFolderPath', '', Settings)) <> '') or
       (Trim(GetIniString('Overrides', 'ControllingModsTxt', '', Settings)) <> '') then
      Result := 'Custom UE4SS mod paths are configured. Restore the default mod paths before using this installer.';
  except
    Result := 'Could not check the installation: ' + GetExceptionMessage;
  end;
end;

procedure SetModEntry(const Enable: Boolean);
var
  Path, Entry: String;
  Lines, Updated: TArrayOfString;
  I, Count, P: Integer;
begin
  Path := ExpandConstant('{#LoaderDir}\Mods\mods.txt');
  if FileExists(Path) and not LoadStringsFromFile(Path, Lines) then
    RaiseException('Cannot read the UE4SS mod list.');
  SetArrayLength(Updated, GetArrayLength(Lines) + 1);
  Count := 0;
  for I := 0 to GetArrayLength(Lines) - 1 do begin
    P := Pos(':', Lines[I]);
    Entry := '';
    if P > 0 then Entry := Trim(Copy(Lines[I], 1, P - 1));
    if CompareText(Entry, 'ObserverTools') <> 0 then begin
      Updated[Count] := Lines[I]; Count := Count + 1;
    end;
  end;
  if Enable then begin Updated[Count] := 'ObserverTools : 1'; Count := Count + 1; end;
  SetArrayLength(Updated, Count);
  if not SaveStringsToFile(Path, Updated, False) then
    RaiseException('Cannot write the UE4SS mod list.');
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then SetModEntry(True);
end;

function InitializeUninstall: Boolean;
begin
  Result := False;
  try
    if GameRunning then MsgBox('Close Observer: System Redux before uninstalling.', mbError, MB_OK)
    else Result := True;
  except
    MsgBox('Could not check whether the game is running: ' + GetExceptionMessage, mbError, MB_OK);
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then SetModEntry(False);
end;
