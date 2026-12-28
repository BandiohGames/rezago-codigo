extends Control
## Una página arrancada (la de Mirta): falta de verdad la mitad de abajo de la hoja. El desgarro es una curva amplia
## y asimétrica: más baja en la mitad izquierda y subiendo de a poco hacia la derecha, en tramos largos y suaves con
## unas pocas irregularidades. Junto al lomo queda el resto que no salió de la costura: es la MISMA hoja de arriba
## (aquí no se dibuja: se deja ver, con su papel, su sombra y sus renglones), así que no hay costura entre los dos.
## Debajo, la hoja siguiente: el mismo papel de la libreta, con renglones y margen (un pelito corridos: es otra
## hoja) y sin nada escrito, aunque la libreta siga (en el hueco nunca asoma letra de otra casa).

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const C_PAPEL := Color("f5ecd2")
const C_PAPEL_PIE := Color("ece0bf")   # (como en Hojas: el papel se oscurece un poco hacia abajo)
const C_FIBRA := Color("fbf6e4")
const C_MARFIL := Color("fdf9ec")      # la fibra del papel rasgado: apenas más clara que la superficie
const MARGEN_X := 22.0
const CORRIDA := Vector2(3.5, 6.0)     # cuánto se corren los renglones y el margen de la hoja de abajo

