#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
if ([Environment]::OSVersion.Platform -ne 'Win32NT' -or -not [Environment]::Is64BitOperatingSystem) {
    throw 'Building Observer Xray requires 64-bit Windows.'
}
if (-not (Get-Command gcc -ErrorAction SilentlyContinue)) {
    throw 'Install the MSYS2 UCRT64 GCC toolchain and add its bin directory to PATH.'
}
$target = & gcc -dumpmachine
if ($LASTEXITCODE -ne 0 -or $target -notmatch '^x86_64-w64-mingw32$') {
    throw 'A Windows x64 MinGW-w64 GCC toolchain is required.'
}
$deps = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Installer\dependencies.json') -Raw | ConvertFrom-Json
$buildDir = Join-Path $PSScriptRoot '.build'
New-Item -ItemType Directory -Path $buildDir -Force | Out-Null
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Get-Dependency($Dependency, [string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) {
        Write-Host "Downloading $([IO.Path]::GetFileName($Path))"
        try { Invoke-WebRequest -Uri $Dependency.url -OutFile $Path -UseBasicParsing }
        catch {
            if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path }
            throw
        }
    }
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Dependency.sha256) {
        Remove-Item -LiteralPath $Path
        throw "Dependency SHA-256 mismatch: $Path"
    }
}

$ueZip = Join-Path $buildDir "UE4SS-$($deps.ue4ss.version).zip"
Get-Dependency $deps.ue4ss $ueZip
$ueDir = Join-Path $buildDir 'ue4ss'
$packageStamp = Join-Path $ueDir '.package-sha256'
if (-not (Test-Path -LiteralPath $packageStamp) -or
    (Get-Content -LiteralPath $packageStamp -Raw).Trim() -ne $deps.ue4ss.sha256 -or
    -not (Test-Path -LiteralPath (Join-Path $ueDir 'ue4ss\UE4SS.dll')) -or
    -not (Test-Path -LiteralPath (Join-Path $ueDir 'dwmapi.dll'))) {
    Expand-Archive -LiteralPath $ueZip -DestinationPath $ueDir -Force
    [IO.File]::WriteAllText($packageStamp, $deps.ue4ss.sha256, [Text.Encoding]::ASCII)
}
foreach ($entry in @(@('ue4ss\UE4SS.dll', $deps.ue4ss.dllSha256), @('dwmapi.dll', $deps.ue4ss.proxySha256))) {
    if ((Get-FileHash -LiteralPath (Join-Path $ueDir $entry[0]) -Algorithm SHA256).Hash -ne $entry[1]) {
        throw "Unexpected UE4SS payload: $($entry[0])"
    }
}

$innoInstaller = Join-Path $buildDir "innosetup-$($deps.inno.version).exe"
Get-Dependency $deps.inno $innoInstaller
$innoDir = Join-Path $buildDir "inno-$($deps.inno.version)"
$iscc = Join-Path $innoDir 'ISCC.exe'
if (-not (Test-Path -LiteralPath $iscc)) {
    $arguments = @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', '/CURRENTUSER', '/PORTABLE=1', ('/DIR="{0}"' -f $innoDir))
    $process = Start-Process -FilePath $innoInstaller -ArgumentList $arguments -WindowStyle Hidden -Wait -PassThru
    if ($process.ExitCode -ne 0) { throw "Inno Setup extraction failed: $($process.ExitCode)" }
}
& (Join-Path $PSScriptRoot 'Native\Build.ps1')
& $iscc ('/DLoaderHash=' + $deps.ue4ss.dllSha256) ('/DProxyHash=' + $deps.ue4ss.proxySha256) (Join-Path $PSScriptRoot 'Installer\ObserverXray.iss')
if ($LASTEXITCODE -ne 0) { throw 'Installer build failed.' }
$installer = Join-Path $PSScriptRoot 'dist\ObserverXraySetup.exe'
$hash = (Get-FileHash -LiteralPath $installer -Algorithm SHA256).Hash.ToLowerInvariant()
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'dist\ObserverXraySetup.exe.sha256'), "$hash  ObserverXraySetup.exe`n", [Text.Encoding]::ASCII)
Write-Host "Built $installer"
