extends SceneTree
## PRUEBA DE HUMO DE LA INTERFAZ (se puede correr con --headless):
##
##   Godot --headless --path . -s res://tests/ui_smoke.gd
##
## Instancia el escritorio, usa sus acciones públicas y comprueba el resultado.

var fallos: Array[String] = []



func _initialize() -> void:
	# En un script -s los autoloads no existen todavía en _initialize ni se conocen al
	# compilar: se espera un fotograma y se piden por ruta; los scripts que los usan
	# se cargan con load() (no con preload) para que compilen ya con ellos registrados.
	await process_frame
	# (19-oct) la prueba busca botones por su texto en el original: en español de Chile, sea cual sea el idioma del
	# sistema o el elegido en Opciones (sin guardarlo)
	var ajustes_es: Node = root.get_node("/root/Ajustes")
	ajustes_es.set("idioma", "es")
	ajustes_es.call("_poner_idioma", "es")
	root.get_node("/root/Datos").call("cargar_todo")
	var juego: Node = root.get_node("/root/Juego")
	var PanelLibreta: GDScript = load("res://scenes/paneles/libreta.gd")
	var esc: Control = load("res://scenes/escritorio.tscn").instantiate()
	root.add_child(esc)
	await process_frame
	await process_frame

	_check(esc.carta_en_mesa == "", "al inicio la mesa está vacía")
	_check(root.get_node("/root/Audio")._ambience_name == "lluvia", "las noches 1-4 suena la lluvia")

	# El saco (bloque 4): al empezar la noche, lo común a su casillero y las cartas a la bandeja
	await process_frame
	_check(esc._saco != null and juego.saco_pendiente(), "la noche empieza con el saco encima de la mesa")
	esc.call("_tomar_sobre")
	_check(esc.carta_en_mesa == "", "con el saco sin repartir no se toma una carta de la bandeja")
	var del_saco: Array = esc._saco.sobres
	_check(del_saco.size() == 11 and del_saco.filter(func(x): return x["tipo"] == "carta").size() == 3 and del_saco[0]["tipo"] == "comun",
		"noche 1: 8 sobres comunes y las 3 cartas mezcladas, empezando por uno común")
	var primero_mal := true
	for s in del_saco:
		if s["tipo"] == "comun" and primero_mal:   # un error: vuelve, sin descuento, y no cuenta como acierto
			esc._saco.soltar_en("A" if s["sector"] != "A" else "B")
			await create_timer(0.3).timeout
			primero_mal = false
		esc._saco.soltar_en("bandeja" if s["tipo"] == "carta" else str(s["sector"]))
		await create_timer(0.5).timeout
	await create_timer(1.0).timeout
	_check(esc._saco == null and not juego.saco_pendiente(), "repartido el saco, se va y queda la mesa")
	_check(juego.saco.get("1", {}) == {"sobres": 8, "aciertos": 7}, "se anota: 8 sobres, 7 al primer intento (%s)" % str(juego.saco.get("1", {})))
	_check(juego.en_bandeja() == 3 and esc._btn_rezago.cuenta == 3, "las 3 cartas quedaron en la bandeja")
	juego.tuning["saco_activo"] = false   # el resto de la prueba recorre las noches sin repartir sacos

	esc.call("_tomar_sobre")
	_check(esc.carta_en_mesa == "n1_comico1", "el primer sobre es n1_comico1 (es %s)" % esc.carta_en_mesa)
	_check(juego.en_bandeja() == 2, "quedan 2 sobres en la bandeja")
	esc.call("_tomar_sobre")   # ya hay uno en la mesa: no debe tomar otro
	_check(esc.carta_en_mesa == "n1_comico1" and juego.en_bandeja() == 2, "no se toma un segundo sobre con uno en la mesa")

	# Mesa de lectura (M2)
	var Mesa: GDScript = load("res://scenes/componentes/mesa_lectura.gd")
	var mesa: Control = esc._mesa
	_check(mesa.carta_id == "n1_comico1", "la mesa muestra la carta 1")
	_check(not mesa._fondo_carta.visible, "con el sobre cerrado no se ve la carta")
	_check(mesa._btn_marcar.disabled, "no se puede marcar con el sobre cerrado")
	var c1: Dictionary = juego.carta("n1_comico1")
	var frente: String = Mesa.call("texto_sobre", c1, false)
	var dorso: String = Mesa.call("texto_sobre", c1, true)
	_check("Sr. Alcalde" in frente and "lapiz" in frente, "el frente muestra destinatario y estampilla")
	_check("Remitente" in dorso and "Alcalde" not in dorso, "el dorso muestra el remitente")
	_check("Llegó sin dirección" not in frente + dorso, "la nota de Tito no se muestra en el sobre")
	mesa.call("_clic_sobre")
	_check(mesa._volteado and mesa._btn_sobre.text == dorso, "un clic voltea el sobre")
	mesa.call("abrir")
	await process_frame
	_check(not mesa._fondo_carta.visible, "al abrir, la hoja no aparece de golpe detrás del sobre")
	await create_timer(1.2).timeout   # asoma, sale y se despliega
	_check(juego.estados["n1_comico1"]["estado"] == "abierta", "ABRIR deja la carta abierta")
	_check(mesa._fondo_carta.visible and not mesa._btn_marcar.disabled, "abierta: se ve la carta y se puede marcar")
	_check("Alcalde" in mesa._texto.get_parsed_text(), "la carta se lee en pantalla")
	_check("[[" not in mesa._texto.get_parsed_text(), "la carta no muestra las marcas internas")
	mesa.call("_clic_frase", "0")   # sin activar MARCAR no hace nada
	_check(juego.estados["n1_comico1"]["marcadas"].is_empty(), "sin MARCAR FRASES, un clic no subraya")
	mesa._btn_marcar.button_pressed = true
	mesa.call("_alternar_marcar")
	var con_hecho := -1
	var frases: Array = juego.frases_de("n1_comico1")
	for i in frases.size():
		if not frases[i]["hechos"].is_empty():
			con_hecho = i
			break
	var hechos_antes: int = juego.hechos.size()   # (lo que se ve en el sobre ya puede estar anotado)
	mesa.call("_clic_frase", str(con_hecho))
	_check(con_hecho in juego.estados["n1_comico1"]["marcadas"], "con MARCAR activo, un clic subraya la oración")
	_check(juego.hechos.size() == hechos_antes + 1 or frases[con_hecho]["hechos"].all(func(h): return juego.hechos.has(h)),
		"subrayar la oración con hecho lo anota (hay %d hechos)" % juego.hechos.size())
	_check("bgcolor" in Mesa.call("bbcode_carta", frases, [con_hecho], -1), "la oración subrayada lleva marcador")
	mesa.call("_clic_frase", str(con_hecho))
	_check(juego.estados["n1_comico1"]["marcadas"].is_empty(), "otro clic quita el subrayado")

	# Lupa (M3)
	_check(not mesa._btn_lupa.disabled, "la lupa está disponible (la carta 1 la admite)")
	mesa._btn_lupa.button_pressed = true
	mesa.call("_alternar_lupa")
	_check(mesa._lupa and not mesa._marcando and mesa._capa_lupa.visible, "activar la lupa apaga el marcador y cubre la hoja")
	mesa.call("_usar_lupa", "frente", Vector2(0.5, 0.5))
	_check(juego.estados["n1_comico1"]["lupa"].is_empty(), "la lupa sobre una zona sin nada no encuentra nada")
	mesa.call("_usar_lupa", "dorso", Vector2(0.5, 0.2))   # la solapa, por detrás
	_check("sobre.solapa" in juego.estados["n1_comico1"]["lupa"], "la lupa sobre la solapa (dorso) la inspecciona")
	_check(juego.hechos.has("f_pintura"), "…y descubre f_pintura")
	_check("crestas" in mesa._visor.text, "el visor muestra lo que vio la lupa")
	_check(Mesa.call("zona_en", ["sobre.solapa"], "frente", Vector2(0.5, 0.2)) == "", "la solapa no está en el frente del sobre")
	_check(Mesa.call("zona_en", ["hoja.pliegues"], "hoja", Vector2(0.5, 0.33)) == "hoja.pliegues", "los pliegues están en la hoja")
	# (auditoría 25-oct) la plumita y la mancha son dos hallazgos: cada uno se lee donde se DIBUJA, no donde cae su franja
	var vistos := {"sobre.dorso2": Vector2(0.27, 0.4)}
	_check(Mesa.call("zona_en", ["sobre.dorso", "sobre.dorso2"], "dorso", Vector2(0.27, 0.4), vistos) == "sobre.dorso2", "la pluma se lee donde se ve")
	_check(Mesa.call("zona_en", ["sobre.mancha"], "frente", Vector2(0.3, 0.3), {"sobre.mancha": Vector2(0.3, 0.3)}) == "sobre.mancha", "la mancha se lee donde se ve")
	# Toda zona de lupa declarada en alguna carta tiene sitio definido, y se puede dar con ella
	var datos: Node = root.get_node("/root/Datos")
	for id in datos.cartas:
		for z in datos.cartas[id]["lupa"] + datos.cartas[id]["uv"] + datos.cartas[id].get("fino", []):
			var u: Dictionary = Mesa.ZONAS_UI.get(z["zona"], {})
			_check(not u.is_empty(), "%s: la zona %s tiene sitio en la mesa" % [id, z["zona"]])
			if not u.is_empty():
				var centro: Vector2 = u["rects"][0].get_center()
				_check(Mesa.call("zona_en", [z["zona"]], u["lado"], centro) == z["zona"], "%s: se alcanza con la lupa" % z["zona"])
	mesa._btn_lupa.button_pressed = false
	mesa.call("_alternar_lupa")
	_check(not mesa._capa_lupa.visible, "apagar la lupa deja libre la hoja")
	# El sobre chico (carta abierta) se trae al centro, en grande, y vuelve a su esquina
	var esquina: Vector2 = mesa._sobre_nodo.size
	mesa.call("_clic_sobre")
	await create_timer(0.6).timeout
	_check(mesa.sobre_grande() and mesa._sobre_nodo.size.x > esquina.x * 1.5, "un clic en el sobre chico lo trae al centro, en grande")
	_check(mesa._sobre_nodo.get_index() > mesa._fondo_carta.get_index() and mesa._velo.visible, "el sobre traído queda encima de la hoja, que se apaga")
	var cara_antes: bool = mesa._volteado
	mesa.call("_clic_sobre")
	await create_timer(0.6).timeout
	_check(mesa._volteado != cara_antes and mesa.sobre_grande(), "con el sobre en grande, un clic lo da vuelta")
	mesa.call("devolver_sobre")
	await create_timer(0.6).timeout
	_check(not mesa.sobre_grande() and mesa._sobre_nodo.size.is_equal_approx(esquina) and not mesa._velo.visible, "devolverlo lo deja en su esquina, bajo la hoja")
	_check(mesa._sobre_nodo.get_index() < mesa._fondo_carta.get_index(), "…y de nuevo bajo la hoja")
	# con la lupa en la mano se trae Y se devuelve (antes se podía traer pero no devolver)
	mesa._btn_lupa.button_pressed = true
	mesa.call("_alternar_lupa")
	mesa._lente.objetivo = {}
	mesa.call("_clic_sobre")
	await create_timer(0.6).timeout
	# (playtest 15-oct) con el sobre en grande, la lupa lee el SOBRE (antes examinaba la hoja de abajo y no anotaba)
	mesa.set("_volteado", true)
	mesa.call("_pintar")
	juego.estados[mesa.carta_id]["lupa"] = []
	var sol_g: Array = mesa.detalles_en_pantalla("lupa").filter(func(d): return d["zona"] == "sobre.solapa")
	if not sol_g.is_empty():
		mesa.call("_examinar_en", sol_g[0]["pos"])
	_check(not sol_g.is_empty() and "sobre.solapa" in juego.estados[mesa.carta_id]["lupa"], "con el sobre en grande, la lupa lee el sobre y no la hoja de abajo")
	mesa.set("_volteado", false)
	mesa.call("_pintar")
	_check(mesa.punto_hoja("postal.firma", "un dibujito de una lancha").distance_to(Vector2(0.82, 0.89)) < 0.01, "la lupa lee la lancha donde se dibuja, no en el centro de la zona")
	var clic_velo := InputEventMouseButton.new()
	clic_velo.button_index = MOUSE_BUTTON_LEFT
	clic_velo.pressed = true
	mesa._velo.gui_input.emit(clic_velo)
	await create_timer(0.6).timeout
	_check(not mesa.sobre_grande(), "con la lupa en la mano, un clic en la hoja devuelve el sobre que se trajo")
	# (playtest 15-oct) el paño ataja los clics (lo que tapa no los recibe) y, con el sobre en grande, lo devuelve
	var paño: Control = mesa.get_child(0)
	_check(paño.mouse_filter == Control.MOUSE_FILTER_PASS, "el paño de la mesa no deja pasar los clics a lo que tapa")
	mesa.call("_clic_sobre")
	await create_timer(0.6).timeout
	paño.gui_input.emit(clic_velo)
	await create_timer(0.6).timeout
	_check(not mesa.sobre_grande(), "un clic en cualquier parte del paño devuelve el sobre traído al centro")
	mesa._btn_lupa.button_pressed = false
	mesa.call("_alternar_lupa")
	var notas: Array = juego.notas_de_la_noche()
	_check(notas.size() == 1 and notas[0]["numero"] == 1 and notas[0]["notas"].size() == 2, "las notas agrupan por carta (2 hechos de la carta 1)")

	# Libreta: en el atril, al lado de la carta (la carta no se tapa)
	esc.call("abrir_libreta")
	await process_frame
	_check(esc.atril_abierto() == "libreta" and esc._panel == null, "la libreta se abre en el atril, no en una ventana encima")
	_check(esc._mesa._fondo_carta.visible, "con la libreta abierta la carta sigue a la vista")
	var pl1: Control = esc._atril.contenido_actual()
	var n_pag := 0
	for sec in pl1._secciones:
		if not (sec["id"] in ["hoy", "tapa"]):
			n_pag += sec["paginas"].size()
	_check(pl1._secciones.size() == 6 and n_pag == 16, "la libreta tiene HOY, TAPA y 4 calles con 16 casas la noche 1 (hay %d secciones, %d casas)" % [pl1._secciones.size(), n_pag])
	_check(pl1._seccion == "hoy", "con hechos anotados la libreta abre en HOY")
	var rich: RichTextLabel = _buscar(pl1, "RichTextLabel")
	_check(rich != null and "pintura" in rich.get_parsed_text(), "HOY muestra lo descubierto (pintura)")
	pl1.call("abrir_pagina", "aro_7")
	_check(pl1._seccion == "C" and pl1.pagina_actual() == "aro_7" and "AROMOS 7" in rich.get_parsed_text(), "abrir una casa salta a la pestaña de su calle")
	pl1.call("abrir_pagina", "cas_47")
	_check(pl1._seccion == "B", "…y otra casa, a la suya")
	_check(PanelLibreta.call("notas_bbcode", []).contains("Todavía no"), "sin hechos, las Notas lo dicen")
	var hueco_txt := "Seudónimo: [hueco:seudonimo_claudia|Tiza] y [hueco:seudonimo_hernan|El Madrugador]"
	var bb_l: String = PanelLibreta.call("a_bbcode", hueco_txt, false, {"seudonimo_claudia": true})
	_check("Tiza" in bb_l and "El Madrugador" not in bb_l and "________" in bb_l, "solo el hueco descubierto se llena; el otro sigue en blanco")

	# Mapa (cambia la pestaña del atril)
	esc.call("abrir_mapa")
	await process_frame
	_check(esc.atril_abierto() == "mapa", "el mapa reemplaza a la libreta en el atril")
	var mapa: Control = esc._atril.contenido_actual()
	var casas: int = mapa._botones.size()
	_check(casas == 17, "el mapa dibuja 17 casas la noche 1 (hay %d)" % casas)

	# Alfiler en el mapa (M4): hay un sobre en la mesa, así que se puede clavar
	if mapa.get("_botones") == null or mapa.get("_alfil") == null:
		mapa = null
	_check(mapa != null, "el panel del mapa se encuentra")
	if mapa != null:
		mapa.call("_clic_casa", "aro_7")
		_check(juego.alfiler_de("n1_comico1") == "aro_7", "clic en Aromos 7 clava el alfiler")
		_check(mapa._alfil.visible, "el alfiler se dibuja en el mapa")
		_check("Aromos 7" in esc._lbl_destino.text, "el escritorio muestra el destino (%s)" % esc._lbl_destino.text)
		_check(esc._btn_quitar_alfiler.visible, "aparece la ✕ para quitarlo")
		mapa.call("_clic_casa", "aro_7")
		_check(juego.alfiler_de("n1_comico1") == "" and not mapa._alfil.visible, "otro clic en la misma casa lo quita")
		mapa.call("_clic_casa", "av_100")
		_check(juego.alfiler_de("n1_comico1") == "", "la oficina no es un destino")
		mapa.call("_clic_casa", "pla_kiosco")
		_check(juego.alfiler_de("n1_comico1") == "pla_kiosco", "el kiosco también se puede marcar")
		esc.call("_quitar_alfiler")
		_check(juego.alfiler_de("n1_comico1") == "", "la ✕ del escritorio lo quita")

	# Cerrar
	esc.call("_cerrar_atril")
	await process_frame
	_check(esc.atril_abierto() == "" and esc._panel == null, "cerrar el atril lo deja vacío")
	_check(is_equal_approx(esc._corrido, 0.0) or esc._tween_correr.is_running(), "…y el secante vuelve a su lugar")

	# Tito
	esc.call("hablar_tito")
	await process_frame
	var rec: Control = esc._panel
	_check(rec != null and rec.get_script().resource_path.ends_with("recados.gd") and rec._notas.size() >= 1,
		"el citófono: Tito deja un recado (con la pista) sobre la mesa")
	var antes: int = esc._recados_noche.size()
	esc.call("_cerrar_panel")
	await create_timer(0.7).timeout
	_check(esc._panel == null and esc._recados_noche.size() > antes and esc._pinche.cuantos == esc._recados_noche.size(),
		"al dejarlo, el recado queda ensartado en el pinche (%d)" % esc._pinche.cuantos)
	var guardados: int = esc._recados_noche.size()
	esc.call("_releer_recados")
	await process_frame
	_check(esc._panel != null and esc._pinche.cuantos == 0 and esc._recados_noche.size() == guardados,
		"el pinche los vuelve a poner sobre la mesa para releerlos (y la lista guardada no se toca)")
	esc.call("_cerrar_panel")
	await create_timer(0.7).timeout
	var tes0: int = esc._tes_hoy
	for k in 4:
		esc.call("_manga_te")
	_check(esc._tes_hoy == esc.TES_POR_NOCHE and esc._tes_hoy >= tes0, "Tito cambia a lo más %d tazas por noche (%d)" % [esc.TES_POR_NOCHE, esc._tes_hoy])
	await create_timer(1.9).timeout
	# D3: al sellar una carta, Tito deja en el pinche un recado suelto, que brilla hasta leerlo (y sale primero)
	esc._sueltos_pendientes = ["(prueba) la gata", "(prueba) el fútbol"]
	var en_pinche: int = esc._recados_noche.size()
	esc.call("_al_timbrar_suelto", "x")
	await create_timer(3.6).timeout
	_check(esc._pinche.nuevos == 1 and esc._recados_noche.size() == en_pinche + 1 and esc._sueltos_pendientes.size() == 1,
		"al sellar, Tito deja UN recado suelto en el pinche, y brilla (%d nuevos)" % esc._pinche.nuevos)
	esc.call("_releer_recados")
	await process_frame
	_check(esc._pinche.nuevos == 0 and esc._panel != null and str(esc._panel._textos.back()).contains("la gata"),
		"al releer, el historial abre en el nuevo y deja de brillar")
	esc.call("_cerrar_panel")
	await create_timer(0.7).timeout
	esc._sueltos_pendientes = []

	# ---- La noche completa (M5)
	var Madrugada: GDScript = load("res://scenes/paneles/madrugada.gd")
	_check(Madrugada.call("pesos", 6200) == "$ 6.200", "formato de pesos: 6200 → %s" % Madrugada.call("pesos", 6200))
	_check(Madrugada.call("pesos", -300) == "−$ 300" and Madrugada.call("pesos", 0) == "$ 0", "pesos negativos y cero")
	_check(Madrugada.call("pesos", 1234567) == "$ 1.234.567", "pesos con dos puntos de miles")

	# sin alfiler no se puede ENTREGAR/DEVOLVER
	esc.call("_sello", "devolver")
	_check(esc.carta_en_mesa == "n1_comico1" and juego.estados["n1_comico1"]["estado"] == "abierta", "sin alfiler, DEVOLVER no timbra")
	await process_frame
	_check(esc.atril_abierto() == "mapa", "…y abre el mapa para clavar la casa")
	esc.call("_cerrar_atril")
	# a medio cerrar el sobre (sin casa todavía) el mapa tiene que poder abrirse: si no, no hay salida
	await create_timer(1.2).timeout   # que termine de abrirse la carta
	esc._mesa.call("iniciar_cierre")
	esc.call("abrir_mapa")
	await process_frame
	_check(esc._mesa.en_cierre() and esc.atril_abierto() == "mapa", "con el sobre a medio cerrar el mapa igual se abre (fase %s, atril %s)" % [esc._mesa._fase, esc.atril_abierto()])
	esc.call("_cerrar_atril")
	esc._mesa.call("cancelar_cierre")
	await create_timer(0.8).timeout
	# El fundamento con HILO ROJO: tomarlo abre el mapa al lado; un cruce une un hecho de la carta con
	# lo que lo confirma (casa del mapa o página de la libreta); con 2, la ficha se revisa por lote
	# Los útiles se toman con 1-4 y se dejan con Esc o clic derecho
	esc._mesa.call("tomar_util", 1)
	_check(esc._mesa._lupa, "la tecla 1 toma la lupa")
	var esc_ev := InputEventAction.new()
	esc_ev.action = "ui_cancel"
	esc_ev.pressed = true
	esc.call("_unhandled_input", esc_ev)
	_check(not esc._mesa.algo_en_mano(), "Esc deja la lupa en su lugar")
	esc._mesa.call("tomar_util", 2)
	var der := InputEventMouseButton.new()
	der.button_index = MOUSE_BUTTON_RIGHT
	der.pressed = true
	esc.call("_unhandled_input", der)
	_check(not esc._mesa.algo_en_mano(), "el clic derecho deja el marcador en su lugar")
	esc._mesa._btn_hilo.button_pressed = true
	esc._mesa.call("_alternar_hilo")
	await process_frame
	_check(esc._mesa.hilo_en_mano() and esc.atril_abierto() == "mapa", "tomar el hilo deja el mapa a la vista para cruzar")
	var mapa_h: Control = esc._atril.contenido_actual()
	_check(esc.call("_confirmacion_en", mapa_h.centro_casa("aro_7")) == "casa:aro_7", "con el hilo, una casa del mapa es algo que confirma")
	juego.agregar_cruce("n1_comico1", "f_pintura", "casa:aro_7")
	_check(juego.revision_fundamento("n1_comico1") == "", "con un solo hilo todavía no se revisa")
	juego.agregar_cruce("n1_comico1", "f_pasaje_sin_salida", "lib_aro_7")
	_check(juego.revision_fundamento("n1_comico1") == "calzan" and juego.esta_bien_fundamentada("n1_comico1"), "dos hilos que lo prueban: COINCIDE")
	juego.agregar_cruce("n1_comico1", "f_pintura", "casa:aro_6")
	_check(juego.estados["n1_comico1"]["fundamento"].size() == 2 and juego.revision_fundamento("n1_comico1") == "no_calza", "un hilo a otra casa reemplaza al de ese hecho: «algo no calza» (sin decir cuál)")
	juego.agregar_cruce("n1_comico1", "f_pintura", "casa:aro_7")
	esc.call("_refrescar")
	_check(esc._ficha_destino.hilos == 2 and esc._ficha_destino.revision == "calzan", "la ficha del destino muestra los 2 hilos y el COINCIDE")
	var logros: Node = root.get_node("/root/Logros")
	_check(logros.tiene("conforme") and logros.ruta.ends_with("prueba_logros.cfg"), "E3: el primer COINCIDE da la chapita (en el archivo de pruebas, no en el del jugador)")
	_check(esc._chapitas_mesa.size() <= 1, "la chapita la trae la manga de Tito a la mesa")
	# D2: una llamada que confirmó deja un papelito junto a la ficha, y el hilo se ata ahí
	var tel_antes: Dictionary = juego.llamadas.duplicate(true)
	juego.llamadas["n1_comico1"] = [{"lugar": "aro_7", "consulta": "Washington"}]
	esc.call("_refrescar")
	var papelito: Control = esc._tarjetas_tel
	var en_papelito: Vector2 = papelito.get_global_transform() * papelito.call("_rect", 0).get_center()
	var tel_id: String = esc.call("_confirmacion_en", en_papelito)
	_check(tel_id == "tel:aro_7:Washington", "con el hilo, el papelito de la llamada es algo que confirma (%s)" % tel_id)
	_check(juego.cruce_valido("n1_comico1", "f_pintura|" + tel_id), "un hecho de la carta atado a la llamada que confirmó la casa correcta: vale")
	juego.llamadas = tel_antes
	esc.call("_refrescar")
	_check(esc.call("_confirmacion_en", en_papelito) == "", "sin llamadas no hay papelito")
	# la física del hilo: tiene un LARGO; atado entre dos puntos, el carrete recoge lo que sobra
	# hasta quedar justo; si se acercan, queda flojo y cuelga; si se alejan, se tensa y suelta más hilo
	var EscScript: GDScript = load("res://scenes/escritorio.gd")
	var cuerda = EscScript.CapaHilos.Cuerda.new()
	cuerda.con_mano = false
	cuerda.iniciar(Vector2(0, 0), Vector2(100, 0), 1.3)
	var comba_de := func() -> float:
		var m := 0.0
		for q in cuerda.pts:
			m = maxf(m, q.y)
		return m
	for f in 300:
		cuerda.paso(Vector2(0, 0), Vector2(100, 0), 1.0 / 60.0)
	_check(comba_de.call() < 6.0 and cuerda.largo < 102.0, "el carrete recoge lo que sobra: el hilo queda justo (comba %.1f, largo %.0f)" % [comba_de.call(), cuerda.largo])
	for f in 30:
		cuerda.paso(Vector2(0, 0), Vector2(50, 0), 1.0 / 60.0)
	_check(comba_de.call() > 8.0, "si las puntas se acercan, sobra hilo: queda flojo y cuelga (comba %.1f)" % comba_de.call())
	for f in 60:
		cuerda.paso(Vector2(0, 0), Vector2(160, 0), 1.0 / 60.0)
	_check(cuerda.tension > 0.6 and cuerda.largo > 150.0, "si se alejan, se tensa y el carrete suelta más (tensión %.2f, largo %.0f)" % [cuerda.tension, cuerda.largo])
	var cm = EscScript.CapaHilos.Cuerda.new()   # con la mano: el cursor salta 80 px hacia arriba
	cm.iniciar(Vector2(0, 0), Vector2(100, 0), 1.0)
	for f in 120:
		cm.paso(Vector2(0, 0), Vector2(100, 0), 1.0 / 60.0)
	var y_max := -INF
	for f in 90:
		cm.paso(Vector2(0, 0), Vector2(100, -80), 1.0 / 60.0)
		for q in cm.pts:
			y_max = maxf(y_max, q.y)
	_check(y_max < 8.0 and cm.mano == Vector2(100, -80) and cm.pts[cm.pts.size() - 1] == Vector2(100, -80), "la punta va exacta en el cursor y el hilo la sigue sin latigazos (bajó a %.1f)" % y_max)
	esc._mesa.call("dejar_hilo")
	esc.call("_cerrar_atril")
	await create_timer(0.3).timeout
	juego.clavar_alfiler("n1_comico1", "aro_7")
	esc.call("_sello", "devolver")
	_check(esc.carta_en_mesa == "" and juego.estados["n1_comico1"]["estado"] == "timbrada", "con alfiler, DEVOLVER timbra y vacía la mesa")
	_check(esc._salida_box.get_child_count() == 1 and "DEVOLVER" in esc._salida_box.get_child(0).text, "el sobre aparece en la bandeja de salida")
	_check(juego.estados["n1_comico1"]["segundos"] >= 0.0, "se registró el tiempo en la carta")
	await process_frame
	esc.call("_recuperar", "n1_comico1")   # cambiar de opinión
	await create_timer(2.2).timeout   # Viaja del cajón a la mesa y se abre solo
	_check(esc.carta_en_mesa == "n1_comico1" and juego.estados["n1_comico1"]["estado"] == "abierta", "recuperar el sobre lo devuelve a la mesa, abierto")
	_check(juego.alfiler_de("n1_comico1") == "aro_7" and juego.estados["n1_comico1"]["fundamento"].size() == 2, "…y conserva alfiler y fundamento")
	esc.call("_sello", "devolver")
	_check(juego.estados["n1_comico1"]["estado"] == "timbrada", "se vuelve a timbrar")
	_check(esc._btn_cerrar_turno.disabled, "con una sola carta timbrada, CERRAR TURNO sigue deshabilitado")

	# las otras 2, con su respuesta correcta
	for id in ["n1_romantico1", "n1_caja1"]:
		esc.call("_tomar_sobre")
		_check(esc.carta_en_mesa == id, "llega el sobre %s" % id)
		esc.call("_sello", "entregar")
		_check(juego.estados[id]["estado"] == "en_mesa", "%s: sin abrir no se puede timbrar" % id)
		esc._mesa.call("abrir")
		if id == "n1_romantico1":
			# H01 (auditoría): la gata y los niños de tercero están en la MISMA frase; con el gesto real
			# (hecho_en sobre esa frase) tienen que salir los dos hechos, uno por hilo, y dar COINCIDE
			var t0 := Time.get_ticks_msec()
			while esc._mesa.ocupada() and Time.get_ticks_msec() - t0 < 4000:
				await process_frame
			var frs: Array = juego.frases_de(id)
			var idx := -1
			var idx2 := -1
			for i in frs.size():
				if "f_gata_mistral" in frs[i]["hechos"]:
					idx = i
				if "f_tercero_basico" in frs[i]["hechos"]:
					idx2 = i
			_check(idx >= 0 and idx2 >= 0 and idx != idx2, "(18-oct) la gata y los niños de tercero son dos frases distintas: se subrayan por separado")
			juego.marcar_frase(id, idx)
			juego.marcar_frase(id, idx2)
			var punto: Vector2 = esc._mesa._texto.get_global_rect().get_center()
			esc._mesa._hover = idx
			var h1: Dictionary = esc._mesa.hecho_en(punto)
			juego.agregar_cruce(id, str(h1.get("hecho", "")), "lib_cas_47")
			esc._mesa._hover = idx2
			var h2: Dictionary = esc._mesa.hecho_en(punto)
			juego.agregar_cruce(id, str(h2.get("hecho", "")), "casa:cas_47")
			_check(h1.get("hecho", "") != "" and h2.get("hecho", "") != "" and h1["hecho"] != h2["hecho"],
				"de dos frases salen dos hilos distintos (%s, %s)" % [h1.get("hecho", ""), h2.get("hecho", "")])
			_check(juego.revision_fundamento(id) == "calzan", "Tiza se puede fundamentar con el gesto real: COINCIDE")
			esc._mesa._hover = -1
			juego.estados[id]["fundamento"] = []   # el resto de la prueba cuenta el pago sin este extra
		var sol: Dictionary = juego.carta(id)["solucion"]
		juego.clavar_alfiler(id, sol["lugar"])
		esc.call("_sello", sol["sello"])
	_check(juego.todas_timbradas() and not esc._btn_cerrar_turno.disabled, "con las 3 timbradas se habilita CERRAR TURNO")
	_check(esc._salida_box.get_child_count() == 3, "la bandeja de salida muestra los 3 sobres")
	# El cajón de salida. Con el ratón sobre el borde del 2.º sobre, ese sale y crece para leerse;
	# los de adelante bajan; al irse el ratón, todos vuelven
	var cajon: Control = esc._cajon
	var arriba1: float = cajon.fondo_de(1, 3) - cajon.SOBRE.y * cajon.ACHATADO
	cajon.demo_raton = Vector2(70.0, arriba1 + 3.0)   # sobre la franja que se ve del 2.º sobre
	await create_timer(0.7).timeout
	var s1: Control = esc._salida_box.get_child(1)
	var s0: Control = esc._salida_box.get_child(0)
	var s3: Control = esc._salida_box.get_child(2)   # (el de más adelante: la noche 1 trae 3)
	_check(cajon._mirado == 1 and s1._alto > 1.0, "el sobre de esa franja se endereza hacia ti (se ve alto: se lee)")
	_check(s3._alto < 0.45 and s0._alto < 0.5, "…los de adelante se echan hacia adelante y los de atrás hacia atrás")
	_check(s3.get_index() > s1.get_index(), "…y los de adelante siguen encima (le tapan un poco de abajo, como en un cajón)")
	var mirados: Array = []
	for f in 20:   # quieto en el mismo punto: no cambia de sobre (antes saltaba entre dos sin parar)
		await process_frame
		mirados.append(cajon._mirado)
	_check(mirados.all(func(x): return x == 1), "con el ratón quieto, el sobre elegido no parpadea (%s)" % str(mirados))
	_check("N°" in str(s1.vis.marcas_tinta) or int(s1.vis.marcas_tinta[0].get("numero", 0)) == 2, "…y su timbre lleva el número de la carta")
	cajon.demo_raton = Vector2(-5000, -5000)
	await create_timer(0.8).timeout
	_check(absf(s1._alto - cajon.ACHATADO) < 0.06, "al irse el ratón, el sobre vuelve a su lugar")
	cajon.demo_raton = Vector2(-999, -999)
	esc.call("cerrar_turno")
	await process_frame
	_check(juego.noche_cerrada_ya and esc._panel != null, "cerrar el turno abre la Madrugada")
	_check(juego.pesos == 1000 + 5550 - 2900, "pago de la noche = 5550 (2000 + 3×800 + 1 propina + 300 fundamento + 350 del saco), sobre el adelanto y menos pieza y micro (fue %d)" % juego.pesos)
	_check(juego.fiado == 1000, "la noche 1 el adelanto sigue anotado como fiado de la Nena")
	_check(juego.huecos.has("seudonimo_claudia"), "acertar la carta 2 llenó el hueco de Claudia en la libreta")
	var boleta := "
