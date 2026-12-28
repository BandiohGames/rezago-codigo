extends "res://autoload/juego/base.gd"
## JUEGO, capa 2: lo que se encuentra en una carta: frases marcadas, lupa, UV, la guía, lo que se ve a simple vista, el
## alfiler y la bandeja de salida.

## Un recuerdo encontrado ahora (los detalles finos de la lupa de joyero). true si es nuevo.
func recibir_recuerdo(id: String) -> bool:
	if recuerdos.has(id):
		return false
	recuerdos[id] = {"noche": noche, "visto": false}
	return true


func poner_en_mesa(carta_id: String) -> void:
	# la devuelta ya la abrió quien la recibió: vuelve abierta, con su nota
	estados[carta_id]["estado"] = "abierta" if es_devuelta(carta_id) and estados[carta_id]["estado"] == "en_bandeja" else "en_mesa"
	_inicio_carta_msec[carta_id] = Time.get_ticks_msec()


## Abre el sobre: la carta queda legible. Si ya estaba abierta (o timbrada) no cambia nada.
func abrir_carta(carta_id: String) -> void:
	if estados[carta_id]["estado"] == "en_mesa":
		estados[carta_id]["estado"] = "abierta"


func frases_de(carta_id: String) -> Array:
	return datos.Parser.frases(carta(carta_id), cumple)


## Subraya o desubraya una oración. Subrayar una que contiene un hecho lo anota
## (descubrirlo no se deshace al quitar el subrayado). Devuelve
## { marcada: bool, relevante: bool, nuevos: [hecho_id] }.
func marcar_frase(carta_id: String, indice: int) -> Dictionary:
	var frases := frases_de(carta_id)
	if indice < 0 or indice >= frases.size():
		return {"marcada": false, "relevante": false, "nuevos": []}
	var marcadas: Array = estados[carta_id]["marcadas"]
	var hechos: Array = frases[indice]["hechos"]
	var nuevos: Array = []
	if indice in marcadas:
		marcadas.erase(indice)
		return {"marcada": false, "relevante": not hechos.is_empty(), "nuevos": nuevos}
	marcadas.append(indice)
	for h in hechos:
		if descubrir_hecho(h, carta_id):
			nuevos.append(h)
	return {"marcada": true, "relevante": not hechos.is_empty(), "nuevos": nuevos}


## Zonas de la carta donde una herramienta de inspección ("lupa" = `== lupa`, "uv" = `== uv`)
## encuentra algo, en orden.
func zonas_de_lupa(carta_id: String, herramienta: String = "lupa") -> Array:
	return zonas(carta_id, herramienta).map(func(z): return z["zona"])


## Lo que encuentra una herramienta en la carta: `== lupa` / `== uv` y, con la lupa de joyero comprada,
## también `== fino`: detalles que la lupa común no alcanza a ver y que van a la lata de recuerdos (bloque 4).
func zonas(carta_id: String, herramienta: String = "lupa") -> Array:
	var c := carta(carta_id)
	if herramienta == "lupa" and activo("lupa_joyero"):
		return c["lupa"] + c.get("fino", [])
	return c[herramienta]


## Pasa la lupa (o la lámpara UV) por una zona. Devuelve {} si ahí no hay nada; si lo hay,
## { zona, texto, hecho, nuevo } (`nuevo`: el hecho se anotó ahora, no antes).
func inspeccionar(carta_id: String, zona: String, herramienta: String = "lupa") -> Dictionary:
	for z in zonas(carta_id, herramienta):
		if z["zona"] != zona:
			continue
		var e: Dictionary = estados[carta_id]
		if not (zona in e[herramienta]):
			e[herramienta].append(zona)
		if str(z["hecho"]).begins_with("rec:"):   # un detalle fino: no es pista, es un recuerdo para la lata
			return {"zona": zona, "texto": z["texto"], "hecho": "", "recuerdo": true,
				"nuevo": recibir_recuerdo(str(z["hecho"]).trim_prefix("rec:"))}
		var nuevo: bool = z["hecho"] != "" and descubrir_hecho(z["hecho"], carta_id)
		var hecho: String = z["hecho"]
		if recuerda(z):   # se reconoce algo de otra carta que ya se leyó: un hecho más
			nuevo = descubrir_hecho(str(z["hecho_recuerdo"]), carta_id) or nuevo
			if hecho == "":
				hecho = str(z["hecho_recuerdo"])
		return {"zona": zona, "texto": texto_zona(z), "hecho": hecho, "nuevo": nuevo}
	return {}


