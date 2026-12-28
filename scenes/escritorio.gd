extends "res://scenes/componentes/escritorio/noche.gd"
## EL ESCRITORIO: la mesa de la oficina de rezago. Base 640×360, todo construido por código; los textos vienen
## de `datos/`. Este archivo es la capa de arriba: arma la escena y recibe el ratón y el teclado. El resto vive en
## `componentes/escritorio/` (base → atril → hilo → tito → correo → radio → noche).

const Tutor := preload("res://scenes/componentes/escritorio/tutor.gd")

## (19-oct) Se rearmó el escritorio por un cambio de idioma: se vuelve sin la fecha sobre el negro.
static var _rearmado_por_idioma := false


func _ready() -> void:
	theme = _tema()
	Cursores.aplicar()
	var cargada := {}
	if Guardado.continuar:
		Guardado.continuar = false
		cargada = Guardado.cargar(Juego)
	if not cargada.get("ok", false):
		Juego.reiniciar()
		Logros.sumar("partidas")   # (M-5) una partida más, al expediente
	_construir()
	_ambiente()
	Audio.volumen_cambiado.connect(_al_cambiar_volumen)
	if cargada.get("ok", false):
		_resumen = cargada["resumen"]
		carta_en_mesa = Juego.carta_activa()
		if carta_en_mesa != "":
			_mesa.mostrar(carta_en_mesa)
		SessionLog.log_event("PARTIDA_CONTINUADA", "noche %d · pesos=%d" % [Juego.noche, Juego.pesos])
		_abrir_saco()   # si se había salido a medio saco, se empieza de nuevo
		if _pinche:   # los recados de esta noche siguen en el pinche
			_pinche.cuantos = _recados_noche.size()
		_retomar_sueltos()
		Logros.migrar()   # (E3, L-E) la primera vez con logros: lo que la partida ya cumplía, sin aviso
	_listo = true
	add_child(Tutor.new(self))   # (19-oct) la señal que enseña: qué tocar ahora (`escritorio/tutor.gd`)
	_retratar_mapa.call_deferred()   # el ícono del mapa: el mapa de verdad en miniatura
	_refrescar()
	if Guardado.prologo and not cargada.get("ok", false):
		# partida nueva desde el título: el prólogo, después la fecha y Tito
		Guardado.prologo = false
		_fade.modulate.a = 1.0
		_lbl_turno.modulate.a = 0.0   # (auditoría 26-oct) el cartel del turno se veía un instante antes del prólogo; sale con la fecha
		var c := _cine(PROLOGO, "negro")
		c.terminado.connect(func():
			_transicion()
			_apertura())
		return
	if _rearmado_por_idioma:   # (cambió el idioma en el menú: la mesa vuelve tal cual, sin la entrada de la noche)
		_rearmado_por_idioma = false
		_franjas[0].position.y = -34.0
		_franjas[1].position.y = 360.0
	else:
		_transicion()   # se entra desde el título: la fecha de la noche sobre el negro
	if Juego.noche_cerrada_ya and not _resumen.is_empty():
		cerrar_turno.call_deferred()   # se había cerrado el turno: vuelve a la Madrugada
	elif not cargada.get("ok", false):
		_apertura.call_deferred()   # partida nueva: Tito explica la primera noche


## Tema gris y plano: botones compactos que respetan el tamaño que se les da.
func _tema() -> Theme:
	var th := Theme.new()
	th.default_font_size = 9
	var colores := {
		"normal": Color("3b3128"), "hover": Color("54453a"),
		"pressed": Color("6b5846"), "disabled": Color("2a231d"),
	}
	for estado in colores:
		th.set_stylebox(estado, "Button", Estilo.boton(colores[estado]))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", C_PAPEL)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", Color("7a6e5c"))
	Estilo.tema_base(th)
	return th


