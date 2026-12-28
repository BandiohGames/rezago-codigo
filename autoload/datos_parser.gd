extends RefCounted
## Lectura de los archivos de `datos/` (barrio.json, libreta.txt, cartas/*.txt).
##
## Sin estado y SIN depender de autoloads: lo usan `Datos` (el juego), el
## validador y los tests. Los formatos están en PROTOTIPO.md §4.

## Noche desde la que existe cada herramienta (para saber si una pista se puede conseguir).
const NOCHE_HERRAMIENTA := {
	"lupa": 1, "guia": 2, "uv": 3, "mapa_ampliado": 5,
}

const SELLOS := ["entregar", "devolver", "rezago"]


static func leer_texto(ruta: String) -> String:
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()


# ----------------------------------------------------------------- barrio

static func leer_barrio(ruta: String) -> Dictionary:
	var d: Variant = JSON.parse_string(leer_texto(ruta))
	if not (d is Dictionary):
		return {}
	var lugares := {}
	for l in d.get("lugares", []):
		lugares[l["id"]] = l
	var personas := {}
	for p in d.get("personas", []):
		personas[p["id"]] = p
	var calles := {}
	for c in d.get("calles", []):
		calles[c["id"]] = c
	d["_lugares"] = lugares
	d["_personas"] = personas
	d["_calles"] = calles
	return d


# ----------------------------------------------------------------- libreta

## id de entrada -> { id, texto (con marcas), huecos:[{id, etiqueta}], uv:[texto],
##                    arrancada:bool, noche_desde:int }
static func leer_libreta(ruta: String) -> Dictionary:
	var out := {}
	var actual := ""
	var lineas: Array = []
	for linea in leer_texto(ruta).split("\n"):
		var l := linea.strip_edges(false, true)
		if l.begins_with("## "):
			_cerrar_entrada(out, actual, lineas)
			actual = l.substr(3).strip_edges()
			lineas = []
		elif l.begins_with("# ") or l == "#":
			continue
		elif actual != "":
			lineas.append(l)
	_cerrar_entrada(out, actual, lineas)
	return out


static func _cerrar_entrada(out: Dictionary, id: String, lineas: Array) -> void:
	if id == "":
		return
	var texto := "\n".join(lineas).strip_edges()
	var e := {"id": id, "texto": texto, "huecos": [], "uv": [], "arrancada": false, "noche_desde": 1}
	var re_hueco := RegEx.create_from_string("\\[hueco:([a-z0-9_]+)\\|([^\\]]*)\\]")
	for m in re_hueco.search_all(texto):
		e["huecos"].append({"id": m.get_string(1), "etiqueta": m.get_string(2)})
	var re_uv := RegEx.create_from_string("\\{uv:([^}]*)\\}")
	for m in re_uv.search_all(texto):
		e["uv"].append(m.get_string(1))
	e["arrancada"] = texto.contains("[arrancada]")
	var re_noche := RegEx.create_from_string("\\(noche>=(\\d+)\\)")
	var mn := re_noche.search(texto)
	if mn:
		e["noche_desde"] = int(mn.get_string(1))
	out[id] = e


# ------------------------------------------------------------------- guía

## La guía telefónica de 1979, en orden: [{ id, texto }]. Formato "id | texto".
static func leer_guia(ruta: String) -> Array:
	var out: Array = []
	for linea in leer_texto(ruta).split("\n"):
		var l := linea.strip_edges()
		if l == "" or l.begins_with("#"):
			continue
		var p := l.split("|", true, 1)
		if p.size() == 2:
			out.append({"id": p[0].strip_edges(), "texto": p[1].strip_edges()})
	return out


# ----------------------------------------------------------------- cartas

