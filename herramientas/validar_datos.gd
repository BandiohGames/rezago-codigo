extends SceneTree
## VALIDADOR DE DATOS — se corre sin abrir el juego:
##
##   Godot --headless --path . -s res://herramientas/validar_datos.gd
##
## Sale con código 1 si hay errores (así sirve en probar.ps1 y antes de cada build).
## Las reglas son las de PROTOTIPO.md §4.4.

const Parser := preload("res://autoload/datos_parser.gd")

var errores: Array[String] = []
var avisos: Array[String] = []
var guia_ids := {}   # id de entrada de la guía de 1979 -> true
var refs_cartas: Array = []   # [carta, carta referida, dónde]: se comprueban cuando ya se leyeron todas
var todas := {}              # id -> carta


func _init() -> void:
	var barrio := Parser.leer_barrio("res://datos/barrio.json")
	var libreta := Parser.leer_libreta("res://datos/libreta.txt")
	if barrio.is_empty():
		errores.append("barrio.json no se pudo leer o no es un objeto JSON.")
	if libreta.is_empty():
		errores.append("libreta.txt no se pudo leer o no tiene entradas.")

	for g in Parser.leer_guia("res://datos/guia.txt"):
		guia_ids[g["id"]] = true
	var ids_vistos := {}
	var n := 0
	for archivo in DirAccess.get_files_at("res://datos/cartas/"):
		if archivo.get_extension() != "txt":
			continue
		n += 1
		var c := Parser.leer_carta("res://datos/cartas/" + archivo)
		if c.is_empty() or c["id"] == "":
			errores.append("%s: no se pudo leer o falta `id`." % archivo)
			continue
		if ids_vistos.has(c["id"]):
			errores.append("%s: id repetido (%s)." % [archivo, c["id"]])
		ids_vistos[c["id"]] = true
		todas[c["id"]] = c
		if archivo.get_basename() != c["id"]:
			avisos.append("%s: el nombre del archivo no coincide con el id (%s)." % [archivo, c["id"]])
		_validar_carta(c, barrio, libreta)

	for r in refs_cartas:
		if not todas.has(r[1]):
			errores.append("%s: %s apunta a una carta que no existe («%s»)." % [r[0], r[2], r[1]])
		elif r[2] == "recuerda" and int(todas[r[1]]["noche"]) >= int(todas[r[0]]["noche"]):
			errores.append("%s: recuerda «%s», que no es de una noche anterior." % [r[0], r[1]])

	# Las cartas de una misma noche con el mismo `orden` solo valen si son ramas excluyentes (`si`/`si_no`).
	var por_orden := {}
	for c in todas.values():
		var k := "%d/%d" % [c["noche"], c["orden"]]
		if not por_orden.has(k):
			por_orden[k] = []
		por_orden[k].append(c)
	for k in por_orden:
		if por_orden[k].size() > 1 and por_orden[k].filter(func(x): return not x.get("secreta", false)).any(func(x): return x["si"].is_empty() and x["si_no"].is_empty()) and por_orden[k].filter(func(x): return not x.get("secreta", false)).size() > 1:
			errores.append("noche/orden %s repetido sin condiciones: %s." % [k, ", ".join(por_orden[k].map(func(x): return x["id"]))])

	for a in avisos:
		print("  aviso: ", a)
	for e in errores:
		print("  ERROR: ", e)
	if errores.is_empty():
		print("VALIDACION: OK (%d cartas, %d avisos)" % [n, avisos.size()])
	else:
		print("VALIDACION: FALLO (%d errores)" % errores.size())
	quit(0 if errores.is_empty() else 1)


