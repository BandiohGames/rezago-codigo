"""VALIDAR UNA TRADUCCIÓN (19-oct). Compara cada archivo de datos/<idioma>/ con su original en datos/ y avisa de todo lo
que rompería el juego, no del estilo. La traducción adapta el TEXTO; lo que hace funcionar la deducción no se toca.

    python -I herramientas/validar_idioma.py en        → revisa datos/en/ y datos/i18n/en.po
    python -I herramientas/validar_idioma.py           → todos los idiomas que tengan carpeta o .po

En las cartas (datos/<idioma>/cartas/*.txt), igual que el original:
  · la cabecera entera (id, noche, solucion, pistas, herramientas, nombres…): ni una letra distinta;
  · `== hechos`: los mismos ids (el texto se traduce);
  · `== cuerpo`: las mismas pistas marcadas [[frase|hecho]], la misma cantidad de veces (la frase se adapta);
  · `== lupa/uv/fino/vista`: las mismas zonas con los mismos hechos (el texto se traduce); lo citado entre "comillas"
    sigue citado (la lupa lo escribe letra por letra);
  · `== guia`, `== sobre` y `== resultados/ayuda`: las mismas claves; en el sobre, el `matasellos`, la `estampilla`
    y el `rezago` sin tocar (se dibujan como documentos chilenos);
En los .json: la misma estructura (claves, largo de las listas, ids, números); solo cambian los textos.
En la libreta y la guía: las mismas páginas/entradas, y los mismos [hueco:…|, (noche>=N), {uv:…}, ~~tachados~~ y [arrancada].
En el .po: los mismos marcadores (%s, %d, {n}…) en cada traducción.
"""
import glob
import json
import os
import re
import sys

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATOS = os.path.join(R, "datos")
IDIOMAS = ["en", "es_ES", "pt_BR", "de", "ru", "zh_CN", "ja", "ko"]
SOBRE_FIJO = ["matasellos", "estampilla", "rezago", "sello"]
errores = []


def error(archivo, msg):
    errores.append(f"  {os.path.relpath(archivo, R)}: {msg}")


# ------------------------------------------------------------------ cartas
def leer_carta(ruta):
    c = {"cabecera": {}, "secciones": {}}
    sec = ""
    for l in open(ruta, encoding="utf-8").read().split("\n"):
        l = l.rstrip()
        if l.startswith("== "):
            sec = l[3:].strip()
            c["secciones"].setdefault(sec, [])
            continue
        if sec == "":
            if ":" in l and not l.startswith("#"):
                k, v = l.split(":", 1)
                c["cabecera"][k.strip()] = v.strip()
        else:
            c["secciones"][sec].append(l)
    return c


def pares(lineas, sep="|", maximo=None):
    out = []
    for l in lineas:
        if l.strip() and sep in l:
            out.append([x.strip() for x in l.split(sep, maximo if maximo else -1)])
    return out


def claves(lineas):
    return {l.split(":", 1)[0].strip(): l.split(":", 1)[1].strip() for l in lineas if ":" in l and l.strip()}


def pistas(texto):
    return sorted(re.findall(r"\[\[[^\]|]*\|([^\]]+)\]\]", texto))


