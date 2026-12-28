extends Control
## Los dobleces de la carta (venía doblada en tres dentro del sobre): el valle con su sombra y el lomo con
## luz, apenas. Van BAJO el texto y bajan con la hoja al hacer scroll.

const Dibujo := preload("res://scenes/componentes/dibujo.gd")


func _draw() -> void:
	var s := size
	for f in [1.0 / 3.0, 2.0 / 3.0]:
		var y: float = s.y * f
		Dibujo.degradado_v(self, Rect2(0, y - 5, s.x, 5), Color(0.3, 0.22, 0.1, 0.0), Color(0.3, 0.22, 0.1, 0.06))
		draw_line(Vector2(0, y), Vector2(s.x, y + 0.6), Color(0.3, 0.22, 0.1, 0.10), 1.0)
		draw_line(Vector2(0, y + 1.0), Vector2(s.x, y + 1.6), Color(1, 1, 1, 0.22), 1.0)
		Dibujo.degradado_v(self, Rect2(0, y + 1.5, s.x, 6), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.0))
