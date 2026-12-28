extends "res://autoload/juego/barrio.gd"
## JUEGO, capa 5: la noche: empezar, el saco, los recuerdos, cerrar la noche, el final y la mañana.

func iniciar_noche(n: int) -> void:
	planilla = []
	titulares = []
	noche = n
	noche_cerrada_ya = false
	estados = {}
	for c in cartas_de_la_noche():
		estados[c["id"]] = estado_nuevo()
	noche_iniciada.emit(n)


## El estado de una carta que recién llega a la bandeja.
func estado_nuevo() -> Dictionary:
	return {"estado": "en_bandeja", "sello": "", "lugar": "", "fundamento": [], "segundos": 0.0, "marcadas": [], "lupa": [], "uv": [], "guia": [], "alfiler": "", "pistas": 0}


## El texto del final que tocó, armado con lo que de verdad pasó (H03, auditoría): cada parte de
## `finales.<final>.partes` en noches.json se cuenta solo si cumple su `si` (ver `cumple()`).
func texto_final(cual: String = "") -> String:
	var f: Dictionary = datos.finales.get(cual if cual != "" else final, {})
	if not f.has("partes"):
		return str(f.get("texto", ""))
	var out: Array = []
	for parte in f["partes"]:
		if cumple(str(parte.get("si", ""))):
			out.append(str(parte["texto"]))
	return " ".join(out)


## Las cartas de respuesta que quedan en la mesa la mañana del final cálido (`noches.json` → manana.respuestas):
## las primeras `max` cuyo `si` se cumple, en el orden del archivo.
func respuestas_de_la_manana(maximo: int = 3) -> Array:
	var out: Array = []
	for r in datos.manana.get("respuestas", []):
		if out.size() < maximo and cumple(str(r.get("si", ""))):
			out.append(r)
	return out


## Pasa a la noche siguiente conservando pesos, hechos, huecos y el contador oculto.
## Solo después de cerrar la noche actual. Devuelve false si no se puede.
func avanzar_noche() -> bool:
	if not noche_cerrada_ya or not hay_siguiente_noche():
		return false
	_inicio_carta_msec = {}
	esta_noche = para_manana.duplicate()   # lo que compraste ayer se usa esta noche
	para_manana = []
	pan_para = ""
	var pan_nuevo := "pan" in esta_noche
	devueltas_hoy = devueltas.slice(0, DEVUELTAS_POR_NOCHE)   # las demás esperan a la noche siguiente
	devueltas = devueltas.slice(DEVUELTAS_POR_NOCHE)
	iniciar_noche(noche + 1)
	if pan_nuevo:   # (D4) el pan dura esta noche y la siguiente
		pan_estado = "entero"
		pan_hasta = noche + 1
	elif pan_estado in ["comido", "convidado"] or noche > pan_hasta:
		pan_estado = ""
	_recibir_recuerdos()
	return true


## ¿Falta repartir el saco de esta noche? (Las devueltas no vienen en el saco: Tito las trae aparte.)
func saco_pendiente() -> bool:
	return bool(tuning.get("saco_activo", true)) and not saco.has(str(noche)) and not noche_cerrada_ya


