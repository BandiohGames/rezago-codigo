extends Control
## El lápiz, al pie de la libreta: un hexágono amarillo de verdad (tres caras a la vista, con su luz), la punta
## tajada con el borde de pintura ondulado, la virola y la goma. Tiene física: al pasar la hoja rueda de cara en
## cara y se asienta en una plana (un hexágono no se queda en la arista).

const Estilo := preload("res://scenes/componentes/estilo.gd")


const LARGO := 128.0
const R := 3.8
var phi := 0.0
var vphi := 0.0
var y0 := 0.0

func _ready() -> void:
	size = Vector2(LARGO + 18.0, R * 2.0 + 10.0)
	pivot_offset = Vector2(size.x * 0.5, size.y * 0.5)
	rotation = -0.035

func empujar(fuerza: float) -> void:
	vphi += fuerza

func _process(d: float) -> void:
	# en cada cara plana hay un pozo (cada 60°); además, un resorte suave lo devuelve a su sitio
	var torque := -14.0 * sin(6.0 * phi) - 2.0 * phi - 4.0 * vphi
	vphi += torque * d
	phi += vphi * d
	position.y = y0 + phi * R * 0.8
	if absf(vphi) > 0.001 or absf(phi) > 0.001:
		queue_redraw()

func _draw() -> void:
	var cy := size.y * 0.5
	var x0 := 3.0
	var xg := x0 + 7.0          # fin de la goma
	var xv := xg + 7.0          # fin de la virola
	var xb := x0 + LARGO        # fin del cuerpo pintado
	var tip := xb + 13.0
	for k in 3:   # la sombra, blanda, en la mesa
		draw_rect(Rect2(x0 + 2.0, cy + R - 1.0 + k * 0.9, tip - x0 - 4.0, 2.6), Color(0, 0, 0, 0.09))
	# las caras del hexágono que se ven, según cuánto rodó
	var caras: Array = []
	for k in 6:
		var a0 := phi + k * PI / 3.0
		var a1 := a0 + PI / 3.0
		var m := a0 + PI / 6.0
		if sin(m) <= 0.02:
			continue
		var ya := cy - R * cos(a0)
		var yb := cy - R * cos(a1)
		var luz := clampf(cos(m) * 0.55 + sin(m) * 0.8, 0.0, 1.0)
		caras.append([minf(ya, yb), maxf(ya, yb), luz, sin(m)])
	for c in caras:
		var col := Color("e8b230").darkened(0.42 * (1.0 - c[2])).lightened(0.12 * c[2] * c[2])
		draw_rect(Rect2(xv, c[0], xb - xv, c[1] - c[0]), col)
		draw_line(Vector2(xv, c[0]), Vector2(xb, c[0]), Color(0.45, 0.3, 0.05, 0.35), 0.4)
		# la punta: cada cara termina en una lengüeta de pintura (el borde ondulado del tajado)
	var ymin := cy - R
	var ymax := cy + R
	draw_colored_polygon(PackedVector2Array([Vector2(xb, ymin), Vector2(tip, cy), Vector2(xb, ymax)]), Color("e0bb86"))
	for g in 3:   # la veta de la madera
		var yy := cy + (g - 1) * R * 0.5
		draw_line(Vector2(xb + 2.0, yy), Vector2(tip - 5.0, lerpf(yy, cy, 0.7)), Color(0.6, 0.42, 0.22, 0.4), 0.4)
	for c in caras:
		var col2 := Color("e8b230").darkened(0.42 * (1.0 - c[2]))
		draw_colored_polygon(PackedVector2Array([Vector2(xb - 0.2, c[0]), Vector2(xb + 3.2, (c[0] + c[1]) * 0.5), Vector2(xb - 0.2, c[1])]), col2)
	draw_colored_polygon(PackedVector2Array([Vector2(tip - 5.0, cy - 1.25), Vector2(tip, cy), Vector2(tip - 5.0, cy + 1.25)]), Color("34343a"))
	draw_line(Vector2(tip - 4.6, cy - 0.5), Vector2(tip - 0.6, cy), Color(1, 1, 1, 0.35), 0.4)
	# la marca, impresa en UNA cara (la de arriba cuando el lápiz está quieto): gira con ella, se angosta al
	# ponerse de canto y desaparece cuando esa cara se va por debajo
	var fm := Estilo.fuente(Estilo.F_MAQUINA)
	var am0 := phi + PI / 3.0
	var am1 := am0 + PI / 3.0
	var vis := sin(phi + PI * 0.5)
	if fm and vis > 0.1:
		var ya := cy - R * cos(am0)
		var yb := cy - R * cos(am1)
		var esc := clampf((yb - ya) / R, 0.05, 1.0)
		draw_set_transform(Vector2(xv + 16.0, (ya + yb) * 0.5), 0.0, Vector2(1.0, esc))
		draw_string(fm, Vector2(0, 1.7), tr("FABER  Nº2  HB"), HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color(0.22, 0.15, 0.03, 0.75 * clampf((vis - 0.1) * 2.5, 0.0, 1.0)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# la virola: un cilindro de metal un pelito más grueso que el lápiz, con brillo, sus anillos y el remache
	var rv := R + 0.5
	_cilindro(xg, xv, cy, rv, Color("b8b49e"), 0.55)
	for k in 3:   # los anillos estampados (sombra y luz)
		var xa := xg + 1.6 + k * 1.9
		draw_line(Vector2(xa, cy - rv), Vector2(xa, cy + rv), Color(0.3, 0.28, 0.2, 0.55), 0.5)
		draw_line(Vector2(xa + 0.6, cy - rv), Vector2(xa + 0.6, cy + rv), Color(1, 1, 1, 0.3), 0.4)
	draw_line(Vector2(xg, cy - rv), Vector2(xg, cy + rv), Color(0.25, 0.22, 0.15, 0.7), 0.6)
	draw_line(Vector2(xv, cy - rv), Vector2(xv, cy + rv), Color(0.25, 0.22, 0.15, 0.7), 0.6)
	for k in 4:   # los remaches: giran con el lápiz (aparecen arriba, pasan por el frente y se van)
		var a := phi + k * PI * 0.5 + 0.4
		if sin(a) <= 0.1:
			continue
		var yr := cy - rv * cos(a)
		draw_circle(Vector2(xg + 5.2, yr), 0.75 * sin(a), Color(0.25, 0.22, 0.15, 0.8))
		draw_circle(Vector2(xg + 5.0, yr - 0.3), 0.35 * sin(a), Color(1, 1, 1, 0.55))
	# la goma: un cilindro rosado, la punta redondeada y gastada, con la marca del molde que gira
	_cilindro(x0 + 1.5, xg, cy, R - 0.1, Color("d07a72"), 0.3)
	var tapa := PackedVector2Array()
	for k in 13:
		var a := -PI * 0.5 + k * PI / 12.0
		tapa.append(Vector2(x0 + 1.5 - 1.8 * cos(a), cy + (R - 0.1) * sin(a)))
	draw_colored_polygon(tapa, Color("c06a62"))
	draw_line(Vector2(x0 + 0.6, cy - R * 0.4), Vector2(x0 + 0.4, cy + R * 0.2), Color(1, 0.85, 0.8, 0.25), 0.6)
	var am := phi + 0.9
	if sin(am) > 0.1:
		var ym := cy - (R - 0.1) * cos(am)
		draw_line(Vector2(x0 + 1.5, ym), Vector2(xg, ym), Color(0.5, 0.2, 0.18, 0.3 * sin(am)), 0.5)

## Un cilindro visto de costado, con la luz de arriba: bandas de luz y sombra a lo largo y un brillo.
func _cilindro(xa: float, xb: float, cy: float, r: float, col: Color, brillo: float) -> void:
	var n := 8
	for b in n:
		var a0 := PI * b / n
		var a1 := PI * (b + 1) / n
		var y0 := cy - r * cos(a0)
		var y1 := cy - r * cos(a1)
		var m := (a0 + a1) * 0.5
		var luz := clampf(cos(m) * 0.55 + sin(m) * 0.8, 0.0, 1.0)
		draw_rect(Rect2(xa, y0, xb - xa, y1 - y0 + 0.15), col.darkened(0.45 * (1.0 - luz)).lightened(brillo * pow(luz, 6.0)))
