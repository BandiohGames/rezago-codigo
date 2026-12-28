extends VBoxContainer
## Panel OPCIONES. Una FICHA de cartulina con cuatro pestañas de fichero — SONIDO · PANTALLA · LECTURA · JUEGO — y
## cada página cabe entera, sin scroll. Abajo, sobre la madera: «restablecer esta página» y LISTO (en el escritorio
## también VOLVER AL TÍTULO y EMPEZAR DE NUEVO). Todo se guarda solo: los volúmenes en `Audio`, lo demás en `Ajustes`.
## Los textos van por `tr()` (datos/i18n/interfaz.csv); lo que va entre paréntesis es la explicación en gris.
##
## (Esteban: «navegable pero no bonito de usar; cosas borrosas; reducir movimiento no es una ayuda»):
## como en los juegos hechos y derechos, UNA FILA POR OPCIÓN — el nombre y su para qué a la izquierda, el control
## alineado a la derecha, la fila se ilumina al pasar —; los sí/no son interruptores; la letra es Courier Prime (una
## máquina de escribir limpia: Special Elite, gastada, se veía borrosa en chico); y «reducir movimiento» pasó a
## PANTALLA. Teclado: flechas (la primera enciende el foco), Enter, Q/E cambian de pestaña.

signal volver_al_titulo
signal empezar_de_nuevo   # el escritorio pide confirmación antes de borrar la partida

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")
const C_TINTA := Color("33240f")
const C_GRIS := Color(0.27, 0.2, 0.1, 0.72)
const C_HOJA := Color("ede5cd")
const C_ROJO := Color("a01818")
const ANCHO_CONTROL := 196.0      # todos los controles miden lo mismo y se alinean a la derecha
const PAGINAS := ["SONIDO", "PANTALLA", "LECTURA", "JUEGO", "PROGRESO"]   # i18n · (PROGRESO: el expediente, los logros y los extras)
## Los volúmenes: [texto, canal, sonido de prueba, de fábrica (los mismos de `Audio`)].
const VOLUMENES := [["Efectos (papel, sellos, objetos)", "sfx", "papel", 0.5], ["Interfaz (al pasar el ratón, botones)", "interfaz", "hover", 0.5],   # i18n
	["Voces (teléfono)", "voces", "voz", 0.5], ["Ambiente (lluvia, reloj, calle)", "ambiente", "", 0.5], ["Radio (música y noticias)", "musica", "", 0.5]]   # i18n

static var _ultima := 0           # la pestaña que quedó abierta, para la próxima vez

var _pestanas: Array = []
var _hoja: PanelContainer
var _paginas: Array = []
var _actual := 0
var _muestra: Label
var _tam_botones: Array = []
var _teclado := false
var _restablecer_enlace: LinkButton


var _con_volver := true


func _init(con_volver: bool = true) -> void:
	_con_volver = con_volver
	add_theme_constant_override("separation", 0)
	_construir()


