"""LOS TEXTOS DE LA INTERFAZ, para traducir (19-oct). El juego está escrito en español de Chile, y ese texto ES la clave:
en el código va `tr("Faltan sobres por timbrar.")` y cada idioma tiene su `datos/i18n/<idioma>.po` con la traducción.
(El contenido — cartas, libreta, guía, noches… — no pasa por aquí: va en `datos/<idioma>/`, ver datos/i18n/LEEME.md.)

    python -I herramientas/textos.py extraer      → datos/i18n/rezago.pot (la plantilla: todos los textos, con dónde están)
    python -I herramientas/textos.py actualizar   → cada datos/i18n/<idioma>.po al día con la plantilla (sin perder nada)
    python -I herramientas/textos.py estado       → cuánto falta en cada idioma

Qué junta `extraer`, en los .gd de scenes/ y autoload/:
  · tr("…"), atr("…"), TranslationServer.translate("…") y tr_n("…", "…", n);
  · las líneas cuyo comentario empieza con `# i18n`: todos sus textos entre comillas (para los `const` con textos, que no pueden
    llamar a tr(): se traducen donde se usan, con tr(variable));
  · un comentario `# TL: …` en la línea de arriba va a la plantilla como nota para quien traduce.
"""
import os
import re
import sys

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
I18N = os.path.join(R, "datos", "i18n")
POT = os.path.join(I18N, "rezago.pot")
CARPETAS = ["scenes", "autoload"]
# los idiomas del juego (además del original, español de Chile): código de Godot → nombre
IDIOMAS = {"en": "English (US)", "es_ES": "Español (España)", "pt_BR": "Português (Brasil)", "de": "Deutsch",
           "ru": "Русский", "zh_CN": "简体中文", "ja": "日本語", "ko": "한국어"}

# las formas del plural de cada idioma (gettext): el ruso tiene tres; el chino, el japonés y el coreano, una
PLURALES = {"en": "nplurals=2; plural=(n != 1);", "es_ES": "nplurals=2; plural=(n != 1);", "pt_BR": "nplurals=2; plural=(n > 1);",
            "de": "nplurals=2; plural=(n != 1);",
            "ru": "nplurals=3; plural=(n%10==1 && n%100!=11 ? 0 : n%10>=2 && n%10<=4 && (n%100<10 || n%100>=20) ? 1 : 2);",
            "zh_CN": "nplurals=1; plural=0;", "ja": "nplurals=1; plural=0;", "ko": "nplurals=1; plural=0;"}

LIT = r'"((?:[^"\\\n]|\\.)*)"'
LLAMADAS = re.compile(r'\b(?:tr|atr|TranslationServer\.translate)\(\s*' + LIT)
PLURAL = re.compile(r'\btr_n\(\s*' + LIT + r'\s*,\s*' + LIT)
CADENA = re.compile(LIT)


def _sin_comentario(linea):
    """La línea sin su comentario final (respetando los # dentro de comillas)."""
    adentro = False
    i = 0
    while i < len(linea):
        c = linea[i]
        if c == "\\" and adentro:
            i += 2
            continue
        if c == '"':
            adentro = not adentro
        elif c == "#" and not adentro:
            return linea[:i], linea[i:]
        i += 1
    return linea, ""


def extraer():
    textos = {}    # msgid → {"refs": [...], "notas": [...], "plural": str|None}
    for carpeta in CARPETAS:
        for raiz, _, archivos in os.walk(os.path.join(R, carpeta)):
            for a in sorted(archivos):
                if not a.endswith(".gd"):
                    continue
                ruta = os.path.join(raiz, a)
                rel = os.path.relpath(ruta, R).replace("\\", "/")
                nota = ""
                for n, linea in enumerate(open(ruta, encoding="utf-8"), 1):
                    codigo, comentario = _sin_comentario(linea.rstrip("\n"))
                    if codigo.strip() == "" and comentario.strip().startswith("# TL:"):
                        nota = comentario.strip()[5:].strip()
                        continue
                    hallados = [(m.group(1), None) for m in LLAMADAS.finditer(codigo)]
                    hallados += [(m.group(1), m.group(2)) for m in PLURAL.finditer(codigo)]
                    if comentario.strip().startswith("# i18n"):
                        for m in CADENA.finditer(codigo):   # (no las claves de diccionario ni los ids: «"texto": …», "titulo")
                            t = m.group(1)
                            if re.match(r"\s*:", codigo[m.end():]) or re.fullmatch(r"[a-z_0-9]+|[A-Z]", t):
                                continue
                            hallados.append((t, None))
                    for t, plural in hallados:
                        if t.strip() == "":
                            continue
                        e = textos.setdefault(t, {"refs": [], "notas": [], "plural": None})
                        e["refs"].append(f"{rel}:{n}")
                        if nota and nota not in e["notas"]:
                            e["notas"].append(nota)
                        if plural:
                            e["plural"] = plural
                    nota = ""
    out = ['msgid ""', 'msgstr ""', '"Content-Type: text/plain; charset=UTF-8\\n"',
           '"Project-Id-Version: REZAGO\\n"', '"Language: es_CL\\n"', ""]
    for t in sorted(textos, key=lambda x: textos[x]["refs"][0]):
        e = textos[t]
        for nota in e["notas"]:
            out.append("#. " + nota)
        out.append("#: " + " ".join(e["refs"][:6]))
        out.append(f'msgid "{t}"')
        if e["plural"]:
            out.append(f'msgid_plural "{e["plural"]}"')
            out.append('msgstr[0] ""')
            out.append('msgstr[1] ""')
        else:
            out.append('msgstr ""')
        out.append("")
    open(POT, "w", encoding="utf-8", newline="\n").write("\n".join(out))
    print(f"rezago.pot: {len(textos)} textos")
    return textos


