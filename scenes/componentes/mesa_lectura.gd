extends "res://scenes/componentes/mesa/abrir.gd"
## LA MESA DE LECTURA: donde se lee el sobre que está en la mesa. Este archivo es la capa de arriba (armarla y el
## tiempo); el resto vive en `componentes/mesa/` (base → sellar → mirar → utiles → cierre → abrir).

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(384, 294)


func _ready() -> void:
	var mesa := TextureRect.new()
	mesa.texture = Estilo.madera(Vector2i(192, 147))
	mesa.stretch_mode = TextureRect.STRETCH_SCALE
	mesa.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mesa.size = size
	# (playtest 15-oct: «con el mapa abierto puedo hacer clic en los sobres nuevos; un clic en el paño verde tomó un
	# sobre»): con el atril abierto la mesa se corre y TAPA las bandejas, pero el paño dejaba pasar el clic a lo de
	# abajo. Ahora el paño lo ataja (PASS: lo de abajo no lo recibe; el clic derecho y Esc siguen llegando al
	# escritorio). Y con el sobre traído al centro, un clic en cualquier parte del paño lo devuelve, con cualquier
	# útil en la mano.
	mesa.mouse_filter = Control.MOUSE_FILTER_PASS
	mesa.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and _sobre_grande:
			devolver_sobre()
			mesa.accept_event())
	add_child(mesa)
	var secante := Secante.new()
	secante.size = size
	secante.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(secante)

	_lbl_vacia = _etiqueta(tr(texto_vacia), Vector2(0, 132), Vector2(384, 26), Color(0.78, 0.86, 0.74, 0.5))
	_lbl_vacia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Estilo.poner_fuente(_lbl_vacia, Estilo.F_ELISEO, 15)
	_papelito(_lbl_vacia, size.x / 2.0)

	# el sobre: dibujo + botón transparente encima (el botón da el clic y la posición para la lupa)
	_sobre_nodo = Control.new()
	_sobre_nodo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sobre_nodo)
	_visual = SobreVisual.new()
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sobre_nodo.add_child(_visual)
	_btn_sobre = BotonObjeto.new()
	_btn_sobre.tipo = "ninguno"
	_btn_sobre.pressed.connect(_clic_sobre)
	_btn_sobre.gui_input.connect(_input_sobre)
	_sobre_nodo.add_child(_btn_sobre)
	_btn_sobre.mouse_entered.connect(func():
		_brillar(1.0)
		_alzar_sobre(true))
	_btn_sobre.mouse_exited.connect(func():
		_brillar(0.0)
		_alzar_sobre(false))

	# donde se agarra la carta cuando asoma (encima de la boca del sobre)
	_agarre = Control.new()
	_agarre.position = Vector2(STAGE_POS.x + STAGE_SIZE.x * 0.1, STAGE_POS.y - STAGE_SIZE.y * ASOMA_ALTO - 4.0)
	_agarre.size = Vector2(STAGE_SIZE.x * 0.8, STAGE_SIZE.y * ASOMA_ALTO + STAGE_SIZE.y * 0.30)
	_agarre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_agarre.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_agarre.gui_input.connect(_input_agarre)
	add_child(_agarre)

	_bandeja_utiles = BandejaUtiles.new()   # Cada útil con su lugar fijo (detrás de todos)
	_bandeja_utiles.position = BandejaUtiles.RECT.position
	_bandeja_utiles.size = BandejaUtiles.RECT.size
	# (playtest 15-oct M-3) un clic en cualquier parte de la bandeja deja el útil que se tenga en la mano (no hace
	# falta atinarle a su hueco)
	_bandeja_utiles.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and algo_en_mano():
			soltar_utiles()
			_bandeja_utiles.accept_event())
	add_child(_bandeja_utiles)
	_bandeja_utiles.mouse_filter = Control.MOUSE_FILTER_PASS   # (después de agregarla: su _ready la deja en IGNORE)
	_utiles = Utiles.new()
	_utiles.mesa = self
	add_child(_utiles)

	# la ayuda: una línea chica, tenue, entre el sobre y la bandeja de útiles
	_pista = _etiqueta("", Vector2(STAGE_POS.x - 6.0, STAGE_POS.y + STAGE_SIZE.y + 1.0), Vector2(STAGE_SIZE.x + 12.0, 13), Color(0.9, 0.86, 0.7, 0.62))
	_pista.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Estilo.poner_fuente(_pista, Estilo.F_ELISEO, 11)

	_btn_abrir = _boton(tr("ABRIR EL SOBRE"), Vector2(0, 0), Vector2(156, 24), abrir)
	_btn_abrir.visible = false      # abrir ahora se hace con las manos; queda el atajo `abrir()`
	# los útiles: OBJETOS en el secante, bajo el sobre (antes, botones con su nombre). Un clic lo
	# toma (queda su silueta en la mesa), otro lo deja.
	_btn_lupa = _boton(tr("LUPA"), BandejaUtiles.casilla(0).position, BandejaUtiles.casilla(0).size, _alternar_lupa, "util_lupa")
	_btn_lupa.toggle_mode = true
	_btn_lupa.tooltip_text = tr("La lupa: tómala y pásala por el sobre y la carta  [1] · para dejarla: clic en la bandeja, clic derecho o Esc")
	_btn_marcar = _boton(tr("MARCAR"), BandejaUtiles.casilla(1).position, BandejaUtiles.casilla(1).size, _alternar_marcar, "util_marcador")
	_btn_marcar.toggle_mode = true
	_btn_marcar.tooltip_text = tr("El marcador: tómalo y haz clic en las frases que importan  [2] · para dejarlo: clic en la bandeja, clic derecho o Esc")
	_btn_uv = _boton("UV", BandejaUtiles.casilla(2).position, BandejaUtiles.casilla(2).size, _alternar_uv, "util_uv")
	_btn_uv.sonido = ""      # el interruptor ya suena por su cuenta
	_btn_uv.toggle_mode = true
	_btn_uv.tooltip_text = tr("La lámpara ultravioleta: muestra lo que alguien quiso borrar  [3] · para dejarla: clic en la bandeja, clic derecho o Esc")
	_btn_hilo = _boton(tr("HILO"), BandejaUtiles.casilla(3).position, BandejaUtiles.casilla(3).size, _alternar_hilo, "util_hilo")
	_btn_hilo.toggle_mode = true
	_btn_hilo.tooltip_text = tr("El hilo rojo: arrastra desde algo que encontraste en la carta hasta lo que lo confirma (mapa o libreta). Dos hilos: fundamentada.  [4] · para dejarlo: clic en la bandeja, clic derecho o Esc")

	_clip_atras = ClipFoto.new()   # la vuelta de atrás del clip de la foto: bajo la hoja
	_clip_atras.mesa = self
	_clip_atras.atras = true
	_clip_atras.acomodar(Rect2(CARTA_POS, CARTA_SIZE))
	add_child(_clip_atras)

	_sombra_carta = SombraHoja.new()   # Blanda y más lejos abajo (antes un rectángulo negro corrido 3 px)
	_sombra_carta.position = CARTA_POS
	_sombra_carta.size = CARTA_SIZE
	_sombra_carta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sombra_carta)

	_fondo_carta = ColorRect.new()
	_fondo_carta.color = C_PAPEL
	_fondo_carta.position = CARTA_POS
	_fondo_carta.size = CARTA_SIZE
	_fondo_carta.pivot_offset = Vector2(CARTA_SIZE.x / 2.0, 0.0)
	_fondo_carta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fondo_carta)
	_clip_frente = ClipFoto.new()   # …y la de adelante: encima de la hoja y la foto
	_clip_frente.mesa = self
	_clip_frente.acomodar(Rect2(CARTA_POS, CARTA_SIZE))
	add_child(_clip_frente)
	_velo = ColorRect.new()   # sobre la hoja cuando el sobre se trae al centro: la apaga y, con un clic, lo devuelve
	_velo.color = Color(0.04, 0.03, 0.02, 0.0)
	_velo.position = CARTA_POS
	_velo.size = CARTA_SIZE
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_velo.visible = false
	# (playtest 15-oct: «con la lupa o la UV en la mano puedo acercar el sobre pero no alejarlo; incoherente»): con
	# ellas en la mano también se devuelve; si justo hay algo sin leer bajo el cristal, el clic izquierdo lo lee primero
	_velo.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			devolver_sobre()
			_velo.accept_event())
	add_child(_velo)

	_plegada = Plegada.new()
	_plegada.position = CARTA_POS
	_plegada.size = CARTA_SIZE
	_plegada.pivot_offset = Vector2(CARTA_SIZE.x / 2.0, CARTA_SIZE.y / 2.0)
	_plegada.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plegada.visible = false
	add_child(_plegada)

	_texto = RichTextLabel.new()
	_texto.bbcode_enabled = true
	_texto.scroll_active = true
	_texto.selection_enabled = false
	_texto.context_menu_enabled = false
	_texto.meta_underlined = false
	_texto.add_theme_color_override("default_color", C_TEXTO)
	_texto.add_theme_font_size_override("normal_font_size", 9)
	_texto.add_theme_constant_override("line_separation", 2)   # que el marcador no tape la línea de arriba
	# (Esteban: «dos frases marcadas seguidas se ven como una sola pieza»): el marcador se pasaba 3 px a cada lado y tapaba
	# el espacio entre frases; sin ese margen, cada frase queda su propio trazo y se ve el corte
	_texto.add_theme_constant_override("text_highlight_h_padding", 0)
	_texto.add_theme_constant_override("text_highlight_v_padding", 0)   # cada renglón, su trazo (no un bloque)
	_fondo_carta.clip_contents = true   # la hoja es más larga que la ventana: lo de fuera no se ve ni se toca
	var grano := TextureRect.new()   # fibra del papel, sobre el color y bajo el texto
	_grano = grano
	grano.texture = Estilo.grano_papel()
	grano.stretch_mode = TextureRect.STRETCH_TILE
	grano.size = _fondo_carta.size
	grano.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fondo_carta.add_child(grano)
	_cifrado = Cifrado.new()   # la carta de símbolos: sobre el grano, solo cuando la carta es esa
	_cifrado.size = _fondo_carta.size
	_cifrado.visible = false
	_fondo_carta.add_child(_cifrado)
	var luz := LuzHoja.new()   # la lámpara: claro arriba a la izquierda, tibio y oscuro abajo a la derecha
	luz.size = _fondo_carta.size
	luz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fondo_carta.add_child(luz)
	_dobleces = DoblecesHoja.new()   # BAJO el texto (en la capa de marcas cruzaban las letras)
	_dobleces.size = _fondo_carta.size
	_dobleces.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fondo_carta.add_child(_dobleces)
	_marcas_bajo = MarcasHoja.new()   # las marcas del papel (pliegues, aro de taza), también bajo la tinta
	_marcas_bajo.bajo = true
	_marcas_bajo.size = _fondo_carta.size
	_marcas_bajo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fondo_carta.add_child(_marcas_bajo)
	var bordes := Bordes.new()
	bordes.size = _fondo_carta.size
	bordes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fondo_carta.add_child(bordes)
	_fondo_carta.add_child(_texto)
	Estilo.barra_laton_v(_texto.get_v_scroll_bar())
	_texto.position = Vector2(6, 6)
	_texto.size = Vector2(216, 240)
	_marcas_hoja = MarcasHoja.new()
	_marcas_hoja.size = _fondo_carta.size
	_marcas_hoja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fondo_carta.add_child(_marcas_hoja)
	_texto.meta_clicked.connect(_clic_frase)
	_texto.meta_hover_started.connect(_entra_frase)
	_texto.meta_hover_ended.connect(_sale_frase)

	_btn_extra = Button.new()   # (D-10) el sobrecito de la hoja se abre: sin útil en la mano, un clic lee su carta
	_btn_extra.flat = true
	_btn_extra.focus_mode = Control.FOCUS_NONE
	_btn_extra.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn_extra.tooltip_text = tr("El sobrecito de Eliseo: ábrelo para leer su carta")
	_btn_extra.visible = false
	for e in ["normal", "hover", "pressed", "focus"]:
		_btn_extra.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	_btn_extra.pressed.connect(func(): leer_extra.emit("eliseo_a_rosa"))
	_marcas_hoja.add_child(_btn_extra)   # hijo de las marcas: sube y baja con la hoja al desplazarla

	_capa_lupa = Control.new()
	_capa_lupa.mouse_filter = Control.MOUSE_FILTER_STOP
	_capa_lupa.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_capa_lupa.gui_input.connect(_clic_capa_lupa)
	_fondo_carta.add_child(_capa_lupa)
	_capa_lupa.size = _fondo_carta.size
	# al bajar con el scroll se mueve LA HOJA ENTERA (grano, manchas, zonas de la lupa), no solo las letras
	# (Esteban: "la mancha se queda estática y parece que la mancha se mueve y la hoja no")
	_texto.get_v_scroll_bar().value_changed.connect(func(_v): _sincronizar_hoja())
	_texto.finished.connect(_sincronizar_hoja)

	# lo que ha mostrado la lupa: una nota adhesiva amarilla, escrita a mano
	_fondo_visor = NotaAdhesiva.new()   # Papel de verdad (antes un ColorRect amarillo con otro de cinta)
	_fondo_visor.position = Vector2(12, 104)   # Bajo el sobre (el cajón de útiles ya no está ahí)
	_fondo_visor.size = Vector2(120, 58)   # termina antes de la línea "Destino"
	_fondo_visor.rotation = -0.025
	_fondo_visor.mouse_filter = Control.MOUSE_FILTER_STOP   # un clic la agranda para leerla entera (`mesa/mirar.gd`)
	_fondo_visor.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_fondo_visor.gui_input.connect(_clic_nota)
	add_child(_fondo_visor)
	_visor = RichTextLabel.new()
	_visor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visor.scroll_active = false
	_visor.selection_enabled = false
	_visor.add_theme_color_override("default_color", Color("4a3a14"))
	Estilo.poner_fuente(_visor, Estilo.F_ELISEO, 10)
	_fondo_visor.add_child(_visor)
	_visor.position = Vector2(4, 5)
	_visor.size = Vector2(112, 50)
	_nota_mas = Label.new()   # si lo escrito no cabe, un «▾» en la esquina avisa que hay más (clic para verlo)
	_nota_mas.text = tr("▾ más")
	_nota_mas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nota_mas.add_theme_color_override("font_color", Color("6a4a14"))
	Estilo.poner_fuente(_nota_mas, Estilo.F_ELISEO, 8)
	_fondo_visor.add_child(_nota_mas)
	_nota_mas.position = Vector2(84, 44)
	_nota_mas.visible = false

	_fibras = CPUParticles2D.new()
	_fibras.emitting = false
	_fibras.amount = 18
	_fibras.lifetime = 0.45
	_fibras.spread = 70.0
	_fibras.direction = Vector2(-0.4, -1.0)
	_fibras.gravity = Vector2(0, 140)
	_fibras.initial_velocity_min = 14.0
	_fibras.initial_velocity_max = 38.0
	_fibras.scale_amount_min = 0.05
	_fibras.scale_amount_max = 0.10
	_fibras.texture = Estilo.bola_suave()
	_fibras.color = Color(0.96, 0.92, 0.8, 0.85)
	add_child(_fibras)
	_barra = BarraSellos.new()
	_barra.mesa = self
	add_child(_barra)

	_lente = Lente.new()
	_lente.resolver = _zona_bajo
	_lente.detalles = detalles_en_pantalla
	_lente.escondido = detalles_en_pantalla.bind("lupa", false, true)
	_lente.puede = _lente_puede
	_lente.examinar.connect(_examinar_en)
	_lente.visible = false
	add_child(_lente)
	_mano = Utiles.new()
	_mano.es_mano = true
	_mano.bandeja = _utiles
	_mano.size = size
	add_child(_mano)
	clip_contents = true     # el lente no se sale de la mesa

	_layout(0.0)
	_pintar()


func _process(d: float) -> void:
	_vista_con_lupa()
	if _acomodando:
		_acomodar(d)
	if _fibras_t > 0.0:
		_fibras_t -= d
		if _fibras_t <= 0.0:
			_fibras.emitting = false