func _validar_carta(c: Dictionary, barrio: Dictionary, libreta: Dictionary) -> void:
	var id: String = c["id"]
	var lugares: Dictionary = barrio.get("_lugares", {})
	var noche: int = c["noche"]

	# 1. Soluciones: sello válido y lugar existente (y ya visible esa noche).
	var respuestas: Array = [c["solucion"]]
	respuestas.append_array(c["tambien"])
	if c["solucion"].is_empty() or c["solucion"].get("sello", "") == "":
		errores.append("%s: falta `solucion`." % id)
	for r in respuestas:
		if r.get("sello", "") not in Parser.SELLOS:
			errores.append("%s: sello inválido «%s»." % [id, r.get("sello", "")])
		elif r["sello"] == "rezago":
			if r.get("lugar", "") != "":
				errores.append("%s: REZAGO no lleva lugar." % id)
		else:
			var lg: String = r.get("lugar", "")
			if not lugares.has(lg):
				errores.append("%s: la solución apunta a un lugar que no existe («%s»)." % [id, lg])
			elif int(lugares[lg].get("noche_desde", 1)) > noche:
				errores.append("%s: el lugar «%s» aún no existe en la noche %d." % [id, lg, noche])

	if c.get("secreta", false):   # la carta cifrada no se resuelve por deducción: solo se sella REZAGO
		if c["solucion"].get("sello", "") != "rezago":
			errores.append("%s: una carta secreta se resuelve con REZAGO." % id)
		return

	# 2. Pistas: al menos 2 y como máximo 1 falsa.
	if c["pistas"].size() < 2:
		errores.append("%s: tiene %d pistas (mínimo 2 que convergen)." % [id, c["pistas"].size()])

	# 3. Todo hecho usado está declarado.
	var fuentes := {}   # hecho -> herramienta mínima ("" = cuerpo)
	for h in Parser.hechos_en_cuerpo(c):
		if not c["hechos"].has(h):
			errores.append("%s: [[…|%s]] no está declarado en == hechos." % [id, h])
		fuentes[h] = ""
	for z in c["vista"]:   # lo que se ve a simple vista se anota solo: como el cuerpo, sin herramienta
		if z["hecho"] != "":
			if not c["hechos"].has(z["hecho"]):
				errores.append("%s: la zona a la vista «%s» da un hecho no declarado (%s)." % [id, z["zona"], z["hecho"]])
			fuentes[z["hecho"]] = ""
	for herr in ["lupa", "uv"]:
		for z in c[herr]:
			if z["hecho"] != "":
				if not c["hechos"].has(z["hecho"]):
					errores.append("%s: la zona %s «%s» da un hecho no declarado (%s)." % [id, herr, z["zona"], z["hecho"]])
				if not fuentes.has(z["hecho"]) or fuentes[z["hecho"]] != "":
					fuentes[z["hecho"]] = herr
			if str(z.get("recuerda", "")) != "":   # reconoce otra carta: que exista, sea anterior y el hecho esté declarado
				refs_cartas.append([id, z["recuerda"], "recuerda"])
				if not c["hechos"].has(str(z.get("hecho_recuerdo", ""))):
					errores.append("%s: la zona «%s» recuerda un hecho no declarado (%s)." % [id, z["zona"], z.get("hecho_recuerdo", "")])
				if not fuentes.has(str(z["hecho_recuerdo"])):
					fuentes[str(z["hecho_recuerdo"])] = "recuerda"

	# 3b. La guía telefónica: la entrada existe y el hecho está declarado.
	for g in c["guia"]:
		if not guia_ids.has(g["entrada"]):
			errores.append("%s: `== guia` apunta a una entrada que no existe en guia.txt («%s»)." % [id, g["entrada"]])
		if not c["hechos"].has(g["hecho"]):
			errores.append("%s: la entrada de guía «%s» da un hecho no declarado (%s)." % [id, g["entrada"], g["hecho"]])
		if not fuentes.has(g["hecho"]):
			fuentes[g["hecho"]] = "guia"

	var re_cond := RegEx.create_from_string("^\\{([^}]*)\\}")
	var re_bien := RegEx.create_from_string(Parser.RE_CONDICIONAL)
	for linea in str(c["cuerpo"]).split("\n"):
		var mc := re_cond.search(linea)
		if mc == null:
			continue
		if re_bien.search(linea) == null:
			errores.append("%s: párrafo condicional mal escrito «%s» (usa {llego:carta}, {!llego:carta}, {archivada:carta} o {retuvo})." % [id, mc.get_string(0)])
		elif ":" in mc.get_string(1):
			refs_cartas.append([id, mc.get_string(1).get_slice(":", 1), "párrafo condicional"])
	for cond in c["si"] + c["si_no"]:
		refs_cartas.append([id, cond["carta"], "si/si_no"])
		if cond["sello"] not in Parser.SELLOS:
			errores.append("%s: condición con sello inválido «%s»." % [id, cond["sello"]])

	# 4. Cada pista se puede conseguir esa noche.
	for p in c["pistas"]:
		if p.begins_with("lib_"):
			var e: String = p.substr(4)
			if not libreta.has(e):
				errores.append("%s: la pista %s apunta a una entrada de libreta que no existe." % [id, p])
			elif int(libreta[e]["noche_desde"]) > noche:
				errores.append("%s: la pista %s aún no está en la libreta la noche %d." % [id, p, noche])
		elif p.begins_with("f_"):
			if not c["hechos"].has(p):
				errores.append("%s: la pista %s no está declarada en == hechos." % [id, p])
			elif not fuentes.has(p):
				errores.append("%s: la pista %s no se puede conseguir (ni en el cuerpo, ni a la vista, ni con lupa/UV)." % [id, p])
			elif fuentes[p] != "" and int(Parser.NOCHE_HERRAMIENTA.get(fuentes[p], 99)) > noche:
				errores.append("%s: la pista %s exige «%s», que llega después de la noche %d." % [id, p, fuentes[p], noche])
			elif fuentes[p] != "" and fuentes[p] not in c["herramientas"]:
				errores.append("%s: la pista %s usa «%s» pero la carta no lo lista en `herramientas`." % [id, p, fuentes[p]])
		else:
			errores.append("%s: pista con formato desconocido («%s»; usa f_… o lib_…)." % [id, p])

	# 4b. El hilo rojo necesita DOS hechos distintos de los que partir, y solo se puede partir de lo que
	#     está en la carta o el sobre (una frase del cuerpo, o una zona de lupa/UV), no de la guía ni del
	# archivador. Sin esto la carta nunca da COINCIDE (H01, auditoría pasó en 3 cartas).
	var origenes: Array = c["pistas"].filter(func(p): return p.begins_with("f_") and fuentes.get(p, "x") in ["", "lupa", "uv"])
	if not c["pistas"].is_empty() and origenes.size() < 2:
		errores.append("%s: el hilo rojo solo puede partir de %d pista(s) de la carta/sobre (%s); hacen falta 2 para COINCIDE." % [id, origenes.size(), ", ".join(origenes)])

	# 5. Los huecos que descubre existen.
	var huecos := {}
	for e in libreta.values():
		for h in e["huecos"]:
			huecos[h["id"]] = true
	for d in c["descubre"]:
		if not huecos.has(d):
			errores.append("%s: `descubre` el hueco «%s», que no existe en libreta.txt." % [id, d])

	# 6. La pista falsa se descarta con algo que existe.
	if not c["falsa"].is_empty():
		var d: String = c["falsa"].get("descarte", "").replace("se descarta con ", "").strip_edges()
		if d == "":
			avisos.append("%s: la pista falsa no dice con qué se descarta." % id)

	# 6b. Las notas de error por casa (`fallo_<lugar>`): la casa existe esa noche y no es la respuesta (ahí no hay error).
	for k in c["resultados"]:
		if not str(k).begins_with("fallo_") or k == "fallo_sello":
			continue
		var lf := str(k).trim_prefix("fallo_")
		if not lugares.has(lf):
			errores.append("%s: `%s` nombra un lugar que no existe." % [id, k])
		elif int(lugares[lf].get("noche_desde", 1)) > noche:
			errores.append("%s: `%s`: ese lugar aún no existe en la noche %d." % [id, k, noche])
		else:
			for r in respuestas:
				if r.get("lugar", "") != "" and (r["lugar"] == lf or lugares[lf].get("equivale", "") == r["lugar"] or lugares.get(r["lugar"], {}).get("equivale", "") == lf):
					errores.append("%s: `%s` es una casa que sí vale como respuesta." % [id, k])

	# 7. Avisos.
	for h in c["hechos"]:
		if not fuentes.has(h):
			avisos.append("%s: el hecho %s está declarado pero no se puede conseguir." % [id, h])
	var palabras := Parser.contar_palabras(Parser.cuerpo_limpio(c))
	if palabras > 180:
		avisos.append("%s: %d palabras (máximo recomendado 180)." % [id, palabras])
	for k in ["resultados"]:
		if not c[k].has("acierto") and not c[k].has("acierto_entregar") and not c[k].has("acierto_devolver"):
			errores.append("%s: falta el resultado `acierto`." % id)
		if not c[k].has("fallo1"):
			avisos.append("%s: falta `fallo1` (la nota de devolución con pista extra)." % id)
	if not c["ayuda"].has("tito"):
		avisos.append("%s: falta la ayuda de Tito." % id)
	for k in ["relajado", "tito3"]:   # la escalera de pistas: cómo mirar · dónde mirar · casi la respuesta
		if not c["ayuda"].has(k):
			avisos.append("%s: falta el peldaño `%s` de la pista de Tito." % [id, k])
