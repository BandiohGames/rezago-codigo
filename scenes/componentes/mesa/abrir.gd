extends "res://scenes/componentes/mesa/cierre.gd"
## LA MESA DE LECTURA, capa 6: el sobre que llega, se corta o se rompe el lacre, y la carta que sale y se despliega.

func mostrar(id: String) -> void:
	_parar_animaciones()
	carta_id = id
	if _nota_abierta:
		_nota_alternar(false)
	if _texto:   # cada carta se empieza a leer desde arriba (si no, heredaba la barra de la anterior)
		_texto.get_v_scroll_bar().value = 0.0
	Juego.leer_sobre(id)   # lo que dice el sobre se lee a simple vista: queda anotado solo
	_volteado = false
	_marcando = false
	_lupa = false
	_uv = false
	_hover = -1
	_visual.flip = 0.0
	_visual.asoma = 0.0
	_visual.lacre_t = 0.0
	_visual.lacre_roto = 0.0
	_visual.corte_x = 0.0
	_visual.tira_fuera = false
	_visual.tira_alza = 0.0
	_visual.nuevo = false
	_visual.marcas_tinta = []
	if _barra:
		_barra.fuera = 0.0
	_vacios = 0
	_poner_marcas()
	if id == "":
		_fase = ""
	else:
		_visual.aplicar(Juego.carta(id))
		if Juego.es_devuelta(id):   # volvió: el timbre de goma que le pusieron donde no era
			_visual.marcas_tinta = [{"sello": "desconocido", "pos": Vector2(0.64, 0.66), "rot": -0.13}]
		_plegada.papel = Estilo.plantilla(Juego.carta(id)["plantilla"])["papel"]
		var abierta := _esta_abierta() and not abrir_al_llegar   # (la que vuelve del cajón llega cerrada y se abre sola)
		_fase = "abierta" if abierta else "cerrado"
		_visual.lacre_viejo = true
		_visual.lacre_roto = 0.0
		_visual.flap = 0.0
		_visual.corte_x = 1.0 if abierta else 0.0
		_visual.tira_fuera = abierta
		_visual.con_carta = not abierta
		_layout(1.0 if abierta else 0.0)
		_fondo_carta.modulate.a = 1.0
		_fondo_carta.scale = Vector2.ONE
		_fondo_carta.position = CARTA_POS
		if abrir_al_llegar:   # (Esteban: «saco el sobre original en vez del mío nuevo») viene en el sobre donde se selló
			_vestir_nuevo_cerrado()
		if not abierta:
			_entrar_sobre()
	_pintar()
	_actualizar_pista()


func vaciar() -> void:
	mostrar("")


## Atajo: todo el gesto de abrir de golpe (doble clic, pruebas, F2).
func abrir() -> void:
	if carta_id == "" or _esta_abierta() or _ocupado:
		return
	_abrir_estado()
	_animar_apertura()


func _abrir_estado() -> void:
	Juego.abrir_carta(carta_id)
	Audio.play("sobre")
	SessionLog.log_event("CARTA_ABIERTA", carta_id)
	carta_abierta.emit(carta_id)
	_fase = "abierta"
	_ocupado = true   # la animación de abrir manda: si no, `_pintar` mostraba la hoja abierta de golpe, detrás del sobre
	_pintar()


func _clic_sobre() -> void:
	if carta_id == "" or ocupada():
		return
	if _marcando and _marcar_en_sobre():
		return   # Con el marcador, el clic subraya lo escrito en el sobre
	if _fase == "abierta" and not _sobre_grande:
		_traer_sobre()   # el sobre chico de la esquina: se trae al centro, en grande
		return
	var ahora := Time.get_ticks_msec() / 1000.0
	var doble := _ultimo_clic_sobre >= 0.0 and ahora - _ultimo_clic_sobre < 0.35
	_ultimo_clic_sobre = ahora
	_volteado = not _volteado
	Audio.play("papel")
	SessionLog.log_event("SOBRE_VOLTEADO", "%s · %s" % [carta_id, "dorso" if _volteado else "frente"])
	if doble and _fase == "cerrado":
		_volteado = not _volteado   # el primer clic ya lo había volteado: se deshace
		abrir()
	else:
		_voltear_visual()
	_pintar()
	_actualizar_pista()


