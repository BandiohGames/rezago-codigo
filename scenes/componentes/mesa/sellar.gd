extends "res://scenes/componentes/mesa/base.gd"
## LA MESA DE LECTURA, capa 2: el timbre: el sobre que se acomoda bajo el sello y el golpe.

## Dónde cae la marca sobre el sobre (0..1): bajo el sello, con el sobre ya acomodado.
func pos_marca(sello: String) -> Vector2:
	return (_barra.centro_afuera(sello) - _pos_bajo_sello(sello)) / STAGE_SIZE


var _apuntado := ""   # el sello al que el sobre ya se acomodó (la barra reintenta si el ratón llegó antes de poder)


func apuntar_sello(sello: String) -> void:
	if _fase != "sellar" or _ocupado or _golpe_pend != "":
		return
	_apuntado = sello
	var destino := STAGE_POS if sello == "" else _pos_bajo_sello(sello)
	_acomodo_obj = destino
	_acomodando = true
	if sello != "" and _sobre_nodo.position.distance_to(destino) > 2.0:
		Audio.play("papel_tap", -20.0, 0.1)
	_pista_sello = "" if sello == "" else "%s · %s" % [_barra.ROTULO[sello], _barra.AYUDA[sello]]
	_actualizar_pista()


func _acomodar(d: float) -> void:
	var x := _sobre_nodo.position
	var v := _acomodo_vel
	var k := RESORTE * (1.7 if _golpe_pend != "" else 1.0)   # con un golpe esperando, llega más ligero
	for _i in 2:   # dos pasos chicos: estable aunque el cuadro dure más
		var h := d * 0.5
		v += (k * k * (_acomodo_obj - x) - 2.0 * k * v) * h
		x += v * h
	_acomodo_vel = v
	_sobre_nodo.position = x
	if _pista:   # el papelito de la pista acompaña al sobre (si no, el sobre lo pisaba al bajar)
		_pista.position.y = x.y + STAGE_SIZE.y + 1.0
	_sobre_nodo.rotation = clampf(-v.y * 0.00045 + v.x * 0.0003, -0.035, 0.035)
	if _golpe_pend != "" and x.distance_to(_acomodo_obj) < 1.0:
		_golpear(_golpe_pend)   # llegó: ahora sí baja el sello
	elif x.distance_to(_acomodo_obj) < 0.15 and v.length() < 2.0:
		_parar_acomodo(true)


func _parar_acomodo(llegar: bool) -> void:
	if llegar:
		_sobre_nodo.position = _acomodo_obj
	_acomodando = false
	_acomodo_vel = Vector2.ZERO
	_sobre_nodo.rotation = 0.0


## Dónde tiene que quedar el sobre para que el sello caiga adentro, moviéndolo lo menos posible: la marca cae donde
## el sello ya está sobre el sobre, salvo que eso quede fuera de su columna (entonces el sobre se corre lo justo).
func _pos_bajo_sello(sello: String) -> Vector2:
	# (Esteban: «el sello debe quedar bien centrado»): la marca cae SIEMPRE en el mismo punto del sobre
	# (PUNTO_SELLO), con cualquiera de los tres sellos; el sobre se corre lo que haga falta (el resorte lo hace suave)
	return _barra.centro_afuera(sello) - PUNTO_SELLO * STAGE_SIZE


## La inclinación de la marca: un poco torcida, siempre la misma para la misma carta.
static func rot_marca(id: String) -> float:
	return -0.07 + 0.05 * float(absi(id.hash()) % 4)


func golpe_sello(sello: String) -> bool:
	if _fase != "sellar" or _ocupado or _golpe_pend != "":
		return false
	if validar_sello.is_valid() and not validar_sello.call(sello):
		return false
	_pista_sello = ""
	_acomodo_obj = _pos_bajo_sello(sello)
	if _sobre_nodo.position.distance_to(_acomodo_obj) > 1.5:
		_golpe_pend = sello
		_acomodando = true
		return true
	_golpear(sello)
	return true


