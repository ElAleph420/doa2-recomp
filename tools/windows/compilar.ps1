<#
  Compila doa2-recomp en Windows a partir de tu propia copia del juego.

  -Juego   Carpeta con SCES_500.03, ROM_00.BIN y MODULES. Si no se indica, se busca.
  -Prueba  Comprueba todo el proceso con un ejecutable minimo, sin el juego (lo usa GitHub Actions).
#>
param(
    [string]$Juego = "",
    [switch]$Prueba
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$Repo      = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$Ps2Recomp = Join-Path $Repo "third_party\PS2Recomp"
$Build     = Join-Path $Repo "build\windows"
$Generado  = Join-Path $Repo "generated"
$Parche    = Join-Path $Repo "patches\0001-ps2recomp-doa2.patch"
$Origen    = "https://github.com/ran-j/PS2Recomp.git"
$Commit    = "d21b8ac6cdb50e76e9f5417619cc07d5b4b4dac9"
$ElfSha256 = "3905b7cdcc305c370245e3a795f40b073986b88be938588ad5df3d529546a8a7"
$RomBytes  = 1291034624

function Paso($texto) { Write-Host ""; Write-Host "== $texto" -ForegroundColor Cyan }
function Fallo($texto) { throw $texto }

# Ejecuta un programa y se detiene si devuelve error.
function Ejecutar([string]$Programa, [string[]]$Argumentos) {
    & $Programa @Argumentos | Out-Host
    if ($LASTEXITCODE -ne 0) { Fallo "Ha fallado: $(Split-Path $Programa -Leaf) $($Argumentos -join ' ')" }
}

function Sha256([string]$ruta) {
    $sha = [Security.Cryptography.SHA256]::Create()
    $flujo = [IO.File]::OpenRead($ruta)
    try { return ([BitConverter]::ToString($sha.ComputeHash($flujo)) -replace "-", "").ToLowerInvariant() }
    finally { $flujo.Dispose(); $sha.Dispose() }
}

function BuscarHerramientas {
    $git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $git) {
        $git = @("$env:ProgramFiles\Git\cmd\git.exe", "$env:LOCALAPPDATA\Programs\Git\cmd\git.exe") |
            Where-Object { Test-Path $_ } | Select-Object -First 1 | ForEach-Object { Get-Command $_ }
        # FetchContent (CMake) tambien necesita encontrarlo.
        if ($git) { $env:PATH = "$(Split-Path $git.Source);$env:PATH" }
    }
    if (-not $git) { Fallo "No encuentro Git. Instalalo desde https://git-scm.com/download/win y vuelve a abrir esta ventana." }

    $vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
    if (-not (Test-Path $vswhere)) { Fallo "No encuentro Visual Studio 2022." }
    $vs = & $vswhere -products * -version "[17.0,18.0)" -latest -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (-not $vs) { Fallo "Visual Studio 2022 no tiene el componente 'Desarrollo para el escritorio con C++'. Anadelo desde Visual Studio Installer." }
    $vs = @($vs)[0]

    # El CMake que trae Visual Studio siempre conoce su generador; si no esta, vale el del sistema.
    $cmake = Join-Path $vs "Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe"
    if (-not (Test-Path $cmake)) {
        $instalado = Get-Command cmake -ErrorAction SilentlyContinue
        if (-not $instalado) { Fallo "No encuentro CMake. Instalalo desde https://cmake.org/download/." }
        $cmake = $instalado.Source
    }
    Write-Host "Git:           $($git.Source)"
    Write-Host "Visual Studio: $vs"
    Write-Host "CMake:         $cmake"
    return @{ Git = $git.Source; CMake = $cmake }
}

