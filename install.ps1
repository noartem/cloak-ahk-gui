$originalLocation = Get-Location
Set-Location -Path $PSScriptRoot

if (-not (Get-Command "cloak" -ErrorAction SilentlyContinue)) {
    throw "Cloak CLI is not installed or is not available in PATH."
}

$compilerPath = "C:\Program Files\AutoHotkey\Compiler\Ahk2Exe.exe"
$scriptPath = Join-Path $PSScriptRoot "cloak.ahk"
if (-not (Test-Path $scriptPath)) {
    throw "Missing $scriptPath"
}
$exePath = Join-Path $PSScriptRoot "cloak.exe"
if (Test-Path $exePath) {
    Remove-Item $exePath
}
$iconPath = Join-Path $PSScriptRoot 'cloak.ico'
if (-not (Test-Path $iconPath)) {
    throw "Missing $iconPath"
}

& $compilerPath /in $scriptPath /out $exePath /icon $iconPath

$shell = New-Object -ComObject WScript.Shell
$startup = [Environment]::GetFolderPath('Startup')

$legacyStartupPath = Join-Path $startup 'cloak tray.lnk'
if (Test-Path $legacyStartupPath) {
    Remove-Item $legacyStartupPath
}

$startupPath = Join-Path $startup 'cloak.lnk'
if (Test-Path $startupPath) {
    Remove-Item $startupPath
}
$shortcut = $shell.CreateShortcut($startupPath)
$shortcut.TargetPath = $exePath
$shortcut.WorkingDirectory = $PSScriptRoot
$shortcut.IconLocation = $iconPath
$shortcut.Arguments = ''
$shortcut.WindowStyle = 1
$shortcut.Description = 'Start Cloak Tray Helper'
$shortcut.Save()


Set-Location -Path $originalLocation
