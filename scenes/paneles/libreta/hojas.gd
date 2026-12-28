extends Control
## Las hojas: el canto (varias hojas que asoman, cada una un pelito corrida), la hoja de arriba con su papel, y el
## lomo, donde el papel se curva y se hunde hacia la costura.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const C_PAPEL := Color("f5ecd2")
const CANTO := 4.0          # el grosor de las hojas que asoma abajo y a la derecha
const LOMO := 12.0          # el lomo: donde la hoja se hunde hacia la costura, a la izquierda
const Libro := preload("res://scenes/paneles/libreta/libro.gd")


func _draw() -> void:
	var h: Rect2 = (get_parent() as Libro).hoja()
	for k in 6:   # de la de más abajo a la de arriba
		var o := CANTO * (1.0 - k / 5.0)
		var rr := Rect2(h.position, h.size + Vector2(o, o))
		draw_rect(rr, Color("e6dab8").darkened(0.035 * (5 - k)))
		draw_line(Vector2(rr.position.x, rr.end.y), rr.end, Color(0.35, 0.27, 0.15, 0.3), 0.5)
		draw_line(Vector2(rr.end.x, rr.position.y), rr.end, Color(0.35, 0.27, 0.15, 0.3), 0.5)
	Dibujo.degradado_v(self, h, C_PAPEL, Color("ece0bf"))
	draw_texture_rect(Estilo.grano_papel(), h, true, Color(1, 1, 1, 0.5))
	# el lomo: del cuero oscuro al papel, el pliegue y el hilo de la encuadernación
	var lomo := Rect2(h.position.x - LOMO, h.position.y - 2.0, LOMO, h.size.y + CANTO + 2.0)
	Dibujo.degradado_h(self, lomo, Color(0.18, 0.1, 0.05, 0.95), Color("d9cba4"))
	Dibujo.degradado_h(self, Rect2(h.position.x, h.position.y, 16.0, h.size.y), Color(0.3, 0.2, 0.1, 0.3), Color(0.3, 0.2, 0.1, 0.0))
	draw_line(Vector2(h.position.x + 9.0, h.position.y), Vector2(h.position.x + 9.0, h.end.y), Color(1, 1, 1, 0.22), 1.2)   # donde la hoja se levanta
	var hx := h.position.x - LOMO * 0.3
	var yy := h.position.y + 8.0
	while yy < h.end.y - 8.0:   # las puntadas del cuadernillo, en el pliegue
		draw_line(Vector2(hx, yy), Vector2(hx, yy + 6.0), Color(0.93, 0.89, 0.8, 0.9), 1.0)
		draw_circle(Vector2(hx, yy - 0.4), 0.8, Color(0.15, 0.08, 0.04, 0.8))
		draw_circle(Vector2(hx, yy + 6.4), 0.8, Color(0.15, 0.08, 0.04, 0.8))
		yy += 16.0
	# un poco de caída de luz hacia abajo-derecha (la hoja no es una lámina plana pareja)
	Dibujo.degradado_v(self, Rect2(h.position.x, h.end.y - 40.0, h.size.x, 40.0), Color(0, 0, 0, 0), Color(0.3, 0.2, 0.1, 0.07))
	draw_rect(h, Color(0.35, 0.28, 0.16, 0.35), false, 0.6)
