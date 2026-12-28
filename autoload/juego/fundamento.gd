extends "res://autoload/juego/pistas.gd"
## JUEGO, capa 3: timbrar, evaluar y el fundamento (los hilos que prueban una decisión).

## ¿Es válida esta respuesta? {correcta, via: "solucion"|"tambien"|"ninguna", neutral}
func evaluar(carta_id: String, sello: String, lugar_id: String) -> Dictionary:
	var c := carta(carta_id)
	var opciones: Array = [c["solucion"]]
	opciones.append_array(c["tambien"])
	for i in opciones.size():
		var o: Dictionary = opciones[i]
		if o["sello"] != sello:
			continue
		if sello == "rezago" or datos.mismo_lugar(o["lugar"], lugar_id):
			return {"correcta": true, "via": "solucion" if i == 0 else "tambien", "neutral": c["neutral"]}
	return {"correcta": false, "via": "ninguna", "neutral": c["neutral"]}


## ¿Alguna de las respuestas correctas de esta carta es ese lugar? (la oficina solo es destino de la carta de Tito)
func acepta_lugar(carta_id: String, lugar_id: String) -> bool:
	var c := carta(carta_id)
	for o in [c["solucion"]] + c["tambien"]:
		if str(o.get("lugar", "")) != "" and datos.mismo_lugar(str(o["lugar"]), lugar_id):
			return true
	return false


## Pone el sello (cambiable hasta cerrar el turno). `fundamento`: hasta 2 ids de
## hecho o de entrada de libreta (`lib_<lugar>`) que el jugador clavó al sobre.
func timbrar(carta_id: String, sello: String, lugar_id: String, fundamento: Array = []) -> void:
	var e: Dictionary = estados[carta_id]
	e["estado"] = "timbrada"
	e["sello"] = sello
	e["lugar"] = lugar_id if sello != "rezago" else ""
	e["fundamento"] = fundamento.slice(0, 2)
	if _inicio_carta_msec.has(carta_id):
		e["segundos"] += (Time.get_ticks_msec() - _inicio_carta_msec[carta_id]) / 1000.0
		_inicio_carta_msec.erase(carta_id)
	carta_timbrada.emit(carta_id)


## Cambiar de opinión (hasta cerrar la noche): la carta vuelve a la mesa, abierta. El
## alfiler y el fundamento se conservan; solo se quita el sello.
func retirar_timbre(carta_id: String) -> void:
	var e: Dictionary = estados[carta_id]
	e["estado"] = "abierta"
	e["sello"] = ""
	e["lugar"] = ""
	_inicio_carta_msec[carta_id] = Time.get_ticks_msec()


## Fundamento: hasta 2 pistas (hechos `f_…` o entradas de libreta `lib_<lugar>`) clavadas al sobre.
func fijar_fundamento(carta_id: String, ids: Array) -> void:
	estados[carta_id]["fundamento"] = ids.slice(0, 2)


## La casa a la que apunta lo que confirma: "lib_<lugar>", "casa:<lugar>" o "tel:<lugar>:…".
func lugar_de_confirmacion(b: String) -> String:
	if b.begins_with("lib_"):
		return b.trim_prefix("lib_")
	if b.begins_with("casa:"):
		return b.trim_prefix("casa:")
	if b.begins_with("tel:"):
		return b.get_slice(":", 1)
	return ""