def validar_carta(orig, trad):
    o, t = leer_carta(orig), leer_carta(trad)
    # `nombres` (cómo se pregunta por teléfono por alguien de la carta) se adapta si el nombre se adapta (un seudónimo
    # como «Tiza» es una pista); lo demás de la cabecera, ni una letra
    dif = [k for k in set(o["cabecera"]) | set(t["cabecera"]) if k != "nombres" and o["cabecera"].get(k) != t["cabecera"].get(k)]
    if dif:
        error(trad, f"la cabecera cambió (no se traduce): {', '.join(sorted(dif))}")
    n_o = [x for x in o["cabecera"].get("nombres", "").split(",") if x.strip()]
    n_t = [x for x in t["cabecera"].get("nombres", "").split(",") if x.strip()]
    if len(n_o) != len(n_t):
        error(trad, f"nombres: tienen que ser los mismos {len(n_o)} (adaptados si hace falta), en el mismo orden")
    if set(o["secciones"]) != set(t["secciones"]):
        error(trad, f"secciones distintas: faltan {sorted(set(o['secciones']) - set(t['secciones']))}, sobran {sorted(set(t['secciones']) - set(o['secciones']))}")
    so, st = o["secciones"], t["secciones"]
    ho = [p[0] for p in pares(so.get("hechos", []), maximo=1)]
    ht = [p[0] for p in pares(st.get("hechos", []), maximo=1)]
    if sorted(ho) != sorted(ht):
        error(trad, f"== hechos: ids distintos ({sorted(set(ho) ^ set(ht))})")
    for sec in ("cuerpo", "intro"):
        po, pt = pistas("\n".join(so.get(sec, []))), pistas("\n".join(st.get(sec, [])))
        if po != pt:
            error(trad, f"== {sec}: las pistas [[…|hecho]] no son las mismas (original {po}, traducción {pt})")
    for sec in ("lupa", "uv", "fino", "vista"):
        zo = [(p[0], p[2] if len(p) > 2 else "") for p in pares(so.get(sec, []), maximo=2)]
        zt = [(p[0], p[2] if len(p) > 2 else "") for p in pares(st.get(sec, []), maximo=2)]
        if zo != zt:
            error(trad, f"== {sec}: zonas o hechos distintos (en el mismo orden): {sorted(set(zo) ^ set(zt))}")
        for a, b in zip(pares(so.get(sec, []), maximo=2), pares(st.get(sec, []), maximo=2)):
            if len(a) > 1 and len(b) > 1 and ('"' in a[1]) != ('"' in b[1]):
                error(trad, f"== {sec} {a[0]}: lo citado entre \"comillas\" tiene que seguir citado (la lupa lo escribe)")
    if [p[0] for p in pares(so.get("guia", []), maximo=1)] != [p[0] for p in pares(st.get("guia", []), maximo=1)] or \
            [p[1] for p in pares(so.get("guia", []), maximo=1)] != [p[1] for p in pares(st.get("guia", []), maximo=1)]:
        error(trad, "== guia: las entradas y sus hechos no se traducen")
    for sec in ("sobre", "resultados", "ayuda"):
        co, ct = claves(so.get(sec, [])), claves(st.get(sec, []))
        if set(co) != set(ct):
            error(trad, f"== {sec}: claves distintas ({sorted(set(co) ^ set(ct))})")
    co, ct = claves(so.get("sobre", [])), claves(st.get("sobre", []))
    for k in SOBRE_FIJO:
        if co.get(k) != ct.get(k):
            error(trad, f"== sobre: «{k}» no se traduce (se dibuja como documento chileno)")


# ------------------------------------------------------------------ json
NO_TRADUCIBLES = {"id", "carta", "si", "zona", "hecho", "lugar", "objeto", "precio", "tipo", "noches", "efecto", "icono", "color",
                  "seccion", "numero", "tinta", "en", "pos", "rot", "voz", "de_compra", "recuerdo", "sector", "fono", "num", "anio",
                  "emisora", "frecuencia", "audio", "sonido", "archivo"}


OPCIONALES = {"dia_breve", "mes_breve"}
SOLO_ORIGINAL = {"discord_app_id"}   # (claves que solo vive en el original: la lee Presencia directo de datos/juego.json)


def comparar_json(a, b, ruta, donde="raíz"):
    if type(a) != type(b):
        error(ruta, f"{donde}: tipo distinto ({type(a).__name__} → {type(b).__name__})")
        return
    if isinstance(a, dict):
        if set(a) - SOLO_ORIGINAL != set(b) - OPCIONALES:   # (las abreviaturas de fecha son opcionales: solo las trae el idioma que las necesita)
            error(ruta, f"{donde}: claves distintas ({sorted((set(a) - SOLO_ORIGINAL) ^ (set(b) - OPCIONALES))[:6]})")
        for k in set(a) & set(b):
            if k in NO_TRADUCIBLES and a[k] != b[k] and not isinstance(a[k], (dict, list)):
                error(ruta, f"{donde}.{k}: no se traduce (era {a[k]!r})")
            else:
                comparar_json(a[k], b[k], ruta, f"{donde}.{k}")
    elif isinstance(a, list):
        if len(a) != len(b):
            error(ruta, f"{donde}: largo distinto ({len(a)} → {len(b)})")
        for i, (x, y) in enumerate(zip(a, b)):
            comparar_json(x, y, ruta, f"{donde}[{i}]")
    elif isinstance(a, (int, float, bool)) and a != b:
        error(ruta, f"{donde}: un número cambió ({a} → {b})")
    elif isinstance(a, str):
        for marca in re.findall(r"%[sd]|\{[a-z_]+\}|\[hueco:[^\]]*\]|\(noche>=\d+\)", a):
            if a.count(marca) != b.count(marca):
                error(ruta, f"{donde}: falta o sobra «{marca}»")


