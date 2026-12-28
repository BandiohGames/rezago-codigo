extends Node
## LOGROS (E3, docs/propuestas/PROPUESTA_LOGROS.md): las chapitas. Se guardan APARTE de la partida, en
## `user://logros.cfg` (la misma carpeta de la partida), y sobreviven a «empezar de nuevo». La lista y sus textos
## están en `datos/logros.json`; aquí, solo cuándo se gana cada una (todo se lee de `Juego`, nada se escribe en él).
##
## `revisar()` mira el estado de la partida y da lo que ya se cumple; el escritorio la llama al refrescar la mesa
## (es barata). Lo que pasa en un instante y no queda en el estado (leer la carta de Eliseo en el final malo) se da
## con `dar()`. Al ganar una avisa `ganado` (el escritorio baja la manga de Tito con la chapita).

signal ganado(id: String)

const RUTA_JUEGO := "user://logros.cfg"
const RUTA_PRUEBAS := "user://prueba_logros.cfg"
const CARTA_ARTURO := "n5_suelta6"
const CARTA_ELISEO := "n5_caja5"
const CARTA_PASCUERO := "n2_suelta2"

var lista: Array = []          # [{ id, seccion, nombre, como, icono, color, secreto }]
var secciones: Array = []      # [{ id, nombre }]
var ganados: Dictionary = {}   # id -> fecha (unix)
## Al abrir el juego por primera vez con logros, lo que la partida ya cumplía se da sin aviso (L-E).
var migrado := false
## Las pruebas y las capturas (`-s script`) usan otro archivo, que parte vacío: nunca tocan los logros del jugador.
var ruta := RUTA_JUEGO
## (playtest 15-oct M-5, «Progreso»): lo que SUMA entre partidas, en el mismo archivo y con la misma regla (sobrevive a
## «empezar de nuevo»): los contadores del cartero y lo que se encontró alguna vez (para el % del juego).
var progreso := {"partidas": 0, "terminadas": 0, "segundos": 0.0, "cartas_bien": 0, "fundamentadas": 0, "llamadas": 0, "sobres": 0}
var vistos := {"finales": [], "estampillas": [], "recuerdos": [], "secretos": []}
var _sin_guardar := 0.0   # el tiempo de juego se guarda cada minuto (y al cerrar)


func _init() -> void:
	if "-s" in OS.get_cmdline_args() or "--script" in OS.get_cmdline_args():   # (los scripts sueltos nunca tocan lo del jugador, ni antes del primer cuadro)
		ruta = RUTA_PRUEBAS


## Los nombres y textos de los logros, en el idioma activo (datos/<idioma>/logros.json si existe). Se vuelve a llamar al
## cambiar de idioma.
func cargar_textos() -> void:
	var f := FileAccess.open(Datos.en_idioma("res://datos/logros.json"), FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			lista = d.get("logros", [])
			secciones = d.get("secciones", [])


func _ready() -> void:
	if ruta == RUTA_PRUEBAS:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))
	cargar_textos()
	var cfg := ConfigFile.new()
	if cfg.load(ruta) == OK:
		for id in cfg.get_section_keys("ganados") if cfg.has_section("ganados") else []:
			ganados[id] = int(cfg.get_value("ganados", id, 0))
		migrado = bool(cfg.get_value("estado", "migrado", false))
		for k in progreso:
			progreso[k] = cfg.get_value("progreso", k, progreso[k])
		for k in vistos:
			vistos[k] = Array(cfg.get_value("vistos", k, []))
	# (playtest 15-oct D-4): la escala, el concurso y E.T. ya no existen (los reemplazaron Doc y Big Smoke); no cuentan
	for viejo in ["escala", "concurso", "et"]:
		vistos["secretos"].erase(viejo)


func _guardar() -> void:
	var cfg := ConfigFile.new()
	for id in ganados:
		cfg.set_value("ganados", id, ganados[id])
	cfg.set_value("estado", "migrado", migrado)
	for k in progreso:
		cfg.set_value("progreso", k, progreso[k])
	for k in vistos:
		cfg.set_value("vistos", k, vistos[k])
	cfg.save(ruta)
	_sin_guardar = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _sin_guardar > 0.0:
		_guardar()


# ------------------------------------------------------------------ progreso (M-5)

## Suma a un contador del progreso (y guarda).
func sumar(clave: String, n: float = 1.0) -> void:
	progreso[clave] = progreso.get(clave, 0) + (n if clave == "segundos" else int(n))
	_guardar()


## El tiempo jugado (lo llama el escritorio cada cuadro): se guarda cada minuto.
func jugando(delta: float) -> void:
	progreso["segundos"] = float(progreso["segundos"]) + delta
	_sin_guardar += delta
	if _sin_guardar >= 60.0:
		_guardar()