def _leer_po(ruta):
    """{msgid: (msgstr o [formas], cabecera_si_es_vacío)} de un .po (solo lo que se necesita aquí)."""
    if not os.path.exists(ruta):
        return {}
    datos = {}
    msgid = None
    actual = None
    estado = None
    for linea in open(ruta, encoding="utf-8"):
        linea = linea.rstrip("\n")
        if linea.startswith("msgid "):
            if msgid is not None:
                datos[msgid] = actual
            msgid = linea[7:-1]
            actual = ""
            estado = "id"
        elif linea.startswith("msgid_plural "):
            actual = []
            estado = "plural"
        elif linea.startswith("msgstr["):
            actual.append(linea[linea.index('"') + 1:-1])
            estado = "str"
        elif linea.startswith("msgstr "):
            actual = linea[8:-1]
            estado = "str"
        elif linea.startswith('"') and estado == "str":
            if isinstance(actual, list):
                actual[-1] += linea[1:-1]
            else:
                actual += linea[1:-1]
        elif linea.startswith('"') and estado == "id":
            msgid += linea[1:-1]
    if msgid is not None:
        datos[msgid] = actual
    return datos


def actualizar():
    textos = extraer()
    for codigo, nombre in IDIOMAS.items():
        ruta = os.path.join(I18N, codigo + ".po")
        viejos = _leer_po(ruta)
        out = ['msgid ""', 'msgstr ""', '"Content-Type: text/plain; charset=UTF-8\\n"',
               f'"Project-Id-Version: REZAGO\\n"', f'"Language: {codigo}\\n"', f'"Plural-Forms: {PLURALES[codigo]}\\n"', ""]
        for t in sorted(textos, key=lambda x: textos[x]["refs"][0]):
            e = textos[t]
            for nota in e["notas"]:
                out.append("#. " + nota)
            out.append("#: " + " ".join(e["refs"][:6]))
            out.append(f'msgid "{t}"')
            v = viejos.get(t, "")
            if e["plural"]:
                formas = v if isinstance(v, list) else [""] * int(PLURALES[codigo].split("nplurals=")[1][0])
                out.append(f'msgid_plural "{e["plural"]}"')
                for i, f in enumerate(formas or ["", ""]):
                    out.append(f'msgstr[{i}] "{f}"')
            else:
                out.append(f'msgstr "{v if isinstance(v, str) else ""}"')
            out.append("")
        sobran = [t for t in viejos if t and t not in textos and viejos[t]]
        for t in sobran:   # lo que ya no está en el juego queda al final, comentado (por si vuelve)
            out.append(f'#~ msgid "{t}"')
            out.append(f'#~ msgstr "{viejos[t]}"')
            out.append("")
        open(ruta, "w", encoding="utf-8", newline="\n").write("\n".join(out))
    estado()


def estado():
    textos = _leer_po(POT)
    total = len([t for t in textos if t])
    porcentajes = {}
    for codigo, nombre in IDIOMAS.items():
        po = _leer_po(os.path.join(I18N, codigo + ".po"))
        hechos = len([t for t in po if t and t in textos and po[t] and (not isinstance(po[t], list) or all(po[t]))])
        porcentajes[codigo] = 100 * hechos // max(total, 1)
        print(f"  {codigo:6s} {nombre:20s} {hechos:4d}/{total}  ({porcentajes[codigo]} %)")
    # el juego solo ofrece los idiomas casi completos (Ajustes.idiomas_disponibles): este archivo le dice cuánto lleva cada uno
    import json
    json.dump(porcentajes, open(os.path.join(I18N, "estado.json"), "w", encoding="utf-8"), indent=1)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    orden = sys.argv[1] if len(sys.argv) > 1 else "estado"
    {"extraer": extraer, "actualizar": actualizar, "estado": estado}[orden]()