## Las pestañas, la hoja con sus páginas y el pie. Se vuelve a llamar al cambiar de idioma (`_rearmar`).
func _construir() -> void:
	var fila := HBoxContainer.new()   # las pestañas, por encima de la hoja (la activa le tapa el borde)
	fila.add_theme_constant_override("separation", 2)
	fila.z_index = 1
	var sangria := Control.new()
	sangria.custom_minimum_size = Vector2(8, 0)
	fila.add_child(sangria)
	for i in PAGINAS.size():
		var p := Pestana.new()
		p.text = tr(PAGINAS[i])
		p.custom_minimum_size = Vector2(92, 19)
		p.pressed.connect(_ir.bind(i))
		fila.add_child(p)
		_pestanas.append(p)
	add_child(fila)

	_hoja = PanelContainer.new()
	_hoja.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := Estilo.hoja(C_HOJA, 12)
	sb.content_margin_top = 14
	sb.content_margin_bottom = 8
	_hoja.add_theme_stylebox_override("panel", sb)
	_hoja.draw.connect(_dibujar_hoja)
	add_child(_hoja)
	for i in PAGINAS.size():   # todas armadas desde el principio; se ve una
		var pg := _armar(i)
		pg.visible = false
		_hoja.add_child(pg)
		_paginas.append(pg)

	var aire := Control.new()
	aire.custom_minimum_size = Vector2(0, 7)
	add_child(aire)
	var pie := HBoxContainer.new()
	pie.add_theme_constant_override("separation", 8)
	add_child(pie)
	var rest := LinkButton.new()
	rest.text = tr("restablecer esta página")
	rest.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	rest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rest.add_theme_color_override("font_color", Color(0.95, 0.88, 0.7, 0.7))
	rest.add_theme_color_override("font_hover_color", Color("ffe08a"))
	rest.add_theme_color_override("font_focus_color", Color("ffe08a"))
	Estilo.poner_fuente(rest, Estilo.F_UI, 8)
	rest.pressed.connect(_restablecer)
	_restablecer_enlace = rest
	pie.add_child(rest)
	var hueco := Control.new()
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pie.add_child(hueco)
	var botones: Array = []
	if _con_volver:   # («Empezar de nuevo…» está en la pestaña JUEGO: es delicado y no hace falta mirando logros)
		botones.append(["VOLVER AL TÍTULO", func(): volver_al_titulo.emit()])   # i18n
	botones.append(["LISTO", _listo])   # i18n
	for def in botones:
		var b := BotonObjeto.new()
		b.text = tr(def[0])
		b.custom_minimum_size = Vector2(70 if def[0] == "LISTO" else 128, 22)   # i18n · (no toma el ancho de su texto)
		b.pressed.connect(def[1])
		pie.add_child(b)
	_ir(_ultima)


func _ready() -> void:
	_poner_foco(false)


## (19-oct, Esteban: «el idioma debe cambiarse en tiempo real sin que se cierre el menú») Arma el menú otra vez, en
## el idioma nuevo, en la misma pestaña. Diferido: se llama desde el selector que se va a borrar.
func _rearmar() -> void:
	for h in get_children():
		remove_child(h)
		h.queue_free()
	_pestanas.clear()
	_paginas.clear()
	_tam_botones.clear()
	_muestra = null
	_restablecer_enlace = null
	_construir()
	_poner_foco(_teclado)


# ------------------------------------------------------------------ pestañas

func _ir(i: int) -> void:
	_actual = clampi(i, 0, PAGINAS.size() - 1)
	_ultima = _actual
	for k in _paginas.size():
		_paginas[k].visible = k == _actual
	for k in _pestanas.size():
		_pestanas[k].activa = k == _actual
		_pestanas[k].queue_redraw()
	if _restablecer_enlace != null:
		_restablecer_enlace.visible = _actual != 4   # el progreso no tiene nada que restablecer
	if is_inside_tree():
		Audio.play("papel", -10.0, 0.08)
		_poner_foco(_teclado)


func _armar(i: int) -> Control:
	match i:
		0: return _pag_sonido()
		1: return _pag_pantalla()
		2: return _pag_lectura()
		4: return load("res://scenes/paneles/progreso.gd").new(false)   # (18-oct) con sus tres pestañas, sin su propio «LISTO»
	return _pag_juego()


## Vuelve la página abierta a como viene de fábrica (y la rearma, para que se vea).
func _restablecer() -> void:
	if _actual == 4:   # el progreso no tiene nada que restablecer
		return
	match _actual:
		0:
			for v in VOLUMENES:
				Audio.set_ajuste(str(v[1]), float(v[3]))
			Ajustes.poner("silenciar_sin_foco", false)
		1:
			Ajustes.poner("resolucion", "")
			Ajustes.poner("pantalla_completa", false)
			Ajustes.poner("vsync", true)
			Ajustes.poner("reducir_movimiento", false)
		2:
			Ajustes.poner("tam_lectura", 0)
			Ajustes.poner("letra_legible", false)
			Ajustes.poner("texto_de_golpe", false)
		3:
			Ajustes.poner("ayudas_mesa", true)
	Audio.play("clic", -6.0, 0.05)
	var vieja: Control = _paginas[_actual]
	var nueva := _armar(_actual)
	_hoja.add_child(nueva)
	_hoja.move_child(nueva, vieja.get_index())
	_paginas[_actual] = nueva
	vieja.queue_free()
	_poner_foco(_teclado)