# ------------------------------------------------------------------ libreta y guía
def bloques_libreta(ruta):
    out = {}
    actual = None
    for l in open(ruta, encoding="utf-8"):
        if l.startswith("## "):
            actual = l[3:].strip()
            out[actual] = ""
        elif actual:
            out[actual] += l
    return out


def validar_libreta(orig, trad):
    o, t = bloques_libreta(orig), bloques_libreta(trad)
    if list(o) != list(t):
        error(trad, f"páginas distintas: {sorted(set(o) ^ set(t))}")
    for k in set(o) & set(t):
        for marca in re.findall(r"\[hueco:[a-z0-9_]+\||\(noche>=\d+\)|\{uv:|~~|\[arrancada\]", o[k]):
            if o[k].count(marca) != t[k].count(marca):
                error(trad, f"## {k}: falta o sobra «{marca}»")


def validar_guia(orig, trad):
    ids = lambda r: [l.split("|")[0].strip() for l in open(r, encoding="utf-8") if "|" in l and not l.startswith("#")]
    if ids(orig) != ids(trad):
        error(trad, "las entradas (ids) no son las mismas ni en el mismo orden")


# ------------------------------------------------------------------ .po
def validar_po(ruta):
    msgid = None
    for l in open(ruta, encoding="utf-8"):
        if l.startswith("msgid "):
            msgid = l[7:-2]
        elif l.startswith("msgstr") and msgid:
            msgstr = l[l.index('"') + 1:-2]
            if msgstr:
                for marca in set(re.findall(r"%[0-9.]*[sdf]|\{[a-z_]+\}", msgid)):
                    if msgid.count(marca) != msgstr.count(marca):
                        error(ruta, f"«{msgid[:50]}»: falta o sobra «{marca}»")


def validar(idioma):
    carpeta = os.path.join(DATOS, idioma)
    for trad in glob.glob(os.path.join(carpeta, "cartas", "*.txt")):
        orig = os.path.join(DATOS, "cartas", os.path.basename(trad))
        if not os.path.exists(orig):
            error(trad, "no existe en el original")
        else:
            validar_carta(orig, trad)
    for trad in glob.glob(os.path.join(carpeta, "*.json")):
        orig = os.path.join(DATOS, os.path.basename(trad))
        if os.path.exists(orig):
            comparar_json(json.load(open(orig, encoding="utf-8")), json.load(open(trad, encoding="utf-8")), trad)
    if os.path.exists(os.path.join(carpeta, "libreta.txt")):
        validar_libreta(os.path.join(DATOS, "libreta.txt"), os.path.join(carpeta, "libreta.txt"))
    if os.path.exists(os.path.join(carpeta, "guia.txt")):
        validar_guia(os.path.join(DATOS, "guia.txt"), os.path.join(carpeta, "guia.txt"))
    po = os.path.join(DATOS, "i18n", idioma + ".po")
    if os.path.exists(po):
        validar_po(po)
    hechas = len(glob.glob(os.path.join(carpeta, "cartas", "*.txt")))
    total = len(glob.glob(os.path.join(DATOS, "cartas", "*.txt")))
    return hechas, total


def revisar_codigo():
    """El texto de una zona (`texto`) viene TRADUCIDO en otro idioma: lo que decide un dibujo («boleto», «pintura») tiene
    que salir del original (`texto_es` / `clave`). Avisa de las líneas de scenes/ que buscan una palabra en español en
    el `texto` de una zona o de una marca (el 19-oct la mancha de pintura azul dejó de verse en inglés por esto)."""
    patron = re.compile(r'"[a-záéíóúñ ]{3,}" in [^#\n]*(?:\["texto"\]|get\("texto"[^)]*\))')
    for ruta, _, archivos in os.walk(os.path.join(R, "scenes")):
        for f in archivos:
            if not f.endswith(".gd"):
                continue
            for n, linea in enumerate(open(os.path.join(ruta, f), encoding="utf-8").read().split("\n"), 1):
                if patron.search(linea) and "texto_es" not in linea and "clave" not in linea and "_clave(" not in linea:
                    errores.append(f"{os.path.relpath(os.path.join(ruta, f), R)}:{n}: decide por el texto de la zona (¿traducido?): usa `texto_es`/`clave`")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    revisar_codigo()
    pedidos = sys.argv[1:] or IDIOMAS
    for idioma in pedidos:
        antes = len(errores)
        hechas, total = validar(idioma)
        print(f"{idioma}: {hechas}/{total} cartas · {len(errores) - antes} problemas")
    for e in errores:
        print(e)
    sys.exit(1 if errores else 0)
