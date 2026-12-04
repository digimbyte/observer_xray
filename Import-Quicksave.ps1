param([string]$SaveName)
$ErrorActionPreference = 'Stop'
if (Get-Process -Name ObserverSystemRedux -ErrorAction SilentlyContinue) {
    throw 'Close Observer before importing a quicksave.'
}
$saveRoot = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'ObserverSystemRedux\Saved\SaveGames'
$quicksaves = @(Get-ChildItem -LiteralPath $saveRoot -Filter 'ObserverQuick_*.sav' -File | Sort-Object LastWriteTime -Descending)
if ($SaveName) {
    $selected = @($quicksaves | Where-Object Name -CEQ $SaveName)
    if ($selected.Count -ne 1) { throw 'Quicksave not found. Supply its ObserverQuick_*.sav filename.' }
    $source = $selected[0]
} else {
    if ($quicksaves.Count -eq 0) { throw 'No ObserverTools quicksaves found.' }
    $source = $quicksaves[0]
}
$profiles = @(Get-ChildItem -LiteralPath $saveRoot -Directory | Where-Object {
    $_.Name -match '^\d{17}$' -and @(Get-ChildItem -LiteralPath $_.FullName -Filter 'savegame_*.sav' -File).Count -gt 0
})
if ($profiles.Count -ne 1) { throw 'Cannot select a single Steam save profile. No files were changed.' }
for ($slot = 1; $slot -le 29; $slot++) {
    $destination = Join-Path $profiles[0].FullName "savegame_$slot.sav"
    if (-not (Test-Path -LiteralPath $destination)) {
        # File.Copy with overwrite=false refuses a race or an existing save.
        [IO.File]::Copy($source.FullName, $destination, $false)
        Write-Output "Imported $($source.Name) into empty slot $slot. Open Load Game to select its timestamp."
        return
    }
}
throw 'All manual slots are occupied. No saves were replaced. Free one slot in the game before importing.'
