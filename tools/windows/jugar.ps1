# Arranca el juego compilado y guarda un registro en registros\ultimo.log
$ErrorActionPreference = "Stop"
$Repo = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$exe  = Join-Path $Repo "build\windows\ps2xRuntime\Release\ps2EntryRunner.exe"
$ruta = Join-Path $Repo "build\juego.txt"
if (-not (Test-Path $exe) -or -not (Test-Path $ruta)) {
    Write-Host "Primero hay que compilar: abre COMPILAR.bat" -ForegroundColor Red
    exit 1
}
$juego = (Get-Content $ruta -Raw -Encoding UTF8).Trim()
$elf = Join-Path $juego "SCES_500.03"
if (-not (Test-Path -LiteralPath $elf)) {
    Write-Host "No encuentro $elf. Vuelve a abrir COMPILAR.bat" -ForegroundColor Red
    exit 1
}

Write-Host "Controles (jugador 1)" -ForegroundColor Cyan
Write-Host "  Flechas      mover"
Write-Host "  W A S D      stick izquierdo"
Write-Host "  Z  X  C  V   cuadrado, equis, circulo, triangulo"
Write-Host "  Q  E  1  3   L1, R1, L2, R2"
Write-Host "  Intro        Start        Mayus derecha   Select"
Write-Host "Con un mando conectado puedes usar las dos cosas a la vez."
Write-Host ""
Write-Host "Deja esta ventana abierta mientras juegas. Para salir, cierra la del juego."

$carpetaLog = Join-Path $Repo "registros"
New-Item -ItemType Directory -Force $carpetaLog | Out-Null
$log = Join-Path $carpetaLog "ultimo.log"
$env:PS2X_PERF_LOG = "1"
$env:PS2X_GS_STATS = "1"
cmd /c "`"`"$exe`" `"$elf`" > `"$log`" 2>&1`""
$codigo = $LASTEXITCODE

Write-Host ""
$medidas = @(Select-String -Path $log -Pattern "game_fps=([0-9.]+)" | ForEach-Object {
    [double]::Parse($_.Matches[0].Groups[1].Value, [Globalization.CultureInfo]::InvariantCulture) })
if ($medidas.Count -gt 0) {
    $r = $medidas | Measure-Object -Average -Minimum -Maximum
    Write-Host ("Imagenes por segundo: media {0:N0}, minima {1:N0}, maxima {2:N0} (lo correcto en modo 60 Hz es 60)" -f $r.Average, $r.Minimum, $r.Maximum) -ForegroundColor Green
}
if ($codigo -ne 0) { Write-Host "El juego se ha cerrado con un error (codigo $codigo)." -ForegroundColor Yellow }
Write-Host "Registro: $log"
exit $codigo