static func leer_carta(ruta: String) -> Dictionary:
	var txt := leer_texto(ruta)
	if txt == "":
		return {}
	var c := {
		"_ruta": ruta, "id": "", "noche": 1, "orden": 0, "hilo": "", "plantilla": "", "letra": "",
		"solucion": {}, "tambien": [], "neutral": false, "solo_telefono": false, "secreta": false, "si_misterio": "", "herramientas": [], "pistas": [], "no_prueban": [], "requiere": [],
		"falsa": {}, "descubre": [], "nombres": [], "peso_contador": 0, "largo_palabras": 0,
		"hechos": {}, "sobre": {}, "cuerpo": "", "intro": "", "lupa": [], "uv": [], "fino": [], "vista": [], "guia": [],
		"si": [], "si_no": [], "resultados": {}, "ayuda": {},
	}
	var seccion := ""
	var cuerpo: Array = []
	var intro: Array = []
	for linea in txt.split("\n"):
		var l := linea.strip_edges(false, true)
		if l.begins_with("== "):
			seccion = l.substr(3).strip_edges()
			continue
		match seccion:
			"":
				_cabecera(c, l)
			"hechos":
				if l.strip_edges() != "":
					var p := l.split("|", true, 1)
					if p.size() == 2:
						c["hechos"][p[0].strip_edges()] = p[1].strip_edges()
			"sobre", "resultados", "ayuda":
				var kv := _clave_valor(l)
				if not kv.is_empty():
					c[seccion][kv[0]] = kv[1]
			"lupa", "uv", "fino", "vista":
				if l.strip_edges() != "":
					var p := l.split("|", true, 2)
					if p.size() >= 2:
						# (sin archivador): una zona puede RECORDAR otra carta ya leída. En el hecho:
						# «f_base + recuerda:<carta>:<hecho>»; en el texto: «lo que se ve // lo que se recuerda».
						var hecho := p[2].strip_edges() if p.size() > 2 else ""
						var texto := p[1].strip_edges()
						var z := {"zona": p[0].strip_edges(), "texto": texto, "hecho": hecho}
						if "recuerda:" in hecho:
							var partes := hecho.split("+")
							z["hecho"] = partes[0].strip_edges() if not partes[0].strip_edges().begins_with("recuerda:") else ""
							var rq := partes[partes.size() - 1].strip_edges().split(":")
							z["recuerda"] = rq[1].strip_edges() if rq.size() > 1 else ""
							z["hecho_recuerdo"] = rq[2].strip_edges() if rq.size() > 2 else ""
						if "//" in texto:
							var tp := texto.split("//", true, 1)
							z["texto"] = tp[0].strip_edges()
							z["texto_recuerdo"] = tp[1].strip_edges()
						c[seccion].append(z)
			"guia":
				if l.strip_edges() != "":
					var p := l.split("|", true, 1)
					if p.size() == 2:
						c["guia"].append({"entrada": p[0].strip_edges(), "hecho": p[1].strip_edges()})
			"cuerpo":
				cuerpo.append(l)
			"intro":
				intro.append(l)
	c["cuerpo"] = "\n".join(cuerpo).strip_edges()
	c["intro"] = "\n".join(intro).strip_edges()
	return c


static func _clave_valor(l: String) -> Array:
	var i := l.find(":")
	if i <= 0:
		return []
	return [l.substr(0, i).strip_edges(), l.substr(i + 1).strip_edges()]


static func _cabecera(c: Dictionary, l: String) -> void:
	var kv := _clave_valor(l)
	if kv.is_empty():
		return
	var k: String = kv[0]
	var v: String = kv[1]
	match k:
		"id", "hilo", "plantilla", "letra", "muestra", "letra_muestra", "si_misterio":
			c[k] = v
		"noche", "orden", "peso_contador", "largo_palabras":
			c[k] = int(v)
		"neutral", "solo_telefono", "secreta":
			c[k] = (v == "si")
		"herramientas", "pistas", "no_prueban", "requiere", "descubre", "nombres":
			var lista: Array = []
			for x in v.split(","):
				if x.strip_edges() != "":
					lista.append(x.strip_edges())
			c[k] = lista
		"si", "si_no":
			c[k].append(_condicion(v))
		"solucion":
			c["solucion"] = _respuesta(v)
		"tambien":
			c["tambien"].append(_respuesta(v))
		"falsa":
			if v != "":
				var p := v.split("|", true, 1)
				c["falsa"] = {
					"hecho": p[0].strip_edges(),
					"descarte": p[1].strip_edges() if p.size() > 1 else "",
				}


