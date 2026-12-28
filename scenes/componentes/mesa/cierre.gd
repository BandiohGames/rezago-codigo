extends "res://scenes/componentes/mesa/utiles.gd"
## LA MESA DE LECTURA, capa 5: devolver la carta al sobre, cerrarlo y dejarlo listo para sellar.

## Dónde y de qué tamaño se pone `_plegada` (la carta doblada en tres, pivote en su centro) para que su
## tira calce justo con la carta que asoma del todo por la boca de un sobre en `pos`/`tam`.
func _pose_tira(pos: Vector2, tam: Vector2) -> Array:
	var alto := tam.y * ASOMA_ALTO
	var centro := pos + Vector2(tam.x * 0.5, -alto * 0.5)
	return [centro - CARTA_SIZE / 2.0, tam.x * 0.8 / CARTA_SIZE.x]


## Cerrar con un sobre NUEVO: la carta se dobla en tres donde está; el sobre viejo (cortado) se aparta
## por la izquierda y desde la caja de la derecha llega uno nuevo, de espaldas y con la solapa abierta,
## con los mismos datos pasados a máquina; la carta doblada se pone sobre su boca.
func iniciar_cierre() -> void:
	if _fase != "abierta" or ocupada() or carta_id == "":
		return
	_sobre_a_su_lugar()
	_layout(1.0)
	_fase = "cierre"
	_ocupado = true
	_sello_pend = ""
	SessionLog.log_event("CIERRE_INICIADO", carta_id)
	Audio.play("papel")
	_actualizar_pista()
	_fondo_carta.visible = false
	_sombra_carta.visible = false
	_plegada.visible = true
	_plegada.p = 0.0
	_plegada.scale = Vector2.ONE
	_plegada.modulate.a = 1.0
	_plegada.position = CARTA_POS
	var pose := _pose_tira(STAGE_POS, STAGE_SIZE)
	_tween_sobre = create_tween()
	# 1. la carta se dobla; el sobre viejo se va de la mesa por la izquierda
	_tween_sobre.tween_property(_plegada, "p", 2.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween_sobre.parallel().tween_callback(Audio.play.bind("pagina", -5.0, 0.1)).set_delay(0.2)
	_tween_sobre.parallel().tween_property(_sobre_nodo, "position", SLOT_POS + Vector2(-150, 40), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween_sobre.parallel().tween_property(_sobre_nodo, "rotation", -0.35, 0.32)
	# 2. llega el nuevo, deslizándose desde la derecha, y la carta va a su boca
	_tween_sobre.tween_callback(_poner_sobre_nuevo)
	_tween_sobre.tween_property(_sobre_nodo, "position", STAGE_POS, 0.36).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tween_sobre.parallel().tween_property(_sobre_nodo, "rotation", 0.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween_sobre.parallel().tween_callback(Audio.play.bind("papel", -6.0, 0.15)).set_delay(0.3)
	_tween_sobre.parallel().tween_property(_plegada, "position", pose[0], 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween_sobre.parallel().tween_property(_plegada, "scale", Vector2.ONE * pose[1], 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween_sobre.tween_callback(func():
		_visual.asoma = 1.0
		_visual.con_carta = true
		_plegada.visible = false
		_ocupado = false
		_fase = "ins_arrastre"
		_agarre.mouse_filter = Control.MOUSE_FILTER_STOP
		_actualizar_pista())


## El sobre de la mesa pasa a ser uno nuevo (fuera de la mesa, a la derecha, listo para entrar).
func _poner_sobre_nuevo() -> void:
	_layout(0.0)
	_sobre_nodo.position = STAGE_POS + Vector2(-260, -40)   # el sobre nuevo llega de la caja (a la izquierda)
	_sobre_nodo.rotation = 0.28
	_visual.nuevo = true
	_visual.papel = PAPEL_NUEVO
	_visual.dorso = true
	_volteado = true
	_visual.flip = 1.0
	_visual.flap = 1.0
	_visual.corte_x = 0.0
	_visual.tira_fuera = false
	_visual.tira_alza = 0.0
	_visual.lacre_viejo = false
	_visual.marcas = []
	_visual.marcas_tinta = []
	_visual.asoma = 0.0
	_visual.con_carta = false
	_actualizar_textos(false)


## La carta bajó del todo y quedó adentro (se le ve el borde por la boca): toca bajar la solapa.
func _completar_insercion() -> void:
	_agarre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ocupado = true
	_actualizar_pista()
	# (Esteban: «que realmente parezca que entra en el sobre») la carta termina de deslizarse adentro
	# acelerando (el roce del papel), el sobre se infla apenas al recibirla y se asienta
	var tw := create_tween()
	tw.tween_callback(Audio.play.bind("papel", -8.0, 0.1))
	tw.tween_property(_visual, "asoma", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_sobre_nodo, "scale", Vector2(0.985, 1.03), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_sobre_nodo, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		Audio.play("papel_tap", -6.0)
		_ocupado = false
		_fase = "cerrar_solapa"
		_agarre.mouse_filter = Control.MOUSE_FILTER_STOP
		_actualizar_pista())
	_tween_sobre = tw


## Bajar la solapa: se arrastra hacia abajo (la solapa sigue al ratón y se dobla sobre el borde) o
## basta un clic. Soltada pasada la mitad, se cierra sola y se aprieta; si no, vuelve a abrirse.
func _input_solapa(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_arrastrando = true
			_arr_y0 = ev.global_position.y
			_arr_sonido = 0.0
		elif _arrastrando:
			_arrastrando = false
			var dy: float = ev.global_position.y - _arr_y0
			if _visual.flap < 0.55 or absf(dy) < 3.0:
				_cerrar_solapa()
			else:
				create_tween().tween_property(_visual, "flap", 1.0, 0.18).set_trans(Tween.TRANS_QUAD)
	elif ev is InputEventMouseMotion and _arrastrando:
		var dy: float = maxf(ev.global_position.y - _arr_y0, 0.0)
		_visual.flap = clampf(1.0 - dy / (STAGE_SIZE.y * 0.6), 0.0, 1.0)
		_arr_sonido += absf(ev.relative.y)
		if _arr_sonido > 26.0:
			_arr_sonido = 0.0
			Audio.play("papel", -12.0, 0.2)


## La solapa cae (el sobre se hunde un poco) y el sobre se da vuelta: sale la
## barra de sellos.
func _cerrar_solapa() -> void:
	if _fase != "cerrar_solapa":
		return
	_agarre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrastrando = false
	_ocupado = true
	_fase = "sellar"
	SessionLog.log_event("SOBRE_CERRADO", carta_id)
	var tw := create_tween()
	tw.tween_property(_visual, "flap", 0.0, 0.14 * maxf(_visual.flap, 0.3)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		Audio.play("papel_tap", -3.0, 0.05)
		_visual.con_carta = false)
	tw.tween_property(_sobre_nodo, "scale", Vector2(1.02, 0.97), 0.05)
	tw.tween_property(_sobre_nodo, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_volteado = false
		_actualizar_textos(false)
		_voltear_visual()
		Audio.play("papel", -6.0))
	tw.tween_interval(0.3)
	tw.tween_callback(Audio.play.bind("cajon", -8.0, 0.05))
	# Sale suave y larga, sin rebote (los sellos la siguen con un leve desfase: ver la barra)
	tw.tween_property(_barra, "fuera", 1.0, 0.55).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_ocupado = false
		_actualizar_pista())
	_tween_sobre = tw


## Arrepentirse a medio sellar: todo vuelve a como estaba, con la carta en la mesa para leerla.
func cancelar_cierre() -> void:
	if not en_cierre():
		return
	_parar_animaciones()
	_agarre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrastrando = false
	SessionLog.log_event("CIERRE_CANCELADO", carta_id)
	_fase = "abierta"
	_volteado = false
	_visual.dorso = false
	_visual.flip = 1.0
	_visual.asoma = 0.0
	_visual.con_carta = false
	_visual.lacre_t = 0.0
	# el sobre nuevo vuelve a la caja; el viejo, cortado, vuelve a su rincón
	_visual.nuevo = false
	_visual.aplicar(Juego.carta(carta_id))
	_visual.flap = 0.0
	_visual.corte_x = 1.0
	_visual.tira_fuera = true
	_visual.lacre_viejo = true
	_visual.marcas_tinta = []
	_poner_marcas()
	_actualizar_textos(false)
	_barra.fuera = 0.0
	_sobre_nodo.rotation = 0.0
	_sobre_nodo.scale = Vector2.ONE
	_layout(1.0)
	_fondo_carta.visible = true
	_sombra_carta.visible = true
	_fondo_carta.modulate.a = 1.0
	_sombra_carta.modulate.a = 1.0
	_fondo_carta.scale = Vector2.ONE
	_fondo_carta.position = CARTA_POS
	Audio.play("papel")
	_pintar()
	_actualizar_pista()
