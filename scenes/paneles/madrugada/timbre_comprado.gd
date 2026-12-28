extends Control
## El timbre de goma COMPRADO: tinta roja, doble marco.

const Estilo := preload("res://scenes/componentes/estilo.gd")


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var tinta := Color(0.72, 0.1, 0.08, 0.88)
	draw_rect(r, Color(1, 0.95, 0.9, 0.18))
	draw_rect(r, tinta, false, 1.4)
	draw_rect(r.grow(-2.2), Color(tinta, 0.7), false, 0.6)
	var f := Estilo.fuente(Estilo.F_MAQUINA)
	for d in [Vector2.ZERO, Vector2(0.35, 0)]:   # el peso de la tinta
		draw_string(f, Vector2(0, size.y / 2.0 + size.y * 0.18) + d, tr("COMPRADO"), HORIZONTAL_ALIGNMENT_CENTER, size.x, int(clampf(size.y * 0.5, 6.0, 8.0)), tinta)
