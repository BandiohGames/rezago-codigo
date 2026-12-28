extends Node
## ★ AUTOLOAD "Datos" — carga barrio.json, libreta.txt y cartas/*.txt.
##
## Todo el texto del juego vive en `datos/`; este autoload solo lo lee (con
## `datos_parser.gd`) y lo ofrece por consultas. No guarda estado de partida:
## eso es de `Juego`.

const Parser := preload("res://autoload/datos_parser.gd")

const RUTA_BARRIO := "res://datos/barrio.json"
const RUTA_LIBRETA := "res://datos/libreta.txt"
const DIR_CARTAS := "res://datos/cartas/"
const RUTA_GUIA := "res://datos/guia.txt"
const RUTA_NOCHES := "res://datos/noches.json"
const RUTA_JUEGO := "res://datos/juego.json"
const RUTA_RADIO := "res://datos/radio.json"
const RUTA_ALMACEN := "res://datos/almacen.json"
const RUTA_RECUERDOS := "res://datos/recuerdos.json"
const RUTA_SECRETOS := "res://datos/secretos.json"

var barrio: Dictionary = {}
var libreta: Dictionary = {}
var juego: Dictionary = {}    # nombre, lema y versión (datos/juego.json)
var guia: Array = []          # guía telefónica de 1979: [{id, texto}]
var noches: Dictionary = {}   # "2" -> { fecha, recados, recuerda… }
var finales: Dictionary = {}  # "calido" / "agridulce" / "malo" -> { titulo, partes }
var manana: Dictionary = {}   # la mesa después del final: respuestas, caja de Eliseo y planilla (noches.json)
var tito: Dictionary = {}     # las líneas de Tito fuera de la apertura (noches.json → "tito")
var cartas: Dictionary = {}   # id -> carta
var radio: Dictionary = {}    # emisoras y lo que dicen cada noche (datos/radio.json)
## Dónde empieza y termina cada nota del noticiero en su audio (lo escribe herramientas/preparar_audio.py).
var noticiero: Dictionary = {}
var almacen: Dictionary = {}  # lo que vende la Nena (datos/almacen.json)
var secretos: Dictionary = {}  # (E4) los números rayados, la llamada de las 3:33 y el misterio (datos/secretos.json)
var ventanilla: Array = []    # lo que el barrio deja en la ventanilla (datos/recuerdos.json)


## Lo que se colecciona en la lata: todo menos los DETALLES de otra pieza (`detalle_de`: las iniciales del overol son
## un detalle de la foto de la plaza, no un recuerdo aparte: cuentan para el ojo de relojero, no para la lata ni el %).
func coleccionables() -> Array:
	return ventanilla.filter(func(r): return str(r.get("detalle_de", "")) == "")


func es_detalle(id: String) -> bool:
	for r in ventanilla:
		if str(r["id"]) == id:
			return str(r.get("detalle_de", "")) != ""
	return false


func _ready() -> void:
	cargar_todo()


## Idiomas (ver datos/i18n/LEEME.md): si el idioma activo no es el original (español de Chile) y existe el mismo archivo
## en `datos/<idioma>/` (p. ej. datos/en/cartas/n1_comico1.txt, datos/es_ES/libreta.txt), se lee ese; si no, el original.
## (19-oct) Primero la carpeta del código completo (es_ES, pt_BR, zh_CN) y después la del idioma solo (en, de…): con
## solo las dos letras, «es_ES» leía el original chileno.
func en_idioma(ruta: String) -> String:
	var loc := TranslationServer.get_locale()
	if loc == "" or loc == "es" or loc == "es_CL":
		return ruta
	for carpeta in [loc, loc.left(2)]:
		if carpeta == "es":
			continue
		var otra := ruta.replace("res://datos/", "res://datos/%s/" % carpeta)
		if FileAccess.file_exists(otra):
			return otra
	return ruta