## LISTO: cierra la ventana que lo contiene (la del título o la del escritorio).
func _listo() -> void:
	var n := get_parent()
	while n != null and not n.has_method("cerrar"):
		n = n.get_parent()
	if n != null:
		n.cerrar()


# ------------------------------------------------------------------ páginas

func _pagina() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	return v


func _pag_sonido() -> Control:
	var v := _pagina()
	for def in VOLUMENES:
		var clave := str(def[1])
		var prueba := str(def[2])
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var s := Regla.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = float(Audio.get("ajuste_" + clave))
		s.custom_minimum_size = Vector2(ANCHO_CONTROL - 50.0, 16)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var num := Label.new()
		num.custom_minimum_size = Vector2(24, 0)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		num.text = str(roundi(s.value * 100.0))
		num.add_theme_color_override("font_color", C_TINTA)
		Estilo.poner_fuente(num, Estilo.F_UI_NEGRITA, 9)
		s.value_changed.connect(func(x: float):
			Audio.set_ajuste(clave, x)
			num.text = str(roundi(x * 100.0)))
		if prueba != "":
			s.drag_ended.connect(func(_c: bool): Audio.play(prueba))
		h.add_child(s)
		h.add_child(num)
		if prueba != "":
			var b := Probar.new()
			b.tooltip_text = tr("Probar")
			b.pressed.connect(func(): Audio.play(prueba))
			h.add_child(b)
		else:
			var c := Control.new()
			c.custom_minimum_size = Vector2(16, 16)
			h.add_child(c)
		v.add_child(_fila(tr(def[0]), h))
	v.add_child(_fila_interruptor("Silenciar en segundo plano (cuando la ventana no está al frente)", "silenciar_sin_foco"))   # i18n
	return v


func _pag_pantalla() -> Control:
	var v := _pagina()
	var opciones: Array = Ajustes.resoluciones_posibles()
	var idx := 0
	for i in opciones.size():
		if str(opciones[i][0]) == Ajustes.resolucion:
			idx = i
	v.add_child(_fila(tr("Tamaño de la ventana"), _selector(opciones.map(func(o): return str(o[1])), idx,
		func(i: int): Ajustes.poner("resolucion", str(opciones[i][0])))))
	v.add_child(_fila_interruptor("Pantalla completa (sin bordes ni barra de tareas)", "pantalla_completa"))   # i18n
	v.add_child(_fila_interruptor("Sincronía vertical (evita que la imagen se corte al moverse)", "vsync"))   # i18n
	v.add_child(_fila_interruptor("Reducir movimiento (sin relámpagos ni polvo en la luz)", "reducir_movimiento"))   # i18n
	return v


func _pag_lectura() -> Control:
	var v := _pagina()
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 0)
	fila.custom_minimum_size = Vector2(ANCHO_CONTROL, 0)
	_tam_botones = []
	for i in 3:
		var b := Segmento.new()
		b.text = tr(["Normal", "Grande", "Más grande"][i])   # i18n
		b.tam = 7 + i   # cada botón, en su tamaño
		b.lado = i - 1
		b.toggle_mode = true
		b.button_pressed = Ajustes.tam_lectura == i
		b.custom_minimum_size = Vector2(0, 20)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_elegir_tam.bind(i))
		fila.add_child(b)
		_tam_botones.append(b)
	v.add_child(_fila(tr("Tamaño de la letra (cartas y libreta)"), fila))
	v.add_child(_fila_interruptor("Letra legible (las cartas a mano, en letra de imprenta)", "letra_legible", _refrescar_muestra))   # i18n
	v.add_child(_fila_interruptor("Texto de golpe (Tito, la Madrugada y el teléfono aparecen enteros)", "texto_de_golpe"))   # i18n
	# la carta de muestra: papel de carta con la letra que se va a usar, al tamaño elegido
	var aire := Control.new()
	aire.custom_minimum_size = Vector2(0, 6)
	v.add_child(aire)
	var carta := PanelContainer.new()
	var sb := Estilo.hoja(Color("f8f1dc"), 8)
	sb.border_color = Color("cbbb8e")
	sb.content_margin_left = 14
	carta.add_theme_stylebox_override("panel", sb)
	carta.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_muestra = Label.new()
	_muestra.text = tr("Señor cartero: le pido por favor que esta carta llegue a quien corresponda, aunque sea tarde.")
	_muestra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_muestra.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_muestra.add_theme_color_override("font_color", Color("1c3d6e"))
	carta.add_child(_muestra)
	v.add_child(carta)
	_refrescar_muestra()
	return v