function BuscarJuego {
    $candidatas = @()
    if ($Juego) { $candidatas += $Juego }
    else {
        $padre = Split-Path $Repo -Parent
        $candidatas += (Join-Path $Repo "game")
        $candidatas += (Join-Path $padre "Extraido")
        $candidatas += (Join-Path ([Environment]::GetFolderPath("Desktop")) "DOA2\Extraido")
        $candidatas = @($candidatas | Select-Object -Unique)
    }
    foreach ($c in $candidatas) {
        if ((Test-Path -LiteralPath (Join-Path $c "SCES_500.03")) -and (Test-Path -LiteralPath (Join-Path $c "ROM_00.BIN"))) {
            return (Resolve-Path -LiteralPath $c).Path
        }
    }
    Fallo ("No encuentro los archivos del juego. He mirado en:`n  " + ($candidatas -join "`n  ") +
           "`nIndica la carpeta asi:  .\COMPILAR.bat -Juego `"C:\ruta\Extraido`"")
}

function ComprobarJuego($carpeta) {
    $hash = Sha256 (Join-Path $carpeta "SCES_500.03")
    if ($hash -ne $ElfSha256) { Fallo "SCES_500.03 no es la version PAL admitida." }
    if ((Get-Item -LiteralPath (Join-Path $carpeta "ROM_00.BIN")).Length -ne $RomBytes) { Fallo "ROM_00.BIN no tiene el tamano esperado. Vuelve a copiarlo desde la ISO." }
    if (-not (Test-Path -LiteralPath (Join-Path $carpeta "MODULES\TLSNDDRV.IRX"))) { Fallo "Falta la carpeta MODULES en $carpeta." }
    Write-Host "Juego:         $carpeta (correcto)"
}

function PrepararPs2Recomp($git) {
    $marca = Join-Path $Ps2Recomp ".doa2-parche"
    $version = "$Commit " + (Sha256 $Parche)
    if ((Test-Path $marca) -and ((Get-Content $marca -Raw).Trim() -eq $version)) {
        Write-Host "PS2Recomp ya esta preparado."
        return
    }
    if (-not (Test-Path (Join-Path $Ps2Recomp ".git"))) {
        New-Item -ItemType Directory -Force $Ps2Recomp | Out-Null
        Ejecutar $git @("-C", $Ps2Recomp, "init", "-q")
        Ejecutar $git @("-C", $Ps2Recomp, "remote", "add", "origin", $Origen)
    }
    # Sin conversion de saltos de linea: con ella el parche no aplica.
    Ejecutar $git @("-C", $Ps2Recomp, "config", "core.autocrlf", "false")
    Ejecutar $git @("-C", $Ps2Recomp, "config", "advice.detachedHead", "false")
    Ejecutar $git @("-C", $Ps2Recomp, "fetch", "-q", "--depth", "1", "origin", $Commit)
    Ejecutar $git @("-C", $Ps2Recomp, "checkout", "-q", "-f", $Commit)
    # Archivos nuevos que anadio una version anterior del parche.
    Ejecutar $git @("-C", $Ps2Recomp, "clean", "-fdq", "--", "ps2xRuntime/src/lib", "ps2xRuntime/include", "ps2xRecomp", "ps2xIOP")
    Ejecutar $git @("-C", $Ps2Recomp, "apply", $Parche)
    Set-Content -Path $marca -Value $version -Encoding ASCII
}

function Configurar($cmake) {
    # /fp:precise (el modo por defecto) y sin /GL: la geometria del juego depende de la
    # precision exacta, y la optimizacion global agota la memoria con tanto codigo.
    $hilos = [Math]::Max(1, [Math]::Min([Environment]::ProcessorCount, [int]((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 3GB)))
    $flags = "/DWIN32 /D_WINDOWS /EHsc /MP$hilos /bigobj /arch:AVX2 /utf-8 /w"
    Ejecutar $cmake @("-S", $Ps2Recomp, "-B", $Build, "-G", "Visual Studio 17 2022", "-A", "x64",
        "-DCMAKE_CXX_FLAGS=$flags",
        "-DPS2X_BUILD_ANALYZER=OFF", "-DPS2X_BUILD_TEST=OFF", "-DPS2X_BUILD_STUDIO=OFF",
        "-DPS2X_ENABLE_DEBUG_UI=OFF", "-DPS2X_ENABLE_SCCACHE=OFF",
        "-DPS2X_ENABLE_RUNTIME_LOGS=OFF", "-DPS2X_ENABLE_AGRESSIVE_LOGS=OFF", "-DPS2X_ENABLE_IOP_RPC_TRACE=OFF")
}

function Compilar($cmake, $objetivo) {
    Ejecutar $cmake @("--build", $Build, "--config", "Release", "--target", $objetivo, "--", "/nologo", "/v:minimal")
}

# Copia solo lo que cambia, para que la siguiente compilacion sea rapida.
function CopiarGenerado {
    $runner  = Join-Path $Ps2Recomp "ps2xRuntime\src\runner"
    $include = Join-Path $Ps2Recomp "ps2xRuntime\include"
    $nombres = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    $copiados = 0
    foreach ($f in [IO.Directory]::GetFiles($Generado)) {
        $nombre = [IO.Path]::GetFileName($f)
        if ($nombre.EndsWith(".cpp")) { $destino = Join-Path $runner $nombre; [void]$nombres.Add($nombre) }
        elseif ($nombre.EndsWith(".h")) { $destino = Join-Path $include $nombre }
        else { continue }
        if ([IO.File]::Exists($destino) -and
            ([IO.FileInfo]$destino).Length -eq ([IO.FileInfo]$f).Length -and
            [IO.File]::ReadAllText($destino) -ceq [IO.File]::ReadAllText($f)) { continue }
        [IO.File]::Copy($f, $destino, $true)
        [IO.File]::SetLastWriteTime($destino, [DateTime]::Now)
        $copiados++
    }
    foreach ($f in [IO.Directory]::GetFiles($runner, "*.cpp")) {
        if (-not $nombres.Contains([IO.Path]::GetFileName($f))) { [IO.File]::Delete($f) }
    }
    Write-Host "$($nombres.Count) archivos de codigo, $copiados actualizados."
}

$inicio = Get-Date
try {
    Paso "1/6 Comprobando herramientas y juego"
    $h = BuscarHerramientas
    if ($Prueba) {
        $config = Join-Path $Repo "tests\prueba.toml"
        if (-not (Test-Path (Join-Path $Repo "game\PRUEBA.ELF"))) { Fallo "Falta game\PRUEBA.ELF (tests\crear_elf_prueba.py lo crea)." }
    }
    else {
        $config = Join-Path $Repo "config\sces_500.03.toml"
        $carpeta = BuscarJuego
        ComprobarJuego $carpeta
        $copiaElf = Join-Path $Repo "game\SCES_500.03"
        if ($carpeta -ne (Join-Path $Repo "game")) {
            New-Item -ItemType Directory -Force (Join-Path $Repo "game") | Out-Null
            Copy-Item -LiteralPath (Join-Path $carpeta "SCES_500.03") -Destination $copiaElf -Force
        }
    }
    $libre = (New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Repo))).AvailableFreeSpace
    if ($libre -lt 8GB) { Fallo "Hacen falta al menos 8 GB libres en el disco $([IO.Path]::GetPathRoot($Repo))" }

    Paso "2/6 Descargando PS2Recomp y aplicando los cambios"
    PrepararPs2Recomp $h.Git

    Paso "3/6 Configurando (la primera vez descarga librerias)"
    Configurar $h.CMake

    Paso "4/6 Compilando el recompilador y traduciendo el juego a C++"
    Compilar $h.CMake "ps2_recomp"
    $recomp = Join-Path $Build "ps2xRecomp\Release\ps2_recomp.exe"
    if (Test-Path $Generado) { Remove-Item -LiteralPath $Generado -Recurse -Force }
    Push-Location $Repo
    try {
        $registro = Join-Path $Repo "build\traduccion.log"
        cmd /c "`"`"$recomp`" `"$config`" > `"$registro`" 2>&1`""
        if ($LASTEXITCODE -ne 0) { Fallo "La traduccion ha fallado. Detalles en $registro" }
    }
    finally { Pop-Location }
    if (-not (Test-Path (Join-Path $Generado "register_functions.cpp"))) { Fallo "La traduccion no ha generado codigo. Detalles en $registro" }
    CopiarGenerado

    Paso "5/6 Compilando el juego (es el paso largo; el PC ira cargado)"
    Configurar $h.CMake
    Compilar $h.CMake "ps2EntryRunner"
    $exe = Join-Path $Build "ps2xRuntime\Release\ps2EntryRunner.exe"
    if (-not (Test-Path $exe)) { Fallo "No se ha creado ps2EntryRunner.exe" }

    Paso "6/6 Terminado"
    if (-not $Prueba) { Set-Content -Path (Join-Path $Repo "build\juego.txt") -Value $carpeta -Encoding UTF8 }
    Write-Host ("Ha tardado {0:N0} minutos." -f ((Get-Date) - $inicio).TotalMinutes) -ForegroundColor Green
    if (-not $Prueba) { Write-Host "Para jugar, abre JUGAR.bat" -ForegroundColor Green }
    exit 0
}
catch {
    Write-Host ""
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
