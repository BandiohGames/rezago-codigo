extends Control
## La luz de la lámpara sobre la hoja (quieta: es la luz, no el papel): claro arriba a la izquierda, tibio y
## más oscuro abajo a la derecha. Lo mismo que el papelito de la Nena y la boleta.

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]),
		PackedColorArray([Color(1, 0.97, 0.88, 0.10), Color(0.35, 0.22, 0.08, 0.04), Color(0.35, 0.22, 0.08, 0.16), Color(0.35, 0.22, 0.08, 0.07)]))