## Busca una entrada de la guía telefónica de 1979 con una carta delante. Devuelve {} si no
## hay carta o la carta no se relaciona con esa entrada; si sí, { entrada, hecho, nuevo }.
## Toda consulta (con o sin resultado) queda en el estado de la carta para el log.
func consultar_guia(carta_id: String, entrada_id: String) -> Dictionary:
	if carta_id == "" or not estados.has(carta_id):
		return {}
	var e: Dictionary = estados[carta_id]
	if not (entrada_id in e["guia"]):
		e["guia"].append(entrada_id)
	for g in carta(carta_id)["guia"]:
		if g["entrada"] == entrada_id:
			return {"entrada": entrada_id, "hecho": g["hecho"], "nuevo": descubrir_hecho(g["hecho"], carta_id)}
	return {}


func leer_sobre(carta_id: String) -> void:
	if not estados.has(carta_id):
		return
	if es_devuelta(carta_id):
		descubrir_hecho(HECHO_DEVUELTA + carta_id, carta_id)
	# (18-oct) la dirección y el destinatario del sobre YA NO se anotan solos: se subrayan con el marcador


## LO QUE SE VE A SIMPLE VISTA (Esteban: «se ve claramente la huella azul; no debería hacer falta la lupa»).
## Regla: lo que se ve, se usa; la lupa es para lo que no se ve. Las zonas de `== vista` se anotan solas en cuanto
## esa cara del sobre queda a la vista (como la dirección). Devuelve las que se anotaron ahora: [{zona, texto}].
func ver_a_simple_vista(carta_id: String, zonas_de_la_cara: Array) -> Array:
	var out: Array = []
	if not estados.has(carta_id):
		return out
	for z in carta(carta_id).get("vista", []):
		if z["zona"] in zonas_de_la_cara and str(z["hecho"]) != "" and descubrir_hecho(str(z["hecho"]), carta_id):
			out.append({"zona": z["zona"], "texto": z["texto"]})
	return out


func hallazgos_de_lupa(carta_id: String) -> Array:
	var out: Array = []
	for herr in ["lupa", "uv"]:
		for z in zonas(carta_id, herr):
			if z["zona"] in estados[carta_id][herr]:
				# `prueba`: el hallazgo es una de las pistas que resuelven la carta (sirve en el fundamento)
				out.append({"zona": z["zona"], "texto": z["texto"], "uv": herr == "uv", "hecho": z["hecho"],
					"prueba": z["hecho"] != "" and z["hecho"] in carta(carta_id).get("pistas", [])})
				if recuerda(z) and str(z.get("texto_recuerdo", "")) != "":   # lo que se reconoce va arriba, en su propia línea
					out.push_front({"zona": z["zona"], "texto": tr("Recuerdas: %s") % str(z["texto_recuerdo"]), "uv": false,
						"hecho": z["hecho_recuerdo"], "prueba": false, "recuerdo": true})
	return out