## Anota que algo se encontró alguna vez (un final, una estampilla, un recuerdo, un secreto). true si es nuevo.
func ver(categoria: String, id: String) -> bool:
	if id == "" or (vistos[categoria] as Array).has(id):
		return false
	(vistos[categoria] as Array).append(id)
	return true


## Al cerrar una noche (una sola vez por noche): lo que hizo el cartero, al expediente.
func sumar_noche() -> void:
	var j := Juego
	for c in j.cartas_de_la_noche():
		if c.get("secreta", false):
			continue
		var h: Dictionary = j.historial.get(c["id"], {})
		if bool(h.get("correcta", false)):
			progreso["cartas_bien"] = int(progreso["cartas_bien"]) + 1
		if j.esta_bien_fundamentada(c["id"]):
			progreso["fundamentadas"] = int(progreso["fundamentadas"]) + 1
	progreso["llamadas"] = int(progreso["llamadas"]) + j.planilla.size()
	progreso["sobres"] = int(progreso["sobres"]) + int(j.saco.get(str(j.noche), {}).get("sobres", 0))
	if j.final != "":
		progreso["terminadas"] = int(progreso["terminadas"]) + 1
	_guardar()


## Los secretos que hay (los números rayados, el 79 79 79, la llamada de las 3:33 y la carta cifrada).
func total_secretos() -> int:
	return Datos.secretos.get("numeros", []).size() + 3


## (26-oct: «8 of 7» en secretos) Los secretos que SÍ existen hoy: lo que quedó anotado de una versión vieja, o de un secreto que se
## reemplazó, no cuenta ni en el total ni en el porcentaje.
func secretos_vistos() -> int:
	var validos: Array = ["79", "333", "cripto"]
	for n in Datos.secretos.get("numeros", []):
		validos.append(str(n["id"]))
	return (vistos["secretos"] as Array).filter(func(s): return str(s) in validos).size()


## Lo visto de una categoría, nunca más que lo que hay (estampillas y recuerdos también pueden traer ids de versiones viejas).
func vistos_de(cat: String) -> int:
	match cat:
		"secretos":
			return mini(secretos_vistos(), total_secretos())
		"estampillas":
			return mini((vistos["estampillas"] as Array).size(), total_estampillas())
		"recuerdos":
			return mini((vistos["recuerdos"] as Array).filter(func(r): return not Datos.es_detalle(str(r))).size(), Datos.coleccionables().size())
	return (vistos[cat] as Array).size()


## Cuánto del juego se ha visto alguna vez, de 0 a 100: logros, finales, estampillas, recuerdos y secretos.
func porcentaje() -> int:
	var hay: int = lista.size() + 3 + total_estampillas() + Datos.coleccionables().size() + total_secretos()
	var visto: int = ganados.size() + vistos["finales"].size() + vistos_de("estampillas") + vistos_de("recuerdos") + vistos_de("secretos")
	return clampi(int(round(100.0 * visto / maxf(hay, 1.0))), 0, 100)


func logro(id: String) -> Dictionary:
	for l in lista:
		if l["id"] == id:
			return l
	return {}


func tiene(id: String) -> bool:
	return Ajustes.ver_todo or ganados.has(id)


func cuantos() -> int:
	return ganados.size()


## Da un logro (si existe y no se tenía). `silencio`: sin aviso (lo de antes, al migrar). true si es nuevo.
func dar(id: String, silencio: bool = false) -> bool:
	if ganados.has(id) or logro(id).is_empty():
		return false
	ganados[id] = int(Time.get_unix_time_from_system())
	_guardar()
	SessionLog.log_event("LOGRO", id)
	if not silencio:
		ganado.emit(id)
	return true


## La primera vez que el juego abre una partida con logros: lo que ya cumple, sin aviso.
func migrar() -> void:
	if migrado:
		return
	revisar(true)
	migrado = true
	_guardar()