## Un hilo vale si (Esteban, playtest 14-oct: «no me deja con lo que tiene sentido»):
## - une ALGO ENCONTRADO EN ESTA CARTA con lo que confirma una casa correcta (su página de la libreta, la casa en
##   el mapa, una llamada): cualquier hecho de la carta, no solo los de la lista de pistas; o
## - cruza dos hechos, y los dos están en la lista de pistas de la carta.
## `con_llamada`: ya hay otro hilo de la misma carta que pasa por una llamada que sí calza (ver abajo).
func cruce_valido(carta_id: String, cruce: String, con_llamada: bool = false) -> bool:
	var partes := cruce.split("|")
	if partes.size() != 2:
		return false
	var c := carta(carta_id)
	var pistas: Array = c["pistas"]
	# (26-oct, Esteban: «si no descubrí quién era Tiza y no lo tengo anotado en la libreta, "Querida Tiza" no debería servirme») un dato
	# que solo se entiende con un hueco de la libreta (`requiere: hecho>hueco`) no vale mientras ese hueco siga vacío
	for r in c.get("requiere", []):
		if str(r).get_slice(">", 0) == partes[0] and not huecos.get(str(r).get_slice(">", 1), false):
			return false
	var lb := lugar_de_confirmacion(partes[1])
	if lb == "":
		return partes[0] in pistas and partes[1] in pistas
	# (auditoría 17-oct, A-21) hay datos que la libreta o el mapa no pueden confirmar todavía (un nombre que la ficha
	# nueva no trae): el hilo no vale, aunque la casa sea la correcta
	if partes[0] in c.get("no_prueban", []) and not partes[1].begins_with("tel:"):
		return false
	if partes[0].begins_with("tel:"):
		# (playtest 15-oct) el hilo también sale del papelito de una llamada (lo que dijeron por teléfono) hacia la
		# casa que lo confirma: vale si la llamada es de esta carta y las dos apuntan a la misma casa
		var ll: Array = llamadas.get(carta_id, [])
		if not ll.any(func(x): return "tel:%s:%s" % [x["lugar"], x["consulta"]] == partes[0]):
			return false
		if not datos.mismo_lugar(lugar_de_confirmacion(partes[0]), lb):
			return false
	elif not (partes[0] in pistas or es_de_la_carta(carta_id, partes[0])):
		return false
	# (E6) a quien llegó después de Eliseo no lo nombra su libreta ni lo prueba el mapa: algo tiene que pasar por el
	# teléfono. (auditoría 17-oct, A-7) Con UNA llamada que calza, lo demás de la carta (un número a lápiz, un dato)
	# vale como pista que acota: la llamada decide y la pista la acompaña.
	if c.get("solo_telefono", false) and not con_llamada and not (partes[0].begins_with("tel:") or partes[1].begins_with("tel:")):
		return false
	for o in [c["solucion"]] + c["tambien"]:
		var l := str(o.get("lugar", ""))
		if l != "" and datos.mismo_lugar(lb, l):
			return true
	return false


## ¿Este dato no se puede probar con la libreta ni el mapa? (la carta lo declara en `no_prueban`)
func no_prueba(carta_id: String, hecho: String) -> bool:
	return hecho in carta(carta_id).get("no_prueban", [])


## ¿El hecho salió de esta carta? (de su texto, su sobre, la lupa, la UV, la guía o la nota de vuelta)
func es_de_la_carta(carta_id: String, h: String) -> bool:
	return carta(carta_id).get("hechos", {}).has(h) or h == HECHO_DEVUELTA + carta_id or hechos.get(h, "") == carta_id


## Tiende un hilo: si ese hecho ya tenía uno, lo reemplaza; si ya hay 2, se va el más viejo.
func agregar_cruce(carta_id: String, hecho: String, confirma: String) -> void:
	var f: Array = estados[carta_id]["fundamento"].filter(func(x): return "|" in str(x) and str(x).get_slice("|", 0) != hecho)
	f.append("%s|%s" % [hecho, confirma])
	estados[carta_id]["fundamento"] = f.slice(maxi(f.size() - 2, 0))


func quitar_cruce(carta_id: String, indice: int) -> void:
	var f: Array = estados[carta_id]["fundamento"]
	if indice >= 0 and indice < f.size():
		f.remove_at(indice)


## La revisión por lote (como Golden Idol): con los 2 hilos puestos, "calzan" o "no_calza" (sin decir cuál).
func revision_fundamento(carta_id: String) -> String:
	if estados[carta_id]["fundamento"].size() < 2:
		return ""
	return "calzan" if esta_bien_fundamentada(carta_id) else "no_calza"


