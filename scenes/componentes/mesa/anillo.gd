extends Control
## El anillo que se llena mientras mantienes el sello sobre la cera.

var progreso := 0.0:
	set(v):
		progreso = v
		queue_redraw()

func _draw() -> void:
	if progreso <= 0.0:
		return
	var c := size / 2.0
	draw_arc(c, 17.0, -PI / 2.0, -PI / 2.0 + TAU * progreso, 32, Color(1, 0.92, 0.6, 0.85), 2.0)
