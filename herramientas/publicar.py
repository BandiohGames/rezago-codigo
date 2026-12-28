"""Publica REZAGO en itch.io de punta a punta, sin intervención (25-oct). Cada paso espera a que el anterior termine y, si algo
falla, se detiene ahí (código de salida 1) sin subir nada.

  python -I herramientas/publicar.py            → publica la versión que dice project.godot
  python -I herramientas/publicar.py --bump     → sube antes el último número (0.9.7 → 0.9.8) en project.godot y export_presets.cfg
  python -I herramientas/publicar.py --sin-commit   → no commitea al final
  python -I herramientas/publicar.py --solo-probar  → importa y corre las pruebas, nada más
  python -I herramientas/publicar.py --sin-mac      → solo Windows (no arma ni sube la de Mac)

Los pasos: 1) la versión tiene que ser nueva en el canal · 2) importar los recursos (Godot --import) · 3) la batería de pruebas
(herramientas/probar.ps1) · 4) empaquetar.py (exporta, LÉEME y zip) y empaquetar_mac.py (Rezago.app en zip) · 5) butler push a
bandioh/rezago:windows y bandioh/rezago:mac-beta (el zip de Mac se sube tal cual: así el ejecutable conserva su permiso 755) ·
6) commit. Si algo falla al empaquetar, no se sube ninguna de las dos.
También hay un doble clic: publicar.bat, en la raíz del proyecto.
"""
import os
import re
import subprocess
import sys

sys.stdout.reconfigure(encoding="utf-8")
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = os.path.dirname(RAIZ)
BUILD = os.path.join(REPO, "build")
GODOT = os.environ.get("GODOT", "godot")
BUTLER = os.environ.get("BUTLER", "butler")
CANAL = "bandioh/rezago:windows"
CANAL_MAC = "bandioh/rezago:mac-beta"  # (2-nov) sin probar en un Mac de verdad: en itch se llama «macOS (BETA)»
PROYECTO = os.path.join(RAIZ, "project.godot")
PRESETS = os.path.join(RAIZ, "export_presets.cfg")


def paso(n: int, titulo: str) -> None:
    print("\n=== %d. %s ===" % (n, titulo), flush=True)


def parar(motivo: str) -> None:
    print("\nDETENIDO: %s\nNo se subió nada." % motivo, flush=True)
    sys.exit(1)


def correr(cmd: list, que: str, timeout: int, cwd: str = RAIZ, malo: str = "") -> str:
    """Corre el comando, espera a que termine y devuelve su salida. Se detiene si falla, se cuelga o la salida trae `malo`."""
    try:
        r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)
    except subprocess.TimeoutExpired:
        parar("%s: pasó de %d s y se canceló" % (que, timeout))
    salida = (r.stdout or "") + (r.stderr or "")
    if r.returncode != 0 or (malo and re.search(malo, salida)):
        print(salida[-3000:])
        parar("%s falló (código %d)" % (que, r.returncode))
    return salida


def version_actual() -> str:
    return re.search(r'config/version="([^"]+)"', open(PROYECTO, encoding="utf-8").read()).group(1)


def poner_version(v: str) -> None:
    for ruta, patron in ((PROYECTO, r'(config/version=")[^"]+(")'),
                         (PRESETS, None)):
        s = open(ruta, encoding="utf-8", newline="").read()
        if patron:
            s = re.sub(patron, r"\g<1>%s\g<2>" % v, s)
        else:
            s = re.sub(r'((?:file|product)_version=")[^"]+(")', r"\g<1>%s.0\g<2>" % v, s)
        open(ruta, "w", encoding="utf-8", newline="").write(s)


def en_itch() -> str:
    """La versión que ya hay en el canal (la última, aunque siga procesándose); '' si no hay."""
    r = subprocess.run([BUTLER, "status", CANAL], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=90)
    vs = re.findall(r"\|\s*(\d+\.\d+\.\d+)\s*\|", r.stdout)
    return vs[-1] if vs else ""


def main() -> None:
    args = sys.argv[1:]
    if "--bump" in args:
        a, b, c = version_actual().split(".")
        poner_version("%s.%s.%d" % (a, b, int(c) + 1))
    version = version_actual()
    mac = "--sin-mac" not in args
    print("REZAGO %s → %s%s" % (version, CANAL, (" + " + CANAL_MAC) if mac else ""), flush=True)

    paso(1, "La versión es nueva en itch")
    subida = en_itch()
    print("  en itch: %s · en el proyecto: %s" % (subida or "—", version))
    if "--solo-probar" not in args and subida == version:
        parar("itch ya tiene la %s: sube config/version en project.godot (o usa --bump)" % version)

    paso(2, "Importar los recursos")
    correr([GODOT, "--headless", "--path", RAIZ, "--import"], "la importación", 900, malo=r"Parse Error|SCRIPT ERROR")
    print("  listo")

    paso(3, "Las pruebas")
    print(correr(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(RAIZ, "herramientas", "probar.ps1")],
                 "las pruebas", 1800)[-600:])
    if "--solo-probar" in args:
        print("\nSolo pruebas: todo en verde.")
        return

    paso(4, "Exportar y empaquetar")
    print(correr([sys.executable, "-I", os.path.join(RAIZ, "herramientas", "empaquetar.py")], "el empaquetado", 1500)[-700:])
    for f in ("Rezago.exe", "Rezago.pck"):
        if not os.path.exists(os.path.join(BUILD, "itch", "Rezago", f)):
            parar("falta %s en build/itch/Rezago" % f)
    zip_mac = os.path.join(BUILD, "Rezago-%s-mac.zip" % version)
    if mac:
        print(correr([sys.executable, "-I", os.path.join(RAIZ, "herramientas", "empaquetar_mac.py")], "el empaquetado de Mac", 1500)[-300:])
        if not os.path.exists(zip_mac):
            parar("falta %s" % os.path.basename(zip_mac))

    paso(5, "Subir a itch.io")
    print(correr([BUTLER, "push", os.path.join(BUILD, "itch"), CANAL, "--userversion", version], "la subida con butler", 3000, cwd=BUILD)[-500:])
    if mac:
        print(correr([BUTLER, "push", zip_mac, CANAL_MAC, "--userversion", version], "la subida de Mac con butler", 3000, cwd=BUILD)[-300:])
    print(correr([BUTLER, "status", "bandioh/rezago"], "butler status", 120)[-800:])

    if "--sin-commit" not in args:
        paso(6, "Commit")
        subprocess.run(["git", "add", "-A", "rezago"], cwd=REPO)
        if subprocess.run(["git", "diff", "--cached", "--quiet"], cwd=REPO).returncode != 0:
            r = subprocess.run(["git", "commit", "-q", "-m",
                                "Versión %s publicada en itch.io" % version], cwd=REPO, capture_output=True, text=True)
            print("  commit hecho" if r.returncode == 0 else "  (el commit falló, pero la subida salió bien)\n" + r.stderr[-400:])
        else:
            print("  nada que commitear")
    print("\nPUBLICADO: REZAGO %s" % version)


main()