## Lo que trae el saco esta noche, en orden: sobres comunes y, mezcladas, las cartas de la noche.
## Siempre lo mismo para la misma noche (si se sale a medio saco, vuelve igual).
## [{ tipo: "comun", lugar, nombre, direccion, sector, membrete } | { tipo: "carta", carta }]
func sobres_del_saco() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7000 + noche
	var por_noche: Array = tuning.get("saco_por_noche", [10])
	var n: int = int(por_noche[clampi(noche - 1, 0, por_noche.size() - 1)])
	var calles: Dictionary = datos.barrio.get("_calles", {})
	# (sin las «s/n»: un sobre común trae la dirección completa, con su número)
	var destinos: Array = datos.destinos_visibles(noche).filter(func(l): return l.get("residentes") != [] and calles.has(str(l.get("calle", ""))) and str(l.get("numero", "")).is_valid_int())
	# Lo común es VARIADO, como en el correo de verdad (ningún sobre se parece a otro): cartas a mano de
	# familiares de otras ciudades (con su estampilla y su matasellos), cuentas de ventanita y sobres kraft. Lo que
	# las separa de las raras no es el sobre: es el timbre violeta de REZAGO (`SobreVisual.motivo_rezago`).
	const CUENTAS := ["Eléctrica del Valle — Boleta de consumo", "Aguas San Carlos — Cuenta del mes", "Municipalidad — Depto. de Rentas",   # i18n
		"Cía. de Teléfonos del Sur — Boleta", "Caja de Previsión — Liquidación de pensión", "Liceo A-12 — Comunicación al apoderado",   # i18n
		"Radio Aurora 1180 AM — Concurso del oyente", "Club Deportivo Las Golondrinas — Cuota social", "Cooperativa de Ahorro El Canal — Estado de cuenta"]   # i18n
	const KRAFT := ["Revista La Huerta — Suscripción", "Instituto por Correspondencia — Lección 4", "Servicio de Salud — Resultados",   # i18n
		"Semillas del Sur — Catálogo de invierno", "Editorial Andina — Fascículo coleccionable"]   # i18n
	const CIUDADES := ["SANTIAGO", "VALPARAÍSO", "TEMUCO", "RANCAGUA", "TALCA", "OSORNO", "LA SERENA", "ANTOFAGASTA", "PUERTO MONTT", "CHILLÁN", "LOS ÁNGELES", "CURICÓ"]
	const LETRAS := ["redonda_azul_prolija", "manuscrita_sureña", "clara_negra", "apretada_azul", "grande_verde", "redonda_negra"]
	const FECHAS := ["28 JUN 96", "29 JUN 96", "30 JUN 96", "1 JUL 96", "2 JUL 96", "3 JUL 96", "5 JUL 96", "6 JUL 96", "8 JUL 96"]
	var out: Array = []
	for i in n:
		var l: Dictionary = destinos[rng.randi() % destinos.size()]
		var calle: Dictionary = calles[str(l["calle"])]
		var nombre_calle := str(calle.get("nombre", ""))
		var alias: Array = calle.get("alias", [])
		if not alias.is_empty() and rng.randf() < 0.35 and noche >= int(calle.get("renombrada_noche", 1)):
			nombre_calle = str(alias[rng.randi() % alias.size()])   # los dos nombres de la calle (la circular de la noche 3)
		var res: Array = l.get("residentes", []) if l.get("residentes") is Array else []
		var nombre := str(l.get("nombre", ""))
		if not res.is_empty():
			nombre = str(datos.persona(str(res[rng.randi() % res.size()])).get("nombre", nombre))
		var sobre := {"tipo": "comun", "n": i, "lugar": l["id"], "nombre": nombre, "sector": str(calle.get("sector", "")),
			"direccion": "%s %s" % [nombre_calle, l["numero"]]}
		var dado := rng.randf()
		if dado < 0.45:   # una carta a mano, de otra ciudad
			sobre["clase"] = "carta"
			sobre["letra"] = LETRAS[rng.randi() % LETRAS.size()]
			sobre["matasellos"] = "%s %s" % [CIUDADES[rng.randi() % CIUDADES.size()], FECHAS[clampi(noche - 1 + rng.randi() % 5, 0, FECHAS.size() - 1)]]
		elif dado < 0.82:
			sobre["clase"] = "cuenta"
			sobre["membrete"] = CUENTAS[rng.randi() % CUENTAS.size()]
		else:
			sobre["clase"] = "kraft"
			sobre["membrete"] = KRAFT[rng.randi() % KRAFT.size()]
		out.append(sobre)
	# las cartas de la noche, mezcladas (las dos primeras del saco son comunes: así se aprende el casillero)
	for c in _cartas_que_tocan(noche):
		out.insert(2 + rng.randi() % (out.size() - 1), {"tipo": "carta", "carta": c["id"]})
	return out


## Se terminó de repartir el saco: queda anotado y se paga en la Madrugada.
func terminar_saco(sobres: int, aciertos: int) -> void:
	saco[str(noche)] = {"sobres": sobres, "aciertos": aciertos}
	saco_apartadas = []


