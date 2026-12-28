extends Control

const Dibujo := preload("res://scenes/componentes/dibujo.gd")


# (20-oct) Sin `_ready` que la deje en IGNORE: la mesa le pone STOP para que un clic la agrande, y ese `_ready` lo
# deshacía (el clic caía en el paño de abajo y «no pasaba nada»).

func _init() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # (20-oct) el grano del papel se repite: agrandada, estiraba su borde en rayas

func _draw() -> void:
	Dibujo.papel(self, Rect2(Vector2.ZERO, size), Color("ecd77e"), 3, "lisa", 0.45)
	# (20-oct) la cinta crece en proporción a la nota (la de 120 px de ancho es la medida base)
	var k := size.x / 120.0
	draw_set_transform(Vector2(size.x * 0.5, 0.5 * k), 0.0, Vector2(k, k))
	var cinta := PackedVector2Array([Vector2(-20, -3.5), Vector2(-18.5, -1.5), Vector2(-20.5, 0.5), Vector2(-19, 3.5),
		Vector2(20, 3.0), Vector2(18.6, 1.0), Vector2(20.4, -1.2), Vector2(19, -3.8)])
	draw_colored_polygon(cinta, Color(1, 1, 0.92, 0.38))
	draw_line(Vector2(-19, -3.4), Vector2(19, -3.6), Color(1, 1, 1, 0.35), 0.6)   # el brillo del plástico
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
