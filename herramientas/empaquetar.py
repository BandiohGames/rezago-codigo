"""Arma la versión para repartir: exporta, agrega el LÉEME y comprime (punto 8 del plan).

  python -I herramientas/empaquetar.py

  · exporta «Windows release» a build/Rezago/ (Rezago.exe + Rezago.pck, con ícono y propiedades de bandioh games);
  · Godot reordena project.godot al exportar: se guarda antes y se devuelve tal cual después (sin tocar git);
  · copia herramientas/LEEME_build.txt como LÉEME.txt (con la versión de project.godot);
  · build/Rezago-<versión>-windows.zip, con rutas «/» y nombres en UTF-8 (se abre bien en cualquier parte).
"""
import os
import re
import shutil
import subprocess
import sys
import zipfile

sys.stdout.reconfigure(encoding="utf-8")
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = os.path.join(RAIZ, "..", "build")
GODOT = os.environ.get("GODOT", "godot")
PROYECTO = os.path.join(RAIZ, "project.godot")

# (19-oct) las fuentes de cada idioma, recortadas a lo que hoy está traducido (si están los originales: ../fuentes_idiomas)
if os.path.isdir(os.path.join(RAIZ, "..", "fuentes_idiomas")):
    subprocess.run([sys.executable, "-I", os.path.join(RAIZ, "herramientas", "fuentes.py"), "recortar"], check=True)
    subprocess.run([sys.executable, "-I", os.path.join(RAIZ, "herramientas", "textos.py"), "estado"], check=True)
proyecto = open(PROYECTO, "rb").read()
version = re.search(rb'config/version="([^"]+)"', proyecto).group(1).decode()
carpeta = os.path.join(BUILD, "Rezago")
shutil.rmtree(carpeta, ignore_errors=True)
os.makedirs(carpeta)
# (21-oct) la extensión de Discord solo existe para el release: en el repo está apagada (`.gdextension.off`, así el editor no
# llena la consola de errores) y solo se enciende mientras se exporta
EXT = os.path.join(RAIZ, "addons", "discord-rpc-gd", "bin", "discord-rpc-gd.gdextension")
os.rename(EXT + ".off", EXT)
try:
    r = subprocess.run([GODOT, "--headless", "--path", RAIZ, "--export-release", "Windows release",
                        os.path.join(carpeta, "Rezago.exe")], capture_output=True, text=True, encoding="utf-8",
                       errors="replace", timeout=600)
finally:
    open(PROYECTO, "wb").write(proyecto)
    os.rename(EXT, EXT + ".off")
    for sobra in (EXT + ".uid",):
        if os.path.exists(sobra):
            os.remove(sobra)
# (20-oct) el editor no carga la extensión de Discord (solo existe para el release): esos avisos no son de la exportación
errores = [l for l in (r.stdout + r.stderr).splitlines() if "ERROR" in l and "GDExtension" not in l and "discord-rpc-gd" not in l]
if errores or not os.path.exists(os.path.join(carpeta, "Rezago.pck")):
    print("\n".join(errores) or "no salió el .pck")
    sys.exit(1)

leeme = open(os.path.join(RAIZ, "herramientas", "LEEME_build.txt"), encoding="utf-8").read()
leeme = leeme.replace("{VERSION}", version).replace("\r\n", "\n").replace("\n", "\r\n")
open(os.path.join(carpeta, "LÉEME.txt"), "w", encoding="utf-8-sig", newline="").write(leeme)

zip_ruta = os.path.join(BUILD, "Rezago-%s-windows.zip" % version)
if os.path.exists(zip_ruta):
    os.remove(zip_ruta)
with zipfile.ZipFile(zip_ruta, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for f in sorted(os.listdir(carpeta)):
        z.write(os.path.join(carpeta, f), "Rezago/" + f)
# (20-oct) Lo que se sube a itch.io (`butler push build/itch ...`): la carpeta Rezago DENTRO de otra, para que el .zip que
# baja la gente desde la página se abra en una carpeta «Rezago» y no suelte los archivos sueltos en el escritorio.
itch = os.path.join(BUILD, "itch")
if os.path.exists(itch):
    shutil.rmtree(itch)
shutil.copytree(carpeta, os.path.join(itch, "Rezago"))
for f in sorted(os.listdir(carpeta)):
    print("  %-12s %6.1f MB" % (f, os.path.getsize(os.path.join(carpeta, f)) / 1e6))
print("%s  %.1f MB" % (os.path.relpath(zip_ruta, os.path.join(RAIZ, "..")), os.path.getsize(zip_ruta) / 1e6))
