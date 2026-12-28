extends Control
## UNA CARTA LEÍDA EN GRANDE (auditoría 17-oct, A-23): sin marco de ventana ni barra de título. Una hoja de papel de verdad,
## un poco torcida, con su sombra y sus dobleces, sobre la mesa oscurecida. La textura del papel es parte de la hoja: si el
## texto es largo y se desplaza con la rueda, el papel se mueve con él (no queda quieta detrás). Se cierra con un clic fuera
## de la hoja, clic derecho o Esc.
##
## Lo usa la carta de Eliseo para la Rosa (el sobrecito de la última noche).

signal cerrado

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")

const HOJA := Vector2(318, 330)          # el tamaño de la hoja a la vista
const MARGEN := Vector2(26.0, 24.0)      # lo que se deja libre dentro del papel

var texto := ""
var letra := ""
var plantilla := ""
var semilla := 0

var _hoja: Control          # la hoja que se ve (con su sombra y su torcedura)
var _scroll: ScrollContainer
var _mas: Label
var _saliendo := false


func _ready() -> void:
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	_hoja = Control.new()
	_hoja.size = HOJA
	_hoja.position = (size - HOJA) / 2.0
	_hoja.pivot_offset = HOJA / 2.0
	_hoja.rotation = -0.014
	_hoja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hoja.draw.connect(_dibujar_sombra)
	add_child(_hoja)

	_scroll = ScrollContainer.new()
	_scroll.size = HOJA
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.clip_contents = true
	_hoja.add_child(_scroll)
	_scroll.get_v_scroll_bar().modulate.a = 0.0   # sin barra: se desliza con la rueda y el «▾» avisa que hay más

	var papel := Papel.new()
	papel.plantilla = plantilla
	papel.semilla = semilla
	papel.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # el grano se repite (si no, estira su borde y salen rayas)
	papel.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(papel)

	var t := RichTextLabel.new()
	t.bbcode_enabled = false
	t.fit_content = true
	t.scroll_active = false
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = MARGEN
	t.size.x = HOJA.x - MARGEN.x * 2.0
	t.add_theme_color_override("default_color", Color(Estilo.tinta(letra)))
	t.add_theme_constant_override("line_separation", 2)
	var ruta := Estilo.fuente_de_letra(letra)
	# la letra se achica hasta que cabe entera (sin scroll); solo si no cabe ni así, se desliza
	var tam := Ajustes.tam(12)
	var f := Estilo.fuente(ruta)
	while f and tam > 9 and f.get_multiline_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, t.size.x - 4.0, tam).y > HOJA.y - MARGEN.y * 2.0:
		tam -= 1
	Estilo.poner_fuente(t, ruta, tam)
	t.text = texto
	papel.add_child(t)
	await get_tree().process_frame
	var alto := maxf(HOJA.y, t.get_content_height() + MARGEN.y * 2.0)
	papel.custom_minimum_size = Vector2(HOJA.x, alto)
	papel.size = Vector2(HOJA.x, alto)

	_mas = Label.new()
	_mas.text = "▾"
	_mas.add_theme_color_override("font_color", Color("5a4a2a"))
	_mas.position = Vector2(HOJA.x / 2.0 - 4.0, HOJA.y - 16.0)
	_mas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hoja.add_child(_mas)
	_scroll.get_v_scroll_bar().value_changed.connect(func(_v): _actualizar_mas())
	_actualizar_mas.call_deferred()

	modulate.a = 0.0
	_hoja.scale = Vector2(0.96, 0.96)
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0, 0.22)
	tw.tween_property(_hoja, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _actualizar_mas() -> void:
	var b := _scroll.get_v_scroll_bar()
	_mas.visible = b.max_value > b.page + 2.0 and b.value < b.max_value - b.page - 2.0


## La mesa oscurecida y la sombra de la hoja (blanda, corrida hacia abajo a la derecha).
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.015, 0.01, 0.62))


func _dibujar_sombra() -> void:
	for k in 5:
		_hoja.draw_rect(Rect2(Vector2(2.0 + k * 1.4, 3.0 + k * 1.8), HOJA), Color(0, 0, 0, 0.16 - k * 0.028))


func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		salir()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_LEFT and not _hoja_global().has_point(ev.global_position):
			accept_event()
			salir()


func _hoja_global() -> Rect2:
	return Rect2(_hoja.global_position, HOJA)


func salir() -> void:
	if _saliendo:
		return
	_saliendo = true
	Audio.play("papel", -8.0, 0.1)
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 0.0, 0.18)
	tw.tween_property(_hoja, "scale", Vector2(0.97, 0.97), 0.18)
	tw.chain().tween_callback(func():
		cerrado.emit()
		queue_free())


## El papel: el color de su plantilla con grano, la luz de la lámpara y dos dobleces. Es hijo del scroll, así que se
## mueve con el texto.
class Papel extends Control:
	var plantilla := ""
	var semilla := 0

	func _draw() -> void:
		var color: Color = Estilo.plantilla(plantilla)["papel"]
		Dibujo.papel(self, Rect2(Vector2.ZERO, size), color, semilla % 97, "lisa", 0.4)
		for k: int in [1, 2]:   # los dobleces de haber venido en un sobre
			var y := size.y * k / 3.0
			draw_line(Vector2(2, y), Vector2(size.x - 2, y), Color(0, 0, 0, 0.07), 1.0)
			draw_line(Vector2(2, y + 1), Vector2(size.x - 2, y + 1), Color(1, 1, 1, 0.14), 1.0)
