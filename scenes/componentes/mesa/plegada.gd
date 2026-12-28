extends Control
## La carta doblándose en tres antes de entrar al sobre: primero el tercio de abajo sube sobre el del
## medio, luego el de arriba baja encima. `p` va de 0 (hoja entera) a 2 (tira de un tercio).

var p := 0.0:
	set(v):
		p = v
		queue_redraw()
var papel := Color("e8dcc0")   # el de la carta (plantilla); el reverso es un poco más oscuro

func _cara(r: Rect2, a: float, hojas: bool) -> void:
	if r.size.y < 0.5:
		return
	var col := papel if a < PI / 2.0 else papel.darkened(0.075)
	col = col.darkened(0.10 * (1.0 - absf(cos(a))))
	draw_rect(r, col)
	draw_rect(r, Color(0.3, 0.22, 0.1, 0.35), false, 1.0)
	if hojas and a < PI / 2.0:
		var n := int(r.size.y / 6.0)
		for i in n:
			var y := r.position.y + 6.0 + i * 6.0
			draw_line(Vector2(r.position.x + 10.0, y), Vector2(r.end.x - 10.0, y), Color(0.2, 0.2, 0.25, 0.22), 1.0)

func _draw() -> void:
	var w := size.x
	var t3 := size.y / 3.0
	var a1 := clampf(p, 0.0, 1.0) * PI          # el tercio de abajo
	var a2 := clampf(p - 1.0, 0.0, 1.0) * PI    # el de arriba
	# sombra de la tira
	draw_rect(Rect2(3, t3 + 3, w, t3), Color(0, 0, 0, 0.22))
	# tercio del medio
	_cara(Rect2(0, t3, w, t3), 0.0, true)
	# tercio de abajo: bisagra en 2/3
	var h1 := t3 * cos(a1)
	var r1 := Rect2(0, 2.0 * t3, w, h1) if h1 >= 0.0 else Rect2(0, 2.0 * t3 + h1, w, -h1)
	_cara(r1, a1, true)
	# tercio de arriba: bisagra en 1/3
	var h2 := t3 * cos(a2)
	var r2 := Rect2(0, t3 - h2, w, h2) if h2 >= 0.0 else Rect2(0, t3, w, -h2)
	_cara(r2, a2, true)