## Las pistas que el jugador puede clavar, en el orden en que le sirven: los apuntes de esta carta,
## los demás apuntes, las páginas de la libreta que ya abrió y, al final, el resto de la libreta.
## [{ id, texto, grupo: "carta"|"apuntes"|"vistas"|"resto" }]
func candidatos_fundamento(carta_id: String = "") -> Array:
	var grupos := {"telefono": [], "carta": [], "apuntes": [], "vistas": [], "resto": []}
	for ll in llamadas.get(carta_id, []):
		var dicho := tr("Por teléfono, en %s: «sí, aquí vive» %s") % [datos.direccion(ll["lugar"]), ll["consulta"]]
		if ll.has("nota"):    # lo que dijeron, en corto (la Gladys: «era su mamá; vive el hijo»)
			dicho = tr("Por teléfono, en %s, por %s: %s") % [datos.direccion(ll["desde"]), ll["consulta"], ll["nota"]]
		elif ll.has("desde"):   # (E6) «No, pero…»: otra casa dijo dónde vive
			dicho = tr("Por teléfono, en %s: %s vive en %s") % [datos.direccion(ll["desde"]), ll["consulta"], datos.direccion(ll["lugar"])]
		grupos["telefono"].append({"id": "tel:%s:%s" % [ll["lugar"], ll["consulta"]], "texto": dicho})
	for h in hechos:
		grupos["carta" if hechos[h] == carta_id else "apuntes"].append({"id": h, "texto": texto_hecho(h)})
	for id in datos.libreta:
		if id != "portada" and int(datos.libreta[id]["noche_desde"]) <= noche:
			grupos["vistas" if paginas_vistas.has(id) else "resto"].append({"id": "lib_" + id, "texto": datos.nombre_libreta(id)})
	var out: Array = []
	for g in ["telefono", "carta", "apuntes", "vistas", "resto"]:
		for c in grupos[g]:
			c["grupo"] = g
			out.append(c)
	return out


## Todo lo que el jugador hizo con una carta (para el log de la sesión y el playtest):
## { estado, sello, lugar, segundos, lupa:[zonas], frases_marcadas, frases_relevantes,
##   hechos:[ids que encontró en ella], fundamento:[ids], alfiler }
func resumen_de_carta(carta_id: String) -> Dictionary:
	var e: Dictionary = estados[carta_id]
	var frases := frases_de(carta_id)
	var relevantes := 0
	for i in e["marcadas"]:
		if i < frases.size() and not frases[i]["hechos"].is_empty():
			relevantes += 1
	var propios: Array = []
	for h in hechos:
		if hechos[h] == carta_id:
			propios.append(h)
	return {
		"estado": e["estado"], "sello": e["sello"], "lugar": e["lugar"], "alfiler": e["alfiler"],
		"segundos": e["segundos"], "lupa": e["lupa"].duplicate(), "uv": e["uv"].duplicate(), "guia": e["guia"].duplicate(),
		"frases_marcadas": e["marcadas"].size(), "frases_relevantes": relevantes,
		"hechos": propios, "fundamento": e["fundamento"].duplicate(),
	}


## Pone la respuesta correcta a una carta sin jugarla (solo para las pruebas desde F2).
func resolver_con_solucion(carta_id: String) -> void:
	var s: Dictionary = carta(carta_id)["solucion"]
	var e: Dictionary = estados[carta_id]
	if e["estado"] == "en_bandeja":
		poner_en_mesa(carta_id)
	abrir_carta(carta_id)
	e["alfiler"] = s["lugar"]
	timbrar(carta_id, s["sello"], s["lugar"], [])


func esta_bien_fundamentada(carta_id: String) -> bool:
	return puntos_fundamento(carta_id) >= 2


## Cuántas razones válidas tiene el fundamento (0, 1 o 2). (Esteban): con UNA bien puesta ya se paga la mitad
## del bono; con las dos, el bono entero y el seguro (si el sello falla, no descuenta).
func puntos_fundamento(carta_id: String) -> int:
	if not tuning["fundamento_activo"]:
		return 0
	var utiles := 0
	var pistas: Array = carta(carta_id)["pistas"]
	var sol: Dictionary = carta(carta_id)["solucion"]
	var hechos_usados: Array = []
	var con_llamada: bool = estados[carta_id]["fundamento"].any(func(x):
		return "tel:" in str(x) and "|" in str(x) and cruce_valido(carta_id, str(x)))
	for f in estados[carta_id]["fundamento"]:
		if "|" in str(f):   # un cruce con hilo: vale si calza, y cada hecho cuenta una sola vez
			var h := str(f).get_slice("|", 0)
			if cruce_valido(carta_id, str(f), con_llamada) and not h in hechos_usados:
				hechos_usados.append(h)
				utiles += 1
		elif f in pistas:
			utiles += 1
		elif str(f).begins_with("tel:") and sol.get("lugar", "") != "":
			# una confirmación por teléfono en la casa correcta vale como una pista
			if datos.mismo_lugar(str(f).get_slice(":", 1), sol["lugar"]):
				utiles += 1
	return mini(utiles, 2)
