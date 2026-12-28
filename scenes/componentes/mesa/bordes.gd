extends Control
## Sombra suave en los bordes de la carta (sin rayas: una hoja lisa se lee mejor).

const Dibujo := preload("res://scenes/componentes/dibujo.gd")


func _draw() -> void:
	var t := Color(0.4, 0.28, 0.1, 0.12)
	var c := Color(t.r, t.g, t.b, 0.0)
	Dibujo.degradado_h(self, Rect2(0, 0, 9, size.y), t, c)
	Dibujo.degradado_h(self, Rect2(size.x - 9, 0, 9, size.y), c, t)
	Dibujo.degradado_v(self, Rect2(0, 0, size.x, 6), t, c)
	Dibujo.degradado_v(self, Rect2(0, size.y - 6, size.x, 6), c, t)