## Mira la partida y da lo que ya se cumple. `en_manana`: ya se está en la mañana del final (los finales y lo que
## mira la partida entera se dan recién ahí, no al cerrar la última noche: sería adelantar el final).
func revisar(silencio: bool = false, en_manana: bool = false) -> void:
	if lista.is_empty():
		return
	var j := Juego
	# --- oficio
	for id in j.estados:
		if j.esta_bien_fundamentada(id):
			dar("conforme", silencio)
			break
	if j.noche_cerrada_ya:
		var cartas: Array = j.cartas_de_la_noche()
		if not cartas.is_empty():
			var redonda := true
			var sin_tito := true
			for c in cartas:
				var e: Dictionary = j.estados.get(c["id"], {})
				if e.is_empty() or c.get("secreta", false):
					continue
				if not (j.evaluar(c["id"], str(e["sello"]), str(e["lugar"]))["correcta"] and j.esta_bien_fundamentada(c["id"])):
					redonda = false
				if int(e.get("pistas", 0)) > 0:
					sin_tito = false
			if redonda:
				dar("noche_redonda", silencio)
			if sin_tito:
				dar("sin_preguntar", silencio)
		if j.noche >= 5 and j.activo("velas"):
			dar("velas", silencio)
	for n in j.saco:
		var s: Dictionary = j.saco[n]
		if int(s.get("sobres", 0)) > 0 and int(s.get("aciertos", 0)) >= int(s.get("sobres", 0)):
			dar("saco_al_dia", silencio)
			break
	# --- historia y el barrio (lo que ya pasó con las cartas)
	if j.llego(CARTA_ARTURO):
		dar("del_norte", silencio)
	if j.llego(CARTA_ELISEO):
		dar("la_de_la_caja", silencio)
	if j.como_quedo(CARTA_ELISEO) == "archivada":
		dar("ser_eliseo", silencio)
	if j.llego(CARTA_PASCUERO):
		dar("polo_norte", silencio)
	if j.estampillas.size() >= total_estampillas():
		dar("album", silencio)
	var lata := Datos.coleccionables()
	if not lata.is_empty() and lata.all(func(r): return j.recuerdos.has(r["id"])):
		dar("lata_llena", silencio)
	var finos := Datos.ventanilla.filter(func(r): return bool(r.get("fino", false)) and str(r.get("carta", "")) != "")
	if not finos.is_empty() and finos.all(func(r): return j.recuerdos.has(r["id"])):
		dar("ojo_de_relojero", silencio)
	if j.pan_estado == "convidado":
		dar("pan_pal_tito", silencio)
	# (19-oct) la colecta del puente: cuenta cuando ya no se puede devolver (la noche siguiente a comprarla)
	var colecta = j.compras.get("colecta")
	if colecta != null and (not (colecta is int) or int(colecta) < j.noche):
		dar("tablones", silencio)
	# --- secretos
	if j.llamo_1979:
		dar("fono_1979", silencio)
	var rayados: Array = Datos.secretos.get("numeros", [])
	if not rayados.is_empty() and rayados.all(func(n): return j.secretos_llamados.has(str(n["id"]))):
		dar("numero_equivocado", silencio)
	if j.recuerdos.has("carnet_tito"):
		dar("el_carnet", silencio)
	var borradas := paginas_con_uv()
	if not borradas.is_empty() and borradas.all(func(p): return j.uv_libreta.has(p)):
		dar("lo_que_borro", silencio)
	# --- lo encontrado alguna vez (M-5): para el % del juego
	var nuevo := false
	for e in j.estampillas:
		nuevo = ver("estampillas", str(e)) or nuevo
	for r in j.recuerdos:
		if not Datos.es_detalle(str(r)):
			nuevo = ver("recuerdos", str(r)) or nuevo
	for s in j.secretos_llamados:
		nuevo = ver("secretos", str(s)) or nuevo
	if j.llamo_1979:
		nuevo = ver("secretos", "79") or nuevo
	if j.misterio.has("3"):
		nuevo = ver("secretos", "333") or nuevo
	# la carta que nadie sabe leer: basta con tenerla en la mesa
	if (j.estados.has("n5_cifrado") and j.estados["n5_cifrado"]["estado"] != "en_bandeja") or j.como_quedo("n5_cifrado") != "":
		dar("el_criptograma", silencio)
		nuevo = ver("secretos", "cripto") or nuevo
	if en_manana and j.final != "":
		nuevo = ver("finales", j.final) or nuevo
	if nuevo:
		_guardar()
	# --- la mañana del final
	if en_manana and j.final != "":
		match j.final:
			"calido":
				dar("manana_tibia", silencio)
			"agridulce":
				dar("manana_nublada", silencio)
		if not j.historial.is_empty() and j.historial.values().all(func(h): return bool(h.get("correcta", false)) and str(h.get("como", "")) != "fallada"):
			dar("cartero_de_oficio", silencio)
		if j.notas_devueltas.is_empty():
			dar("a_la_primera", silencio)


## Cuántas estampillas distintas hay en el álbum (una por tipo de las cartas, como lo arma la lata).
func total_estampillas() -> int:
	var SV := load("res://scenes/componentes/sobre_visual.gd")
	var vistas := {}
	for id in Datos.cartas:
		var e: String = SV.estampilla_de(Datos.cartas[id])
		if e != "":
			vistas[e] = true
	return vistas.size()


## Las páginas de la libreta donde Eliseo borró algo (lo que se lee con la UV).
func paginas_con_uv() -> Array:
	var out: Array = []
	for id in Datos.libreta:
		if "{uv:" in str(Datos.libreta[id].get("texto", "")):
			out.append(id)
	return out
