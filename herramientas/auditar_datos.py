"""Súper auditoría (13-oct): revisa en los datos lo que el validador de Godot no mira.

  python -I herramientas/auditar_datos.py

  · pistas de cada carta: ¿se pueden encontrar? (frase marcada, lupa, UV, vista, guía, libreta)
  · hechos definidos que nadie puede encontrar, y hechos encontrables que no sirven de pista
  · nombres de personas que se repiten entre personajes distintos
  · años que aparecen en los textos (el juego es de 1996; la guía, de 1979)
  · lo que dice Tito y el barrio: nombres que no existen en el barrio
"""
import json
import os
import re
import sys
from collections import defaultdict

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = os.path.join(RAIZ, "datos")


def leer(p):
    return open(p, encoding="utf-8").read()


def secciones(t):
    out = defaultdict(list)
    sec = ""
    for l in t.splitlines():
        if l.startswith("== "):
            sec = l[3:].strip()
            continue
        out[sec].append(l)
    return out


cartas = {}
for f in sorted(os.listdir(os.path.join(D, "cartas"))):
    if f.endswith(".txt"):
        t = leer(os.path.join(D, "cartas", f))
        cartas[f[:-4]] = (t, secciones(t))

libreta = leer(os.path.join(D, "libreta.txt"))
lib_ids = set(re.findall(r"^\s*\[?([a-z]+_[0-9a-z]+)\]?", libreta, re.M))
guia = leer(os.path.join(D, "guia.txt"))
barrio = json.load(open(os.path.join(D, "barrio.json"), encoding="utf-8"))

hallazgos = []


def nota(tipo, carta, texto):
    hallazgos.append((tipo, carta, texto))


for cid, (t, s) in cartas.items():
    cab = {}
    for l in s[""]:
        if ":" in l:
            k, v = l.split(":", 1)
            cab[k.strip()] = v.strip()
    definidos = {}
    for l in s["hechos"]:
        if "|" in l:
            k, v = l.split("|", 1)
            definidos[k.strip()] = v.strip()
    encontrables = set()
    cuerpo = "\n".join(s["cuerpo"])
    encontrables |= set(re.findall(r"\|(f_[a-z0-9_]+)\]\]", cuerpo))
    for sec in ("lupa", "uv", "vista", "fino"):
        for l in s[sec]:
            p = l.split("|")
            if len(p) >= 3:
                for h in re.findall(r"f_[a-z0-9_]+", p[2]):
                    encontrables.add(h)
    for l in s["guia"]:
        for h in re.findall(r"f_[a-z0-9_]+", l):
            encontrables.add(h)
    pistas = [x.strip() for x in cab.get("pistas", "").split(",") if x.strip()]
    for pz in pistas:
        if pz.startswith("lib_"):
            continue
        if pz not in definidos:
            nota("ERROR", cid, "la pista %s no está definida en == hechos" % pz)
        elif pz not in encontrables:
            nota("ERROR", cid, "la pista %s no se puede encontrar (ni frase, ni lupa/UV/vista, ni guía)" % pz)
    for h in definidos:
        if h not in encontrables:
            nota("AVISO", cid, "el hecho %s está definido pero no hay dónde encontrarlo" % h)
    # años
    for a in sorted(set(re.findall(r"\b(19[0-9]{2})\b", t))):
        if a not in ("1996", "1979", "1985", "1995", "1966", "1994", "1993", "1990"):
            nota("REVISAR", cid, "aparece el año %s" % a)

# nombres repetidos (personas del barrio con el mismo nombre de pila)
personas = barrio.get("personas", {})
por_nombre = defaultdict(list)
for pid, pv in (personas.items() if isinstance(personas, dict) else []):
    nombre = str(pv.get("nombre", pid)) if isinstance(pv, dict) else str(pv)
    pila = nombre.split()[0] if nombre else ""
    if pila:
        por_nombre[pila].append(nombre)
for pila, ns in por_nombre.items():
    if len(set(ns)) > 1:
        nota("REVISAR", "barrio", "nombre de pila repetido: %s → %s" % (pila, ", ".join(sorted(set(ns)))))

# nombres propios en lo que dice Tito (noches.json) que no aparecen en ningún otro dato
noches = leer(os.path.join(D, "noches.json"))
todo = libreta + guia + json.dumps(barrio, ensure_ascii=False) + "".join(t for t, _ in cartas.values())
for n in sorted(set(re.findall(r"\b(?:la |el |don |doña )?([A-ZÁÉÍÓÚÑ][a-záéíóúñ]{2,})\b", noches))):
    if n not in todo and n not in ("Tito", "Esa", "Rosa", "Hoy", "Le", "Se", "La", "El", "Los", "Las", "Un", "Una", "Ya", "Pero",
                                   "Joven", "Mire", "Dicen", "Anoche", "Circular", "Lleg", "Primero", "Sirve", "Aquí", "Acá", "Del"):
        nota("REVISAR", "noches.json", "nombre o palabra con mayúscula que no aparece en otros datos: %s" % n)

orden = {"ERROR": 0, "AVISO": 1, "REVISAR": 2}
for tipo, carta, texto in sorted(hallazgos, key=lambda x: (orden[x[0]], x[1])):
    print("%-8s %-14s %s" % (tipo, carta, texto))
print("\n%d hallazgos" % len(hallazgos))
sys.exit(1 if any(h[0] == "ERROR" for h in hallazgos) else 0)