## (18-oct) La nota amarilla de la mesa: lo que mostró la lupa o la UV Y lo que se aprendió subrayando frases (el dato
## queda aunque se quite el subrayado). Cada línea: {zona, texto, uv, hecho, prueba, recuerdo?}.
func hallazgos_de_carta(carta_id: String) -> Array:
	var out := hallazgos_de_lupa(carta_id)
	var ya: Array = out.map(func(h): return str(h.get("hecho", "")))
	var pistas: Array = carta(carta_id).get("pistas", [])
	for f in frases_de(carta_id):
		for h in f["hechos"]:
			if hechos.get(str(h), "") == carta_id and not (str(h) in ya):
				ya.append(str(h))
				out.append({"zona": "", "texto": texto_hecho(str(h)), "uv": false, "hecho": str(h), "prueba": str(h) in pistas})
	# (20-oct) lo que se ve a simple vista (el avioncito de la solapa, p. ej.) también queda en la nota de la mesa
	for z in carta(carta_id).get("vista", []):
		var hv := str(z.get("hecho", ""))
		if hv != "" and hechos.get(hv, "") == carta_id and not (hv in ya):
			ya.append(hv)
			out.append({"zona": z["zona"], "texto": z["texto"], "uv": false, "hecho": hv, "prueba": hv in pistas})
	return out


## Los hechos que el jugador lleva anotados esta noche, por carta, en el orden de la noche:
## [{ carta, numero, hilo, notas:[texto] }]  (solo cartas con alguna nota).
func notas_de_la_noche() -> Array:
	var out: Array = []
	var n := 0
	for c in cartas_de_la_noche():
		n += 1
		var notas := notas_de_carta(c["id"])
		if not notas.is_empty():
			out.append({"carta": c["id"], "numero": n, "hilo": c["hilo"], "notas": notas.values()})
	return out


func alfiler_de(carta_id: String) -> String:
	return estados[carta_id]["alfiler"] if estados.has(carta_id) else ""


## Clava el alfiler en un lugar (uno a la vez; clavarlo donde ya está lo quita).
## Devuelve el lugar que queda clavado ("" si quedó sin alfiler).
func clavar_alfiler(carta_id: String, lugar_id: String) -> String:
	var e: Dictionary = estados[carta_id]
	e["alfiler"] = "" if e["alfiler"] == lugar_id else lugar_id
	alfiler_cambiado.emit(carta_id, e["alfiler"])
	return e["alfiler"]


func quitar_alfiler(carta_id: String) -> void:
	if estados[carta_id]["alfiler"] != "":
		estados[carta_id]["alfiler"] = ""
		alfiler_cambiado.emit(carta_id, "")


func siguiente_en_bandeja() -> String:
	for c in cartas_de_la_noche():
		if estados[c["id"]]["estado"] == "en_bandeja":
			return c["id"]
	return ""


func en_bandeja() -> int:
	var n := 0
	for id in estados:
		if estados[id]["estado"] == "en_bandeja":
			n += 1
	return n


func todas_timbradas() -> bool:
	if estados.is_empty():
		return false
	for id in estados:
		if estados[id]["estado"] != "timbrada":
			return false
	return true


func descubrir_hecho(hecho_id: String, carta_id: String) -> bool:
	if hechos.has(hecho_id):
		return false
	hechos[hecho_id] = carta_id
	llenar_hueco(hecho_id)   # si la libreta tiene un hueco con ese id, se llena
	hecho_descubierto.emit(hecho_id, carta_id)
	return true


func llenar_hueco(hueco_id: String) -> void:
	huecos[hueco_id] = true


## Los hechos de esa carta que el jugador ya encontró: id -> texto de la nota.
func notas_de_carta(carta_id: String) -> Dictionary:
	var out := {}
	var c := carta(carta_id)
	for h in c.get("hechos", {}):
		if hechos.get(h, "") == carta_id:
			out[h] = c["hechos"][h]
	if hechos.has(HECHO_DEVUELTA + carta_id):
		out[HECHO_DEVUELTA + carta_id] = texto_hecho(HECHO_DEVUELTA + carta_id)
	return out


## La libreta avisa qué páginas se abrieron (el fundamento las pone primero).
func ver_pagina(id: String) -> void:
	paginas_vistas[id] = true