## Lo que dejaron en la ventanilla por las cartas que llegaron bien: entra a la lata al empezar la noche.
func _recibir_recuerdos() -> void:
	for r in datos.ventanilla:
		if not bool(r.get("fino", false)) and not recuerdos.has(r["id"]) and como_quedo(str(r["carta"])) == "entregada":
			recuerdos[r["id"]] = {"noche": noche, "visto": false}


## Los que llegaron y todavía no se miran en la lata.
func recuerdos_sin_ver() -> int:
	return recuerdos.values().filter(func(x): return not bool(x.get("visto", false))).size()


func marcar_recuerdos_vistos() -> void:
	for id in recuerdos:
		recuerdos[id]["visto"] = true


## Calcula el resultado de la noche. Nada se ve hasta aquí (la Madrugada).
## Devuelve { pago, lineas:[{carta, correcta, neutral, pago, fundamentada, nota}], notas_manana:[texto] }
func cerrar_noche() -> Dictionary:
	if noche_cerrada_ya:
		return {}
	noche_cerrada_ya = true
	var total: int = tuning["sueldo_base"]
	var lineas: Array = []
	var notas: Array = []
	for c in cartas_de_la_noche():
		var e: Dictionary = estados[c["id"]]
		if c.get("secreta", false):   # (18-oct) la carta cifrada no cuenta: ni pago, ni nota, ni contador, ni fila en la Madrugada
			historial[c["id"]] = {"sello": e["sello"], "correcta": true, "como": "archivada"}
			continue
		var ev := evaluar(c["id"], e["sello"], e["lugar"])
		var fund := esta_bien_fundamentada(c["id"])
		var pago := 0
		# Archivar es válido en los dilemas, pero no puede ser la jugada segura para no leer:
		# cobra solo el pago base, sin propina ni bono de fundamento (HOJA_DE_RUTA §2.3).
		var archivada: bool = ev["correcta"] and ev["via"] == "tambien" and e["sello"] == "rezago"
		# REZAGO donde no vale (la carta era deducible y no hay dilema): error, pero con su propia nota.
		var retenida: bool = not ev["correcta"] and e["sello"] == "rezago" and c["resultados"].has("nota_rezago")
		# Casa correcta, sello equivocado (p. ej. ENTREGAR donde había que DEVOLVER): dedujiste bien a quién,
		# te faltó el qué. No descuenta y la Madrugada explica la diferencia.
		var casi: bool = not ev["correcta"] and e["sello"] in ["entregar", "devolver"] \
			and c["solucion"]["sello"] in ["entregar", "devolver"] and datos.mismo_lugar(c["solucion"]["lugar"], e["lugar"])
		# La carta devuelta: es su segunda vuelta (paga la mitad) o, si es la primera vez que se deja en una casa
		# equivocada y queda otra noche, vuelve mañana (sin descuento: todavía no es un error).
		var devuelta := es_devuelta(c["id"])
		var vuelve: bool = not ev["correcta"] and not casi and not devuelta and e["sello"] in ["entregar", "devolver"] \
			and e["lugar"] != "" and hay_siguiente_noche()
		if vuelve:
			pass
		elif devuelta and (ev["correcta"] or casi):
			pago += int(tuning["pago_carta"]) / 2
			if ev["correcta"]:
				for h in c["descubre"]:
					llenar_hueco(h)
		elif ev["correcta"]:
			for h in c["descubre"]:
				llenar_hueco(h)   # resolver bien una carta completa la libreta
			pago += tuning["pago_carta"]
			var con_ayuda := ayudada(c["id"])   # Tito casi se la dijo: sin propina ni bono
			if c["hilo"] in tuning["hilos_con_propina"] and not archivada and not con_ayuda:
				pago += tuning["propina"]
			if fund and not archivada and not con_ayuda:
				pago += tuning["bonus_fundamento"]
			elif puntos_fundamento(c["id"]) == 1 and not archivada and not con_ayuda:
				pago += int(tuning["bonus_fundamento"]) / 2   # un solo hilo bien puesto: medio bono
		elif casi:   # Casa correcta, timbre equivocado (decisión de Esteban): el pago base, sin propina ni extra
			pago += tuning["pago_carta"]
		elif not fund:
			pago -= tuning["descuento_error"]
		total += pago

		var como := "fallada"
		if vuelve:
			como = "devuelta"
		elif ev["correcta"]:
			como = "archivada" if e["sello"] == "rezago" else "entregada"
		elif casi:
			como = "casi"
		elif retenida:
			como = "retenida"
		historial[c["id"]] = {"sello": e["sello"], "correcta": ev["correcta"], "como": como}
		var nota := ""
		if ev["correcta"]:
			nota = _texto_acierto(c, e)
			if int(c["peso_contador"]) > 0:
				if e["sello"] == "rezago":
					retuvo += int(c["peso_contador"])
				else:
					entrego += int(c["peso_contador"])
		elif retenida:
			# Guardarla no era la respuesta, pero es lo que hacía Eliseo: el barrio lo nota y el contador lo registra.
			nota = c["resultados"]["nota_rezago"]
			if int(c["peso_contador"]) > 0:
				retuvo += int(c["peso_contador"])
		elif vuelve:
			nota = nota_de_fallo(c["id"], e["lugar"])
			devueltas.append(c["id"])
			notas_devueltas[c["id"]] = {"lugar": e["lugar"], "nota": nota}
			nota += tr("\n(Vuelve mañana.)")
		elif devuelta and not casi:   # segunda vez en una casa equivocada: queda en rezago
			nota = str(c["resultados"].get("fallo2", nota_de_fallo(c["id"], e["lugar"])))
		else:
			nota = nota_de_fallo(c["id"], e["lugar"])
			if casi:
				nota = _nota_sello(c, e["sello"])
		var estampilla_nueva := ""
		if fund and ev["correcta"] and not archivada:   # perfecta: su estampilla va al álbum
			var ide: String = load("res://scenes/componentes/sobre_visual.gd").estampilla_de(c)
			if ide != "" and not estampillas.has(ide):
				estampillas[ide] = {"noche": noche, "carta": c["id"], "visto": false}
				estampilla_nueva = ide
		if fund and ev["correcta"] and not archivada and not ayudada(c["id"]) and not devuelta:   # el barrio (Tito) lo nota
			nota += ("\n" if nota != "" else "") + tr(str(LINEAS_FUNDAMENTO[absi(hash(c["id"])) % LINEAS_FUNDAMENTO.size()]))
		if nota != "":
			notas.append({"carta": c["id"], "texto": nota})
		lineas.append({"carta": c["id"], "numero": lineas.size() + 1, "hilo": c["hilo"],
			"correcta": ev["correcta"], "archivada": archivada, "retenida": retenida, "casi": casi, "neutral": ev["neutral"], "pago": pago,
			"fundamentada": fund and not archivada and not ayudada(c["id"]) and not devuelta, "ayudada": ayudada(c["id"]) and ev["correcta"],
			"medio": not fund and puntos_fundamento(c["id"]) == 1 and ev["correcta"] and not archivada and not ayudada(c["id"]) and not devuelta,
			"vuelve": vuelve, "devuelta": devuelta, "estampilla": estampilla_nueva})
	if not hay_siguiente_noche():   # las que esperaban volver ya no tienen mañana: quedan como fallidas
		for id in devueltas:
			historial[id]["como"] = "fallada"
		devueltas = []
	var del_saco: Dictionary = saco.get(str(noche), {})
	var pago_saco: int = int(del_saco.get("aciertos", 0)) * int(tuning.get("pago_saco", 0))
	total += pago_saco
	pesos += total
	# lo que cuesta vivir (la pieza, la micro, la once): si no alcanza, Tito fía y el bolsillo queda en rojo
	var gastos: Array = []
	for g in tuning.get("gastos", []):
		gastos.append({"que": str(g[0]), "cuanto": int(g[1])})
		pesos -= int(g[1])
	if not planilla.is_empty():   # las llamadas de la planilla: Correos las descuenta
		var costo_ll: int = planilla.size() * int(tuning["ficha"])
		gastos.append({"que": tr("Llamadas telefónicas registradas (%d)") % planilla.size(), "cuanto": costo_ll})
		pesos -= costo_ll
	if fiado > 0 and noche >= 2:   # la Nena cobra lo que anotó en el cuaderno
		gastos.append({"que": tr("Reintegro de anticipo (fiado, Almacén Donde la Nena)"), "cuanto": fiado})
		pesos -= fiado
		fiado = 0
	if not hay_siguiente_noche():
		final = calcular_final()
	var resumen := {"sueldo_base": tuning["sueldo_base"], "pago": total, "lineas": lineas, "notas_manana": notas, "final": final,
		"saco": {"sobres": int(del_saco.get("sobres", 0)), "aciertos": int(del_saco.get("aciertos", 0)), "pago": pago_saco},
		"gastos": gastos, "fiado": fiado}
	noche_cerrada.emit(resumen)
	return resumen


