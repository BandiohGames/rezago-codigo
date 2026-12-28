# LA BATERIA ENTERA, CON UN COMANDO.
#
#   powershell -ExecutionPolicy Bypass -File herramientas\probar.ps1
#
# Correr esto ANTES de pasarle una build a alguien. Sale con codigo 1 si algo falla.
# (Archivo en ASCII a proposito: Windows PowerShell 5.1 lee mal los acentos sin BOM.)

param(
    [string]$Godot = $(if ($env:GODOT) { $env:GODOT } else { "godot" }),
    [int]$TimeoutSeg = 120
)

$raiz = Split-Path -Parent $PSScriptRoot
# La ruta del proyecto tiene espacios: Start-Process no entrecomilla solo.
$q = '"' + $raiz + '"'
$pruebas = @(
    @{ Nombre = "VALIDACION"; Args = @("--headless", "--path", $q, "-s", "res://herramientas/validar_datos.gd"); Marca = "VALIDACION: OK" },
    @{ Nombre = "SMOKE";      Args = @("--headless", "--path", $q, "-s", "res://tests/smoke.gd");                  Marca = "SMOKE: OK" },
    @{ Nombre = "RELOJ";      Args = @("--headless", "--path", $q, "-s", "res://herramientas/prueba_reloj.gd");    Marca = "RELOJ: OK" },
    @{ Nombre = "AVISO";      Args = @("--headless", "--path", $q, "-s", "res://herramientas/prueba_aviso.gd");    Marca = "AVISO: OK" },
    @{ Nombre = "RECUERDOS";    Args = @("--headless", "--path", $q, "-s", "res://herramientas/prueba_recuerdos.gd");    Marca = "RECUERDOS: OK" },
    @{ Nombre = "LOGROS";     Args = @("--headless", "--path", $q, "-s", "res://herramientas/prueba_logros.gd");    Marca = "LOGROS: OK" },
    @{ Nombre = "UI";        Args = @("--headless", "--path", $q, "-s", "res://tests/ui_smoke.gd");               Marca = "UI: OK" },
    @{ Nombre = "ARRANQUE";   Args = @("--headless", "--path", $q, "--quit-after", "30");                          Marca = "Datos: " }
)

$fallo = $false
foreach ($p in $pruebas) {
    $salida = Join-Path $env:TEMP ("rezago_" + $p.Nombre + ".txt")
    $proc = Start-Process -FilePath $Godot -ArgumentList $p.Args -NoNewWindow -PassThru -RedirectStandardOutput $salida -RedirectStandardError ($salida + ".err")
    if (-not $proc.WaitForExit($TimeoutSeg * 1000)) {
        $proc.Kill()
        Write-Host ("[{0}] TIMEOUT" -f $p.Nombre) -ForegroundColor Red
        $fallo = $true
        continue
    }
    $texto = (Get-Content $salida -Raw) + (Get-Content ($salida + ".err") -Raw)
    $hayError = $texto -match "SCRIPT ERROR|Parse Error|FALLO"
    if (($texto -like ("*" + $p.Marca + "*")) -and (-not $hayError)) {
        Write-Host ("[{0}] OK" -f $p.Nombre) -ForegroundColor Green
    } else {
        Write-Host ("[{0}] FALLO" -f $p.Nombre) -ForegroundColor Red
        Write-Host $texto
        $fallo = $true
    }
}
if ($fallo) { exit 1 } else { Write-Host "TODO EN VERDE" -ForegroundColor Green; exit 0 }