## (E3) El tablero de corcho con las chapitas.


func _pag_juego() -> Control:
	var v := _pagina()
	v.add_child(_fila_interruptor("Ayudas de la mesa (qué toca ahora)", "ayudas_mesa"))   # i18n
	if Ajustes.pruebas():   # (solo quien desarrolla) revisar el arte sin jugar hasta ahí
		v.add_child(_fila_interruptor("Ver todo desbloqueado (chapitas, estampillas y recuerdos; no toca tu partida)", "ver_todo"))   # i18n
	# (19-oct) el idioma: los disponibles, cada uno con su nombre en su idioma; se cambia en el momento, sin cerrar el menú
	var codigos: Array = Ajustes.idiomas_disponibles()
	var nombres: Array = codigos.map(func(c): return str(Ajustes.IDIOMAS.filter(func(p): return p[0] == c)[0][1]))
	var titulo_idioma := tr("Idioma")
	v.add_child(_fila(titulo_idioma, _selector(nombres, maxi(codigos.find(Ajustes.idioma), 0), func(i: int):
		Ajustes.poner("idioma", codigos[i])   # (el título y el escritorio se cambian solos: escuchan `Ajustes.cambiado`)
		_rearmar.call_deferred())))
	if _con_volver:   # (19-oct) antes iba en el pie de todas las pestañas
		var b := BotonObjeto.new()
		b.text = tr("EMPEZAR DE NUEVO…")
		b.custom_minimum_size = Vector2(128, 22)
		b.pressed.connect(func(): empezar_de_nuevo.emit())
		v.add_child(_fila(tr("Empezar de nuevo (borra la partida en curso; los logros y lo encontrado se conservan)"), b))
	return v


# ------------------------------------------------------------------ piezas

## «Efectos (papel, sellos, objetos)» → ["Efectos", "papel, sellos, objetos"].
static func _partir(t: String) -> Array:
	var i := t.find(" (")
	if i < 0 or not t.ends_with(")"):
		return [t, ""]
	return [t.substr(0, i), t.substr(i + 2, t.length() - i - 3)]


## Una fila: el nombre (y su para qué en gris, de lo que va entre paréntesis) a la izquierda y el control a la derecha.
func _fila(texto: String, control: Control) -> Control:
	var partes := _partir(texto)
	var f := Fila.new()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(h)
	var izq := VBoxContainer.new()
	izq.add_theme_constant_override("separation", -1)
	izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	izq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	izq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = partes[0]
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # (idiomas: un nombre largo baja de línea, no empuja el control)
	l.custom_minimum_size.x = 80.0
	l.add_theme_color_override("font_color", C_TINTA)
	Estilo.poner_fuente(l, Estilo.F_UI_NEGRITA, 9)
	izq.add_child(l)
	if partes[1] != "":
		var d := Label.new()
		d.text = partes[1]
		d.add_theme_color_override("font_color", C_GRIS)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size.x = 80.0
		Estilo.poner_fuente(d, Estilo.F_UI, 7)
		izq.add_child(d)
	h.add_child(izq)
	var der := HBoxContainer.new()
	der.alignment = BoxContainer.ALIGNMENT_END
	der.custom_minimum_size = Vector2(ANCHO_CONTROL, 0)
	der.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	der.add_child(control)
	h.add_child(der)
	f.titulo = l
	return f