func cargar_todo() -> void:
	barrio = Parser.leer_barrio(en_idioma(RUTA_BARRIO))
	libreta = Parser.leer_libreta(en_idioma(RUTA_LIBRETA))
	guia = Parser.leer_guia(en_idioma(RUTA_GUIA))
	var j: Variant = JSON.parse_string(Parser.leer_texto(en_idioma(RUTA_JUEGO)))
	juego = j if j is Dictionary else {}
	var n: Variant = JSON.parse_string(Parser.leer_texto(en_idioma(RUTA_NOCHES)))
	noches = n.get("noches", {}) if n is Dictionary else {}
	finales = n.get("finales", {}) if n is Dictionary else {}
	manana = n.get("manana", {}) if n is Dictionary else {}
	tito = n.get("tito", {}) if n is Dictionary else {}
	var r: Variant = JSON.parse_string(Parser.leer_texto(en_idioma(RUTA_RADIO)))
	radio = r if r is Dictionary else {}
	var nt: Variant = JSON.parse_string(Parser.leer_texto(en_idioma("res://datos/radio_noticiero.json")))
	noticiero = nt if nt is Dictionary else {}
	var al: Variant = JSON.parse_string(Parser.leer_texto(en_idioma(RUTA_ALMACEN)))
	almacen = al if al is Dictionary else {}
	var rc: Variant = JSON.parse_string(Parser.leer_texto(en_idioma(RUTA_RECUERDOS)))
	ventanilla = rc.get("recuerdos", []) if rc is Dictionary else []
	var sc: Variant = JSON.parse_string(Parser.leer_texto(en_idioma(RUTA_SECRETOS)))
	secretos = sc if sc is Dictionary else {}
	cartas = {}
	for archivo in DirAccess.get_files_at(DIR_CARTAS):
		if archivo.get_extension() != "txt":
			continue
		var ruta := DIR_CARTAS + archivo
		var traducida := en_idioma(ruta)
		var c := Parser.leer_carta(traducida)
		if traducida != ruta and not c.is_empty():
			_con_original(c, Parser.leer_carta(ruta))
		if not c.is_empty() and c["id"] != "":
			cartas[c["id"]] = c
	print("Datos: %d lugares, %d personas, %d entradas de libreta, %d cartas." % [
		lugares().size(), barrio.get("_personas", {}).size(), libreta.size(), cartas.size()])


## (19-oct) Una carta traducida guarda también el texto original de cada zona (`texto_es`) y su sobre (`sobre_es`):
## varios dibujos y estilos se deciden por palabras del original («pintura azul» → la motita, «café» → la mancha,
## «Para …» → el motivo del timbre de rezago), y la traducción no tiene por qué decir esas mismas palabras.
func _con_original(c: Dictionary, orig: Dictionary) -> void:
	c["sobre_es"] = orig.get("sobre", {})
	for herr in ["lupa", "uv", "fino", "vista"]:
		var por_zona := {}
		for z in orig.get(herr, []):
			por_zona[str(z["zona"])] = str(z["texto"])
		for z in c.get(herr, []):
			z["texto_es"] = por_zona.get(str(z["zona"]), str(z["texto"]))


# ---------------------------------------------------------------- consultas

func lugares() -> Dictionary:
	return barrio.get("_lugares", {})


func lugar(id: String) -> Dictionary:
	return lugares().get(id, {})


func persona(id: String) -> Dictionary:
	return barrio.get("_personas", {}).get(id, {})


## "Av. Las Golondrinas 112", "Pasaje Los Aromos 7", "La Plaza s/n"
func direccion(lugar_id: String) -> String:
	var l := lugar(lugar_id)
	if l.is_empty():
		return lugar_id
	var calle: Dictionary = barrio.get("_calles", {}).get(l["calle"], {})
	return "%s %s" % [calle.get("nombre", l["calle"]), l["numero"]]


## El lugar que hoy está en esa dirección ("Los Castaños 55" -> "cas_55"), o "" si ya no existe.
func lugar_por_direccion(dir: String) -> String:
	for id in lugares():
		if direccion(id) == dir:
			return id
	return ""


## Cómo se llama una página de la libreta en la lista.
func nombre_libreta(id: String) -> String:
	if id == "portada":
		return tr("Portada")
	if id == "pla_kiosco":
		return tr("Kiosco / La Plaza 3")
	return direccion(id) if not lugar(id).is_empty() else id


