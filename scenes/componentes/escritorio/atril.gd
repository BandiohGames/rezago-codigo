extends "res://scenes/componentes/escritorio/base.gd"
## EL ESCRITORIO, capa 2: el atril (libreta y mapa a la derecha), sus viajes desde el ícono y cómo se aparta.

## (playtest 15-oct D-10: «la carta de Eliseo para Rosa es diminuta») El sobrecito de la hoja se abre: su carta, en
## grande, en la letra de Eliseo, en un panel. Es la misma que Tito deja en la mañana del final malo.
func _leer_extra(id: String) -> void:
	var c: Dictionary = Datos.manana.get("carta_rosa", {})
	if c.is_empty() or str(c.get("id", "")) != id:
		return
	SessionLog.log_event("CARTA_EXTRA_LEIDA", id)
	_abrir_carta_leida(str(c.get("texto", "")), str(c.get("letra", "")), str(c.get("plantilla", "carta_amarillenta")), id)


func abrir_libreta() -> void:
	_abrir_atril("libreta")


func abrir_mapa() -> void:
	_abrir_atril("mapa")


## Las herramientas que hoy se pueden abrir en el atril (las de noches posteriores todavía no están;
## el fundamento, solo con una carta en la mesa).
func _pestanas_atril() -> Array:
	var p: Array = [{"id": "libreta", "texto": tr("LIBRETA"), "ayuda": tr("La libreta de Eliseo: quién vive dónde")},
		{"id": "mapa", "texto": tr("MAPA"), "ayuda": tr("El plano del barrio: aquí se clava la casa de destino")}]
	return p


## Abre (o cambia) la herramienta del atril. La primera vez el atril entra por la derecha y el secante
## se corre a la izquierda; la carta sigue a la vista y a la mano.
func _abrir_atril(cual: String) -> void:
	# Se puede abrir en cualquier momento, también con el sobre a medio cerrar: si no, faltaba la casa
	# en el mapa, no se podía timbrar y no había cómo clavarla (Esteban quedó atrapado). Correr la
	# mesa no estorba a sus animaciones: van en coordenadas de la mesa.
	var pestanas := _pestanas_atril()
	if not pestanas.any(func(p): return p["id"] == cual):
		return
	SessionLog.log_event("PANEL_ABIERTO", cual)
	_cerrar_panel()
	var hay := _atril != null and is_instance_valid(_atril)
	if hay and _atril.actual == cual:
		return
	if hay and _atril.get("_pestanas").size() != pestanas.size():   # cambió lo disponible: se rehace
		_atril.queue_free()
		hay = false
	if not hay:
		_atril = Atril.new(pestanas)
		_atril.pestana.connect(_abrir_atril)
		_atril.cerrar_pedido.connect(_cerrar_atril)
		add_child(_atril)
		_correr_mesa(true)
	if Ajustes.reducir_movimiento or _sin_viaje or not cual in ["libreta", "mapa"]:   # (opción) sin viajes: como antes
		if cual == "mapa":
			Audio.play("papel", -4.0, 0.08)
		else:
			Audio.play("pagina")
		_atril.mostrar(cual, _contenido_atril(cual))
		return
	# (PROPUESTA_TRANSICIONES.md) lo que tocas es lo que llega: si había otra cosa abierta, se cierra y vuelve a
	# su lugar mientras la nueva viene del suyo; las dos se cruzan en el camino
	_terminar_traslados()
	var retraso := 0.1 if not hay else 0.0
	if hay and _atril.actual != "" and _atril.actual in ["libreta", "mapa"]:
		var viejo_id: String = _atril.actual
		var viejo: Control = _atril.soltar_contenido()
		if viejo != null:
			var cierre := 0.85 if viejo_id == "libreta" else 0.85
			if modo_cambio == "aparta":
				_traslado(viejo_id, viejo, false)
				_apartar_atril(cierre)
				retraso = cierre + 0.62
			else:
				_traslado(viejo_id, viejo, false, 0.0, _fuera_derecha(viejo_id))
				retraso = cierre + 0.08
	var nuevo := _contenido_atril(cual)
	_atril.mostrar(cual, nuevo, true)
	var desde := Rect2()
	if hay and modo_cambio == "desliza":
		desde = _fuera_derecha(cual)
	_traslado(cual, nuevo, true, retraso, desde)


func _contenido_atril(cual: String) -> Control:
	match cual:
		"libreta":
			var l := PanelLibreta.new()
			l.ver_en_mapa.connect(_ir_a_mapa)
			return l
		"mapa":
			var m := PanelMapa.new()
			m.ver_en_libreta.connect(_ir_a_libreta)
			return m
		"guia":
			var g := PanelGuia.new(carta_en_mesa)
			g.aviso.connect(_aviso)
			g.ver_en_mapa.connect(_ir_a_mapa)
			return g
	return Control.new()


