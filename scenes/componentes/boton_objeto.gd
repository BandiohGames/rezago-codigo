extends "res://scenes/componentes/boton_objeto/casas.gd"
## BOTON_OBJETO: un botón que se ve como un OBJETO del escritorio. Sigue siendo un Button de verdad (misma lógica,
## `text`, `disabled`, `pressed`), pero en vez de su estilo dibuja `tipo`. Al pasar el ratón se levanta; al pulsar se
## hunde. Este archivo es la capa de arriba (la vida: resortes, sonido, chispas, y qué dibujar); los dibujos viven en
## `componentes/boton_objeto/` (base → utiles → iconos → bandejas → casas).

func _init() -> void:
	clip_text = true      # el texto no se pinta aquí: que no ensanche el botón


var hover_forzado := false   # lo pone quien lo tapa (los recados de Tito) cuando el ratón está sobre él


func _ready() -> void:
	flat = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # (19-oct) la pintura viene grande: se achica nítida
	clip_text = true      # el texto no se pinta aquí: que no ensanche el botón
	focus_mode = Control.FOCUS_NONE
	if tipo != "ninguno":
		mouse_default_cursor_shape = Control.CURSOR_HELP if tipo == "casa" else Control.CURSOR_POINTING_HAND
	for e in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(e, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))
	if tipo == "libreta":   # El lápiz, al lado de la libreta, apoyado en la mesa: el MISMO de la interfaz
		var L: GDScript = load("res://scenes/paneles/libreta.gd")
		var lp: Control = L.Lapiz.new()
		lp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(lp)
		lp.set_process(false)
		lp.scale = Vector2.ONE * 0.255
		lp.rotation = PI / 2.0 + 0.1
		var ubicar := func(): lp.position = Vector2(size.x - 9.8, 23.0) - lp.size / 2.0   # (el tamaño del ícono llega después)
		ubicar.call()
		resized.connect(ubicar)
		mouse_entered.connect(_pasa)
	pressed.connect(_suena)
	button_down.connect(_al_bajar)
	toggled.connect(func(_b): queue_redraw())
	resized.connect(_al_cambiar_tamano)
	_al_cambiar_tamano()


func _al_cambiar_tamano() -> void:
	pivot_offset = Vector2(size.x / 2.0, size.y)   # se aplasta apoyado en la mesa
	queue_redraw()


func _pasa() -> void:
	if not disabled and tipo != "ninguno" and tipo != "casa":
		Audio.play("hover", 0.0, 0.12)


func _al_bajar() -> void:
	var s := str(SONIDO_BAJAR.get(tipo, "")) if sonido_bajar == "auto" else sonido_bajar
	if s != "":
		Audio.play(s, 0.0, 0.04)


func _suena() -> void:
	var s := str(SONIDO_POR_TIPO.get(tipo, "")) if sonido == "auto" else sonido
	if s != "":
		Audio.play(s, 0.0, 0.05)
	_estallar()


## Un manojo de chispas (o polvo) donde se pulsó.
func _estallar() -> void:
	var col: Color = CHISPAS.get(tipo, Color(0, 0, 0, 0))
	if col.a <= 0.0:
		return
	if _chispas == null:
		_chispas = CPUParticles2D.new()
		_chispas.one_shot = true
		_chispas.explosiveness = 1.0
		_chispas.amount = 9
		_chispas.lifetime = 0.55
		_chispas.texture = Estilo.bola_suave()
		_chispas.direction = Vector2(0, -1)
		_chispas.spread = 70.0
		_chispas.initial_velocity_min = 16.0
		_chispas.initial_velocity_max = 40.0
		_chispas.gravity = Vector2(0, 110)
		_chispas.scale_amount_min = 0.10
		_chispas.scale_amount_max = 0.24
		add_child(_chispas)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	g.colors = PackedColorArray([Color(col.r, col.g, col.b, 0.95), Color(col.r, col.g, col.b, 0.55), Color(col.r, col.g, col.b, 0.0)])
	_chispas.color_ramp = g
	_chispas.position = get_local_mouse_position() if is_hovered() else size / 2.0
	_chispas.restart()
	_chispas.emitting = true


## «No»: el objeto se sacude de lado a lado y suena una nota que baja.
func sacudir() -> void:
	Audio.play("negar", 0.0, 0.0)
	var x0 := position.x
	var tw := create_tween()
	for dx in [4.0, -4.0, 3.0, -2.0, 0.0]:
		tw.tween_property(self, "position:x", x0 + dx, 0.045)


func _sincronizar() -> void:
	var d := _desplazamiento()
	for a in _acompanantes:
		if is_instance_valid(a["nodo"]):
			a["nodo"].position = a["base"] + d