func calcular_final() -> String:
	var cartas := _cartas_que_tocan(noche)   # sin las devueltas: la carta final es la última de la noche
	if cartas.is_empty():
		return "agridulce"
	var ultima: String = cartas[cartas.size() - 1]["id"]
	var h: Dictionary = historial.get(ultima, {})
	var entregada: bool = not h.is_empty() and h["correcta"] and h["sello"] != "rezago"
	if entregada and entrego >= retuvo:
		return "calido"
	if not llego(ultima) and proporcion_llegaron() <= MALO_MAX_LLEGARON:
		return "malo"
	return "agridulce"


## De las cartas resueltas en la partida, qué parte le llegó a quien era (0..1).
func proporcion_llegaron() -> float:
	if historial.is_empty():
		return 0.0
	var n := 0
	for id in historial:
		if llego(id):
			n += 1
	return float(n) / historial.size()


## La nota con que vuelve una carta dejada en una casa equivocada: la de quien vive ahí (`fallo_<lugar>` en la
## carta) o, si no hay una escrita para esa casa, la genérica sin firma (`fallo1`). Antes era siempre `fallo1`,
## firmada por alguien fijo aunque la carta se hubiera dejado en otra casa (bloque 4).
func nota_de_fallo(carta_id: String, lugar_id: String) -> String:
	var r: Dictionary = carta(carta_id)["resultados"]
	if lugar_id != "":
		for k in r:
			if str(k).begins_with("fallo_") and k != "fallo_sello" and datos.mismo_lugar(str(k).trim_prefix("fallo_"), lugar_id):
				return str(r[k])
	return str(r.get("fallo1", ""))