## Libreta, mapa y guía son vistas del mismo barrio: desde una se salta a la otra en la misma casa.
func _ir_a_mapa(lugar_id: String) -> void:
	_abrir_atril.call_deferred("mapa")
	(func():
		if atril_abierto() != "mapa":
			return
		var mapa: Control = _atril.contenido_actual()
		mapa.preseleccionar(lugar_id)
		# (A-10) el círculo empieza cuando el mapa terminó de abrirse, no mientras viaja
		var viaje: Traslado = null
		for t in _traslados:
			if is_instance_valid(t) and t.que == "mapa" and t.abrir:
				viaje = t
		if viaje != null:
			await viaje.termino
		if atril_abierto() == "mapa" and is_instance_valid(mapa):
			mapa.resaltar(lugar_id)).call_deferred()


func _ir_a_libreta(lugar_id: String) -> void:
	_abrir_atril.call_deferred("libreta")
	(func(): if atril_abierto() == "libreta": _atril.contenido_actual().abrir_pagina(lugar_id)).call_deferred()


func _cerrar_atril() -> void:
	_terminar_traslados()
	var c_viaja := false   # el libro o el mapa vuelven volando a la columna (~0,9 s)
	if _atril != null and is_instance_valid(_atril):
		var a := _atril
		var id: String = a.actual
		var c: Control = a.soltar_contenido() if (not Ajustes.reducir_movimiento and id in ["libreta", "mapa"]) else null
		c_viaja = c != null
		if c != null:   # se cierra (o se repliega) en el atril y vuelve a su lugar; el atril se va detrás
			_traslado(id, c, false)
			get_tree().create_timer(0.87).timeout.connect(func():   # cuando terminó de cerrarse
				if is_instance_valid(a):
					a.salir())
		else:
			a.salir()
			Audio.play("papel", -8.0, 0.1)
	_atril = null
	_correr_mesa(false, c_viaja)