## "n4_caja4 entregar"  ->  { carta, sello }
static func _condicion(v: String) -> Dictionary:
	var p := v.strip_edges().split(" ", false)
	return {"carta": p[0] if p.size() > 0 else "", "sello": p[1] if p.size() > 1 else ""}


## "devolver aro_7"  /  "rezago | nota"  ->  { sello, lugar, nota }
static func _respuesta(v: String) -> Dictionary:
	var partes := v.split("|", true, 1)
	var izq := partes[0].strip_edges().split(" ", false)
	return {
		"sello": izq[0] if izq.size() > 0 else "",
		"lugar": izq[1] if izq.size() > 1 else "",
		"nota": partes[1].strip_edges() if partes.size() > 1 else "",
	}


# ---------------------------------------------------- utilidades de texto

## Los ids de hecho marcados con [[oración|f_x]] dentro del cuerpo.
static func hechos_en_cuerpo(c: Dictionary) -> Array:
	var out: Array = []
	var re := RegEx.create_from_string("\\[\\[(.+?)\\|(f_[a-z0-9_]+)\\]\\]")
	for m in re.search_all(c["cuerpo"]):
		out.append(m.get_string(2))
	return out


## El cuerpo sin las marcas [[…|f_x]] (lo que lee el jugador, y sirve para contar palabras).
static func cuerpo_limpio(c: Dictionary) -> String:
	var re := RegEx.create_from_string("\\[\\[(.+?)\\|(f_[a-z0-9_]+)\\]\\]")
	return re.sub(filtrar_condicionales(c["cuerpo"]), "$1", true)


## Párrafos que dependen de lo que pasó antes (H03, auditoría): una línea del cuerpo que empieza con
## `{condición}` solo se lee si la condición se cumple. Condiciones: `llego:<carta>` (le llegó a quien era),
## `archivada:<carta>`, `casi:<carta>` (casa bien, timbre mal), `retuvo` (guardaste alguna); con `!` delante, al revés. Ver `Juego.cumple()`.
## Sin `cumple` (el validador, contar palabras) quedan todas las líneas, sin la marca.
const RE_CONDICIONAL := "^\\{(!?[a-z_]+(?::[a-z0-9_]+)?)\\}\\s*"


static func filtrar_condicionales(cuerpo: String, cumple: Callable = Callable()) -> String:
	if not "{" in cuerpo:
		return cuerpo
	var re := RegEx.create_from_string(RE_CONDICIONAL)
	var out: Array = []
	for linea in cuerpo.split("\n"):
		var m := re.search(linea)
		if m == null:
			out.append(linea)
		elif not cumple.is_valid() or bool(cumple.call(m.get_string(1))):
			out.append(linea.substr(m.get_end()))
	return "\n".join(out)


const _ABREVIATURAS := ["sr", "sra", "srta", "dr", "dra", "ud", "uds", "av", "avda", "sta", "sto", "pdte", "n"]