## El sobre, en la mesa: su rectángulo (coordenadas de la mesa).
func _rect_sobre() -> Rect2:
	return Rect2(_sobre_nodo.position, _sobre_nodo.size)


## La línea por la que corre el abrecartas: el borde de arriba del sobre (alto 0).
func rect_corte() -> Rect2:
	var r := _rect_sobre()
	return Rect2(r.position + Vector2(0, 1.7 * r.size.x / 120.0), Vector2(r.size.x, 0))


func progreso_corte() -> float:
	return _visual.corte_x


## La hoja del abrecartas llegó a `x` (coordenadas de la mesa) avanzando a `vel` px/s. La ranura llega
## justo hasta ahí; suena un grano de rasgado cada pocos píxeles (más fuerte cuanto más rápido) y la
## punta suelta polvillo de papel. Al llegar al otro extremo, la boca se abre.
func util_cortar(x: float, vel: float) -> void:
	if _fase != "cerrado" or _ocupado:
		return
	var r := rect_corte()
	var p := clampf((x - r.position.x) / r.size.x, 0.0, 1.0)
	var antes: float = _visual.corte_x
	if p <= antes:
		return
	_visual.corte_x = p
	_visual.tira_alza = clampf(p * 3.0, 0.0, 1.0)
	var rapidez := clampf(vel / Utiles.VEL_MAX, 0.0, 1.0)
	_corte_sonido -= (p - antes) * r.size.x
	if _corte_sonido <= 0.0:
		_corte_sonido = 11.0
		Audio.play("corte", lerpf(-15.0, -5.0, rapidez), 0.10)
	_fibras.position = Vector2(x, r.position.y)
	_fibras.emitting = true
	_fibras_t = 0.08
	if p >= 0.995:
		_abrir_por_corte()