var corte := 100.0          # lo más alto que llega el desgarro (justo bajo la última línea escrita)
var limite := 200.0         # lo más bajo que puede llegar (sobre la franja de los botones)
var semilla := 0
var paso := 18.0            # el rayado de la libreta
var base := 14.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5300 + semilla
	var hondo := clampf(size.y * 0.09, 0.0, maxf(limite - corte - 6.0, 0.0))   # cuánto más baja queda la izquierda
	var f1 := rng.randf() * TAU
	var f2 := rng.randf() * TAU
	var orilla := PackedVector2Array()
	var x := 0.0
	while true:
		var u := x / maxf(size.x, 1.0)
		# baja a la izquierda y sube de a poco hacia la derecha (smoothstep: sin escalón en el medio)
		var s := clampf((u - 0.12) / 0.88, 0.0, 1.0)
		var y := hondo * (1.0 - s * s * (3.0 - 2.0 * s))
		y += sin(x * 0.03 + f1) * 1.2 + sin(x * 0.11 + f2) * 0.4 + rng.randf_range(-0.3, 0.3)
		if rng.randf() < 0.04:
			y += rng.randf_range(0.4, 0.9)   # una lengüeta que se fue con la otra mitad
		orilla.append(Vector2(x, y))
		if x >= size.x:
			break
		x = minf(x + rng.randf_range(2.0, 6.5), size.x)
	# dos o tres irregularidades chicas, desiguales y poco hondas, separadas entre sí (nunca dos puntas juntas):
	# cada una es un mordisco redondeado de 4 puntos de hondura dispareja, no un triángulo
	var muescas: Array = []
	var tramos := rng.randi_range(2, 3)
	for k in tramos:
		var ancho_tramo := (size.x * 0.44) / tramos
		var xn := size.x * 0.28 + ancho_tramo * (k + rng.randf_range(0.2, 0.8))
		var hondo_m := rng.randf_range(0.6, 1.2)
		var largo_m := rng.randf_range(2.5, 4.5)
		var x_ini := xn - largo_m * 0.5
		var x_fin := xn + largo_m * 0.5
		var nueva := PackedVector2Array()
		for q in orilla:
			if q.x < x_ini or q.x > x_fin:
				nueva.append(q)
		var j := 0
		while j < nueva.size() and nueva[j].x < x_ini:
			j += 1
		var mordisco: Array = [Vector2(x_ini, _y_en(orilla, x_ini))]
		for f in [0.3, 0.55, 0.8]:
			var xq := lerpf(x_ini, x_fin, f + rng.randf_range(-0.06, 0.06))
			mordisco.append(Vector2(xq, _y_en(orilla, xq) + hondo_m * rng.randf_range(0.45, 1.0)))
		mordisco.append(Vector2(x_fin, _y_en(orilla, x_fin)))
		for m in range(mordisco.size() - 1, -1, -1):
			nueva.insert(j, mordisco[m])
		orilla = nueva
		muescas.append(xn)
	var arriba := INF
	for p in orilla:
		arriba = minf(arriba, p.y)
	for i in orilla.size():   # que lo más alto quede en `corte` (nunca encima de la letra)
		orilla[i].y += corte - arriba

	# el resto junto al lomo: su orilla derecha baja angosta desde el desgarro (más ancho arriba)
	var x_tira := 10.0
	var tira := PackedVector2Array()
	var y := _y_en(orilla, x_tira) + 2.0
	var y0 := y
	while y < size.y:
		var t := (y - y0) / maxf(size.y - y0, 1.0)
		tira.append(Vector2(lerpf(8.5, 4.0, t) + rng.randf_range(-0.7, 0.7), y))
		y += rng.randf_range(3.0, 7.0)
	tira.append(Vector2(3.5, size.y))

	# la hoja de abajo: lo que queda entre la orilla, el resto del lomo y los bordes de la hoja
	var fondo := PackedVector2Array([Vector2(x_tira, _y_en(orilla, x_tira))])
	for p in orilla:
		if p.x > x_tira:
			fondo.append(p)
	fondo.append(Vector2(size.x, size.y))
	for i in range(tira.size() - 1, -1, -1):
		fondo.append(tira[i])
	var colores := PackedColorArray()
	for p in fondo:
		colores.append(C_PAPEL.lerp(C_PAPEL_PIE, clampf(p.y / size.y, 0.0, 1.0)))
	draw_polygon(fondo, colores)
	var grano := Estilo.grano_papel()
	var uv := PackedVector2Array()
	for p in fondo:
		uv.append((p + Vector2(37, 53)) / Vector2(grano.get_size()))   # corrido: que no calce con el grano de la de arriba
	draw_polygon(fondo, PackedColorArray([Color(1, 1, 1, 0.5)]), uv, grano)
	# sus renglones y su margen, sin letra
	var ry := fposmod(base + CORRIDA.y, paso)
	while ry <= corte:
		ry += paso
	while ry < size.y - 1.0:
		var desde := _x_tira(tira, ry) + 0.5
		while desde < size.x and _y_en(orilla, desde) > ry:   # la raya asoma recién donde la orilla quedó arriba
			desde += 1.0
		if desde < size.x:
			draw_line(Vector2(desde, ry), Vector2(size.x, ry), Color(0.35, 0.5, 0.75, 0.32), 0.8)
		ry += paso
	var xm := MARGEN_X - 4.0 + CORRIDA.x
	draw_line(Vector2(xm, _y_en(orilla, xm)), Vector2(xm, size.y), Color(0.75, 0.2, 0.2, 0.42), 0.8)
	# el lomo (la hoja de abajo también se hunde hacia la costura) y la caída de luz de abajo, como en Hojas
	for i in tira.size() - 1:
		var a := tira[i]
		var b := tira[i + 1]
		var ca := Color(0.3, 0.2, 0.1, 0.3 * (1.0 - a.x / 16.0))
		var cb := Color(0.3, 0.2, 0.1, 0.3 * (1.0 - b.x / 16.0))
		var c0 := Color(0.3, 0.2, 0.1, 0.0)
		draw_polygon(PackedVector2Array([a, Vector2(16, a.y), Vector2(16, b.y), b]), PackedColorArray([ca, c0, c0, cb]))
	Dibujo.degradado_v(self, Rect2(9.0, size.y - 40.0, size.x - 9.0, 40.0), Color(0, 0, 0, 0), Color(0.3, 0.2, 0.1, 0.07))
	draw_line(Vector2(size.x - 0.3, _y_en(orilla, size.x)), Vector2(size.x - 0.3, size.y), Color(0.35, 0.28, 0.16, 0.35), 0.6)
	draw_line(Vector2(tira[tira.size() - 1].x, size.y - 0.3), Vector2(size.x, size.y - 0.3), Color(0.35, 0.28, 0.16, 0.35), 0.6)

	# el relieve: la orilla rota no queda plana. En algunos tramos el papel se levanta un poco (bultos suaves de largo
	# y alto al azar): ahí la sombra sobre la hoja de abajo se abre y se difumina, y el papel alzado toma algo de
	# luz; donde queda pegado, casi no hay sombra. Nada de línea oscura pareja.
	var borde := PackedVector2Array([Vector2(x_tira, _y_en(orilla, x_tira))])
	for p in orilla:
		if p.x > x_tira:
			borde.append(p)
	var borde_tira := PackedVector2Array()
	for i in range(tira.size() - 1, -1, -1):
		borde_tira.append(tira[i])
	borde_tira.append(borde[0])
	var bultos: Array = []
	for k in rng.randi_range(4, 6):   # (los dos primeros, en el centro y la derecha: ahí la hoja se alza más)
		var x0 := rng.randf_range(size.x * 0.4, size.x * 0.95) if k < 2 else rng.randf_range(x_tira, size.x)
		bultos.append([x0, rng.randf_range(20.0, 36.0) if k < 2 else rng.randf_range(10.0, 26.0),
			rng.randf_range(0.45, 0.7) if k < 2 else rng.randf_range(0.3, 0.65)])   # (anchos y bajos: sin un bulto oscuro)
	var alzado := func(q: Vector2) -> float:
		var v := 0.08
		for b in bultos:
			v += b[2] * exp(-pow((q.x - b[0]) / b[1], 2.0))
		return clampf(v, 0.0, 0.75)
	var alzado_borde: Array = []
	var fuerza: Array = []   # la sombra pesa algo más del centro a la derecha
	for q in borde:
		alzado_borde.append(alzado.call(q))
		fuerza.append(lerpf(0.85, 1.35, smoothstep(0.25, 0.7, q.x / size.x)))
	_relieve(borde, alzado_borde, fuerza, Vector2(0.35, 1.0), rng)
	for xn in muescas:   # en las irregularidades, alguna fibra corta que quedó colgando
		var p := Vector2(xn, _y_en(orilla, xn))
		if rng.randf() < 0.6:   # alguna, no todas
			var d := Vector2(rng.randf_range(-1.0, 1.0), 0.6).normalized() * rng.randf_range(0.6, 1.2)
			draw_line(p + Vector2(rng.randf_range(-1.0, 1.0), -0.4), p + d, Color(C_MARFIL, 0.45), 0.3)
	# una luz tenue sobre las dos o tres curvas más altas del papel
	bultos.sort_custom(func(a, b): return a[2] > b[2])
	for b in bultos.slice(0, rng.randi_range(2, 3)):
		for i in borde.size() - 1:
			var p := borde[i]
			var q := borde[i + 1]
			var la := 0.32 * exp(-pow((p.x - b[0]) / (b[1] * 0.55), 2.0))
			var lb := 0.32 * exp(-pow((q.x - b[0]) / (b[1] * 0.55), 2.0))
			if la < 0.01 and lb < 0.01:
				continue
			var h := Vector2(0, -2.6)
			draw_polygon(PackedVector2Array([p + Vector2(0, -0.3), q + Vector2(0, -0.3), q + h, p + h]),
				PackedColorArray([Color(C_FIBRA, la * 0.4), Color(C_FIBRA, lb * 0.4), Color(C_FIBRA, 0.0), Color(C_FIBRA, 0.0)]))
			draw_polygon(PackedVector2Array([p + Vector2(0, -0.3), q + Vector2(0, -0.3), q + h * 0.45, p + h * 0.45]),
				PackedColorArray([Color(C_FIBRA, la), Color(C_FIBRA, lb), Color(C_FIBRA, 0.0), Color(C_FIBRA, 0.0)]))
	var alzado_tira: Array = []
	for q in borde_tira:   # el resto del lomo: casi pegado, con algún punto que se despega
		alzado_tira.append(0.1 + 0.4 * maxf(0.0, sin(q.y * 0.09 + f1)) ** 3)
	_relieve(borde_tira, alzado_tira, [], Vector2(1.0, 0.25), rng)


