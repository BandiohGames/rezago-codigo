extends Control
## EL ATRIL: donde se abren las herramientas de consulta (libreta, mapa, guía, archivador y
## fundamento) AL LADO de la carta, no encima. Es la lección de Papers, Please: el reglamento se
## consulta en la misma mesa que los documentos. Mientras está abierto, el escritorio corre el secante
## (con la carta) hacia la izquierda; el atril tapa las bandejas, que no se usan mientras se consulta.
##
## No oscurece nada ni se cierra al hacer clic fuera: la carta sigue a la mano (se puede leer, marcar
## y pasar la lupa con la libreta abierta). Arriba, pestañas de cartón para cambiar de herramienta sin
## cerrarlo; la X (o Esc) lo cierra.
##
##   var a := Atril.new([{"id": "libreta", "texto": "LIBRETA"}, …])
##   add_child(a);  a.mostrar("libreta", contenido)

signal pestana(cual: String)
signal cerrar_pedido

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")

const AREA := Rect2(362, 22, 274, 300)         # dónde va, en el escritorio (640×360)
const ALTO_PESTANA := 15.0
const CONTENIDO := Rect2(6, ALTO_PESTANA + 4.0, 262, 275)   # el hueco para la herramienta

var actual := ""
var _pestanas: Array = []          # [{id, texto}]
var _botones: Dictionary = {}      # id -> Pestana
var _contenido: Control = null
var _hueco: Control
var _saliendo := false


## Una pestaña de cartón: la elegida es clara y se funde con el tablero; las otras, más oscuras y bajas.
## (Un Control y no un Button: el botón crecía para que le cupiera el texto y tapaba la herramienta.)
class Pestana extends Control:
	signal presionada
	var texto := ""
	var _encima := false
	var _lbl: Label
	var elegida := false:
		set(v):
			elegida = v
			queue_redraw()
			if _lbl:
				_lbl.add_theme_color_override("font_color", Color("3a2808") if v else Color("4a3a1c"))
				_lbl.position.y = 1.0 if v else 2.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		clip_contents = true
		_lbl = Label.new()
		_lbl.text = texto
		_lbl.size = size
		_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lbl.add_theme_stylebox_override("normal", StyleBoxEmpty.new())   # sin márgenes del tema
		_lbl.clip_text = true
		Estilo.poner_fuente(_lbl, Estilo.F_MAQUINA, 7)
		add_child(_lbl)
		_lbl.size = size
		elegida = elegida
		mouse_entered.connect(func():
			_encima = true
			queue_redraw())
		mouse_exited.connect(func():
			_encima = false
			queue_redraw())

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if not elegida:
				Audio.play("papel_tap", 0.0, 0.05)
			presionada.emit()
			accept_event()

	func _draw() -> void:
		# (Esteban: «se ven como una pieza aparte»): son pestañas del MISMO tablero de madera; la elegida
		# baja y se funde con él (tapa su canto), las otras quedan detrás, más oscuras. El nombre, en una etiqueta de
		# papel calzada en la madera.
		var t := Dibujo.pestana(self, size.x, size.y, Color("4a3220") if elegida else Color("33241a"), elegida,
			1.0 if _encima else 0.0, 1.0, Color("1e1209"))
		var et := Rect2(t.position + Vector2(2.5, 2.5), t.size - Vector2(5.0, 4.0 if elegida else 3.0))
		draw_rect(Rect2(et.position + Vector2(0.5, 0.6), et.size), Color(0, 0, 0, 0.35))
		draw_rect(et, Color("e9dcb8") if elegida else Color("b9a983"))
		t = et
		if _lbl:   # el texto, centrado en la parte que se ve
			_lbl.position = t.position
			_lbl.size = t.size