func _apartar_atril(espera: float) -> void:
	var at := _atril
	if at == null:
		return
	_apartando = true
	var x0 := Atril.AREA.position.x
	var tw := create_tween()
	tw.tween_interval(espera)
	tw.tween_property(at, "position:x", x0 + 286.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(0.5)
	tw.tween_property(at, "position:x", x0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():   # el atril ya los tapa: quedan apagados (como siempre con el atril abierto)
		_apartando = false
		for h in _herramientas:
			h.modulate.a = 1.0)


## «Desliza»: un rectángulo del tamaño del objeto cerrado, fuera de la pantalla a la derecha (hacia la columna).
func _fuera_derecha(cual: String) -> Rect2:
	var tam := Atril.CONTENIDO.size
	if cual == "mapa":
		tam = Vector2(Atril.CONTENIDO.size.x / Traslado.PANELES, Atril.CONTENIDO.size.y / 2.0)
	return Rect2(Vector2(650.0, Atril.AREA.position.y + Atril.CONTENIDO.position.y), tam)


func _traslado(cual: String, c: Control, abrir: bool, retraso: float = 0.0, desde_pestana: Rect2 = Rect2()) -> void:
	var icono: Control = _herramientas[0 if cual == "libreta" else 1]
	var t := Traslado.new()
	t.que = cual
	t.abrir = abrir
	t.contenido = c
	t.tema = theme
	t.retraso = retraso
	t.escala_pantalla = maxf(1.0, get_window().size.y / 360.0)
	# dónde está dibujado el objeto dentro de su ícono (ver BotonObjeto._libreta / _mapa)
	if cual == "libreta":
		t.desde = Rect2(icono.position + Vector2(icono.size.x / 2.0 - 7.0 - 22.0, 24.0 - 19.0), Vector2(44, 38))
		t.giro_desde = -0.10
		t.lapiz_desde = icono.position + Vector2(icono.size.x - 9.8, 23.0)   # su lápiz, al lado (BotonObjeto._ready)
	else:   # el mapa plegado, tal como lo dibuja su ícono (Traslado.tam_icono_mapa)
		var tam := Traslado.tam_icono_mapa(Atril.CONTENIDO.size.x / Atril.CONTENIDO.size.y)
		t.desde = Rect2(icono.position + Vector2(icono.size.x / 2.0, 25.0) - tam / 2.0, tam)
		t.giro_desde = -0.06
	if desde_pestana.size != Vector2.ZERO:   # con el atril abierto: sale de (o vuelve a) su pestaña
		t.desde = desde_pestana
		t.giro_desde = 0.0
		t.lapiz_desde = Vector2.ZERO
	t.hasta = Rect2(Atril.AREA.position + Atril.CONTENIDO.position, Atril.CONTENIDO.size)
	var atril := _atril
	if abrir and desde_pestana.size == Vector2.ZERO:   # sale de la columna: su lugar queda vacío al levantarlo
		get_tree().create_timer(retraso).timeout.connect(func(): icono.modulate.a = 0.0)
	if abrir:
		t.al_terminar = func(x: Control):
			if atril != null and is_instance_valid(atril) and atril.contenido_actual() == x:
				atril.recibir(x)
			elif is_instance_valid(x):
				x.queue_free()
	else:
		var a_la_columna := desde_pestana.size == Vector2.ZERO
		if a_la_columna:
			_icono_en_viaje = icono   # su lugar sigue vacío hasta que vuelva
			icono.modulate.a = 0.0
		t.al_terminar = func(x: Control):
			if is_instance_valid(x):
				x.queue_free()
			if a_la_columna:
				if _icono_en_viaje == icono:
					_icono_en_viaje = null
				# Llegó a su lugar: se queda a la vista; si el atril está apartado, es el atril al volver
				# el que lo tapa (antes se apagaba al llegar)
				icono.modulate.a = 1.0
			if cual == "mapa":
				_retratar_mapa()   # el ícono, con lo último que se clavó
	t.termino.connect(func(): _traslados.erase(t))
	_traslados.append(t)
	add_child(t)


## El ícono del mapa es el mapa de verdad en miniatura (PROPUESTA_TRANSICIONES.md,): se dibuja la interfaz del
## mapa fuera de pantalla y su foto queda en el ícono (al empezar la noche y cada vez que el mapa vuelve a su lugar).
func _retratar_mapa() -> void:
	if _herramientas.size() < 2:
		return
	var tam := Atril.CONTENIDO.size
	var vp := SubViewport.new()
	vp.transparent_bg = true
	var esc := maxf(1.0, get_window().size.y / 360.0)
	vp.size = Vector2i((tam * minf(esc, 2.0)).ceil())
	vp.size_2d_override = Vector2i(tam.ceil())
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var raiz := Control.new()
	raiz.theme = theme
	raiz.size = tam
	vp.add_child(raiz)
	var m := PanelMapa.new()
	m.size = tam
	raiz.add_child(m)
	m.size = tam
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img and not img.is_empty():
		img.generate_mipmaps()
		_herramientas[1].foto_mapa = ImageTexture.create_from_image(img)
		_herramientas[1].queue_redraw()


## Termina en el acto los traslados en curso (un clic, Esc, o porque empieza otro).
func _terminar_traslados() -> void:
	for t in _traslados.duplicate():
		if is_instance_valid(t):
			t.terminar_ya()
	_traslados.clear()


func atril_abierto() -> String:
	return _atril.actual if _atril != null and is_instance_valid(_atril) else ""


## El secante (con la carta, el sobre y los útiles) se desliza a la izquierda para dejarle sitio al
## atril, o vuelve. Lo que va pegado a la mesa (el destino y el fundamento) viaja con ella.
## `viaje`: se cierra el atril y su contenido vuelve volando. (auditoría 26-oct: «la ficha y el MATCH se movían muy bruscos
## por encima del libro mientras se cerraba») la ficha se apaga, la mesa vuelve cuando el libro ya llegó y la ficha reaparece.
func _correr_mesa(si: bool, viaje: bool = false) -> void:
	var meta := CORRER if si else 0.0
	if _tween_correr:
		_tween_correr.kill()
	_lbl_destino.modulate.a = 1.0
	_capa_hilos.modulate.a = 1.0
	if is_equal_approx(meta, _corrido):
		return
	if not is_inside_tree():
		_poner_corrido(meta)
		return
	_tween_correr = create_tween()
	if viaje and not si:
		_tween_correr.tween_property(_lbl_destino, "modulate:a", 0.0, 0.12)
		_tween_correr.parallel().tween_property(_capa_hilos, "modulate:a", 0.0, 0.12)   # (26-oct) los hilos también: no quedan flotando
		_tween_correr.tween_interval(0.6)
		_tween_correr.tween_method(_poner_corrido, _corrido, meta, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tween_correr.tween_property(_lbl_destino, "modulate:a", 1.0, 0.2)
		_tween_correr.parallel().tween_property(_capa_hilos, "modulate:a", 1.0, 0.2)
		return
	_tween_correr.tween_method(_poner_corrido, _corrido, meta, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _poner_corrido(v: float) -> void:
	var dx := v - _corrido
	_corrido = v
	for n in [_mesa, _lbl_destino, _btn_quitar_alfiler]:
		n.position.x += dx
	_seguir_lampara()   # (E1) la lámpara a pilas va con la carta
	# La ficha del destino queda A LA VISTA con el atril abierto (es donde se atan los hilos del
	# fundamento); se apagan solo los iconos de herramientas, que el atril reemplaza con sus pestañas
	var a := 1.0 - clampf(v / CORRER, 0.0, 1.0)
	for h in _herramientas:
		# (Esteban: «se ve cómo desaparecen») ya no se apagan: el tablero del atril los tapa. Solo queda vacío
		# el lugar del que está viajando
		h.modulate.a = 0.0 if h == _icono_en_viaje else 1.0