## Sombra de contacto y luz de una orilla rota según cuánto se levanta el papel en cada punto (`alto`, 0..1):
## la sombra cae hacia `hacia`; donde el papel se apoya es estrecha y definida, donde se alza se separa del borde,
## se abre y se suaviza. `fuerza` (opcional, por punto) la oscurece. Sobre la orilla, la franja de fibras marfil.
func _relieve(pts: PackedVector2Array, alto: Array, fuerza: Array, hacia: Vector2, rng: RandomNumberGenerator) -> void:
	var sin_sombra := Color(0.2, 0.12, 0.04, 0.0)
	# la orilla promediada: la sombra no copia cada mordisco (si no, se ven dientes)
	var suave := PackedVector2Array()
	for i in pts.size():
		var acc := Vector2.ZERO
		var n := 0
		for k in range(maxi(i - 3, 0), mini(i + 4, pts.size())):
			acc += pts[k]
			n += 1
		suave.append(acc / n)
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var pico_a := clampf((a - suave[i]).dot(hacia.normalized()) / 1.2, 0.0, 0.7)   # cuánto se mete en un mordisco
		var pico_b := clampf((b - suave[i + 1]).dot(hacia.normalized()) / 1.2, 0.0, 0.7)
		var la: float = alto[i]
		var lb: float = alto[i + 1]
		# la sombra: un degradado que nace en la orilla (o un poco más allá, si el papel está alzado)
		var fa: float = fuerza[i] if fuerza.size() > i else 1.0
		var fb: float = fuerza[i + 1] if fuerza.size() > i + 1 else 1.0
		var oa := hacia * (0.1 + 1.8 * la)   # cuánto se separa la sombra del borde
		var ob := hacia * (0.1 + 1.8 * lb)
		var wa := hacia * (0.6 + 3.6 * la)   # y cuánto se abre
		var wb := hacia * (0.6 + 3.6 * lb)
		var ca := Color(0.2, 0.12, 0.04, (0.16 + 0.04 * la) * fa * (1.0 - pico_a))
		var cb := Color(0.2, 0.12, 0.04, (0.16 + 0.04 * lb) * fb * (1.0 - pico_b))
		var fuera_a := suave[i] + oa + wa   # el borde de afuera de la sombra, con la orilla promediada
		var fuera_b := suave[i + 1] + ob + wb
		fuera_a = fuera_a if (fuera_a - a).dot(hacia) > 0.4 else a + hacia * 0.4
		fuera_b = fuera_b if (fuera_b - b).dot(hacia) > 0.4 else b + hacia * 0.4
		draw_polygon(PackedVector2Array([a + oa * 0.35, b + ob * 0.35, fuera_b, fuera_a]),
			PackedColorArray([ca, cb, sin_sombra, sin_sombra]))
		# el papel alzado toma luz justo sobre la orilla
		var luz_a := Color(C_FIBRA, 0.12 * la)
		var luz_b := Color(C_FIBRA, 0.12 * lb)
		var sin_luz := Color(C_FIBRA, 0.0)
		draw_polygon(PackedVector2Array([a, b, b - hacia * (0.6 + 1.4 * lb), a - hacia * (0.6 + 1.4 * la)]),
			PackedColorArray([luz_a, luz_b, sin_luz, sin_luz]))
	_fibras(pts, alto, hacia, rng)