func _golpear(sello: String) -> void:
	_golpe_pend = ""
	_apuntado = ""
	_sello_pend = sello
	_parar_acomodo(true)
	_barra.golpe_y_vuelta(sello)
	var marcas: Array = _visual.marcas_tinta.duplicate()
	marcas.append({"sello": sello, "pos": pos_marca(sello), "rot": rot_marca(carta_id)})
	_visual.marcas_tinta = marcas
	_fase = "volando"
	Audio.play("sello")
	Audio.play("goma_down", -7.0, 0.05)   # (bloque 6) debajo, el cuerpo de la goma contra la mesa
	SessionLog.log_event("CIERRE_SELLADO", "%s · %s" % [carta_id, sello])
	_actualizar_pista()
	_impacto(_barra.centro_afuera(sello))
	var tw := create_tween()
	tw.tween_interval(0.28)
	tw.tween_callback(Audio.play.bind("cajon", -10.0, 0.05))
	tw.tween_property(_barra, "fuera", 0.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(0.35)    # la marca, recién descubierta, se mira un momento antes de despachar
	tw.tween_callback(func(): cierre_listo.emit(sello))
	_tween_carta = tw


## El golpe del sello: la mesa se sacude un poco y la goma suelta un soplo de polvillo.
func _impacto(donde: Vector2) -> void:
	# (bloque 6) la pausa del golpe: dos cuadros quietos, como cuando la mano se apoya en el sello
	Engine.time_scale = 0.0
	get_tree().create_timer(0.035, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
	var base := _sobre_nodo.position
	var sac := create_tween()
	for d in [Vector2(0, 2.5), Vector2(1.4, -1.4), Vector2(-1.0, 0.8), Vector2(0.4, -0.3), Vector2.ZERO]:
		sac.tween_property(_sobre_nodo, "position", base + d, 0.04)
	var p := CPUParticles2D.new()
	p.position = donde
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(24, 13)
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 16
	p.lifetime = 0.45
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 12.0
	p.initial_velocity_max = 30.0
	p.damping_min = 40.0
	p.damping_max = 60.0
	p.scale_amount_min = 0.06
	p.scale_amount_max = 0.12
	p.texture = Estilo.bola_suave()
	p.color = Color(0.95, 0.9, 0.78, 0.6)
	add_child(p)
	move_child(p, _barra.get_index())
	p.emitting = true
	get_tree().create_timer(0.7).timeout.connect(p.queue_free)


## Lo que dice la nota bajo el sobre: la siguiente cosa que hay que hacer.
func _actualizar_pista() -> void:
	if _pista == null:
		return
	if _btn_sobre:
		_btn_sobre.mouse_default_cursor_shape = Control.CURSOR_CROSS if (_lupa or _uv) else Control.CURSOR_POINTING_HAND
	var t := ""
	match _fase:
		"cerrado":
			t = tr("Toma el abrecartas y deslízalo por el borde de arriba")
		"solapa":
			t = tr("Saca la carta por el corte")
		"ins_arrastre":
			t = tr("Métela en el sobre nuevo   ·   Esc: arrepentirse")
		"cerrar_solapa":
			t = tr("Baja la solapa para cerrarlo")
		"sellar":
			t = tr("Golpea con el sello que corresponde")
	_pista.text = t if Ajustes.ayudas_mesa else ""   # opción: las ayudas de la mesa se pueden apagar
	if _fase == "sellar" and _pista_sello != "":   # para qué sirve el sello señalado (eso no es una ayuda: va siempre)
		_pista.text = _pista_sello
	if _fase != "sellar":   # (al sellar, sigue al sobre: ver `_acomodar`)
		_pista.position.y = STAGE_POS.y + STAGE_SIZE.y + 1.0
	_papelito(_pista, STAGE_POS.x + STAGE_SIZE.x / 2.0)