## Los dos resortes (levantar y hundir). Solo redibuja mientras algo se mueve.
func _process(delta: float) -> void:
	if tipo == "ninguno" or not is_visible_in_tree():
		return
	if tipo == "radio" and _alza > 0.01:   # la aguja tiembla mientras el ratón está encima
		queue_redraw()
	if tipo == "taza":
		_vivir_taza(delta)
	var h := 1.0 if ((is_hovered() or hover_forzado) and not disabled) else 0.0
	var p := 1.0 if (is_pressed() and not disabled) else 0.0
	var quieto := absf(h - _alza) < 0.002 and absf(_alza_v) < 0.01 and absf(p - _hund) < 0.002 and absf(_hund_v) < 0.01
	if quieto:
		if _alza != h or _hund != p:
			_alza = h
			_hund = p
			_alza_v = 0.0
			_hund_v = 0.0
			_aplicar()
		return
	var d := minf(delta, 0.033)
	_alza_v += ((h - _alza) * 380.0 - _alza_v * 22.0) * d
	_alza += _alza_v * d
	_hund_v += ((p - _hund) * 760.0 - _hund_v * 26.0) * d
	_hund += _hund_v * d
	_aplicar()


## La taza viva: la cucharita tiene su propio ritmo, más lento que el resorte del ícono (sale del
## platillo, sube en arco y entra a la taza en ~0,8 s, y vuelve igual); recién adentro empieza a revolver. El giro se
## acumula con inercia (al soltar, frena de a poco). Suenan la loza al tomarla, al entrar y al dejarla, y el revolver
## (una grabación real, en bucle) con el volumen de la velocidad.
func _vivir_taza(delta: float) -> void:
	var quiere := 1.0 if (is_hovered() and not disabled and nivel > 0.02) else 0.0   # sin té, no hay qué revolver
	var antes := _cuchara
	_cuchara = move_toward(_cuchara, quiere, delta / 0.8)
	if antes == 0.0 and _cuchara > 0.0:
		Audio.play("ceramica_tap", -16.0, 0.1)   # la toma del platillo
	if antes < 0.92 and _cuchara >= 0.92:
		Audio.play("ceramica_tap", -18.0, 0.1)   # toca el borde al entrar
	if antes > 0.0 and _cuchara == 0.0:
		Audio.play("ceramica_tap", -12.0, 0.1)   # la deja en el platillo
	var adentro := clampf((_cuchara - 0.9) / 0.1, 0.0, 1.0)
	_vel_te = move_toward(_vel_te, 7.5 * adentro * quiere, delta * 9.0)
	_fase_te += _vel_te * delta
	var k := _vel_te / 7.5
	if k > 0.02:
		if _bucle_te == null:
			_bucle_te = Audio._bucle("revolver", Audio.CANAL["sfx"])
		if not _bucle_te.playing:
			_bucle_te.play(randf() * 3.0)
		_bucle_te.volume_db = Audio.master_sfx_db + 2.0 + linear_to_db(k)
	elif _bucle_te != null and _bucle_te.playing:
		_bucle_te.stop()
	if _cuchara > 0.0 or antes > 0.0 or _vel_te > 0.01:
		queue_redraw()


func _exit_tree() -> void:
	if _bucle_te != null and is_instance_valid(_bucle_te):
		_bucle_te.queue_free()


func _aplicar() -> void:
	var s := _hund
	scale = Vector2(1.0 + 0.035 * s, 1.0 - 0.05 * s)
	_sincronizar()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED or what == NOTIFICATION_ENABLED:
		queue_redraw()


func _draw() -> void:
	var presionado := is_pressed() and not disabled
	var desp := _desplazamiento()
	if _halo:   # el brillo que invita (el halo, por detrás del objeto)
		_halo.visible = invitar and not disabled
	match tipo:
		"libreta": _libreta(desp)
		"mapa": _mapa(desp)
		"guia": _guia(desp)
		"radio": _radio(desp)
		"campana": _campana(desp)
		"bandeja": _bandeja(desp)
		"sobres": _sobres(desp)
		"equis": _equis(desp)
		"casa": _casa(desp)
		"taza": _taza(desp)
		"util_lupa": _util_lupa(desp)
		"util_marcador": _util_marcador(desp)
		"util_hilo": _util_hilo(desp)
		"util_uv": _util_uv(desp)
		"lata": _lata(desp)
		"ninguno": pass
		_: _laton(desp)
	if insignia > 0:   # (19-oct) lo nuevo adentro: el sello rojo con el número
		Dibujo.insignia(self, Vector2(size.x - 15.0, 17.0) + desp, insignia)