## La franja de fibras del papel rasgado, marfil, sobre la orilla: de ancho variable (cambia suave, no a saltos),
## con cortes cortos y fibras sueltas. Se nota más donde el papel está apoyado (poco contraste) y casi nada donde
## ya hay relieve y sombra. Nunca un contorno parejo ni un brillo.
func _fibras(pts: PackedVector2Array, alto: Array, hacia: Vector2, rng: RandomNumberGenerator) -> void:
	var ancho: Array = []
	var w := 0.6
	for i in pts.size():
		w = clampf(w * 0.55 + rng.randf_range(0.25, 1.25) * 0.45, 0.25, 1.2)
		ancho.append(w)
	var corte := 0   # cuántos tramos le quedan a la interrupción de ahora
	for i in pts.size() - 1:
		if corte > 0:
			corte -= 1
			continue
		if rng.randf() < 0.1:
			corte = rng.randi_range(0, 1)
			continue
		var a := pts[i]
		var b := pts[i + 1]
		var va := lerpf(0.75, 0.25, alto[i])
		var vb := lerpf(0.75, 0.25, alto[i + 1])
		var ca := Color(C_MARFIL, va)
		var cb := Color(C_MARFIL, vb)
		draw_polygon(PackedVector2Array([a + hacia * 0.15, b + hacia * 0.15, b - hacia * ancho[i + 1], a - hacia * ancho[i]]),
			PackedColorArray([ca, cb, Color(C_MARFIL, vb * 0.35), Color(C_MARFIL, va * 0.35)]))
	# fibras sueltas: pelitos tendidos casi a lo largo de la orilla, que se salen apenas hacia el hueco (no peine)
	var n := int(pts.size() * 0.2)
	for k in n:
		var i := rng.randi_range(1, pts.size() - 2)
		var p := pts[i]
		var tan := (pts[i + 1] - pts[i - 1]).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
		var d := (tan + hacia.normalized() * rng.randf_range(0.15, 0.7)).normalized()
		var largo := rng.randf_range(0.8, 2.0)
		var medio := p + d * largo * 0.5 + hacia.normalized() * rng.randf_range(-0.25, 0.25)
		var c := Color(C_MARFIL, lerpf(0.6, 0.2, alto[i]) * rng.randf_range(0.5, 1.0))
		draw_polyline(PackedVector2Array([p - hacia * 0.3, medio, p + d * largo]), c, 0.3)


## La orilla del resto del lomo a la altura `y`.
func _x_tira(tira: PackedVector2Array, y: float) -> float:
	if y <= tira[0].y:
		return tira[0].x
	for i in range(1, tira.size()):
		if tira[i].y >= y:
			var a := tira[i - 1]
			var b := tira[i]
			return lerpf(a.x, b.x, (y - a.y) / maxf(b.y - a.y, 0.001))
	return tira[tira.size() - 1].x


## La altura de la orilla en `x` (interpolada entre sus puntos).
func _y_en(orilla: PackedVector2Array, x: float) -> float:
	for i in range(1, orilla.size()):
		if orilla[i].x >= x:
			var a := orilla[i - 1]
			var b := orilla[i]
			return lerpf(a.y, b.y, (x - a.x) / maxf(b.x - a.x, 0.001))
	return orilla[orilla.size() - 1].y


func _corrida(pts: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + d)
	return out