## Una opción de sí o no: la fila con su interruptor. Toda la fila lo acciona.
func _fila_interruptor(clave_texto: String, clave: String, al_cambiar: Callable = Callable()) -> Control:
	var c := Interruptor.new()
	c.button_pressed = bool(Ajustes.get(clave))
	c.toggled.connect(func(si: bool):
		Ajustes.poner(clave, si)
		Audio.play("clic", -6.0, 0.05)
		if al_cambiar.is_valid():
			al_cambiar.call())
	var f: Fila = _fila(tr(clave_texto), c)
	f.al_clic = func(): c.button_pressed = not c.button_pressed
	return f


## Un selector ◀ valor ▶ (sin lista desplegable): `al_elegir(i)`.
func _selector(valores: Array, i0: int, al_elegir: Callable) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.custom_minimum_size = Vector2(ANCHO_CONTROL, 0)
	var izq := Flecha.new()
	izq.izquierda = true
	var der := Flecha.new()
	var l := Label.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", C_TINTA)
	Estilo.poner_fuente(l, Estilo.F_UI_NEGRITA, 9)
	var estado := {"i": i0}
	var poner := func() -> void:
		l.text = str(valores[estado["i"]])
		izq.disabled = estado["i"] <= 0
		der.disabled = estado["i"] >= valores.size() - 1
		izq.queue_redraw()
		der.queue_redraw()
	izq.pressed.connect(func():
		estado["i"] = maxi(estado["i"] - 1, 0)
		poner.call()
		al_elegir.call(estado["i"])
		Audio.play("clic", -6.0, 0.05))
	der.pressed.connect(func():
		estado["i"] = mini(estado["i"] + 1, valores.size() - 1)
		poner.call()
		al_elegir.call(estado["i"])
		Audio.play("clic", -6.0, 0.05))
	poner.call()
	h.add_child(izq)
	h.add_child(l)
	h.add_child(der)
	return h


func _elegir_tam(i: int) -> void:
	Ajustes.poner("tam_lectura", i)
	for k in _tam_botones.size():
		_tam_botones[k].set_pressed_no_signal(k == i)
		_tam_botones[k].queue_redraw()
	Audio.play("clic", -6.0, 0.05)
	_refrescar_muestra()


## La carta de muestra con la letra de las cartas a mano (o la legible) y al tamaño elegido.
func _refrescar_muestra() -> void:
	if _muestra == null:
		return
	Estilo.poner_fuente(_muestra, Estilo.F_MANO, Ajustes.tam(11))


## La hoja de la ficha: el grano del papel y, arriba, la doble línea roja de las fichas de oficina.
func _dibujar_hoja() -> void:
	var r := Rect2(Vector2.ZERO, _hoja.size).grow(-1.0)
	var g := Estilo.grano_papel()
	if g:
		_hoja.draw_texture_rect(g, r, true, Color(1, 1, 1, 0.45))
	_hoja.draw_line(Vector2(r.position.x + 4, 6.5), Vector2(r.end.x - 4, 6.5), Color(0.72, 0.22, 0.2, 0.55), 1.0)
	_hoja.draw_line(Vector2(r.position.x + 4, 9.0), Vector2(r.end.x - 4, 9.0), Color(0.72, 0.22, 0.2, 0.35), 1.0)


# ------------------------------------------------------------------ teclado

## Con el ratón nada muestra foco; la primera flecha (o Tab) lo enciende en la pestaña abierta.
func _poner_foco(si: bool) -> void:
	_teclado = si
	var modo := Control.FOCUS_ALL if si else Control.FOCUS_NONE
	for n in _todos(self):
		if n is BaseButton or n is Slider:
			n.focus_mode = modo
	if si and is_inside_tree() and get_viewport().gui_get_focus_owner() == null:
		var primero := _primero(_paginas[_actual])
		if primero:
			primero.grab_focus()
		else:
			_pestanas[_actual].grab_focus()


func _primero(n: Node) -> Control:
	for h in n.get_children():
		if (h is BaseButton or h is Slider) and h.visible:
			return h
		var r := _primero(h)
		if r:
			return r
	return null


func _todos(n: Node) -> Array:
	var out: Array = []
	for h in n.get_children():
		out.append(h)
		out.append_array(_todos(h))
	return out


