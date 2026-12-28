extends Control
## La tapa de cuero (la de atrás: la libreta está abierta): su sombra, la costura, el canto biselado y el elástico.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const TAPA_BORDE := 5.0
const PESTANA := 15.0       # lo que asoman las pestañas sobre la hoja
const CANTO := 4.0          # el grosor de las hojas que asoma abajo y a la derecha
const LOMO := 12.0          # el lomo: donde la hoja se hunde hacia la costura, a la izquierda


func hoja() -> Rect2:
	return Rect2(Vector2(TAPA_BORDE + LOMO, TAPA_BORDE + PESTANA),
		size - Vector2(TAPA_BORDE * 2.0 + LOMO + CANTO, TAPA_BORDE * 2.0 + PESTANA + CANTO))

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	for k in 3:   # la sombra en el atril, blanda
		draw_rect(Rect2(Vector2(1.5 + k, 2.5 + k), size), Color(0, 0, 0, 0.13))
	var cuero := Estilo.textura("cuero")
	if cuero:
		draw_texture_rect(cuero, r, true, Color(0.6, 0.4, 0.26))
	else:
		draw_rect(r, Color("5a3a22"))
	Dibujo.degradado_v(self, r, Color(1, 0.9, 0.75, 0.06), Color(0, 0, 0, 0.22))   # luz desde arriba
	# el bisel: el canto de la tapa con luz arriba-izquierda y sombra abajo-derecha
	draw_line(Vector2(1, 1), Vector2(size.x - 1, 1), Color(1, 0.85, 0.65, 0.22), 1.0)
	draw_line(Vector2(1, 1), Vector2(1, size.y - 1), Color(1, 0.85, 0.65, 0.16), 1.0)
	draw_line(Vector2(1, size.y - 1), Vector2(size.x - 1, size.y - 1), Color(0, 0, 0, 0.45), 1.0)
	draw_line(Vector2(size.x - 1, 1), Vector2(size.x - 1, size.y - 1), Color(0, 0, 0, 0.4), 1.0)
	var c := r.grow(-2.5)
	var x := c.position.x
	var hilo := Color(0.9, 0.76, 0.52, 0.5)
	while x < c.end.x:   # la puntada de la tapa
		draw_line(Vector2(x, c.position.y), Vector2(minf(x + 2.2, c.end.x), c.position.y), hilo, 0.6)
		draw_line(Vector2(x, c.end.y), Vector2(minf(x + 2.2, c.end.x), c.end.y), hilo, 0.6)
		x += 4.0
	var y := c.position.y
	while y < c.end.y:
		draw_line(Vector2(c.position.x, y), Vector2(c.position.x, minf(y + 2.2, c.end.y)), hilo, 0.6)
		draw_line(Vector2(c.end.x, y), Vector2(c.end.x, minf(y + 2.2, c.end.y)), hilo, 0.6)
		y += 4.0
	draw_rect(r, Color(0.12, 0.06, 0.02), false, 1.0)
	# el elástico que cierra la libreta, por el borde derecho de la tapa
	var ex := size.x - 4.2
	draw_rect(Rect2(ex + 0.6, 0, 3.0, size.y), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(ex, 0, 3.0, size.y), Color("2a1a12"))
	draw_line(Vector2(ex + 0.8, 0), Vector2(ex + 0.8, size.y), Color(1, 1, 1, 0.12), 0.6)
