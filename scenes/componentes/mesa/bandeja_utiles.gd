extends Control
## La nota adhesiva de lo que mostró la lupa: un papel amarillo de verdad (grano, luz, la esquina de abajo
## levantada) y su cinta, translúcida, con las puntas cortadas a mano.
## LA BANDEJA DE ÚTILES (Esteban: "reorganizar los objetos"): un organizador de madera de
## escritorio, como un portalápices, con un lugar FIJO para cada cosa: arriba cuatro compartimentos de fieltro
## (lupa, marcador, UV, hilo) y abajo la canaleta larga del abrecartas. Lo que aún no tienes (la UV antes de la
## noche 3) deja su compartimento vacío: así se entiende que ahí va algo.

## (Esteban: «el cajón ocupa demasiado espacio y satura»): sin cajón. Los útiles quedan sueltos en una
## canaleta angosta al pie de la columna izquierda (la de un portalápices de escritorio), uno al lado del otro y
## SOLO los que hay: si falta uno (la UV antes de comprarla), los demás se juntan (`acomodar`).
## El abrecartas va en la misma canaleta (arriba), y los demás útiles abajo, centrados: ni el
## abrecartas queda solo ni queda el hueco de la UV cuando todavía no se compra.
const RECT := Rect2(6, 166, 132, 96)            # en la mesa
const PASO := 32.5

## La casilla (en la mesa) del lugar `i` de la fila de abajo, con `n` útiles en la fila (centrados).
static func casilla(i: int, n: int = 4) -> Rect2:
	var x0 := (RECT.size.x - n * PASO) / 2.0
	return Rect2(RECT.position + Vector2(x0 + 1.0 + i * PASO, 50.0), Vector2(30.5, 44.0))

## Pone los útiles visibles uno al lado del otro, sin huecos y centrados bajo el abrecartas.
static func acomodar(botones: Array) -> void:
	var n := botones.filter(func(b): return b.visible).size()
	var i := 0
	for b in botones:
		if b.visible:
			b.position = casilla(i, n).position
			i += 1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	# la canaleta: un surco bajo en el cuero, apenas hundido (sombra arriba, luz en el canto de abajo)
	var r := Rect2(Vector2(0, 3.0), Vector2(size.x, size.y - 3.0))
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	sb.anti_aliasing = true
	sb.bg_color = Color(0.08, 0.05, 0.03, 0.12)
	draw_style_box(sb, r)
	draw_line(r.position + Vector2(8, 1.0), Vector2(r.end.x - 8, r.position.y + 1.0), Color(0, 0, 0, 0.16), 1.2)
	draw_line(Vector2(r.position.x + 6, r.end.y - 0.5), r.end - Vector2(6, 0.5), Color(1, 0.88, 0.65, 0.16), 1.0)