func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if ev is InputEventMouseButton and ev.pressed and _teclado:
		var f := get_viewport().gui_get_focus_owner()
		if f:
			f.release_focus()
		_poner_foco(false)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_Q or ev.keycode == KEY_E:
			_ir(posmod(_actual + (1 if ev.keycode == KEY_E else -1), PAGINAS.size()))
			get_viewport().set_input_as_handled()
		elif not _teclado and (ev.is_action("ui_up") or ev.is_action("ui_down") or ev.is_action("ui_left") or ev.is_action("ui_right") or ev.is_action("ui_focus_next")):
			_poner_foco(true)
			get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ dibujos

## Una fila de opción: se ilumina apenas al pasar el ratón (o cuando algo suyo tiene el foco), con una raya fina
## debajo que separa una de otra. Si es de sí o no, un clic en cualquier parte de la fila lo cambia.
class Fila extends MarginContainer:
	var titulo: Label
	var al_clic: Callable = Callable()
	var _encima := false

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 27)
		mouse_filter = Control.MOUSE_FILTER_PASS
		for m in ["margin_left", "margin_right"]:
			add_theme_constant_override(m, 6)
		add_theme_constant_override("margin_top", 3)
		add_theme_constant_override("margin_bottom", 3)
		mouse_entered.connect(func():
			_encima = true
			queue_redraw())
		mouse_exited.connect(func():
			_encima = false
			queue_redraw())
		if al_clic.is_valid():
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _process(_d: float) -> void:   # el ratón puede estar sobre un control hijo: se mira el rectángulo
		var dentro := get_global_rect().has_point(get_global_mouse_position())
		var foco := false
		var f := get_viewport().gui_get_focus_owner()
		if f != null and is_ancestor_of(f):
			foco = true
		if dentro != _encima or foco != has_meta("foco"):
			_encima = dentro
			if foco:
				set_meta("foco", true)
			else:
				remove_meta("foco")
			if titulo:
				titulo.add_theme_color_override("font_color", C_ROJO if foco else C_TINTA)
			queue_redraw()

	func _gui_input(ev: InputEvent) -> void:
		if al_clic.is_valid() and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			al_clic.call()
			accept_event()

	func _draw() -> void:
		if _encima or has_meta("foco"):
			draw_rect(Rect2(Vector2(0, 1), size - Vector2(0, 2)), Color(0.55, 0.42, 0.2, 0.09))
			draw_rect(Rect2(Vector2(0, 1), Vector2(2, size.y - 2)), Color(C_ROJO, 0.7))
		draw_line(Vector2(4, size.y - 0.5), Vector2(size.x - 4, size.y - 0.5), Color(0.3, 0.22, 0.1, 0.13), 1.0)


## Una pestaña de fichero: cartulina con los hombros cortados en diagonal; la activa es del color de la hoja,
## más alta, y baja hasta taparle el borde (se lee como la misma pieza).
class Pestana extends Button:
	const C_CARTULINA := Color("cbb98c")
	var activa := false
	var insignia := 0:   # (19-oct) cuántas cosas nuevas hay en esa pestaña: el sello rojo con el número
		set(v):
			insignia = v
			queue_redraw()

	func _ready() -> void:
		flat = true
		for e in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(e, StyleBoxEmpty.new())
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			add_theme_color_override(k, Color(0, 0, 0, 0))
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var col := C_HOJA if activa else C_CARTULINA
		var t := Dibujo.pestana(self, size.x, size.y, col, activa, 1.0 if is_hovered() else 0.0)
		var f: Font = Estilo.fuente(Estilo.F_UI_NEGRITA)
		if f == null:
			f = get_theme_font("font")
		var tinta := C_TINTA if activa else Color(C_TINTA, 0.65)
		if has_focus():
			tinta = C_ROJO
		Dibujo.texto_centrado(self, f, text, t, 9, tinta)
		if insignia > 0:
			Dibujo.insignia(self, Vector2(size.x - 7.0, 4.0), insignia)


