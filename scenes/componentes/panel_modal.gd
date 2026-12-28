extends Control
## Ventana superpuesta sobre el escritorio: velo oscuro + caja con título y botón de cerrar.
## Se cierra con la X, con clic en el velo o con Esc (lo maneja el escritorio).
##
##   var p := PanelModal.new("Libreta", contenido, Vector2(560, 300))
##   add_child(p)

signal cerrado

const BASE := Vector2(640, 360)
const Estilo := preload("res://scenes/componentes/estilo.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")

var _velo: ColorRect
var _caja: PanelContainer
var _saliendo := false
var _tam := Vector2.ZERO
var _titulo: Label
## (PROPUESTA_TRANSICIONES.md X-D) de dónde sale: la ventana nace del objeto que se tocó (la lata, el teléfono)
## y vuelve a él al cerrarse. Vacío = como siempre, al centro.
var origen := Rect2()


func _init(titulo: String, contenido: Control, tam: Vector2 = Vector2(560, 300)) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.55)
	velo.position = Vector2.ZERO
	velo.size = BASE
	velo.gui_input.connect(_on_velo_input)
	add_child(velo)
	_velo = velo

	_tam = tam
	var caja := PanelContainer.new()
	caja.position = ((BASE - tam) / 2.0).floor()
	caja.size = tam
	_caja = caja
	# (lo aprendido en la tienda): una TABLA de madera barnizada con esquineras de bronce, no una
	# caja con borde dorado; el título, grabado en una placa de latón (ver `_dibujar`)
	var sb := StyleBoxEmpty.new()
	sb.set_content_margin_all(9)
	caja.add_theme_stylebox_override("panel", sb)
	caja.draw.connect(_dibujar)
	add_child(caja)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	caja.add_child(vb)

	var barra := HBoxContainer.new()
	vb.add_child(barra)
	var t := Label.new()
	t.text = titulo
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_color_override("font_color", Color("3a2808"))
	t.add_theme_color_override("font_shadow_color", Color(1, 0.95, 0.7, 0.5))
	t.add_theme_constant_override("shadow_offset_x", 0)
	t.add_theme_constant_override("shadow_offset_y", 1)
	var margen := StyleBoxEmpty.new()
	margen.content_margin_left = 7
	t.add_theme_stylebox_override("normal", margen)
	Estilo.poner_fuente(t, Estilo.F_MAQUINA, 9)
	barra.add_child(t)
	_titulo = t
	var x := BotonObjeto.new()
	x.tipo = "equis"
	x.custom_minimum_size = Vector2(16, 16)
	x.pressed.connect(cerrar)
	barra.add_child(x)

	contenido.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(contenido)



## Cambia el título de la ventana (al cambiar de idioma con ella abierta).
func titular(texto: String) -> void:
	if _titulo:
		_titulo.text = texto
		_caja.queue_redraw()


## La tabla y la placa del título (se dibujan en la caja, detrás de su contenido).
func _dibujar() -> void:
	Dibujo.tabla(_caja, Rect2(Vector2.ZERO, _caja.size))
	if _titulo and _titulo.text != "":
		var f := _titulo.get_theme_font("font")
		var ancho := f.get_string_size(_titulo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _titulo.get_theme_font_size("font_size")).x if f else 80.0
		var pos := _titulo.get_global_rect().position - _caja.get_global_rect().position
		pos /= _caja.scale
		Dibujo.laton(_caja, Rect2(pos + Vector2(0, -1), Vector2(ancho + 14.0, _titulo.size.y + 2.0)), 2.0)

## Al abrirse: el velo se oscurece y la ventana sube un poco mientras aparece (como un papel que se
## pone delante), con un mínimo de rebote.
func _ready() -> void:
	# si algo pidió más alto mientras se armaba (un texto sin ancho todavía), vuelve al tamaño pedido
	_ajustar_caja.call_deferred()
	var destino := _caja.position
	_caja.pivot_offset = _caja.size / 2.0
	if origen.size != Vector2.ZERO and not Ajustes.reducir_movimiento:
		# crece desde el objeto: sale de su centro, del tamaño del objeto, y se abre hasta su lugar con un rebote
		_caja.position = origen.get_center() - _caja.size / 2.0
		_caja.scale = Vector2.ONE * clampf(origen.size.x / _caja.size.x, 0.08, 0.5)
		_caja.modulate.a = 0.0
		_velo.modulate.a = 0.0
		var tw0 := create_tween().set_parallel(true)
		tw0.tween_property(_velo, "modulate:a", 1.0, 0.25)
		tw0.tween_property(_caja, "modulate:a", 1.0, 0.1)
		tw0.tween_property(_caja, "position", destino, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw0.tween_property(_caja, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	_caja.position = destino + Vector2(0, 10)
	_caja.scale = Vector2(0.97, 0.97)
	_caja.modulate.a = 0.0
	_velo.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_velo, "modulate:a", 1.0, 0.16)
	tw.tween_property(_caja, "modulate:a", 1.0, 0.12)
	tw.tween_property(_caja, "position", destino, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_caja, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_velo_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		cerrar()


func cerrar() -> void:
	if _saliendo:
		return
	cerrado.emit()
	salir()


## Se va (baja un poco y se desvanece) y se libera. Desde ya no recibe clics.
func salir() -> void:
	if _saliendo:
		return
	_saliendo = true
	propagate_call("set_mouse_filter", [Control.MOUSE_FILTER_IGNORE])
	if not is_inside_tree():
		queue_free()
		return
	var tw := create_tween().set_parallel(true)
	if origen.size != Vector2.ZERO and not Ajustes.reducir_movimiento:   # vuelve a meterse en el objeto
		tw.tween_property(_velo, "modulate:a", 0.0, 0.22)
		tw.tween_property(_caja, "position", origen.get_center() - _caja.size / 2.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(_caja, "scale", Vector2.ONE * clampf(origen.size.x / _caja.size.x, 0.08, 0.5), 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(_caja, "modulate:a", 0.0, 0.1).set_delay(0.18)
		tw.chain().tween_callback(queue_free)
		return
	tw.tween_property(_velo, "modulate:a", 0.0, 0.14)
	tw.tween_property(_caja, "modulate:a", 0.0, 0.12)
	tw.tween_property(_caja, "position:y", _caja.position.y + 8.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(queue_free)


## La caja vuelve al tamaño pedido (o al mínimo de su contenido, si es mayor), centrada.
func _ajustar_caja() -> void:
	if _caja == null:
		return
	var t := _tam.max(_caja.get_combined_minimum_size())
	_caja.size = t
	_caja.position = ((BASE - t) / 2.0).floor()
	_caja.pivot_offset = t / 2.0
