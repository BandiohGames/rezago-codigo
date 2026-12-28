"""Arma la versión de prueba para macOS (2-nov): Rezago.app universal (Intel + Apple Silicon) con firma ad-hoc.

  python -I herramientas/empaquetar_mac.py

  · exporta el preset «macOS» a un zip con Rezago.app (Godot lo firma ad-hoc solo; sin notarizar: eso es de pago);
  · le agrega LÉEME.txt (herramientas/LEEME_mac.txt, en inglés y español: cómo saltarse el aviso de Gatekeeper);
  · deja build/Rezago-<versión>-mac.zip.
  Necesita la plantilla macos.zip en %APPDATA%/Godot/export_templates/4.6.2.stable/ y
  `textures/vram_compression/import_etc2_astc=true` en project.godot (los Mac con chip M usan ASTC).
  La extensión de Discord no existe para Mac: se deja apagada (presencia.gd se desactiva sola).
"""
import os
import re
import subprocess
import sys
import zipfile

sys.stdout.reconfigure(encoding="utf-8")
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = os.path.join(RAIZ, "..", "build")
GODOT = os.environ.get("GODOT", "godot")
PROYECTO = os.path.join(RAIZ, "project.godot")
PRESETS = os.path.join(RAIZ, "export_presets.cfg")

proyecto = open(PROYECTO, "rb").read()
version = re.search(rb'config/version="([^"]+)"', proyecto).group(1).decode()
# la versión que muestra el Finder sale del preset: se pone al día con la de project.godot
presets = open(PRESETS, "rb").read()
presets_mac = re.sub(rb'(application/(?:short_)?version=)"[^"]*"', rb'\1"' + version.encode() + rb'"', presets)
open(PRESETS, "wb").write(presets_mac)

tmp = os.path.join(BUILD, "_mac_tmp.zip")
os.makedirs(BUILD, exist_ok=True)
if os.path.exists(tmp):
    os.remove(tmp)
try:
    r = subprocess.run([GODOT, "--headless", "--path", RAIZ, "--export-release", "macOS", tmp],
                       capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=900)
finally:
    open(PROYECTO, "wb").write(proyecto)  # Godot reordena project.godot al exportar
errores = [l for l in (r.stdout + r.stderr).splitlines() if "ERROR" in l and "GDExtension" not in l and "discord-rpc-gd" not in l]
if errores or not os.path.exists(tmp):
    print("\n".join(errores) or "no salió el zip")
    sys.exit(1)

leeme = open(os.path.join(RAIZ, "herramientas", "LEEME_mac.txt"), encoding="utf-8").read()
leeme = leeme.replace("{VERSION}", version).replace("\r\n", "\n")
zip_ruta = os.path.join(BUILD, "Rezago-%s-mac.zip" % version)
if os.path.exists(zip_ruta):
    os.remove(zip_ruta)
# se copia entrada por entrada para conservar los permisos (el ejecutable va con 755) y se suma el LÉEME
with zipfile.ZipFile(tmp) as origen, zipfile.ZipFile(zip_ruta, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for info in origen.infolist():
        z.writestr(info, origen.read(info.filename))
    nota = zipfile.ZipInfo("README - LEEME.txt", date_time=(2026, 1, 1, 0, 0, 0))
    nota.external_attr = 0o100644 << 16  # sin esto queda 600 en el Mac
    z.writestr(nota, leeme.encode("utf-8"), zipfile.ZIP_DEFLATED)
os.remove(tmp)
print("%s  %.1f MB" % (os.path.relpath(zip_ruta, os.path.join(RAIZ, "..")), os.path.getsize(zip_ruta) / 1e6))