func _init(pestanas: Array) -> void:
	_pestanas = pestanas
	position = AREA.position
	size = AREA.size
	mouse_filter = Control.MOUSE_FILTER_STOP   # lo de abajo (las bandejas) no recibe clics
	var x := 4.0
	# cada pestaña, del ancho de su palabra (que FUNDAMENTO quepa entera); si no alcanza, se aprietan
	var f := Estilo.fuente(Estilo.F_MAQUINA)
	var anchos: Array = pestanas.map(func(p): return 18.0 + (f.get_string_size(str(p["texto"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x if f else 5.5 * str(p["texto"]).length()))
	var k := minf(1.0, (size.x - 28.0) / maxf(anchos.reduce(func(a, w): return a + w, 0.0), 1.0))
	for i in pestanas.size():
		var p: Dictionary = pestanas[i]
		var ancho: float = anchos[i] * k
		var b := Pestana.new()
		b.texto = str(p["texto"])
		b.position = Vector2(x, 2)
		b.size = Vector2(ancho - 2.0, ALTO_PESTANA)
		b.presionada.connect(func(): pestana.emit(str(p["id"])))
		b.tooltip_text = str(p.get("ayuda", ""))
		add_child(b)
		_botones[str(p["id"])] = b
		x += ancho
	var equis := BotonObjeto.new()
	equis.tipo = "equis"
	equis.position = Vector2(size.x - 19, 2)
	equis.size = Vector2(15, 14)
	equis.tooltip_text = tr("Cerrar (Esc)")
	equis.pressed.connect(func(): cerrar_pedido.emit())
	add_child(equis)
	_hueco = Control.new()
	_hueco.position = CONTENIDO.position
	_hueco.size = CONTENIDO.size
	_hueco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hueco)


## Al abrirse entra desde la derecha (de donde están las bandejas), con un mínimo de rebote.
func _ready() -> void:
	var x0 := position.x
	position.x = x0 + 40.0
	# Entra opaco (sin fundido): así tapa los íconos de la columna en vez de dejarlos trasluciendo
	var tw := create_tween()
	tw.tween_property(self, "position:x", x0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## El tablero del atril: madera oscura con un borde de latón; abajo, el reborde donde se apoya el papel.
## La luz viene de arriba a la izquierda (la ventana): el canto de la izquierda se ve más claro.
func _draw() -> void:
	var r := Rect2(0, ALTO_PESTANA + 1.0, size.x, size.y - ALTO_PESTANA - 1.0)
	Dibujo.caja(self, Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.45), 4.0)   # sombra sobre la mesa
	Dibujo.caja(self, r, Color("4a3220"), 4.0, Color("1e1209"), 1, 3.0)
	Dibujo.degradado_h(self, Rect2(r.position + Vector2(1, 1), Vector2(10, r.size.y - 2)), Color(1, 0.85, 0.6, 0.12), Color(1, 0.85, 0.6, 0.0))
	draw_rect(Rect2(r.position + Vector2(3, 3), r.size - Vector2(6, 6)), Color("2a1b10"))   # el fondo, detrás del papel
	var reborde := Rect2(r.position.x + 2, r.end.y - 7, r.size.x - 4, 6)
	Dibujo.caja(self, reborde, Color("6b4a2a"), 2.0, Color("2e1a0c"))
	draw_line(reborde.position + Vector2(2, 1), Vector2(reborde.end.x - 2, reborde.position.y + 1), Color(1, 0.85, 0.6, 0.3), 1.0)


## Pone `contenido` en el atril (reemplaza al anterior, que se va). `en_viaje`: la interfaz todavía viene en camino
## (el traslado la trae desde la columna y la abre, ver `traslado.gd`); queda anotada y llega con `recibir`.
func mostrar(cual: String, contenido: Control, en_viaje: bool = false) -> void:
	actual = cual
	for id in _botones:
		_botones[id].elegida = id == cual
	if _contenido != null and is_instance_valid(_contenido) and _contenido.get_parent() == _hueco:
		_contenido.queue_free()
	_contenido = contenido
	if en_viaje:
		return
	contenido.position = Vector2.ZERO
	contenido.size = _hueco.size
	_hueco.add_child(contenido)
	contenido.size = _hueco.size
	if is_inside_tree():
		contenido.modulate.a = 0.0
		contenido.position.y = 6.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(contenido, "modulate:a", 1.0, 0.12)
		tw.tween_property(contenido, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## La interfaz que llegó con el traslado: entra al hueco tal cual (ya se vio abrirse).
func recibir(contenido: Control) -> void:
	if contenido != _contenido or not is_instance_valid(contenido):
		if is_instance_valid(contenido):
			contenido.queue_free()
		return
	contenido.position = Vector2.ZERO
	contenido.size = _hueco.size
	_hueco.add_child(contenido)
	contenido.size = _hueco.size


## Saca la interfaz del atril (para que el traslado la cierre y la lleve a su lugar). Devuelve null si no hay.
func soltar_contenido() -> Control:
	var c := _contenido
	_contenido = null
	if c == null or not is_instance_valid(c):
		return null
	if c.get_parent() == _hueco:
		_hueco.remove_child(c)
	return c


func contenido_actual() -> Control:
	return _contenido


func tiene(cual: String) -> bool:
	return _botones.has(cual)


## Se va hacia la derecha y se libera. Desde ya no recibe clics.
func salir() -> void:
	if _saliendo:
		return
	_saliendo = true
	propagate_call("set_mouse_filter", [Control.MOUSE_FILTER_IGNORE])
	if not is_inside_tree():
		queue_free()
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position:x", position.x + 30.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, 0.14)
	tw.chain().tween_callback(queue_free)
