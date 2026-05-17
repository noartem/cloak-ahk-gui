$originalLocation = Get-Location
Set-Location -Path $PSScriptRoot

$startup = [Environment]::GetFolderPath('Startup')

$legacyStartupPath = Join-Path $startup 'cloak tray.lnk'
if (Test-Path $legacyStartupPath) {
    Remove-Item $legacyStartupPath
}

$startupPath = Join-Path $startup 'cloak.lnk'
if (Test-Path $startupPath) {
    Remove-Item $startupPath
}


Set-Location -Path $originalLocation
