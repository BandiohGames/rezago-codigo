extends Control
## La esquina de abajo de la hoja: al pasarle el mouse se dobla (invita a pasar la página); al tocarla, se pasa.

signal pulsada
var doblez := 0.0:
	set(v):
		doblez = v
		queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = tr("Pasar la hoja")
	mouse_entered.connect(func(): create_tween().tween_property(self, "doblez", 1.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	mouse_exited.connect(func(): create_tween().tween_property(self, "doblez", 0.0, 0.18))

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		pulsada.emit()
		accept_event()

func _draw() -> void:
	var s := 7.0 + 11.0 * doblez
	var c := size
	# debajo, la hoja siguiente (un poco en sombra); encima, la punta doblada con su reverso
	draw_colored_polygon(PackedVector2Array([c - Vector2(s, 0), c - Vector2(0, s), c]), Color("ddd0ad"))
	draw_colored_polygon(PackedVector2Array([c - Vector2(s, 0) + Vector2(1.2, 0.8), c - Vector2(0, s) + Vector2(1.2, 0.8), c - Vector2(s, s) + Vector2(1.6, 1.6)]), Color(0, 0, 0, 0.18))
	var pts := PackedVector2Array([c - Vector2(s, 0), c - Vector2(0, s), c - Vector2(s, s)])
	draw_polygon(pts, PackedColorArray([Color("e9dcb8"), Color("e9dcb8"), Color("f8f0da")]))
	draw_line(c - Vector2(s, 0), c - Vector2(0, s), Color(0.35, 0.25, 0.12, 0.35), 0.7)