## El abrecartas llegó al otro extremo: el último tirón (suena el desgarro final), el abrecartas sale
## de la ranura, la boca se abre de golpe con un saltito del sobre y la carta asoma.
func _abrir_por_corte() -> void:
	if _fase != "cerrado" or _ocupado:
		return
	_fase = "solapa"
	_ocupado = true
	_visual.corte_x = 1.0
	_utiles.soltar()
	SessionLog.log_event("SOBRE_CORTADO", carta_id)
	Audio.play("corte_fin", -4.0, 0.05)
	_actualizar_pista()
	_tween_sobre = create_tween()
	# (Esteban: «el chas»): un instante de pausa al llegar al final (la hoja se traba en la última fibra) y
	# recién entonces el CHAS: el desgarro, un golpe seco de papel encima, el polvillo y la tira que salta
	_tween_sobre.tween_interval(0.06)
	_tween_sobre.tween_callback(func():
		Audio.play("papel_tap", -2.0, 0.05)
		_polvo_borde())
	_tween_sobre.tween_property(_visual, "tira_alza", 2.4, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween_sobre.parallel().tween_property(_sobre_nodo, "scale", Vector2(1.025, 0.975), 0.07)
	_tween_sobre.tween_callback(func(): _visual.tira_fuera = true)
	_tween_sobre.tween_property(_sobre_nodo, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween_sobre.parallel().tween_property(_visual, "asoma", ASOMA_BASE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween_sobre.tween_callback(func():
		_ocupado = false
		_agarre.mouse_filter = Control.MOUSE_FILTER_STOP
		_actualizar_pista())


## Al abrirse la boca, un soplo de polvillo de papel a lo largo de todo el borde.
func _polvo_borde() -> void:
	var r := rect_corte()
	var p := CPUParticles2D.new()
	p.position = r.position + Vector2(r.size.x * 0.5, 0)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(r.size.x * 0.5, 1.0)
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 26
	p.lifetime = 0.6
	p.direction = Vector2(0, -1)
	p.spread = 40.0
	p.gravity = Vector2(0, 90)
	p.initial_velocity_min = 10.0
	p.initial_velocity_max = 30.0
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.10
	p.texture = Estilo.bola_suave()
	p.color = Color(0.96, 0.92, 0.8, 0.8)
	add_child(p)
	move_child(p, _mano.get_index())
	p.emitting = true
	get_tree().create_timer(0.9).timeout.connect(p.queue_free)


func _asoma_por_px(dy: float) -> float:
	return dy / (STAGE_SIZE.y * ASOMA_ALTO)


func _input_agarre(ev: InputEvent) -> void:
	if _fase == "cerrar_solapa":
		_input_solapa(ev)
		return
	if _fase != "solapa" and _fase != "ins_arrastre":
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_arrastrando = true
			_agarre.mouse_default_cursor_shape = Control.CURSOR_CAN_DROP   # el puño: la tienes agarrada
			_arr_y0 = ev.global_position.y
			_arr_asoma0 = _visual.asoma
			_arr_sonido = 0.0
		elif _arrastrando:
			_arrastrando = false
			_agarre.mouse_default_cursor_shape = Control.CURSOR_DRAG
			_soltar_carta()
	elif ev is InputEventMouseMotion and _arrastrando:
		var dy: float = _arr_y0 - ev.global_position.y
		_visual.asoma = clampf(_arr_asoma0 + _asoma_por_px(dy), 0.0, 1.0)
		_arr_sonido += absf(ev.relative.y)
		if _arr_sonido > 22.0:
			_arr_sonido = 0.0
			Audio.play("papel", -9.0, 0.2)


func _soltar_carta() -> void:
	if _fase == "solapa":
		if _visual.asoma >= 0.85:
			_completar_extraccion()
		else:
			create_tween().tween_property(_visual, "asoma", ASOMA_BASE, 0.18).set_trans(Tween.TRANS_QUAD)
	elif _fase == "ins_arrastre":
		if _visual.asoma <= 0.2:
			_completar_insercion()
		else:
			create_tween().tween_property(_visual, "asoma", 1.0, 0.18).set_trans(Tween.TRANS_QUAD)


## La carta salió del todo: el sobre se va a la esquina y la carta se despliega.
func _completar_extraccion() -> void:
	_agarre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_abrir_estado()
	_desplegar_carta()


## Abrir de golpe: el sobre se da vuelta (girando, no de un salto), la carta asoma por la boca y sale.
func _animar_apertura() -> void:
	_ocupado = true
	_visual.corte_x = 1.0
	_visual.tira_fuera = true
	_tween_sobre = create_tween()
	if not _visual.dorso:
		_volteado = true
		_voltear_visual()
		_tween_sobre.tween_interval(0.45)
	_volteado = true
	_actualizar_pista()
	_tween_sobre.tween_property(_visual, "asoma", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
	_tween_sobre.tween_callback(_desplegar_carta)


## La carta, ya fuera del sobre (todavía doblada en tres), viaja a su sitio y se despliega en el
## camino; el sobre vacío se va a la esquina. Nada se transparenta ni atraviesa nada: la tira sale de
## donde asomaba y la hoja abierta es la misma que se ve después.
func _desplegar_carta() -> void:
	_ocupado = true
	_fase = "abierta"
	var pose := _pose_tira(_sobre_nodo.position, _sobre_nodo.size)
	var desde_nuevo: bool = _visual.nuevo
	_visual.asoma = 0.0
	_visual.con_carta = false
	_fondo_carta.visible = false
	_sombra_carta.visible = false
	_plegada.visible = true
	_plegada.modulate.a = 1.0
	_plegada.p = 2.0
	_plegada.position = pose[0]
	_plegada.scale = Vector2.ONE * pose[1]
	Audio.play("papel")
	for t in [_tween_sobre, _tween_carta]:
		if t:
			t.kill()
	_tween_sobre = create_tween()
	if desde_nuevo:
		_cambiar_al_original()
	else:
		_tween_sobre.tween_method(_layout, 0.0, 1.0, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween_carta = create_tween()
	_tween_carta.set_parallel(true)
	_tween_carta.tween_property(_plegada, "position", CARTA_POS, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween_carta.tween_property(_plegada, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween_carta.tween_property(_plegada, "p", 0.0, 0.52).set_delay(0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween_carta.tween_callback(Audio.play.bind("pagina", -6.0, 0.1)).set_delay(0.42)
	_tween_carta.chain().tween_callback(func():
		_plegada.visible = false
		_fondo_carta.visible = true
		_sombra_carta.visible = true
		_fondo_carta.modulate.a = 1.0
		_sombra_carta.modulate.a = 1.0
		_fondo_carta.position = CARTA_POS
		_fondo_carta.scale = Vector2.ONE
		_texto.modulate.a = 0.0   # la tinta "aparece" sobre la hoja ya abierta
		create_tween().tween_property(_texto, "modulate:a", 1.0, 0.22)
		_ocupado = false
		_volteado = false
		_voltear_visual()          # el sobre vacío, ya en la esquina, se da vuelta solo
		_pintar()
		_actualizar_pista())


## El sobre de la mesa se viste como el NUEVO en que se selló la carta: de frente, cerrado, la dirección a máquina.
func _vestir_nuevo_cerrado() -> void:
	_visual.nuevo = true
	_visual.papel = PAPEL_NUEVO
	_visual.dorso = false
	_volteado = false
	_visual.flip = 1.0
	_visual.flap = 0.0
	_visual.corte_x = 0.0
	_visual.tira_fuera = false
	_visual.lacre_viejo = false
	_visual.marcas = []
	_visual.marcas_tinta = []
	_visual.con_carta = true
	_visual.asoma = 0.0
	_actualizar_textos(false)


## La carta que volvió del cajón sale de su sobre nuevo: se da vuelta, la solapa se despega (la goma cede) y la
## carta asoma por la boca; después, como siempre, sale doblada y se despliega.
func _reabrir_nuevo() -> void:
	_ocupado = true
	_volteado = true
	_voltear_visual()
	_actualizar_pista()
	_tween_sobre = create_tween()
	_tween_sobre.tween_interval(0.45)
	_tween_sobre.tween_callback(Audio.play.bind("papel", -6.0, 0.15))
	_tween_sobre.tween_property(_visual, "flap", 1.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween_sobre.tween_property(_visual, "asoma", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
	_tween_sobre.tween_callback(_desplegar_carta)


## El cierre, al revés: el sobre nuevo (ya vacío) vuelve a su caja por la izquierda, y el ORIGINAL entra a la
## esquina desde donde se había ido al cerrar, abierto y con su corte.
func _cambiar_al_original() -> void:
	var vacio := SobreVisual.new()
	vacio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vacio.size = _sobre_nodo.size
	vacio.aplicar(Juego.carta(carta_id))
	for prop in ["nuevo", "papel", "dorso", "flip", "flap", "fuente", "tinta", "titulo", "principal", "secundario"]:
		vacio.set(prop, _visual.get(prop))
	vacio.con_carta = false
	vacio.asoma = 0.0
	vacio.position = _sobre_nodo.position
	vacio.pivot_offset = vacio.size / 2.0
	add_child(vacio)
	move_child(vacio, _sobre_nodo.get_index())
	var tv := create_tween().set_parallel()
	tv.tween_property(vacio, "position", SLOT_POS + Vector2(-260, 60), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tv.tween_property(vacio, "rotation", 0.3, 0.42)
	tv.tween_property(vacio, "scale", Vector2.ONE * 0.6, 0.42)
	tv.chain().tween_callback(vacio.queue_free)
	# el original, abierto (cortado o con el lacre roto), entra a la esquina
	_visual.aplicar(Juego.carta(carta_id))
	_visual.nuevo = false
	_visual.dorso = false
	_volteado = false
	_visual.flip = 1.0
	_visual.flap = 0.0
	_visual.corte_x = 1.0
	_visual.tira_fuera = true
	_visual.lacre_viejo = true
	_visual.con_carta = false
	_visual.asoma = 0.0
	_poner_marcas()
	if Juego.es_devuelta(carta_id):
		_visual.marcas_tinta = [{"sello": "desconocido", "pos": Vector2(0.64, 0.66), "rot": -0.13}]
	_actualizar_textos(false)
	_layout(1.0)
	_sobre_nodo.position = SLOT_POS + Vector2(-150, 40)
	_sobre_nodo.rotation = -0.35
	_tween_sobre.set_parallel()
	_tween_sobre.tween_property(_sobre_nodo, "position", SLOT_POS, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.1)
	_tween_sobre.tween_property(_sobre_nodo, "rotation", 0.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.1)

func _entrar_sobre() -> void:
	var destino := _sobre_nodo.position
	_visual.modulate.a = 1.0
	_btn_sobre.modulate.a = 1.0
	if not origen_entrada.is_empty() and not Ajustes.reducir_movimiento:
		# (Esteban: «el sobre sale de la nada al clickear en la ENTRADA») se levanta de SU lugar en el montón
		# (posición, giro y tamaño exactos), viaja en arco por encima de la mesa y se asienta con un rebote. La mesa
		# deja de recortar mientras tanto (si no, el sobre aparecía en su borde).
		var o := origen_entrada
		origen_entrada = {}
		var desde: Vector2 = get_global_transform().affine_inverse() * (o["centro"] as Vector2) - _sobre_nodo.size / 2.0
		var esc0: float = clampf(float(o["ancho"]) / get_global_transform().get_scale().x / _sobre_nodo.size.x, 0.1, 1.0)
		var giro0: float = float(o["angulo"])
		clip_contents = false
		_sobre_nodo.scale = Vector2.ONE * esc0
		_sobre_nodo.rotation = giro0
		_sobre_nodo.position = desde
		Audio.play("papel", -9.0, 0.12)   # lo toma del montón
		_tween_sobre = create_tween()
		_tween_sobre.tween_method(func(u: float):
			var e := smoothstep(0.0, 1.0, u)
			_sobre_nodo.position = desde.lerp(destino, e) + Vector2(0, -sin(PI * e) * 34.0)
			_sobre_nodo.scale = Vector2.ONE * lerpf(esc0, 1.0, e) * (1.0 + 0.06 * sin(PI * e))
			_sobre_nodo.rotation = lerpf(giro0, 0.0, e), 0.0, 1.0, 0.55)
		_tween_sobre.tween_callback(func():
			clip_contents = true
			Audio.play("papel_tap", -5.0, 0.1))
		_tween_sobre.tween_property(_sobre_nodo, "scale", Vector2(1.025, 0.975), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_tween_sobre.tween_property(_sobre_nodo, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if abrir_al_llegar:
			abrir_al_llegar = false
			_tween_sobre.tween_interval(0.15)
			_tween_sobre.tween_callback(func():
				_abrir_estado()
				_reabrir_nuevo())
		return
	_sobre_nodo.position = destino + Vector2(-250, -46)   # llega de la bandeja de entrada (a la izquierda)
	_sobre_nodo.rotation = -0.32
	_tween_sobre = create_tween()
	_tween_sobre.set_parallel(true)
	_tween_sobre.tween_property(_sobre_nodo, "position", destino, 0.38).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tween_sobre.tween_property(_sobre_nodo, "rotation", 0.0, 0.44).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween_sobre.tween_callback(Audio.play.bind("papel", -7.0, 0.15)).set_delay(0.28)


## Con la lupa o la UV activas, el clic izquierdo examina; el derecho da vuelta el sobre.
func _input_sobre(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT):
		return
	if _sobre_grande and not (_lupa or _uv or _marcando or _hilo):   # sin nada en la mano: vuelve a su esquina
		devolver_sobre()
		accept_event()
		return
	if carta_id == "" or ocupada() or not (_lupa or _uv):
		return
	_volteado = not _volteado
	Audio.play("papel")
	SessionLog.log_event("SOBRE_VOLTEADO", "%s · %s (clic derecho)" % [carta_id, "dorso" if _volteado else "frente"])
	_voltear_visual()
	_pintar()
	accept_event()