func _construir() -> void:
	_rect(self, Vector2.ZERO, Vector2(640, 360), C_FONDO)
	var pared := TextureRect.new()   # madera de fondo, oscurecida: lo que queda a los lados de la mesa
	pared.texture = Estilo.madera(Vector2i(320, 180))
	pared.stretch_mode = TextureRect.STRETCH_SCALE
	pared.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pared.size = Vector2(640, 360)
	pared.modulate = Color(0.62, 0.58, 0.55)
	pared.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pared)

	# HUD: calendario con la fecha, sobrecitos de la noche, visor del dinero
	_hud = Hud.new()
	add_child(_hud)
	_lbl_noche = _etiqueta(self, "", Vector2(94, 4), Vector2(138, 15), Color("2a2218"))   # en la tarjeta del turno
	_lbl_pesos = _etiqueta(self, "", Vector2(460, 3), Vector2(76, 16), Color("1f5a34"), HORIZONTAL_ALIGNMENT_CENTER)   # tu plata: verde billete
	_lbl_pesos.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Estilo.poner_fuente(_lbl_noche, Estilo.F_MAQUINA, 8)
	_lbl_noche.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Estilo.poner_fuente(_lbl_pesos, Estilo.F_MAQUINA, 10)
	# (Tito ya no está en la barra de arriba: se le llama con el timbre de la portería, abajo)
	_btn_menu = _obj("laton", tr("Menú"), Vector2(596, 2), Vector2(42, 18), abrir_menu)

	# Columna DERECHA: lo que se consulta. Va del mismo lado en que se abre el atril (ley de
	# Fitts: el icono pegado a lo que abre; antes estaba a la izquierda y había que cruzar la pantalla).
	_herramientas = [_obj("libreta", tr("LIBRETA"), Vector2(554, 46), Vector2(80, 58), abrir_libreta),
		_obj("mapa", tr("MAPA"), Vector2(554, 108), Vector2(80, 58), abrir_mapa)]   # Más juntos y bajo el tablero del atril
	# (la guía telefónica vive junto al teléfono; ya no tiene ícono propio ni pestaña en el atril)
	_btn_guia = _obj("guia", tr("GUÍA"), Vector2(554, 150), Vector2(80, 58), abrir_guia)
	_btn_guia.visible = false
	_herramientas.append_array([_btn_guia])   # (sin archivador: la letra se reconoce con la lupa)
	# la lata de galletas: lo que el barrio deja en la ventanilla (bloque 4); aparece con lo primero
	_btn_recuerdos = _obj("lata", tr("Recuerdos"), Vector2(556, 174), Vector2(76, 62), abrir_recuerdos)
	_btn_recuerdos.visible = false
	_btn_recuerdos.pivot_offset = Vector2(38, 50)
	_btn_recuerdos.gui_input.connect(_sacudir_lata)   # (E4) sacudirla: suenan los recuerdos
	_taza = _obj("taza", "", Vector2(563, 276), Vector2(62, 46), _sorber)   # a la derecha, como la pone un diestro
	_taza.tooltip_text = TAZA_TOOLTIP
	_vapor(_taza.position + Vector2(29, 14))   # la boca de la taza pintada
	_btn_pan = Button.new()   # (D4) encima del pan del platillo: la taza sigue siendo para tomar té
	_btn_pan.flat = true
	_btn_pan.focus_mode = Control.FOCUS_NONE
	_btn_pan.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		_btn_pan.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	_btn_pan.visible = false
	_btn_pan.pressed.connect(_clic_pan)
	add_child(_btn_pan)
	_poner_pan()

	# Columna IZQUIERDA (antes que la mesa: con el atril abierto, la mesa se corre ENCIMA de ellas):
	# el flujo de las cartas, de arriba abajo: entrada → sobres nuevos → salida
	# (los sellos están en la barra de la mesa)
	_btn_rezago = _obj("bandeja", "", Vector2(6, 26), Vector2(146, 66), _tomar_sobre)
	_btn_sobres = _obj("sobres", tr("SOBRES NUEVOS"), Vector2(6, 98), Vector2(146, 86), _pedir_sobre_nuevo)
	_btn_sobres.tooltip_text = tr("Sobres nuevos: el viejo ya va cortado. Pasa la carta a uno, ciérralo y séllalo.")
	_cajon = CajonSalida.new()   # El cajón archivador de salida
	_cajon.position = Vector2(6, 190)
	_cajon.size = Vector2(146, 128)
	_cajon.puede = func() -> bool: return _panel == null and _atril == null and not Juego.noche_cerrada_ya and not _mesa.ocupada()
	_cajon.recuperar.connect(_recuperar)
	add_child(_cajon)
	_salida_box = _cajon.sobres

	# Mesa de lectura
	_mesa = MesaLectura.new()
	_mesa.position = Vector2(160, 24)
	_mesa.aviso.connect(_aviso)
	_mesa.carta_abierta.connect(func(id: String):
		if id == "n5_cifrado":
			_apagar_radio_de_golpe())
	_mesa.leer_extra.connect(_leer_extra)
	_mesa.recuerdo_encontrado.connect(func():
		Audio.play("metal_tap", -6.0)
		_refrescar())   # la lata aparece (o brilla) con lo que encontró la lupa de joyero
	_mesa.cierre_listo.connect(_al_cierre_listo)
	_mesa.validar_sello = _validar_sello
	_mesa.hilo_cambiado.connect(_al_hilo)
	add_child(_mesa)
	_lbl_destino = _etiqueta(self, "", Vector2(176, 290), Vector2(196, 14), Color("2a1e14"))
	Estilo.poner_fuente(_lbl_destino, Estilo.F_MAQUINA, 8)
	_lbl_destino.z_index = 5   # (25-oct, auditoría: «MATCH queda detrás de la libreta») con la ficha y las llamadas, por encima del atril, como los hilos
	# (D2) las tarjetas de las llamadas que confirmaron: antes que la ficha, para quedar metidas detrás de ella
	_tarjetas_tel = TarjetaLlamada.new()
	_tarjetas_tel.show_behind_parent = true
	_lbl_destino.add_child(_tarjetas_tel)
	# (nada de letras sueltas sobre la mesa): el destino va escrito en una FICHA de cartón, con su ojal
	_ficha_destino = FichaDestino.new()
	_ficha_destino.show_behind_parent = true
	_lbl_destino.add_child(_ficha_destino)
	_btn_quitar_alfiler = _obj("equis", "✕", Vector2(376, 290), Vector2(14, 14), _quitar_alfiler)
	Juego.alfiler_cambiado.connect(_al_cambiar_alfiler)
	_capa_hilos = CapaHilos.new()
	_capa_hilos.esc = self
	_capa_hilos.z_index = 5   # encima del atril (se esconde con ventanas abiertas)
	add_child(_capa_hilos)

	# Barra inferior
	var barra := BarraInferior.new()
	barra.position = Vector2(0, 324)
	barra.size = Vector2(640, 36)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(barra)
	# (HUD/UX): el reloj, de pared, arriba al medio con la fecha, el turno y la plata (lo que se
	# mira); en la repisa de abajo quedan los aparatos que se USAN: la radio, el teléfono y el citófono de Tito.
	_reloj = RelojPaletas.new()   # De paletas, como el fechador (antes, uno de pared)
	_reloj.position = Vector2(289, 2.5)
	_reloj.pressed.connect(_mirar_reloj)
	add_child(_reloj)
	_radio = _obj("radio", tr("Radio"), Vector2(8, 325), Vector2(62, 33), abrir_radio)
	_radio.tooltip_text = tr("Radio: prender, apagar y sintonizar")
	var tel := AparatoCable.new()   # fijo: al pasar el ratón se levanta el auricular, con su cable de resorte
	tel.modo = "telefono"
	tel.text = tr("Teléfono")
	tel.size = Vector2(70, 40)
	tel.scale = Vector2(0.8, 0.8)              # cabe en la repisa (apoyado en el listón); el auricular sí sube
	tel.position = Vector2(74, 354.5 - 40 * 0.8)
	tel.pivot_offset = Vector2(35, 40)   # (E4) cuando suena solo, tiembla apoyado en la repisa
	tel.pressed.connect(abrir_telefono)
	tel.tooltip_text = tr("Teléfono: cada llamada que contestan se anota en la planilla")
	add_child(tel)
	_tel = tel
	var timbre := AparatoCable.new()   # el citófono de la portería: se levanta el micrófono de mano
	timbre.modo = "citofono"
	timbre.text = tr("Tito")
	timbre.size = Vector2(54, 40)
	timbre.scale = Vector2(0.8, 0.8)
	timbre.position = Vector2(130, 354.5 - 40 * 0.8)
	timbre.pressed.connect(hablar_tito)
	timbre.tooltip_text = tr("El citófono de la portería: llama a Tito, el guardia")
	add_child(timbre)
	_citofono = timbre
	_pinche = Recados.Pinche.new()   # (PROPUESTA_TITO.md) los recados de la noche, ensartados
	_pinche.position = Vector2(176, 322)
	_pinche.size = Vector2(34, 34)
	_pinche.pressed.connect(_releer_recados)
	Juego.carta_timbrada.connect(_al_timbrar_suelto)   # (D3) con cada carta sellada, Tito deja un recado suelto
	Logros.ganado.connect(_chapita_ganada)   # (E3) la manga de Tito trae la chapita
	add_child(_pinche)
	# el reborde de la repisa: tapa la base de lo que está apoyado en ella (que no flote ni se corte)
	var reborde := Reborde.new()
	reborde.position = Vector2(0, 354)
	reborde.size = Vector2(640, 6)
	reborde.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# CERRAR TURNO reposa en la repisa como lo demás (sobrepasaba el reborde y parecía flotar):
	# se crea ANTES del reborde para que el listón le tape la base
	_btn_cerrar_turno = _obj("campana", tr("CERRAR TURNO"), Vector2(470, 327), Vector2(164, 28), cerrar_turno)
	add_child(reborde)

	# Aviso breve: una notita de papel que se desvanece, en la barra de abajo (en la mesa tapaba
	# el botón FUNDAMENTO y la línea del destino)
	_toast = _etiqueta(self, "", Vector2(212, 328), Vector2(252, 26), Color("2a2a2a"), HORIZONTAL_ALIGNMENT_CENTER)
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var margen_toast := StyleBoxEmpty.new()   # (A-3) el texto no toca los bordes de la tira
	margen_toast.content_margin_left = 10
	margen_toast.content_margin_right = 10
	_toast.add_theme_stylebox_override("normal", margen_toast)
	Estilo.poner_fuente(_toast, Estilo.F_MAQUINA, 8)
	_toast.modulate.a = 0.0
	# El aviso es una tira de papel de máquina (dientes arriba y abajo, luz de lámpara, sombra), no
	# un rectángulo blanco; asoma desde abajo con un saltito y se desvanece
	_tira_aviso = TiraAviso.new()
	_tira_aviso.position = _toast.position
	_tira_aviso.size = _toast.size
	_tira_aviso.modulate.a = 0.0
	add_child(_tira_aviso)
	move_child(_tira_aviso, _toast.get_index())
	_toast.z_index = 6   # (25-oct) por encima del atril (y de los hilos): la tira no se esconde ni se corre con el libro abierto
	_tira_aviso.z_index = 6

	# Polvo en la luz, luz de lámpara, esquinas oscuras y el negro entre noches
	_motas()
	# la luz: lo que multiplica (lámpara y penumbra) y lo que suma (resplandor, ventana, relámpago)
	_halo = Estilo.capa_luz(Vector2(640, 360), Estilo.SHADER_LUZ_MUL)
	add_child(_halo)
	_vineta = Estilo.capa_luz(Vector2(640, 360), Estilo.SHADER_LUZ_ADD)
	add_child(_vineta)
	if not Audio.relampago.is_connected(_destello):
		Audio.relampago.connect(_destello)
	_fade = _rect(self, Vector2.ZERO, Vector2(640, 360), Color.BLACK)   # (probado en penumbra tibia; Esteban lo prefiere negro)
	_fade.modulate.a = 0.0
	_fade.z_index = 50   # por encima de los paneles: Tito aparece cuando el negro se aclara
	_lbl_fecha = _etiqueta(_fade, "", Vector2(0, 150), Vector2(640, 24), Color("efe3c0"), HORIZONTAL_ALIGNMENT_CENTER)
	Estilo.poner_fuente(_lbl_fecha, Estilo.F_MAQUINA, 16)
	_lbl_turno = _etiqueta(_fade, tr("Oficina de Correos · Villa Las Golondrinas · turno de noche"), Vector2(0, 178), Vector2(640, 14), Color(0.85, 0.78, 0.6, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	Estilo.poner_fuente(_lbl_turno, Estilo.F_ELISEO, 11)
	for arriba in [true, false]:
		var f := _rect(self, Vector2(0, -34.0 if arriba else 360.0), Vector2(640, 34), Color.BLACK)
		f.z_index = 51
		_franjas.append(f)
	_luz()


## El vapor del té (Esteban: "un efecto de humo más bonito, estilizado"): ya no bolitas, sino
## hebras (ver `Vapor`).
func _vapor(donde: Vector2) -> void:
	var v := Vapor.new()
	v.position = donde
	add_child(v)
	_vapor_p = v


## Motas de polvo que flotan en el cono de luz de la lámpara.
func _motas() -> void:
	if Ajustes.reducir_movimiento:   # opción: sin polvo flotando en la luz
		return
	var p := CPUParticles2D.new()
	p.position = Vector2(300, 150)
	p.texture = Estilo.bola_suave()
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(230, 120)
	p.amount = 26
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.direction = Vector2(0.3, -1.0)
	p.spread = 60.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 4.0
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.22
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	g.colors = PackedColorArray([Color(1, 0.92, 0.7, 0.0), Color(1, 0.92, 0.7, 0.35), Color(1, 0.92, 0.7, 0.35), Color(1, 0.92, 0.7, 0.0)])
	p.color_ramp = g
	add_child(p)


## Relámpago: la ventana se enciende de blanco frío (con el marco marcado en la mesa) y la sala
## parpadea dos veces; la segunda, más larga, se apaga despacio. El trueno llega después (`Audio`).
func _destello(fuerza: float) -> void:
	if Ajustes.reducir_movimiento:   # opción: sin destellos (el trueno se sigue oyendo)
		return
	if _halo == null:
		return
	if _rayo_tween:
		_rayo_tween.kill()
	var mul: ShaderMaterial = _halo.material
	var add: ShaderMaterial = _vineta.material
	_rayo_tween = create_tween()
	var poner := func(v: float) -> void:
		add.set_shader_parameter("destello", v)
		mul.set_shader_parameter("destello", v * 0.5)
	var antes := 0.0
	for paso in [[1.0, 0.035], [0.12, 0.09], [0.75, 0.05], [0.0, 0.7]]:
		var v: float = paso[0] * fuerza
		_rayo_tween.tween_method(poner, antes, v, paso[1]).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		antes = v


## Cerrar la ventana con la X: lo leído, subrayado y pedido desde el último sello se guarda igual (H04).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_guardar()


## El té se enfría solo y el efecto del último sorbo se acaba.
func _process(delta: float) -> void:
	# (auditoría 26-oct) la ficha del destino va sobre el atril, pero NO sobre un panel (recuerdos, teléfono, radio…)
	_lbl_destino.z_index = 0 if (_panel != null and is_instance_valid(_panel)) else 5
	# sin parafina en la pieza se llega helado: el té se enfría el doble de rápido (solo comodidad)
	# Despeja ~8 min (antes ~3), y el vapor se apaga JUSTO cuando deja de despejar (antes seguía
	# viéndose 2 minutos más y no se entendía por qué ya no servía)
	_calor = maxf(_calor - delta / (1740.0 if Juego.activo("te_hoja") else 870.0) * (2.0 if Juego.falta("once") else 1.0), 0.1)
	if _vapor_p:
		_vapor_p.modulate.a = clampf((_calor - TE_TIBIO) / 0.25, 0.0, 1.0) * (1.0 if _te_nivel > 0.02 else 0.0)
	if _calor <= TE_TIBIO and not _avisado_frio and _te_nivel > 0.02:
		_avisado_frio = true
		_taza.tooltip_text = tr("Té frío: ya no despeja. Tito puede traer otro (el citófono).")
		if _tes_hoy == 0 and not _de_manana:   # (PROPUESTA_TITO.md T-D) la primera vez, sin que se lo pidan
			get_tree().create_timer(6.0).timeout.connect(_manga_te)
		else:
			_aviso(tr("El té se enfrió. Tito podría traer otro: el citófono, abajo."))
	if _taza and absf(_taza.calor - _calor) > 0.05:
		_taza.calor = _calor
	if _concentrado_hasta > 0 and Time.get_ticks_msec() > _concentrado_hasta:
		_concentrado_hasta = 0
		_mesa.concentrado(false)
	_subtitulos(delta)
	Logros.jugando(delta)   # (M-5) el tiempo jugado, al expediente
	_avanzar_reloj(delta)


func _input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton) or _panel != null:
		return
	if ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed and _hilo_a.is_empty() and _quitar_hilo_en(get_global_mouse_position()):
		get_viewport().set_input_as_handled()
		return
	if not _mesa.hilo_en_mano():
		# (playtest 15-oct: «el papelito de la llamada no me deja hilarlo»): lo que dijeron por teléfono también es
		# un dato; un clic en el papelito toma el hilo (aunque no esté en la mano) y empieza ahí
		if not (ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed and _tarjetas_tel and _mesa._btn_hilo.visible
				and _tarjetas_tel.confirmacion_en(get_global_mouse_position()) != ""):
			return
		_mesa._btn_hilo.button_pressed = true
		if not _mesa.hilo_en_mano():
			_mesa._alternar_hilo()
	if ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:   # clic derecho: suelta el extremo, o deja el hilo
		if not _hilo_a.is_empty():
			_cancelar_hilo()
		else:
			_mesa.soltar_utiles()
		get_viewport().set_input_as_handled()
		return
	if ev.button_index != MOUSE_BUTTON_LEFT:
		return
	var g := get_global_mouse_position()
	# Si la libreta o el mapa vienen en camino, llegan ya: el hilo necesita su lugar real. (playtest 15-oct: «con el
	# hilo, cambiar entre mapa y libreta se ve dos veces»): no al SOLTAR el clic de una pestaña, que recién empezó
	# el viaje (lo terminaba de golpe); sí al soltar arrastrando un hilo
	if ev.pressed or not _hilo_a.is_empty():
		_terminar_traslados()
	if ev.pressed:
		if not _hilo_a.is_empty():   # ya tendido (modo clic): este clic ata, o cambia el extremo
			var b0 := _confirmacion_en(g)
			if b0 != "" and b0 != _hilo_a["hecho"]:
				get_viewport().set_input_as_handled()
				_atar_hilo(b0)
				return
		var a: Dictionary = _mesa.hecho_en(g)
		if not a.is_empty():   # se toma el hilo desde la carta y empieza el arrastre
			_hilo_a = {"hecho": a["hecho"], "local": _mesa.get_global_transform().affine_inverse() * (a["pos"] as Vector2)}
			if a.get("sobre", false):
				_hilo_a["sobre"] = {"lado": a["lado"], "n": a["n"]}
			else:   # en la hoja: sigue al scroll del texto
				_hilo_a["hoja"] = _mesa.ancla_hoja(a["pos"])
			_arrastre_desde = g
			Audio.play("alfiler", -8.0, 0.1)
			get_viewport().set_input_as_handled()
		elif _tarjetas_tel and _tarjetas_tel.confirmacion_en(g) != "":   # el hilo se toma desde el papelito de la llamada
			var tel: String = _tarjetas_tel.confirmacion_en(g)
			_hilo_a = {"hecho": tel, "local": _mesa.get_global_transform().affine_inverse() * _tarjetas_tel.punto_de(tel)}
			_arrastre_desde = g
			Audio.play("alfiler", -8.0, 0.1)
			get_viewport().set_input_as_handled()
		elif _hilo_a.is_empty():   # Algo del sobre que se ve pero todavía no se miró con la lupa: decirlo
			for d in _mesa.detalles_en_pantalla("lupa", true):
				if (d["pos"] as Vector2).distance_to(g) <= 16.0 and d.get("pendiente", false):
					_aviso(tr("Eso todavía no lo has mirado con la lupa: el hilo se ata a lo que ya encontraste (lo rojo)."))
					break
		return
	# se suelta el botón
	if _hilo_a.is_empty() or _arrastre_desde.x == INF:
		return
	var se_movio := g.distance_to(_arrastre_desde) > 6.0
	_arrastre_desde = Vector2.INF
	get_viewport().set_input_as_handled()
	var b := _confirmacion_en(g)
	var desde_tel := str(_hilo_a["hecho"]).begins_with("tel:")
	if b != "" and b != _hilo_a["hecho"]:
		_atar_hilo(b)
	elif se_movio:
		_cancelar_hilo()
		_aviso(tr("Suéltalo sobre la casa del mapa o la página de la libreta que lo confirma%s.") % ("" if desde_tel else _o_la_tarjeta()))
	elif desde_tel:
		_aviso(tr("Atado en el papelito de la llamada. Ahora arrástralo (o haz clic) a la casa del mapa o la página de la libreta que lo confirma."))
	else:
		_aviso(tr("Atado en la carta. Ahora arrástralo (o haz clic) a la casa del mapa o la página de la libreta que lo confirma%s.") % _o_la_tarjeta())


func _o_la_tarjeta() -> String:
	return tr(", o al papelito de la llamada") if not _tarjetas_tel.llamadas.is_empty() else ""


func abrir_telefono() -> void:
	SessionLog.log_event("PANEL_ABIERTO", "telefono")
	var p := PanelTelefono.new(carta_en_mesa if carta_en_mesa != "" and Juego.estados[carta_en_mesa]["estado"] != "en_mesa" else "")
	p.llamada_hecha.connect(_refrescar)
	p.aviso.connect(_aviso)
	p.ver_en_mapa.connect(func(l):   # → en la guía: cierra el teléfono y muestra la casa en el mapa
		_cerrar_panel()
		_ir_a_mapa(l))
	_abrir_panel(tr("Teléfono · guía"), p, Vector2(624, 338), "clic", _tel.get_global_rect() if _tel else Rect2())
	if _tel_sonando:   # (E4) estaba sonando: se contesta. Nadie habla; de fondo, un tren de carga
		_tel_sonando = false
		Juego.misterio["3"] = true
		SessionLog.log_event("TELEFONO_CONTESTADO", "3:33")
		_reloj_retenido = 30.0   # el reloj sigue en esa hora mientras dura la llamada
		p.contestar_entrante(Datos.secretos.get("entrante", {}))


func abrir_menu() -> void:
	SessionLog.log_event("PANEL_ABIERTO", "menu")
	var p := PanelMenu.new()
	p.volver_al_titulo.connect(_volver_al_titulo)
	p.empezar_de_nuevo.connect(_confirmar_empezar_de_nuevo)
	_abrir_panel(tr("Menú"), p, Vector2(540, 310))
	# (19-oct, Esteban: «cambiar el idioma dentro del juego no lo cambia completamente») el menú cambia en el momento;
	# el escritorio arma sus textos al construirse, así que al cerrar el menú se vuelve a armar desde la partida
	# guardada (se guarda con cada cambio), ya en el idioma nuevo
	var idioma_antes := Ajustes.idioma
	_panel.cerrado.connect(func():
		if Ajustes.idioma != idioma_antes:
			_rearmar_en_idioma.call_deferred())


func _rearmar_en_idioma() -> void:
	_guardar()
	Guardado.continuar = true
	_rearmado_por_idioma = true
	get_tree().reload_current_scene()


func abrir_recuerdos() -> void:
	if _lata_sacudida:   # (E4) se estaba sacudiendo: soltarla no la abre
		_lata_sacudida = false
		return
	SessionLog.log_event("PANEL_ABIERTO", "recuerdos")
	var p := PanelRecuerdos.new()
	_abrir_panel(tr("Recuerdos"), p, Vector2(520, 316), "pagina", _btn_recuerdos.get_rect())
	Juego.marcar_recuerdos_vistos()   # después de armar el panel: así se ve qué es nuevo
	_refrescar()


func abrir_guia() -> void:   # la guía vive junto al teléfono
	abrir_telefono()


func _unhandled_input(ev: InputEvent) -> void:
	# Los útiles se dejan con Esc o clic derecho (en cualquier parte de la mesa), y se toman
	# con 1-4 (opcional: todo se puede con el ratón)
	if _panel == null and _mesa.algo_en_mano() and (ev.is_action_pressed("ui_cancel") or \
			(ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT)):
		_mesa.soltar_utiles()
		get_viewport().set_input_as_handled()
		return
	if _panel == null and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_1, KEY_2, KEY_3, KEY_4]:
		_mesa.tomar_util(int(ev.keycode - KEY_0))
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("ui_cancel") and _cine_actual != null and is_instance_valid(_cine_actual):
		_cine_actual.saltar()
		get_viewport().set_input_as_handled()
		return
	var volver: bool = ev.is_action_pressed("ui_cancel") or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT)
	if _panel == null and atril_abierto() == "" and _mesa.sobre_grande() and volver:
		_mesa.devolver_sobre()   # el sobre traído al centro vuelve a su esquina
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("ui_cancel") and _panel == null and _mesa.en_cierre():
		_mesa.cancelar_cierre()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("ui_cancel") and _panel != null and _panel.get_script() == PantallaMadrugada:
		# (19-oct, revisión de la tienda) la madrugada ya no tiene ✕ para volver a la mesa (no queda nada que hacer
		# ahí): Esc abre el menú, y al cerrarlo se vuelve a la madrugada
		abrir_menu()
		var menu := _panel
		menu.tree_exiting.connect(func():   # (se cierre con su ✕ o con Esc: los dos terminan sacándolo del árbol)
			if is_inside_tree() and not is_queued_for_deletion() and (_panel == null or _panel == menu) and Juego.noche_cerrada_ya:
				cerrar_turno.call_deferred())
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("ui_cancel") and _panel != null:
		_cerrar_panel()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("ui_cancel") and _atril != null:
		_cerrar_atril()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("ui_cancel") and _panel == null and not Juego.noche_cerrada_ya:
		abrir_menu()   # (27-oct) con nada que cerrar, Esc abre el menú
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F2:
		abrir_f2()
		get_viewport().set_input_as_handled()
