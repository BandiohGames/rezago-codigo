extends Control
## La sombra de la carta en el secante: blanda (varias capas) y más lejos abajo, donde la hoja se levanta.

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	for k in 5:
		var a := Vector2(1.0, 1.2) + Vector2(k, k) * 0.7
		var b := Vector2(2.6, 4.2) + Vector2(k, k) * 0.7
		draw_colored_polygon(PackedVector2Array([a, Vector2(size.x, 0) + a, size + b, Vector2(0, size.y) + b]), Color(0, 0, 0, 0.07))