## Lo que pasa cuando la casa era la correcta pero el sello no (la carta vuelve con una nota).
## Casa correcta, timbre equivocado: llegó a la puerta que era, pero el timbre le dijo otra cosa a quien abrió.
## (antes decía que la carta "volvía", lo que no tenía sentido si había llegado a la casa correcta.)
func _nota_sello(c: Dictionary, sello: String) -> String:
	if c["resultados"].has("fallo_sello"):
		return str(c["resultados"]["fallo_sello"])
	if sello == "entregar":
		return tr("Llegó a la casa que era, pero timbrada ENTREGADA: la abrieron como si fuera una carta para ellos, y les costó entender que era la suya que volvía. (Era para DEVOLVER: ese timbre le dice a quien abre que su carta no pudo llegar.)")
	return tr("Llegó a la casa que era, pero timbrada DEVUELTA: pensaron que era una carta suya que no llegó, hasta que la abrieron. (Era para ENTREGAR: ese timbre le dice que la carta es para él.)")


func _texto_acierto(c: Dictionary, e: Dictionary) -> String:
	var r: Dictionary = c["resultados"]
	if e["sello"] == "rezago" and r.has("acierto_rezago"):
		return r["acierto_rezago"]
	if e["sello"] == "devolver" and r.has("acierto_devolver"):
		return r["acierto_devolver"]
	if r.has("acierto_entregar") and e["sello"] != "rezago":
		return r["acierto_entregar"]
	return r.get("acierto", "")
