# Spielt ein Update auf Windows durch. Aufruf: tools/update_test.ps1 <Ordner mit ProjektR.zip, version.json und ProjektR/ProjektR.pck>
# Ein lokaler Server bietet dieselbe .pck mit einem angehängten Byte als neueren Stand an.
param([string]$Release)
$ErrorActionPreference = "Stop"
$work = Join-Path ([IO.Path]::GetTempPath()) "projektr_update"
$logs = "$env:APPDATA/Godot/app_userdata/Projekt R/logs"
Remove-Item $work, $logs -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory "$work/server/latest/download", "$work/server/download/test" | Out-Null
Expand-Archive "$Release/ProjektR.zip" $work

$new = "$work/server/download/test/ProjektR.pck"
[IO.File]::WriteAllBytes($new, [IO.File]::ReadAllBytes((Resolve-Path "$Release/ProjektR/ProjektR.pck")) + [byte]0)
$hash = (Get-FileHash $new).Hash.ToLower()
$info = Get-Content "$Release/version.json" -Raw | ConvertFrom-Json
$info.build += 1
$info.tag = "test"
$info.sha256 = $hash
$info | ConvertTo-Json | Set-Content "$work/server/latest/download/version.json"

$server = Start-Process python -ArgumentList "-m", "http.server", "8123", "--bind", "127.0.0.1", "--directory", "$work/server" -PassThru -NoNewWindow
try {
	Start-Sleep 3
	$game = Start-Process "$work/ProjektR/ProjektR.exe" -ArgumentList "--headless", "--", "--update-from=http://127.0.0.1:8123/" -PassThru
	$pck = "$work/ProjektR/ProjektR.pck"
	$ok = $false
	for ($i = 0; $i -lt 60 -and -not $ok; $i++) {
		Start-Sleep 1
		# Erster Start beendet, zweiter läuft und hat sich gemeldet
		$starts = @(Get-ChildItem $logs -Filter *.log -ErrorAction SilentlyContinue | Select-String "Projekt R, Version").Count
		$ok = $game.HasExited -and $starts -ge 2 -and (Test-Path $pck) -and (Get-FileHash $pck).Hash.ToLower() -eq $hash
	}
	Start-Sleep 5
	$running = @(Get-Process ProjektR -ErrorAction SilentlyContinue).Count
	Get-ChildItem $logs, "$work/ProjektR" | Format-Table Name, Length
	Get-ChildItem $logs -Filter *.log | Get-Content
	$errors = Get-ChildItem $logs -Filter *.log | Select-String "SCRIPT ERROR"
	if (-not $ok -or $running -ne 1 -or $errors) { throw "Update fehlgeschlagen: getauscht und neu gestartet=$ok, laufende Spiele=$running" }
	Write-Host "Update durchgespielt: Datei getauscht, Spiel neu gestartet und läuft."
} finally {
	Get-Process ProjektR -ErrorAction SilentlyContinue | Stop-Process -Force
	Stop-Process $server -Force
}