## El cuerpo partido en oraciones subrayables, en orden:
##   [{ texto, hechos:[f_x], antes }]
## `antes` es lo que se imprime antes de la oración: "" la primera, " " si sigue en la
## misma línea, "\n" por cada salto (una línea en blanco = "\n\n"). Una oración lleva el
## hecho de toda marca [[…|f_x]] que la toque, aunque la marca sea solo un trozo.
static func frases(c: Dictionary, cumple: Callable = Callable()) -> Array:
	# 1) texto limpio + rangos de cada marca
	var limpio := ""
	var rangos: Array = []   # {ini, fin, hecho}
	var re := RegEx.create_from_string("\\[\\[(.+?)\\|(f_[a-z0-9_]+)\\]\\]")
	var resto: String = filtrar_condicionales(c["cuerpo"], cumple)
	var pos := 0
	for m in re.search_all(resto):
		limpio += resto.substr(pos, m.get_start() - pos)
		var ini := limpio.length()
		limpio += m.get_string(1)
		rangos.append({"ini": ini, "fin": limpio.length(), "hecho": m.get_string(2)})
		pos = m.get_end()
	limpio += resto.substr(pos)

	# 2) línea por línea, oración por oración
	var out: Array = []
	var offset := 0
	var saltos := 0
	for linea in limpio.split("\n"):
		var largo := linea.length()
		if linea.strip_edges() == "":
			saltos += 1
		else:
			var primera := true
			for r in _oraciones(linea):
				# (18-oct) una oración con DOS datos marcados se parte en dos frases, una por dato: así cada uno se
				# subraya por separado y no se puede hilar dos veces desde lo mismo
				for t in _trozos(offset + r.x, offset + r.y, rangos):
					var ini: int = t.x
					var fin: int = t.y
					var hechos: Array = []
					for g in rangos:
						if g["ini"] < fin and g["fin"] > ini and not (g["hecho"] in hechos):
							hechos.append(g["hecho"])
					var antes := ""
					if not out.is_empty():
						antes = "\n".repeat(saltos + 1) if primera else " "
					out.append({"texto": limpio.substr(ini, fin - ini).strip_edges(false, true), "hechos": hechos, "antes": antes})
					primera = false
			saltos = 0
		offset += largo + 1
	return out


## Parte una oración [ini, fin) donde empieza cada dato marcado después del primero. Una oración con un solo dato (o
## ninguno) queda entera.
static func _trozos(ini: int, fin: int, rangos: Array) -> Array:
	var dentro: Array = rangos.filter(func(g): return g["ini"] < fin and g["fin"] > ini)
	dentro.sort_custom(func(a, b): return a["ini"] < b["ini"])
	var out: Array = []
	var desde := ini
	for k in range(1, dentro.size()):
		var corte := int(dentro[k]["ini"])
		if corte > desde and corte < fin:
			out.append(Vector2i(desde, corte))
			desde = corte
	out.append(Vector2i(desde, fin))
	return out


## Rangos (inicio, fin) de las oraciones de UNA línea. Corta tras . ! ? … (con comillas
## o paréntesis de cierre) seguidos de espacio; no corta en "Sr." ni en una inicial "J.".
static func _oraciones(linea: String) -> Array:
	var out: Array = []
	var n := linea.length()
	var ini := 0
	var i := 0
	while i < n:
		if linea[i] in ".!?…":
			var j := i
			while j + 1 < n and linea[j + 1] in ".!?…":
				j += 1
			var fin := j + 1
			while fin < n and linea[fin] in "\"»”’)":
				fin += 1
			var corta := fin >= n or linea[fin] == " "
			if corta and linea[i] == "." and j == i and _es_abreviatura(linea, i):
				corta = false
			if corta:
				out.append(_recortar(linea, ini, fin))
				while fin < n and linea[fin] == " ":
					fin += 1
				ini = fin
			i = maxi(fin, j + 1)
		else:
			i += 1
	if ini < n and linea.substr(ini).strip_edges() != "":
		out.append(_recortar(linea, ini, n))
	return out


static func _recortar(linea: String, ini: int, fin: int) -> Vector2i:
	while ini < fin and linea[ini] == " ":
		ini += 1
	while fin > ini and linea[fin - 1] == " ":
		fin -= 1
	return Vector2i(ini, fin)


static func _es_abreviatura(linea: String, punto: int) -> bool:
	var k := punto
	while k > 0 and linea[k - 1] != " " and linea[k - 1] != "(":
		k -= 1
	var palabra := linea.substr(k, punto - k)
	if palabra.length() == 1 and palabra == palabra.to_upper():
		return true   # inicial: "J. Pérez"
	return palabra.to_lower() in _ABREVIATURAS


static func contar_palabras(texto: String) -> int:
	return texto.split(" ", false).size() + texto.count("\n")  # aproximado, suficiente para el aviso