## Lugares que se dibujan en el mapa esa noche.
func lugares_visibles(noche: int) -> Array:
	var out: Array = []
	for id in lugares():
		var l: Dictionary = lugares()[id]
		if int(l.get("noche_desde", 1)) <= noche:
			out.append(l)
	return out


## Lo mismo, sin la oficina de correos (que no es destino de ninguna carta).
func destinos_visibles(noche: int) -> Array:
	return lugares_visibles(noche).filter(func(l): return l.get("destino", true))


## Dos lugares que son la misma respuesta (kiosco ↔ La Plaza 3).
func mismo_lugar(a: String, b: String) -> bool:
	if a == b:
		return true
	return lugar(a).get("equivale", "") == b or lugar(b).get("equivale", "") == a


## La fecha del turno: { dia, num, mes, anio } de la tarde en que empieza, o de la madrugada en que termina.
func fecha(noche: int, madrugada: bool = false) -> Dictionary:
	return noches.get(str(noche), {}).get("madrugada" if madrugada else "fecha", {})


## "jueves 4 de julio de 1996" (o, con corto, "jueves 4 de julio"). El orden lo decide cada idioma; los nombres del día
## y del mes vienen de noches.json (el traducido, en datos/<idioma>/).
func fecha_texto(noche: int, madrugada: bool = false, corto: bool = false) -> String:
	var f := fecha(noche, madrugada)
	if f.is_empty():
		return tr("Noche %d") % noche
	var partes := {"dia": f["dia"], "num": int(f["num"]), "mes": f["mes"], "anio": int(f["anio"])}
	if corto:
		# TL: date without the year, e.g. "jueves 4 de julio". {dia} weekday, {num} day number, {mes} month name
		return tr("{dia} {num} de {mes}").format(partes)
	# TL: full date, e.g. "jueves 4 de julio de 1996". {dia} weekday, {num} day number, {mes} month name, {anio} year
	return tr("{dia} {num} de {mes} de {anio}").format(partes)


## "jue 4 jul" (para listas apretadas). Las abreviaturas: `dia_breve` y `mes_breve` en noches.json, si el idioma las
## necesita (en chino o japonés, cortar en tres letras no sirve); si no, las tres primeras letras.
func fecha_breve(noche: int) -> String:
	var f := fecha(noche)
	if f.is_empty():
		return "N%d" % noche
	var partes := {"dia": str(f.get("dia_breve", str(f["dia"]).left(3))), "num": int(f["num"]), "mes": str(f.get("mes_breve", str(f["mes"]).left(3)))}
	# TL: short date for tight lists, e.g. "jue 4 jul". {dia} short weekday, {num} day number, {mes} short month
	return tr("{dia} {num} {mes}").format(partes)


## Los recados de Tito al empezar esa noche (PROPUESTA_TITO.md): uno por papelito. Solo lo que hace falta para jugar.
func recados(noche: int) -> Array:
	return noches.get(str(noche), {}).get("recados", [])


## (D3, playtest 14-oct) Los recados que no hacen falta para jugar: Tito los deja en el pinche durante la noche.
func recados_sueltos(noche: int) -> Array:
	return noches.get(str(noche), {}).get("recados_sueltos", [])


## La explicación completa, en recados (Tito la repite si se le llama sin carta en la mesa); [] si esa noche no hay.
func recados_larga(noche: int) -> Array:
	return noches.get(str(noche), {}).get("recados_larga", [])


## ¿El primer recado de esa noche lleva el carnet de Tito? (la noche 1: la única vez que se le ve la cara)
func con_carnet(noche: int) -> bool:
	return bool(noches.get(str(noche), {}).get("carnet", false))


## Lo que Tito recuerda de la noche anterior: [{ carta, si_correcta, si_no }].
func recuerdos(noche: int) -> Array:
	return noches.get(str(noche), {}).get("recuerda", [])


func cartas_de_noche(noche: int) -> Array:
	var out: Array = []
	for id in cartas:
		if int(cartas[id]["noche"]) == noche:
			out.append(cartas[id])
	out.sort_custom(func(x, y): return int(x["orden"]) < int(y["orden"]) if int(x["orden"]) != int(y["orden"]) else str(x["id"]) < str(y["id"]))
	return out
