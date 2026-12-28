extends Control
## El secante de escritorio: fieltro verde con borde de cuero cosido y esquineros.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")


func _draw() -> void:
	var r := Rect2(5, 5, size.x - 10.0, size.y - 10.0)
	Dibujo.caja(self, Rect2(r.position + Vector2(1.5, 2.5), r.size), Color(0, 0, 0, 0.4), 4.0)
	Dibujo.caja(self, r, Color("2c4636"), 4.0, Color("1a2a20"))
	# la carpeta de escritorio: cuero verde liso (el fieltro fotográfico "no calzaba"; demasiada
	# trama). El cuero, teñido, da un grano suave y parejo; encima, la luz de la lámpara cae de arriba a
	# la izquierda y se apaga hacia la esquina contraria.
	var piel := Estilo.textura_gris("cuero")
	if piel:
		draw_texture_rect(piel, r.grow(-1.0), true, Color("3d6b4e"))
	draw_texture_rect(Estilo.uso_cuero(), r.grow(-1.0), false)   # el roce de las manos, los rincones oscuros
	Dibujo.degradado_v(self, r.grow(-1.0), Color(1, 1, 1, 0.06), Color(0, 0, 0, 0.20))
	Dibujo.degradado_h(self, r.grow(-1.0), Color(1, 0.95, 0.8, 0.04), Color(0, 0, 0, 0.10))
	# el brillo del cuero: una franja ancha y tenue donde se refleja la lámpara. entra Y sale suave
	# (antes subía hasta su máximo y terminaba de golpe al 43 % del ancho: se veía una división vertical)
	var bx := r.position.x + r.size.x * 0.08
	var bw := r.size.x * 0.36
	Dibujo.degradado_h(self, Rect2(bx, r.position.y + 6, bw / 2.0, r.size.y - 12), Color(1, 0.98, 0.9, 0.0), Color(1, 0.98, 0.9, 0.035))
	Dibujo.degradado_h(self, Rect2(bx + bw / 2.0, r.position.y + 6, bw / 2.0, r.size.y - 12), Color(1, 0.98, 0.9, 0.035), Color(1, 0.98, 0.9, 0.0))
	var cuero := Color("5b3720")
	var foto_cuero := Estilo.textura("cuero")
	for borde in [Rect2(r.position, Vector2(r.size.x, 4)), Rect2(r.position + Vector2(0, r.size.y - 4), Vector2(r.size.x, 4)),
			Rect2(r.position, Vector2(4, r.size.y)), Rect2(r.position + Vector2(r.size.x - 4, 0), Vector2(4, r.size.y))]:
		draw_rect(borde, cuero)               # borde de cuero
		if foto_cuero:
			draw_texture_rect(foto_cuero, borde, true, Color(1.25, 1.1, 1.0, 0.9))
	draw_rect(Rect2(r.position + Vector2(0, 3), Vector2(r.size.x, 1)), Color(1, 0.8, 0.5, 0.18))
	var x := r.position.x + 6.0
	while x < r.end.x - 6.0:   # la costura
		draw_line(Vector2(x, r.position.y + 2.0), Vector2(x + 3.0, r.position.y + 2.0), Color(0.85, 0.7, 0.45, 0.5), 1.0)
		draw_line(Vector2(x, r.end.y - 2.0), Vector2(x + 3.0, r.end.y - 2.0), Color(0.85, 0.7, 0.45, 0.5), 1.0)
		x += 6.0
	for p in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var sx := 1.0 if p.x < size.x / 2.0 else -1.0
		var sy := 1.0 if p.y < size.y / 2.0 else -1.0
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(sx * 20, 0), p + Vector2(0, sy * 20)]), Color("3e2514"))
		draw_circle(p + Vector2(sx * 5.5, sy * 5.5), 1.6, Dibujo.LATON)
