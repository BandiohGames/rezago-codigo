"""LOS TEXTOS DE UN .json DE DATOS, para traducirlos (19-oct). Saca cada texto que lee el jugador con su ruta dentro del
archivo; se traduce esa lista (un .tsv: ruta<TAB>texto) y se arma datos/<idioma>/<archivo>.json con la misma estructura.

    python -I herramientas/json_textos.py extraer barrio.json            → todos los textos (ruta<TAB>texto)
    python -I herramientas/json_textos.py armar barrio.json en lista.tsv → datos/en/barrio.json (lo que no esté en la
                                                                           lista queda como el original)

No salen: ids, números, calles, teléfonos, rutas a archivos ni las notas de documentación (`nota` de la raíz).
"""
import json
import os
import sys

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATOS = os.path.join(R, "datos")
NO = {"id", "calle", "numero", "tipo", "icono", "voz", "residentes", "fono", "pos", "lugar", "sector", "si", "hecho", "carta",
      "objeto", "seccion", "color", "tinta", "en", "rot", "efecto", "recuerdo", "de_compra", "programa", "musica", "dial",
      "audio", "sonido", "archivo", "fondo", "estilo", "emblema", "forma", "zona", "desde", "noches", "precio", "num",
      "anio", "requiere", "condicion", "cuando", "rumores", "destino", "sin_salida", "renombrada_noche", "alias", "personas_id",
      "version", "icono_mapa", "numero_rayado", "rayado", "voz_id", "recados_id", "orden", "noche", "secreta", "fino",
      "de_tito", "regalo", "necesidad", "solo_noche", "carnet", "guia_1979", "edad", "nombre_corto_id", "rq", "personaje",
      "simbolo", "tinte", "equivale", "libreta", "misterio", "fecha_id", "letra", "plantilla", "recuerda", "estampilla", "matasellos", "rezago", "sello", "detalle_de"}


def _tiene_dicts(v):
    return isinstance(v, dict) or (isinstance(v, list) and any(isinstance(x, dict) for x in v))


def textos(nodo, ruta="", raiz=True):
    if isinstance(nodo, dict):
        for k, v in nodo.items():
            if k in NO and not _tiene_dicts(v):
                continue   # (una clave interna con un dato simple; si adentro hay diccionarios, ahí puede haber textos)
            if k.startswith("nota") and isinstance(v, str) and (raiz or len(v) > 120):
                continue   # las notas de documentación (las que se muestran son cortas)
            yield from textos(v, f"{ruta}/{k}", False)
    elif isinstance(nodo, list):
        for i, v in enumerate(nodo):
            yield from textos(v, f"{ruta}/{i}", False)
    elif isinstance(nodo, str) and any(c.isalpha() for c in nodo):
        yield ruta, nodo


def poner(nodo, partes, valor):
    for p in partes[:-1]:
        nodo = nodo[int(p)] if isinstance(nodo, list) else nodo[p]
    ult = partes[-1]
    if isinstance(nodo, list):
        nodo[int(ult)] = valor
    else:
        nodo[ult] = valor


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    orden, archivo = sys.argv[1], sys.argv[2]
    datos = json.load(open(os.path.join(DATOS, archivo), encoding="utf-8"))
    if orden == "extraer":
        for ruta, t in textos(datos):
            print(ruta + "\t" + t.replace("\n", "\\n"))   # (los saltos de línea, escritos «\n»)
    elif orden == "armar":
        idioma, lista = sys.argv[3], sys.argv[4]
        n = 0
        for linea in open(lista, encoding="utf-8").read().split("\n"):
            if "\t" not in linea:
                continue
            ruta, t = linea.split("\t", 1)
            t = t.replace("\\n", "\n")
            poner(datos, ruta.strip("/").split("/"), t)
            n += 1
        os.makedirs(os.path.join(DATOS, idioma), exist_ok=True)
        json.dump(datos, open(os.path.join(DATOS, idioma, archivo), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        print(f"datos/{idioma}/{archivo}: {n} textos")