## El interruptor de sí o no: una ranura redonda; encendido, de tinta con la palabra «Sí» y la perilla de latón a la
## derecha; apagado, de cartulina con «No» y la perilla a la izquierda. La perilla se desliza.
class Interruptor extends CheckBox:
	var _t := 0.0

	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(40, 16)
		for n in ["checked", "unchecked", "checked_disabled", "unchecked_disabled"]:
			add_theme_icon_override(n, Vacio.de(1))
		for e in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(e, StyleBoxEmpty.new())
		_t = 1.0 if button_pressed else 0.0
		toggled.connect(func(si: bool): create_tween().tween_property(self, "_t", 1.0 if si else 0.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2(size.x - 40, (size.y - 15) / 2.0), Vector2(40, 15))
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(8)
		sb.anti_aliasing = true
		sb.bg_color = Color("d4c49b").lerp(Color("3a2a14"), _t)
		sb.border_color = C_ROJO if has_focus() else Color(0.24, 0.17, 0.08, 0.85)
		sb.set_border_width_all(1)
		draw_style_box(sb, r)
		var f: Font = Estilo.fuente(Estilo.F_UI_NEGRITA)
		if f:
			var si := tr("Sí")
			var no := tr("No")
			draw_string(f, Vector2(r.position.x + 5, r.position.y + 10.5), si, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(1, 0.94, 0.8, _t))
			draw_string(f, Vector2(r.end.x - 19, r.position.y + 10.5), no, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(C_TINTA, 0.7 * (1.0 - _t)))
		var c := Vector2(lerpf(r.position.x + 7.5, r.end.x - 7.5, _t), r.get_center().y)
		draw_circle(c + Vector2(0.4, 0.9), 6.0, Color(0, 0, 0, 0.3))
		draw_circle(c, 6.0, Color("7a5618"))
		draw_circle(c + Vector2(-0.3, -0.3), 5.1, Color("c9a24a").lightened(0.15 if is_hovered() else 0.0))
		draw_circle(c + Vector2(-1.3, -1.4), 2.4, Color(1.0, 0.93, 0.68, 0.75))


## Un ícono transparente: reserva el lugar; el dibujo lo hace la clase.
class Vacio:
	static var _hechos: Dictionary = {}
	static func de(lado: int) -> Texture2D:
		if not _hechos.has(lado):
			var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_hechos[lado] = ImageTexture.create_from_image(img)
		return _hechos[lado]


## La regla de latón, en vector: la ranura grabada con su luz debajo, lo lleno en bronce, las marcas de una regla
## cada 10 (más largas en 0, 50 y 100) y la perilla de latón con su brillo. Se maneja como cualquier deslizador.
class Regla extends HSlider:
	const G := 14.0
	var _encima := false

	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for n in ["grabber", "grabber_highlight", "grabber_disabled"]:
			add_theme_icon_override(n, Vacio.de(int(G)))
		for e in ["slider", "grabber_area", "grabber_area_highlight", "focus"]:
			add_theme_stylebox_override(e, StyleBoxEmpty.new())
		value_changed.connect(func(_v): queue_redraw())
		mouse_entered.connect(func():
			_encima = true
			queue_redraw())
		mouse_exited.connect(func():
			_encima = false
			queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var x0 := G / 2.0
		var x1 := size.x - G / 2.0
		var cy := size.y / 2.0 - 1.0
		var t := 0.0 if max_value <= min_value else (value - min_value) / (max_value - min_value)
		var cx := lerpf(x0, x1, t)
		for i in 11:   # las marcas
			var x := lerpf(x0, x1, i / 10.0)
			var largo := 3.0 if i % 5 == 0 else 1.6
			draw_line(Vector2(x, cy + 3.5), Vector2(x, cy + 3.5 + largo), Color(0.24, 0.17, 0.08, 0.4), 1.0)
		var ranura := StyleBoxFlat.new()
		ranura.set_corner_radius_all(2)
		ranura.anti_aliasing = true
		ranura.bg_color = Color(0.25, 0.17, 0.08, 0.38)
		draw_style_box(ranura, Rect2(x0, cy - 2.0, x1 - x0, 4.0))
		if cx > x0 + 1.0:
			var lleno: StyleBoxFlat = ranura.duplicate()
			lleno.bg_color = Color("b88a3a")
			draw_style_box(lleno, Rect2(x0, cy - 2.0, cx - x0, 4.0))
			draw_line(Vector2(x0 + 1, cy - 1.2), Vector2(cx, cy - 1.2), Color("ecc77a"), 1.0)
		var vivo := _encima or has_focus()
		var c := Vector2(cx, cy)
		draw_circle(c + Vector2(0.5, 1.2), 5.8, Color(0, 0, 0, 0.3))
		draw_circle(c, 5.6, Color("7a5618"))
		draw_circle(c + Vector2(-0.3, -0.3), 4.8, Color("c9a24a").lightened(0.15 if vivo else 0.0))
		draw_circle(c + Vector2(-1.2, -1.3), 2.4, Color(1.0, 0.92, 0.65, 0.75))
		draw_arc(c, 5.6, 0.0, TAU, 32, C_ROJO if has_focus() else Color("4a3008"), 1.0, true)


## Los tres botones del tamaño de letra, pegados como un selector de tres partes: el elegido es papel claro con
## una raya roja debajo; los otros, cartulina. Cada uno escrito en su tamaño.
class Segmento extends Button:
	var tam := 8
	var lado := 0   # -1 el de la izquierda, 0 el del medio, 1 el de la derecha (esquinas redondas solo afuera)

	func _ready() -> void:
		flat = true
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for e in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(e, StyleBoxEmpty.new())
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			add_theme_color_override(k, Color(0, 0, 0, 0))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		toggled.connect(func(_b): queue_redraw())

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("3a2a14") if button_pressed else (Color("e4d6b0") if is_hovered() else Color("d6c7a0"))
		sb.border_color = C_ROJO if has_focus() else Color(0.24, 0.17, 0.08, 0.85)
		sb.set_border_width_all(1)
		sb.border_width_right = 1 if lado == 1 else 0
		sb.corner_radius_top_left = 4 if lado == -1 else 0
		sb.corner_radius_bottom_left = 4 if lado == -1 else 0
		sb.corner_radius_top_right = 4 if lado == 1 else 0
		sb.corner_radius_bottom_right = 4 if lado == 1 else 0
		sb.anti_aliasing = true
		draw_style_box(sb, r)
		var f: Font = Estilo.fuente(Estilo.F_UI_NEGRITA)
		if f == null:
			f = get_theme_font("font")
		var alto := f.get_height(tam)
		draw_string(f, Vector2(0, (size.y - alto) / 2.0 + f.get_ascent(tam)), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, tam,
			Color(1, 0.94, 0.8) if button_pressed else Color(C_TINTA, 0.8))


## El ▶ de probar un volumen: un triangulito de tinta en un botón redondo de papel.
class Probar extends Button:
	func _ready() -> void:
		flat = true
		custom_minimum_size = Vector2(16, 16)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for e in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(e, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var c := size / 2.0
		var vivo := is_hovered() or has_focus()
		draw_circle(c, 7.0, Color("3a2a14") if vivo else Color("d6c7a0"))
		draw_arc(c, 7.0, 0.0, TAU, 32, C_ROJO if has_focus() else Color(0.24, 0.17, 0.08, 0.85), 1.0, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-2.0, -3.5), c + Vector2(3.5, 0), c + Vector2(-2.0, 3.5)]), Color(1, 0.94, 0.8) if vivo else C_TINTA)


## Las flechas del selector ◀ ▶.
class Flecha extends Button:
	var izquierda := false

	func _ready() -> void:
		flat = true
		custom_minimum_size = Vector2(18, 18)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for e in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(e, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var c := size / 2.0
		var s := -1.0 if izquierda else 1.0
		var col := C_TINTA
		if disabled:
			col.a = 0.2
		elif is_hovered() or has_focus():
			col = C_ROJO
		draw_colored_polygon(PackedVector2Array([c + Vector2(-3.0 * s, -4.5), c + Vector2(3.5 * s, 0), c + Vector2(-3.0 * s, 4.5)]), col)
