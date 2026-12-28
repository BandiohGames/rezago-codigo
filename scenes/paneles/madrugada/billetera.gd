extends Control
## La billetera de cuero, cerrada, sobre el mostrador, y metido debajo un papelito con la cuenta de lo que
## queda (a mano): el saldo siempre a la vista y apoyado en algo.

const Estilo := preload("res://scenes/componentes/estilo.gd")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	# el papelito (debajo): sale por la derecha de la billetera
	draw_set_transform(Vector2(88, 22), 0.035, Vector2.ONE)
	var r := Rect2(Vector2(-52, -14), Vector2(100, 28))
	draw_rect(Rect2(r.position + Vector2(1.5, 2), r.size), Color(0, 0, 0, 0.3))
	draw_rect(r, Color("f2ead6"))
	var g := Estilo.grano_papel()
	if g:
		draw_texture_rect(g, r, true)
	draw_line(Vector2(r.position.x + 30, r.position.y + 21), Vector2(r.end.x - 4, r.position.y + 21), Color(0.45, 0.6, 0.8, 0.35), 0.8)
	var f := Estilo.fuente(Estilo.F_MAQUINA)
	draw_string(f, Vector2(r.position.x + 34, r.position.y + 6), tr("TE QUEDA"), HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color(0.25, 0.18, 0.1, 0.65))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# la billetera, encima
	var m := Estilo.objeto("billetera")
	if m:   # encima del canto izquierdo del papelito, como si lo apretara contra el mostrador
		var t := m.get_size() * 0.5 * 1.2
		draw_texture_rect(m, Rect2(Vector2(16, size.y - t.y - 4), t), false)
