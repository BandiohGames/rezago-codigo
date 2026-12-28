extends Control
## La boleta: una tira de papel cortada a mano contra la sierrita, sobre el escritorio bajo la lámpara.
## V2 (Esteban: que se vea tan bien como las hojas arrancadas del papelito). Lo que la hace real:
##   · el corte de arriba y de abajo IRREGULAR (dientes de alto y ancho distintos, como corta una sierrita a
##     mano; los de antes eran triángulos perfectos y se leían "de computador"); los costados, apenas ondulados;
##   · la luz de la lámpara: más clara arriba a la izquierda, más tibia y oscura abajo a la derecha (degradé
##     por vértice, suave);
##   · el papel de boleta se enrosca: la orilla de abajo se levanta (franja que recibe luz, el quiebre más
##     oscuro) y ahí la sombra se aleja; y un doblez marcado a un tercio, de haber estado doblada.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const PAPEL_BOLETA := Color("f2ead2")


var _forma_cache := PackedVector2Array()
var _tam_cache := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

## El contorno (fijo para un tamaño: la misma semilla siempre da los mismos dientes).
func _forma() -> PackedVector2Array:
	if _tam_cache == size and not _forma_cache.is_empty():
		return _forma_cache
	var r := RandomNumberGenerator.new()
	r.seed = 1996
	var pts := PackedVector2Array()
	var x := 0.0
	var arriba := true
	while x < size.x:   # arriba, de izquierda a derecha
		pts.append(Vector2(x, (r.randf_range(2.2, 3.8) if arriba else r.randf_range(0.0, 0.9))))
		x += r.randf_range(2.6, 4.2)
		arriba = not arriba
	pts.append(Vector2(size.x, 1.5))
	for k in range(1, 8):   # el costado derecho, apenas ondulado
		pts.append(Vector2(size.x + sin(k * 1.7) * 0.35, size.y * k / 8.0))
	x = size.x
	arriba = true
	while x > 0.0:   # abajo, de derecha a izquierda
		pts.append(Vector2(x, size.y - (r.randf_range(2.2, 3.8) if arriba else r.randf_range(0.0, 0.9))))
		x -= r.randf_range(2.6, 4.2)
		arriba = not arriba
	pts.append(Vector2(0, size.y - 1.5))
	for k in range(7, 0, -1):   # el costado izquierdo
		pts.append(Vector2(sin(k * 2.3) * 0.35, size.y * k / 8.0))
	_forma_cache = pts
	_tam_cache = size
	return pts

func _draw() -> void:
	var forma := _forma()
	# la sombra: corrida abajo a la derecha (la lámpara está arriba a la izquierda), más lejos abajo,
	# donde el papel se enrosca y se levanta
	for k in 5:
		var sombra := PackedVector2Array()
		for q in forma:
			var t := clampf((q.y - size.y * 0.7) / (size.y * 0.3), 0.0, 1.0)
			sombra.append(q + Vector2(1.0 + 1.6 * t, 1.4 + 3.2 * t) + Vector2(k, k * 1.1) * 0.75)
		draw_colored_polygon(sombra, Color(0, 0, 0, 0.06))
	draw_colored_polygon(forma, PAPEL_BOLETA)
	var g := Estilo.grano_papel()
	if g:   # el grano, recortado a la misma forma
		var uvs := PackedVector2Array()
		for q in forma:
			uvs.append(q / g.get_size())
		draw_polygon(forma, PackedColorArray([Color(1, 1, 1, 0.9)]), uvs, g)
	# la luz de la lámpara: un degradé por vértice (claro arriba a la izquierda, tibio y oscuro abajo a la
	# derecha)
	var luz := PackedColorArray()
	for q in forma:
		var d := clampf((q.x / size.x) * 0.45 + (q.y / size.y) * 0.75, 0.0, 1.0)
		luz.append(Color(0.35, 0.22, 0.08, 0.02 + 0.13 * d * d))
	draw_polygon(forma, luz)
	# el doblez a un tercio: el valle (sombra) y el lomo (luz), apenas
	var yd := size.y * 0.36
	for k in 3:
		draw_line(Vector2(2, yd - k * 0.8), Vector2(size.x - 2, yd - k * 0.8 + 0.4), Color(0.3, 0.2, 0.08, 0.025 - k * 0.006), 1.0)
	draw_line(Vector2(2, yd + 0.9), Vector2(size.x - 2, yd + 1.3), Color(1, 1, 0.95, 0.18), 0.8)
	# la orilla de abajo se enrosca: el quiebre más oscuro y, debajo, la franja que se levanta hacia la luz
	var yc := size.y - 16.0
	for k in 8:
		draw_rect(Rect2(1, yc + k, size.x - 2, 1.0), Color(0.3, 0.18, 0.06, 0.012 * (8 - absi(k - 4) * 2)))
	for k in 6:
		draw_rect(Rect2(1, size.y - 8.0 + k, size.x - 2, 1.0), Color(1, 0.98, 0.9, 0.035 * (6 - k) * 0.6))
	# los bordes, apenas tostados (siguen el contorno, no son rectángulos)
	draw_polyline(forma + PackedVector2Array([forma[0]]), Color(0.55, 0.4, 0.2, 0.22), 0.8, true)
	# el membrete de la oficina
	var f := Estilo.fuente(Estilo.F_MAQUINA)
	draw_string(f, Vector2(16, 14), tr("CORREOS DE CHILE · OFICINA DE REZAGO"), HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(0.3, 0.25, 0.18, 0.55))