".join(_todos(esc._panel).filter(func(n): return n is Label).map(func(n): return n.text))
	_check("BIEN" in boleta and "bien fundamentada" in boleta and "SALDO LÍQUIDO" in boleta, "la boleta de la Madrugada muestra el acierto, el fundamento y el saldo")
	var cuaderno: Array = _todos(esc._panel).filter(func(n): return n is Button and n.text == "PAGAR FIADO")
	_check(cuaderno.size() == 1, "el cuaderno de la Nena muestra el fiado y se puede pagar")
	_check(esc._btn_cerrar_turno.text == "VER LA MADRUGADA", "tras cerrar, el botón permite volver a verla")
	esc.call("_sello", "rezago")
	esc.call("_recuperar", "n1_comico1")
	_check(juego.estados["n1_comico1"]["estado"] == "timbrada", "cerrada la noche, ya no se cambia nada")
	_check(juego.cerrar_noche().is_empty(), "no se puede cobrar la noche dos veces")
	esc.call("nueva_partida")
	await process_frame
	_check(juego.pesos == 1000 and juego.hechos.is_empty() and juego.en_bandeja() == 3, "EMPEZAR DE NUEVO deja todo en la noche 1 desde cero (con el adelanto)")
	_check(esc._panel != null and esc._panel.get("_notas") != null and esc._panel._notas.size() >= 3 and esc._panel.carnet_en == 0,
		"…y Tito abre la primera noche con sus recados (el primero, con su carnet)")
	esc.call("_cerrar_panel")

	# ---- Panel F2 y sonidos (M6)
	var audio: Node = root.get_node("/root/Audio")
	for snd in ["papel", "pagina", "marcar", "sello", "lupa", "clic", "sobre", "uv", "alfiler", "cajon", "campana", "lacre", "tecla", "hover", "taza", "moneda", "laton", "estatica", "estatica_clic", "ev_trueno", "ev_auto", "ev_campana", "telefono_timbre", "telefono_colgar"]:
		_check(audio.sound_length(snd) > 0.0, "existe el sonido '%s' (y está importado)" % snd)
	esc.call("abrir_f2")
	await process_frame
	_check(esc._panel != null and esc._panel.has_meta("f2"), "F2 abre el panel de pruebas")
	var spin: SpinBox = _buscar(esc._panel, "SpinBox")
	_check(spin != null, "F2 trae los números de balance")
	if spin != null:
		spin.value = 1000
		spin.value_changed.emit(1000.0)
		_check(juego.tuning["sueldo_base"] == 1000, "cambiar el sueldo base en F2 lo aplica en vivo")
		juego.tuning["sueldo_base"] = 2000
	esc.call("abrir_f2")
	await process_frame
	_check(esc._panel == null, "F2 otra vez lo cierra")
	esc.call("f2_resolver", "n1_caja1")
	await process_frame
	_check(juego.estados["n1_caja1"]["estado"] == "timbrada", "F2 resuelve una carta con su solución")
	_check(esc._panel != null and esc._panel.has_meta("f2"), "…y el panel se repinta")
	esc.call("f2_tomar", "n1_romantico1")
	_check(esc.carta_en_mesa == "n1_romantico1" and esc._panel == null, "F2 trae la carta elegida a la mesa (saltando el orden)")
	esc.call("nueva_partida")
	await process_frame

	# ---- Noche 2: la Madrugada ofrece la siguiente noche; guía telefónica
	_check(not esc._btn_guia.visible, "la guía no se ve en la noche 1")
	for c in juego.cartas_de_la_noche():
		juego.resolver_con_solucion(c["id"])
	esc.call("cerrar_turno")
	await process_frame
	# La Madrugada y el almacén son una sola pantalla; la mercadería está en el mostrador
	var comprar_b: Array = _todos(esc._panel).filter(func(n): return n is Button and n.text in ["COMPRAR", "COMPRADO", "FALTA PLATA"])
	var seguir_b: Array = _todos(esc._panel).filter(func(n): return n is Button and "IR A DORMIR" in n.text)
	var en_venta: int = juego.productos_en_venta(juego.noche + 1).size()
	_check(comprar_b.size() == en_venta and seguir_b.size() == 1, "la Madrugada trae el mostrador de la Nena con sus %d productos y la salida a la pensión" % en_venta)
	var plata_antes: int = juego.pesos
	var pan_b: Array = comprar_b.filter(func(n): return str(n.producto.get("id", "")) == "pan")
	pan_b[0].emit_signal("pressed")
	_check(juego.comprado("pan") and juego.pesos == plata_antes - int(juego.producto("pan")["precio"]) and pan_b[0].text == "COMPRADO", "un clic en la mercadería la compra")
	seguir_b[0].emit_signal("pressed")
	_check(juego.noche == 1 and "IRSE IGUAL" in seguir_b[0].text, "sin lo de la casa, la Nena pregunta antes de dejarte ir")
	seguir_b[0].emit_signal("pressed")
	await process_frame
	await process_frame
	_check(juego.noche == 2 and juego.en_bandeja() == 6 and esc.carta_en_mesa == "", "siguiente_noche deja la noche 2 con 6 sobres")
	_check("viernes" in esc._lbl_noche.text and esc._hud.dia == 5 and not esc._btn_guia.visible, "el escritorio muestra la noche 2 (viernes 5); la guía ya no tiene ícono: vive en el teléfono")
	_check(esc._panel != null, "Tito abre la noche 2 con su apertura")
	esc.call("_tomar_sobre")
	juego.abrir_carta(esc.carta_en_mesa)
	esc.call("abrir_guia")   # abre el teléfono, con la guía al lado
	await process_frame
	var panel_guia: Control = _todos(esc._panel).filter(func(n): return n.has_method("filas"))[0]
	var n_guia: int = panel_guia.filas()
	_check(n_guia == 12, "la guía lista 12 abonados (hay %d)" % n_guia)
	panel_guia.ver_en_mapa.emit("cas_55")
	await process_frame
	await process_frame
	_check(esc.atril_abierto() == "mapa" and esc._atril.contenido_actual()._tocada == "cas_55", "la flecha de la guía lleva a esa casa en el mapa")
	esc._atril.contenido_actual().ver_en_libreta.emit("cas_55")
	await process_frame
	await process_frame
	_check(esc.atril_abierto() == "libreta" and esc._atril.contenido_actual().pagina_actual() == "cas_55", "…y del mapa a su página en la libreta")
	_check(root.get_node("/root/Datos").lugar_por_direccion("Av. Las Golondrinas 104") == "", "la casa demolida de la guía no está en el plano de hoy")
	esc.call("_cerrar_atril")
	esc.call("abrir_guia")
	await process_frame
	panel_guia = _todos(esc._panel).filter(func(n): return n.has_method("filas"))[0]
	panel_guia.call("_consultar", "g_araya")
	_check(juego.estados["n2_romantico2"]["guia"] == ["g_araya"] and juego.hechos.has("f_guia_rojas_41") == false, "consultar una entrada la registra, sin anotar nada ajeno")
	esc.call("_cerrar_panel")

	# ---- Noche 3: lámpara UV en la mesa y en la libreta
	for c in juego.cartas_de_la_noche():
		esc.call("f2_resolver", c["id"])
	esc.call("cerrar_turno")
	await process_frame
	esc.call("siguiente_noche")
	await process_frame
	_check(juego.noche == 3 and "sábado" in esc._lbl_noche.text and esc._hud.dia == 6, "siguiente_noche deja la noche 3")
	esc.call("_cerrar_panel")
	esc.call("_tomar_sobre")
	_check(esc.carta_en_mesa == "n3_comico2", "la primera carta de la noche 3 es el oficio")
	esc._mesa.call("abrir")
	var mesa3: Control = esc._mesa
	_check(mesa3._btn_uv.visible, "la carta admite la lámpara UV: el botón se ve")
	mesa3._btn_uv.button_pressed = true
	mesa3.call("_alternar_uv")
	_check(mesa3._uv and not mesa3._lupa and mesa3._capa_lupa.visible, "encender la UV apaga la lupa y cubre la hoja")
	mesa3.call("_usar_lupa", "frente", Vector2(0.5, 0.9))
	_check(juego.hechos.has("f_borrador") and juego.estados["n3_comico2"]["uv"] == ["sobre.sello_uv"], "la UV sobre el sobre descubre el sello invisible")
	_check("[UV]" in mesa3._visor.text, "el visor marca lo que vio la UV")
	mesa3.call("_usar_lupa", "frente", Vector2(0.5, 0.2))
	# (lo que dice el sobre se anota solo al ponerlo en la mesa: no cuenta como uso de la lupa)
	_check(juego.estados["n3_comico2"]["lupa"].all(func(z): return z in juego.ZONAS_A_LA_VISTA), "con la UV encendida no se usa la lupa")
	mesa3._btn_lupa.button_pressed = true
	mesa3.call("_alternar_lupa")
	_check(mesa3._lupa and not mesa3._uv, "encender la lupa apaga la UV")
	esc.call("abrir_libreta")
	await process_frame
	var pl: Control = esc._atril.contenido_actual()
	_check(not pl._btn_uv.visible and pl._uv_disponible(), "desde la noche 3 lo borrado de la libreta se ve con la linterna de la mesa (sin botón propio)")
	pl.call("abrir_seccion", "tapa")   # la portada
	# La regla borrada está escrita en tinta invisible en la página (ocupa su lugar) y solo la capa de la
	# linterna (`_texto_uv`, recortada a la mancha de luz) la muestra, y solo con la linterna en la mano
	_check("[color=#00000000]…salvo lo que haga" in pl._texto.text and not pl._texto_uv.visible, "con la UV apagada la regla borrada no se ve")
	pl._btn_uv.button_pressed = true
	_check(pl._texto_uv.visible and "[color=#c4ecff]…salvo lo que haga daño" in pl._texto_uv.text, "con la linterna en la mano, la regla 4 fluorece")
	pl._btn_uv.button_pressed = false
	esc.call("abrir_mapa")
	await process_frame
	var planos: Array = _todos(esc._atril.contenido_actual()).filter(func(n): return n.get("calles") != null)
	var nombres: Array = planos[0].calles.map(func(c): return c.get("nombre", "")) if not planos.is_empty() else []
	_check("ELISEO FUENTES" in nombres and not ("LOS CASTAÑOS" in nombres), "la noche 3 el mapa rotula la calle como Eliseo Fuentes (antes Los Castaños) (%s)" % str(nombres))
	esc.call("_cerrar_atril")

	# Dos zonas en el mismo lugar (la foto y sus iniciales, que solo ve el joyero): se leen las dos, una tras otra
	# (antes se leía siempre la primera y la lupa volvía a encontrar la otra sin fin: un sonido infinito)
	juego.compras["lupa_joyero"] = juego.noche
	juego.estados["n3_tragico2"]["estado"] = "abierta"
	mesa3.call("mostrar", "n3_tragico2")
	var en_foto: Vector2 = Mesa.ZONAS_UI["hoja.foto"]["rects"][0].get_center()
	mesa3.call("_usar_lupa", "hoja", en_foto)
	mesa3.call("_usar_lupa", "hoja", en_foto)
	_check("hoja.foto" in juego.estados["n3_tragico2"]["lupa"] and "fino.foto" in juego.estados["n3_tragico2"]["lupa"], "la foto y sus iniciales se leen las dos (%s)" % str(juego.estados["n3_tragico2"]["lupa"]))
	juego.compras.erase("lupa_joyero")

	# ---- Noche 4: archivador. Noche 5: el final
	esc.call("f2_resolver", esc.carta_en_mesa)
	for c in juego.cartas_de_la_noche():
		if juego.estados[c["id"]]["estado"] != "timbrada":
			esc.call("f2_resolver", c["id"])
	esc.call("cerrar_turno")
	await process_frame
	esc.call("siguiente_noche")
	await process_frame
	_check(juego.noche == 4, "se llega a la noche 4")
	esc.call("_cerrar_panel")
	esc.call("_tomar_sobre")
	_check(esc.carta_en_mesa == "n4_romantico3", "la primera carta de la noche 4 es la del sobre equivocado")
	esc._mesa.call("abrir")
	var lec: Dictionary = juego.inspeccionar("n4_romantico3", "hoja.papelito")
	_check(juego.hechos.has("f_letra_washington") and "Washington" in str(lec.get("texto", "")), "la lupa en el papelito de Pincel reconoce la letra de la carta del 79")
	for c in juego.cartas_de_la_noche():
		if juego.estados[c["id"]]["estado"] != "timbrada":
			esc.call("f2_resolver", c["id"])
	esc.call("cerrar_turno")
	await process_frame
	esc.call("siguiente_noche")
	await process_frame
	esc.call("_cerrar_panel")
	_check(juego.noche == 5 and "lunes" in esc._lbl_noche.text and esc._hud.dia == 8, "la noche 5")
	_check(root.get_node("/root/Audio")._ambience_name == "noche_seca", "la noche 5 no llueve: suena el reloj de noche seca")
	for c in juego.cartas_de_la_noche():
		if juego.estados[c["id"]]["estado"] != "timbrada":
			esc.call("f2_resolver", c["id"])
	esc.call("cerrar_turno")
	await process_frame
	var botones_fin: Array = _todos(esc._panel).filter(func(n): return n is Button and "MAÑANA SIGUIENTE" in n.text)
	var botones_sig: Array = _todos(esc._panel).filter(func(n): return n is Button and "IR A DORMIR" in n.text)
	_check(botones_fin.size() == 1 and botones_sig.is_empty(), "la Madrugada de la noche 5 ofrece el final, no otra noche")
	esc.call("ver_final")
	await process_frame
	esc._cine_actual.saltar()
	await create_timer(4.2).timeout
	var man: Control = esc._manana_nodo
	_check(man != null and esc._de_manana and "mañana" in esc._lbl_noche.text and esc._panel == null, "después del cine, la mesa de DÍA (sin panel encima)")
	_check(not _todos(esc).any(func(n): return (n is Label and "Final cálido" in n.text) or (n is RichTextLabel and "Final cálido" in n.get_parsed_text())), "«Final cálido» no se ve en ninguna parte (F-B)")
	_check(man._sobres.size() >= 1 and man._sobres.size() <= 3, "quedan entre 1 y 3 respuestas sobre la mesa (%d)" % man._sobres.size())
	for i in man._sobres.size():
		man._abrir(i)
		await create_timer(1.8).timeout
		man._dejar_hoja()
		await create_timer(1.2).timeout
	await create_timer(1.0).timeout
	_check(man._planilla != null and man._planilla.entregadas == juego.entrego and man._planilla.guardadas == juego.retuvo, "leídas las respuestas, Tito deja la planilla con el contador")
	man._firmar()
	await create_timer(4.6).timeout
	var cred: Array = esc.get_children().filter(func(n): return n.get_script() != null and n.get_script().resource_path.ends_with("creditos.gd"))
	_check(cred.size() == 1, "firmar la planilla pasa a los créditos")
	for n in cred:
		n.queue_free()
	esc.call("nueva_partida")
	await process_frame
	_check(juego.noche == 1 and juego.pesos == 1000 and juego.historial.is_empty() and juego.final == "", "EMPEZAR DE NUEVO vuelve a la noche 1")

	# ---- Abrir y sellar con las manos (abrecartas por el riel, sobre nuevo, solapa y barra de sellos)
	esc.call("_tomar_sobre")
	var m: Control = esc._mesa
	var cid: String = esc.carta_en_mesa
	_check(m._fase == "cerrado" and not m.ocupada(), "el sobre llega cerrado (con su lacre)")
	await create_timer(0.7).timeout
	_check(m.util_toca("abrecartas"), "con el sobre cerrado sirve el abrecartas")
	var rc: Rect2 = m.rect_corte()
	m._utiles.agarrar()
	_check(m._utiles.acercando and not m._utiles.encajado, "al agarrarlo NO salta junto al sobre: queda en la mano, acercándose por su camino")
	m._utiles.encajar()   # (lo que hace subir el ratón hasta la ranura)
	_check(m._utiles.encajado and m._utiles.pose.punta.distance_to(rc.position) < 2.0, "al llegar, la hoja se encaja en la esquina izquierda del borde")
	m.util_cortar(rc.position.x + rc.size.x * 0.5, 200.0)
	_check(m._fase == "cerrado" and absf(m._visual.corte_x - 0.5) < 0.01, "a medio camino: la ranura llega justo hasta la hoja")
	m.util_cortar(rc.position.x + rc.size.x * 0.3, 200.0)
	_check(absf(m._visual.corte_x - 0.5) < 0.01, "el corte no retrocede")
	m._utiles.soltar()
	await create_timer(0.5).timeout
	_check(not m._utiles.en_mano and m._visual.corte_x > 0.49, "soltarlo a medias: vuelve a la bandeja y el corte queda donde llegó")
	m._utiles.agarrar()
	m._utiles.encajar()
	_check(absf(m._utiles.pose.punta.x - (rc.position.x + rc.size.x * 0.5)) < 2.0, "al agarrarlo de nuevo, se encaja donde había quedado el corte")
	m.util_cortar(rc.end.x, 300.0)
	_check(m._fase == "solapa" and not m._utiles.en_mano, "al llegar al otro extremo la boca se abre y el abrecartas sale solo")
	await create_timer(0.9).timeout
	_check(m._visual.asoma > 0.3 and m._visual.tira_fuera, "la carta asoma por la boca abierta")
	m._visual.asoma = 0.4
	m.call("_soltar_carta")   # soltarla a medias: vuelve a su sitio
	await create_timer(0.4).timeout
	_check(juego.estados[cid]["estado"] == "en_mesa", "si no la sacas del todo, la carta no se abre")
	m._visual.asoma = 1.0
	m.call("_soltar_carta")
	_check(juego.estados[cid]["estado"] == "abierta" and m._fase == "abierta", "deslizar la carta hacia arriba la abre")
	await create_timer(0.8).timeout
	_check(not m.ocupada() and m._fondo_carta.visible, "la carta queda desplegada para leerla")
	var sol: Dictionary = juego.carta(cid)["solucion"]
	esc.call("_pedir_sobre_nuevo")
	_check(m._fase == "cierre", "la caja de sobres nuevos empieza el cierre")
	await create_timer(1.2).timeout
	_check(m._fase == "ins_arrastre" and m._visual.nuevo and m._visual.dorso and m._visual.flap > 0.99, "llega un sobre NUEVO, de espaldas y con la solapa abierta")
	_check(m._visual.marcas.is_empty() and m._visual.corte_x == 0.0, "…limpio: sin las manchas ni el corte del viejo")
	m.call("cancelar_cierre")
	_check(m._fase == "abierta" and m._fondo_carta.visible and not m._visual.nuevo and m._visual.tira_fuera, "Esc a medio cerrar: vuelve el sobre viejo, cortado, y la carta abierta")
	esc.call("_pedir_sobre_nuevo")
	await create_timer(1.2).timeout
	m._visual.asoma = 0.1
	m.call("_soltar_carta")
	await create_timer(0.9).timeout   # La carta termina de entrar y el sobre se asienta
	_check(m._fase == "cerrar_solapa", "la carta entró: toca bajar la solapa (fase %s)" % m._fase)
	m._visual.flap = 0.3
	m.call("_cerrar_solapa")
	await create_timer(1.9).timeout   # cae la solapa, el pulgar la aprieta, se da vuelta y sale la barra
	_check(m._fase == "sellar" and not m._visual.dorso and m._barra.fuera > 0.99 and m._barra.visible, "solapa abajo: el sobre se da vuelta y sale la barra de sellos")
	_check(juego.estados[cid]["estado"] == "abierta", "mientras no se golpee un sello, la carta no está timbrada")
	if sol["sello"] != "rezago":
		juego.quitar_alfiler(cid)
		_check(not m.golpe_sello(sol["sello"]) and m._visual.marcas_tinta.is_empty(), "sin una casa clavada en el mapa el sello no marca")
	juego.clavar_alfiler(cid, sol["lugar"])
	_check(m.golpe_sello(sol["sello"]), "el sello golpea al apretarlo")
	_check(m._visual.marcas_tinta.is_empty(), "si el sobre aún no está bajo el sello, el golpe espera a que llegue")
	await create_timer(0.5).timeout
	var mk: Dictionary = m._visual.marcas_tinta[0] if m._visual.marcas_tinta.size() == 1 else {}
	var dentro: bool = not mk.is_empty() and mk["pos"].x + 0.135 <= 1.0 and mk["pos"].y - 0.12 >= 0.0 and mk["pos"].y + 0.12 <= 1.0
	_check(dentro, "la marca queda entera sobre el sobre, bajo el sello (%s)" % str(mk.get("pos", "?")))
	await create_timer(1.0).timeout
	_check(juego.estados[cid]["estado"] == "timbrada" and juego.estados[cid]["sello"] == sol["sello"], "con el golpe se timbra con ese sello")
	_check(esc._salida_box.get_child_count() == 1, "el sobre queda en la bandeja de salida")
	await create_timer(1.2).timeout
	_check(esc._salida_box.get_child(0).modulate.a > 0.99, "…y se ve de pie en el portacartas cuando termina de llegar")
	esc.call("nueva_partida")
	await process_frame

	# ---- Radio, taza, teléfono y menú
	_check(esc._radio.activo and root.get_node("/root/Audio").music_activa(), "la radio está prendida desde el principio")
	esc.call("_alternar_radio")
	_check(not esc._radio.activo and not root.get_node("/root/Audio").music_activa(), "…se apaga con un clic")
	esc.call("_alternar_radio")
	_check(esc._radio.activo and root.get_node("/root/Audio").music_activa(), "…y se vuelve a prender")
	var au: Node = root.get_node("/root/Audio")
	var p1: float = au.radio_posicion("aurora", 120.0)
	_check(p1 >= 0.0 and p1 < 120.0 and absf(au.radio_posicion("aurora", 120.0) - p1) < 0.5, "la radio va por un reloj: apagar y prender no hace saltar la canción")
	_check(au.radio_posicion("aurora", 120.0) != au.radio_posicion("tonada", 120.0), "…y cada emisora va en su propio punto")
	# La radio apagada se prende girando la perilla DE A POCO (antes había que girar 22° de un tirón)
	esc.call("_alternar_radio")
	esc.call("abrir_radio")
	await process_frame
	var fr: Control = _todos(esc._panel).filter(func(n): return n.has_method("_perilla"))[0]
	var cv: Vector2 = fr.call("_perilla", "vol")
	var rv: float = fr.call("_radio_perilla") - 6.0
	var evp := InputEventMouseButton.new()
	evp.button_index = MOUSE_BUTTON_LEFT
	evp.pressed = true
	evp.position = cv + Vector2(rv, 0)
	fr._gui_input(evp)
	for k in 10:   # 10 movimientos chicos de 4°, en el sentido del reloj
		var evm := InputEventMouseMotion.new()
		evm.position = cv + Vector2.from_angle(deg_to_rad(4.0 * (k + 1))) * rv
		fr._gui_input(evm)
	evp = evp.duplicate()
	evp.pressed = false
	fr._gui_input(evp)
	_check(esc._radio.activo, "la radio apagada se prende girando la perilla de a poco hasta el clic")
	esc.call("_cerrar_panel")
	await process_frame
	# Cada sonido va a su canal; ninguno directo al Master (ahí no lo alcanza ningún volumen del menú)
	var en_master: Array = _todos(root).filter(func(n): return n is AudioStreamPlayer and n.bus == "Master").map(func(n): return str(n.get_path()))
	_check(en_master.is_empty(), "ningún sonido va directo al Master (%s)" % str(en_master))
	var vol_antes: float = au.ajuste_musica
	au.ajuste_musica = 0.25   # (sin `set_ajuste`: no tocar el archivo de ajustes del jugador)
	au.call("_aplicar_canal", "musica")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Radio")), linear_to_db(0.25)), "la barra Radio del menú cambia el volumen al instante")
	au.ajuste_musica = vol_antes
	au.call("_aplicar_canal", "musica")
	esc.call("_sorber")
	juego.pesos = 1000
	esc.call("abrir_telefono")
	await process_frame
	_check(esc._panel != null, "el teléfono abre su panel")
	var pt: Control = _todos(esc._panel).filter(func(n): return n.has_method("preguntar"))[0]
	pt.call("meter_ficha")
	pt.call("marcar_numero", "521000", false)
	_check(juego.pesos == 1000 and juego.planilla.is_empty() and pt._fase == "colgado", "si nadie contesta (ocupado), no se anota nada")
	pt.call("meter_ficha")
	pt.call("marcar_numero", "526706", false)
	_check(pt._fase == "hablando" and pt._lugar == "aro_6", "el 52 67 06 es la casa de Teresa y contesta")
	_check(juego.pesos == 1000 and juego.planilla.size() == 1, "al contestar, la llamada se anota en la planilla (no se cobra al tiro)")
	_check(_todos(pt).filter(func(n): return n is LineEdit).is_empty(), "el teléfono no pide escribir nada")
	# el disco marca el 0 aunque el dedo se pase del tope (antes daba la vuelta y no marcaba)
	var disco: Control = pt._disco
	disco.activo = true
	var marcados: Array = []
	disco.digito.connect(func(dd): marcados.append(dd))
	var cc: Vector2 = disco.size / 2.0
	var rr0: float = minf(disco.size.x, disco.size.y) / 2.0 - 18.0 - 9.5
	var a0: float = disco._angulo(9)
	var ev_p := InputEventMouseButton.new()
	ev_p.button_index = MOUSE_BUTTON_LEFT
	ev_p.pressed = true
	ev_p.position = cc + Vector2(cos(a0), sin(a0)) * rr0
	disco._gui_input(ev_p)
	for k in 40:   # 360° de giro en el sentido del reloj: 30° más allá del tope del 0
		var aa: float = a0 + deg_to_rad(9.0 * (k + 1))
		var ev_m := InputEventMouseMotion.new()
		ev_m.position = cc + Vector2(cos(aa), sin(aa)) * rr0
		disco._gui_input(ev_m)
	ev_p = ev_p.duplicate()
	ev_p.pressed = false
	disco._gui_input(ev_p)
	await create_timer(1.4).timeout
	_check(marcados == [0], "el disco marca el 0 aunque te pases del tope (marcó %s)" % str(marcados))
	pt.call("preguntar", "Teresa")
	_check(juego.pesos == 1000 and juego.planilla.size() == 1, "preguntar no anota otra llamada")
	_check("Sí, aquí vive" in pt.texto_oido(), "…y Teresa vive ahí")
	esc.call("_cerrar_panel")
	esc.call("abrir_menu")
	await process_frame
	_check(esc._panel != null and _buscar(esc._panel, "HSlider") != null, "el menú abre con sus deslizadores de volumen")
	_check(_todos(esc._panel).filter(func(n): return n is CheckBox).size() >= 7, "el menú trae las opciones de comodidad (lectura, movimiento, pantalla…)")
	_check(TranslationServer.translate("SONIDO") == "SONIDO", "los textos del menú pasan por la traducción (es)")
	var aj: Node = root.get_node("/root/Ajustes")
	var Est: GDScript = load("res://scenes/componentes/estilo.gd")
	aj.letra_legible = true   # (sin `poner`: las pruebas no tocan el archivo de ajustes del jugador)
	_check(Est.call("fuente", Est.F_MANO) == ThemeDB.fallback_font and Est.call("fuente", Est.F_MAQUINA) != ThemeDB.fallback_font, "letra legible: lo manuscrito cambia de letra; lo de máquina no")
	aj.letra_legible = false
	aj.tam_lectura = 2
	_check(aj.tam(10) == 13, "letra más grande: 10 pasa a 13")
	aj.tam_lectura = 0
	esc.call("_cerrar_panel")
	esc.call("nueva_partida")
	await process_frame

	# ---- Ningún panel se sale de la pantalla (el teléfono crecía con cada llamada y se cortaba)
	aj.tam_lectura = 2
	for k in 6:
		juego.planilla.append({"numero": "52670%d" % k, "lugar": "aro_6"})
	for abrir in ["abrir_telefono", "abrir_radio", "abrir_menu", "abrir_f2"]:
		esc.call(abrir)
		for _f in 3:
			await process_frame
		if esc._panel == null:
			continue
		var caja: Rect2 = Rect2(esc._panel._caja.position, esc._panel._caja.size)
		_check(Rect2(0, 0, 640, 360).encloses(caja), "%s cabe en la pantalla con 6 llamadas y letra grande (%s)" % [abrir, str(caja)])
		esc.call("_cerrar_panel")
		await process_frame
	aj.tam_lectura = 0
	esc.call("nueva_partida")
	await process_frame

	# ---- Guardado: CONTINUAR vuelve al mismo punto, y nada borra la partida sin preguntar
	var guardado: Node = root.get_node("/root/Guardado")
	_check(guardado.ruta != "user://partida.save", "las pruebas no tocan la partida del jugador (%s)" % guardado.ruta)
	esc.call("_tomar_sobre")
	var id_g: String = esc.carta_en_mesa
	esc._mesa.call("abrir")
	juego.clavar_alfiler(id_g, "aro_7")
	juego.pesos = 4321
	esc.call("_refrescar")
	_check(guardado.existe(), "jugar deja la partida guardada")
	esc.call("abrir_menu")
	await process_frame
	var b_emp: Array = _todos(esc._panel).filter(func(n): return n is Button and n.text.begins_with("EMPEZAR DE NUEVO"))
	_check(b_emp.size() == 1, "el menú tiene EMPEZAR DE NUEVO")
	if b_emp.size() == 1:
		b_emp[0].pressed.emit()
		await process_frame
		var sigue: bool = juego.pesos == 4321 and esc._panel != null
		_check(sigue and _todos(esc._panel).any(func(n): return n is Button and n.text == "NO, SEGUIR JUGANDO"), "EMPEZAR DE NUEVO pregunta antes de borrar nada")
	esc.call("_cerrar_panel")
	esc.queue_free()
	await process_frame
	juego.reiniciar()   # como si se hubiera cerrado el juego
	guardado.continuar = true
	var esc2: Control = load("res://scenes/escritorio.tscn").instantiate()
	root.add_child(esc2)
	await process_frame
	await process_frame
	_check(juego.pesos == 4321 and esc2.carta_en_mesa == id_g and juego.alfiler_de(id_g) == "aro_7", "CONTINUAR vuelve con la plata, la carta en la mesa y su alfiler")
	_check(juego.estados[id_g]["estado"] == "abierta", "…y la carta sigue abierta")
	for c in juego.cartas_de_la_noche():
		esc2.call("f2_resolver", c["id"])
	esc2.call("cerrar_turno")
	await process_frame
	_check(not _todos(esc2._panel).any(func(n): return n is Button and "EMPEZAR" in n.text), "la Madrugada ya no tiene EMPEZAR DE NUEVO")
	esc2.queue_free()
	await process_frame
	juego.reiniciar()
	guardado.continuar = true
	var esc3: Control = load("res://scenes/escritorio.tscn").instantiate()
	root.add_child(esc3)
	await process_frame
	await process_frame
	_check(juego.noche_cerrada_ya and esc3._panel != null and _todos(esc3._panel).any(func(n): return n is Label and n.text == "SALDO LÍQUIDO"), "si se guardó con la noche cerrada, CONTINUAR vuelve a la Madrugada")
	esc3.queue_free()
	await process_frame
	var tit: Control = load("res://scenes/titulo.tscn").instantiate()
	root.add_child(tit)
	await process_frame
	_check(tit._botones.size() == 5 and tit._botones[0].text.begins_with("CONTINUAR") and tit._botones.any(func(x): return x.text == "PROGRESO"), "con partida guardada, el título ofrece CONTINUAR primero (y PROGRESO)")
	tit.call("_abrir_progreso")
	await process_frame
	_check(tit._panel != null, "PROGRESO abre la carpeta de personal")
	tit.call("_cerrar_panel")
	# (A-4) tres ranuras: PARTIDAS lista las tres (la 1 con partida, las otras vacías), BORRAR pregunta antes
	_check(tit._botones.any(func(x): return x.text == "PARTIDAS") and not tit._botones.any(func(x): return x.text == "NUEVA PARTIDA"), "con partida guardada, el título ofrece PARTIDAS (no la nueva directa)")
	tit.call("_abrir_partidas")
	await process_frame
	await process_frame
	var bs: Array = _todos(tit._panel).filter(func(n): return n is Button)
	_check(_todos(tit._panel).filter(func(n): return n is Label and n.text.begins_with("PARTIDA ")).size() == 3, "PARTIDAS muestra las tres ranuras")
	_check(bs.filter(func(n): return n.text == "CONTINUAR").size() == 1 and bs.filter(func(n): return n.text == "NUEVA").size() == 2 and bs.filter(func(n): return n.text == "BORRAR").size() == 1, "la ranura con partida ofrece CONTINUAR y BORRAR; las vacías, NUEVA")
	tit.call("_confirmar_borrar", 1)
	await process_frame
	await process_frame
	var caja_conf: Control = tit._panel._caja if tit._panel else null
	_check(caja_conf != null and caja_conf.size.y < 200.0, "la confirmación de BORRAR cabe en pantalla (alto %s)" % (str(caja_conf.size.y) if caja_conf else "—"))
	var si_btn: Array = _todos(tit._panel).filter(func(n): return n is Button and n.text.begins_with("SÍ"))
	_check(si_btn.size() == 1 and si_btn[0].get_global_rect().end.y <= 360.0, "…y su botón SÍ se ve y se puede pulsar")
	_check(guardado.existe(), "…y no borra nada hasta que se confirma")
	# las ranuras son independientes: lo de la 2 no toca la 1
	guardado.usar_ranura(2)
	_check(not guardado.existe() and guardado.info_de(2).is_empty(), "la ranura 2 empieza vacía")
	juego.pesos = 777
	guardado.guardar(juego)
	_check(guardado.info_de(2).get("noche", 0) > 0 and guardado.info_de(1).get("noche", 0) > 0 and guardado.ranuras_usadas() == [1, 2], "guardar en la 2 no pisa la 1 (%s)" % str(guardado.ranuras_usadas()))
	guardado.borrar_ranura(2)
	guardado.usar_ranura(1)
	_check(guardado.ranuras_usadas() == [1], "borrar la 2 deja la 1")
	tit.queue_free()
	guardado.borrar()

	# Convertidor de marcas de la libreta
	var bb: String = PanelLibreta.call("a_bbcode", "4. ~~Todo se entrega.~~ {uv:…salvo lo que haga daño.} (noche>=5)")
	_check("[s]Todo se entrega.[/s]" in bb, "el tachado se convierte en [s]")
	_check("salvo" not in bb, "la línea UV no se ve sin lámpara")
	_check("noche>=" not in bb, "la marca (noche>=N) se quita")
	var bb_uv: String = PanelLibreta.call("a_bbcode", "{uv:salvo lo que haga daño.}", true)
	_check("salvo lo que haga daño." in bb_uv, "con lámpara UV sí se ve")
	var bb_h: String = PanelLibreta.call("a_bbcode", "Seudónimo: [hueco:seudonimo_hernan|El Madrugador]")
	_check("El Madrugador" not in bb_h and "____" in bb_h, "el hueco no revela su respuesta")

	if fallos.is_empty():
		print("UI: OK")
		quit(0)
	else:
		for f in fallos:
			print("  FALLO: ", f)
		print("UI: FALLO (%d)" % fallos.size())
		quit(1)


func _buscar(n: Node, clase: String) -> Node:
	if n.get_class() == clase:
		return n
	for h in n.get_children():
		var r := _buscar(h, clase)
		if r != null:
			return r
	return null


func _todos(n: Node) -> Array:
	var out: Array = [n]
	for h in n.get_children():
		out.append_array(_todos(h))
	return out


func _contar_botones(n: Node) -> int:
	var total := 1 if n is Button else 0
	for h in n.get_children():
		total += _contar_botones(h)
	return total


func _check(cond: bool, mensaje: String) -> void:
	if not cond:
		fallos.append(mensaje)
