# Builds a single self-contained Windows .exe at export/GoGoKartRacer.exe.
#
#   powershell -ExecutionPolicy Bypass -File tools/build_windows.ps1 [-Godot <path to Godot console exe>]
#
# The game is pure GDScript, so the standard (non-.NET) Windows export template works even
# when the editor is the .NET build, which would otherwise look for .NET templates. The
# script points the preset at the installed standard template for the duration of the
# export, then restores export_presets.cfg, so no machine-specific paths get committed.
param(
	[string]$Godot = "",
	[string]$Version = "4.7.2.stable"
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

if (-not $Godot) {
	$cmd = Get-Command godot*console* -ErrorAction SilentlyContinue | Select-Object -First 1
	if ($cmd) { $Godot = $cmd.Source }
	else {
		$Godot = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "Godot*console.exe" -ErrorAction SilentlyContinue |
			Select-Object -First 1 -ExpandProperty FullName
	}
}
if (-not $Godot -or -not (Test-Path $Godot)) { throw "Godot console executable not found; pass -Godot <path>." }

$tpl = Join-Path $env:APPDATA "Godot\export_templates\$Version"
$release = Join-Path $tpl "windows_release_x86_64.exe"
$debug = Join-Path $tpl "windows_debug_x86_64.exe"
if (-not (Test-Path $release)) { throw "Windows export template not found at $release. Install the $Version export templates from the Godot editor (Editor > Manage Export Templates)." }

$presets = Join-Path $root "export_presets.cfg"
$original = [IO.File]::ReadAllText($presets)
$utf8 = New-Object System.Text.UTF8Encoding($false)
try {
	$patched = $original.Replace('custom_template/debug=""', "custom_template/debug=`"$($debug.Replace('\', '/'))`"").
		Replace('custom_template/release=""', "custom_template/release=`"$($release.Replace('\', '/'))`"")
	[IO.File]::WriteAllText($presets, $patched, $utf8)
	New-Item -ItemType Directory -Force (Join-Path $root "export") | Out-Null
	& $Godot --headless --path $root --import | Out-Null
	& $Godot --headless --path $root --export-release "Windows Desktop" "export/GoGoKartRacer.exe"
	if ($LASTEXITCODE -ne 0) { throw "Export failed with exit code $LASTEXITCODE" }
}
finally {
	[IO.File]::WriteAllText($presets, $original, $utf8)
}
$exe = Get-Item (Join-Path $root "export/GoGoKartRacer.exe")
"Built {0} ({1:N0} MB)" -f $exe.FullName, ($exe.Length / 1MB)
