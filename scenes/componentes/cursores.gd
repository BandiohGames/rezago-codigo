extends RefCounted
## CURSORES: los punteros del juego, dibujados por código en el estilo del escritorio (relleno claro,
## borde café oscuro, una sombra). Se rasterizan una vez con formas de distancia (círculos, cápsulas,
## cajas redondeadas, polígonos) y se registran en Godot por forma de cursor:
##
##   ARROW          el plumín dorado de una pluma fuente (lo normal; la punta es el clic)
##   POINTING_HAND  mano que señala, con el puño de la camisa y la manga azul de Correos (todo lo que se pulsa)
##                  · en modo subrayar: el marcador
##   DRAG / CAN_DROP mano abierta (se puede agarrar) / puño (agarrando)
##   CROSS          mira chiquita (con la lupa: el cristal es el que mira)
##   MOVE           el sello de latón (apretar la cera)
##   HELP           el alfiler (casas del mapa)

## (PROPUESTA_MENU.md M-F): las figuras se diseñan en un cuadro de 32 y se pintan al tamaño de la pantalla
## (32 px en 1080p, 48 en 1440p, 64 en 4K): el cursor mide lo mismo a la vista y no se ve borroso.
const DISENO := 32.0
static var T := 0                  # tamaño de cada cursor en píxeles de pantalla (ver `_tamano`)
const BORDE := Color(0.24, 0.15, 0.08, 1.0)
const ESCALA := 0.8              # las figuras se dibujan a este tamaño (más finas, menos protagonistas)
const CREMA := Color(0.97, 0.93, 0.82, 1.0)
const PIEL := Color(0.98, 0.9, 0.78, 1.0)

static var _cache: Dictionary = {}


# ---------------------------------------------------------- formas (distancias)

static func _circ(p: Vector2, c: Vector2, r: float) -> float:
	return p.distance_to(c) - r


static func _caps(p: Vector2, a: Vector2, b: Vector2, r: float) -> float:
	var pa := p - a
	var ba := b - a
	var h := clampf(pa.dot(ba) / ba.dot(ba), 0.0, 1.0)
	return (pa - ba * h).length() - r


static func _caja(p: Vector2, c: Vector2, med: Vector2, r: float) -> float:
	var q := (p - c).abs() - med + Vector2(r, r)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r


static func _poli(p: Vector2, v: Array) -> float:
	var v0: Vector2 = v[0]
	var d: float = (p - v0).length_squared()
	var s := 1.0
	var j := v.size() - 1
	for i in v.size():
		var e: Vector2 = v[j] - v[i]
		var w: Vector2 = p - v[i]
		var b: Vector2 = w - e * clampf(w.dot(e) / e.dot(e), 0.0, 1.0)
		d = minf(d, b.length_squared())
		var vi: Vector2 = v[i]
		var vj: Vector2 = v[j]
		var c1: bool = p.y >= vi.y
		var c2: bool = p.y < vj.y
		var c3 := e.x * w.y > e.y * w.x
		if (c1 and c2 and c3) or (not c1 and not c2 and not c3):
			s = -s
		j = i
	return s * sqrt(d)


# ---------------------------------------------------------- rasterizado

## `capas`: [{ "d": Callable(p) -> distancia, "col": Color }] de atrás hacia adelante. Toda la figura
## es UNA silueta: el borde, la sombra y el relleno salen de la unión de las capas (nada de contornos
## internos entre piezas). Cada capa solo decide el COLOR donde queda encima. `surcos`: líneas finas y
## tenues que separan partes a propósito (los dedos), [[a, b], ...]. Suavizado 3×3 por píxel.
static func _pintar(capas: Array, surcos: Array = []) -> ImageTexture:
	_tamano()
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	var a := DISENO / float(T)        # de píxel de pantalla a unidad del diseño
	var m := 3 if T <= 48 else 2      # suavizado: menos muestras cuando sobran píxeles
	for y in T:
		for x in T:
			var acc := Color(0, 0, 0, 0)
			for sy in m:
				for sx in m:
					var p := Vector2(x + (sx + 0.5) / m, y + (sy + 0.5) / m) * a
					acc += _muestra(p, capas, surcos)
			img.set_pixel(x, y, _desmultiplicar(acc / float(m * m)))
	return ImageTexture.create_from_image(img)


## El tamaño del cursor según el alto de la pantalla (una vez por partida).
static func _tamano() -> void:
	if T > 0:
		return
	var alto := 1080
	if DisplayServer.get_name() != "headless":
		alto = DisplayServer.screen_get_size().y
	T = int(round(DISENO * clampf(alto / 1080.0, 1.0, 2.0) / 8.0)) * 8


## Un punto del diseño (32) llevado a píxeles de pantalla, con la escala de las figuras: para los puntos de clic.
static func _px(v: Vector2) -> Vector2:
	_tamano()
	return v * ESCALA * float(T) / DISENO


## Un punto de la figura, en color premultiplicado (para promediar bien las muestras).
static func _muestra(p0: Vector2, capas: Array, surcos: Array) -> Color:
	var p := p0 / ESCALA
	var union := 99.0
	var arriba: Color = CREMA
	for c in capas:
		var d: float = c["d"].call(p)
		union = minf(union, d)
		if d < 0.0:
			arriba = c["col"]          # la última capa que cubre el punto pone el color
	# sombra: difusa y pegada a la figura (no una copia corrida, que se lee como un doble)
	var sombra := 99.0
	for c in capas:
		sombra = minf(sombra, c["d"].call(p - Vector2(0.4, 1.0)))
	var col := Color(0.05, 0.03, 0.01, 0.30 * clampf(1.0 - sombra / 2.4, 0.0, 1.0))
	if union < 0.0:
		if union > -1.05:
			col = BORDE                # el contorno: solo por fuera de la silueta entera
		else:
			var luz := clampf(1.0 - (p.x + p.y) / (DISENO * 2.0), 0.0, 1.0)
			col = arriba.lightened(0.16 * luz).darkened(0.12 * (1.0 - luz))
			for sg in surcos:
				var dd := _caps(p, sg[0], sg[1], 0.0)
				if dd < 0.6:
					col = col.lerp(BORDE, 0.45)
		col.a = 1.0
	return Color(col.r * col.a, col.g * col.a, col.b * col.a, col.a)


static func _desmultiplicar(c: Color) -> Color:
	if c.a <= 0.001:
		return Color(0, 0, 0, 0)
	return Color(c.r / c.a, c.g / c.a, c.b / c.a, c.a)


static func _sobre(abajo: Color, arriba: Color) -> Color:
	var a := arriba.a + abajo.a * (1.0 - arriba.a)
	if a <= 0.0:
		return Color(0, 0, 0, 0)
	return Color((arriba.r * arriba.a + abajo.r * abajo.a * (1.0 - arriba.a)) / a,
		(arriba.g * arriba.a + abajo.g * abajo.a * (1.0 - arriba.a)) / a,
		(arriba.b * arriba.a + abajo.b * abajo.a * (1.0 - arriba.a)) / a, a)


# ---------------------------------------------------------- los cursores

## El plumín de una pluma fuente, de oro, apuntando arriba a la izquierda (la punta, en (3, 2), es el clic): la
## punta afilada, los hombros, la ranura con su agujero, y detrás el cuerpo negro de la pluma con su anillo.
static func _flecha() -> ImageTexture:
	var eje := Vector2(1, 1).normalized()
	var lado := eje.orthogonal()
	var punta := Vector2(3, 2)
	var en := func(u: float, w: float) -> Vector2: return punta + eje * u + lado * w
	var nib := [en.call(0.0, 0.0), en.call(8.0, 3.4), en.call(12.0, 4.9), en.call(12.8, 4.1), en.call(14.0, 5.4), en.call(18.5, 5.4),
		en.call(18.5, -5.4), en.call(14.0, -5.4), en.call(12.8, -4.1), en.call(12.0, -4.9), en.call(8.0, -3.4)]   # con sus hombros
	var oro := Color(0.9, 0.72, 0.32)
	return _pintar([
		{"d": func(p): return _caps(p, en.call(22.0, 0.0), en.call(31.0, 0.0), 4.6), "col": Color(0.13, 0.1, 0.09)},   # el cuerpo
		{"d": func(p): return _caps(p, en.call(17.5, 0.0), en.call(19.5, 0.0), 5.6), "col": Color(0.78, 0.6, 0.26)},  # el anillo
		{"d": func(p): return _poli(p, nib), "col": oro},
		{"d": func(p): return _caps(p, en.call(1.6, 0.0), en.call(10.5, 0.0), 0.35), "col": BORDE},   # la ranura
		{"d": func(p): return _circ(p, en.call(10.8, 0.0), 1.2), "col": BORDE},   # el agujero de respiro
		{"d": func(p): return _caps(p, en.call(13.0, 1.6), en.call(17.5, 1.6), 0.7), "col": Color(1.0, 0.92, 0.65)},   # el brillo
	])


## La camisa celeste de oficina y el azul del uniforme de Correos (la manga de quien juega). OJO: las piezas se
## solapan más de una unidad; si apenas se tocan, el contorno se cuela entre ellas (pasó con el pulgar).
const CAMISA := Color(0.86, 0.9, 0.95)
const MANGA := Color(0.2, 0.27, 0.42)


static func _mano() -> ImageTexture:
	return _pintar([
		{"d": func(p): return _caja(p, Vector2(17, 34.0), Vector2(8.4, 3.2), 1.2), "col": MANGA},
		{"d": func(p): return _caja(p, Vector2(17, 29.6), Vector2(7.6, 2.6), 1.0), "col": CAMISA},
		{"d": func(p): return _caja(p, Vector2(17, 22), Vector2(7, 6.5), 3.5), "col": PIEL},
		{"d": func(p): return _caps(p, Vector2(12.5, 25), Vector2(9.5, 20.5), 3.4), "col": PIEL},   # la base del pulgar: lo une a la palma sin pliegue
		{"d": func(p): return _caps(p, Vector2(11, 22.5), Vector2(6.5, 17), 2.5), "col": PIEL},
		{"d": func(p): return _caps(p, Vector2(13, 4.5), Vector2(13, 18), 2.6), "col": PIEL},
		{"d": func(p): return _caps(p, Vector2(17, 14.5), Vector2(17, 18), 2.4), "col": PIEL},
		{"d": func(p): return _caps(p, Vector2(20.5, 15.5), Vector2(20.5, 19), 2.3), "col": PIEL},
		{"d": func(p): return _caps(p, Vector2(23.5, 17), Vector2(23.5, 20), 2.1), "col": PIEL},
	], [[Vector2(15.2, 15.5), Vector2(15.2, 19.5)], [Vector2(18.8, 16.5), Vector2(18.8, 20)], [Vector2(22.1, 18), Vector2(22.1, 21)]])


static func _mano_abierta() -> ImageTexture:
	return _pintar([
		{"d": func(p): return _caja(p, Vector2(16, 33.0), Vector2(8.4, 3.2), 1.2), "col": MANGA},
		{"d": func(p): return _caja(p, Vector2(16, 28.6), Vector2(7.6, 2.6), 1.0), "col": CAMISA},
		{"d": func(p): return _caja(p, Vector2(16, 21), Vector2(7, 6.5), 3.5), "col": PIEL},
		{"d": func(p): return _caps(p, Vector2(10, 7), Vector2(11, 17), 2.3), "col": PIEL},
		{"d": func(p): return _caps(p, Vector2(14.5, 4), Vector2(14.5, 16), 2.4), "col": PIEL},
		{"d": func(p): return _caps(p, Vector2(19, 5), Vector2(18.5, 16), 2.3), "col": PIEL},
		{"d": func(p): return _caps(p, Vector2(23, 9), Vector2(22, 18), 2.1), "col": PIEL},
		{"d": func(p): return _caps(p, Vector2(11.5, 24), Vector2(8.5, 19.5), 3.2), "col": PIEL},
		{"d": func(p): return _caps(p, Vector2(10, 22), Vector2(4.5, 16.5), 2.4), "col": PIEL},
	], [[Vector2(12.7, 9), Vector2(12.7, 17)], [Vector2(16.8, 9), Vector2(16.6, 17)], [Vector2(20.8, 11), Vector2(20.3, 17.5)]])


static func _puno() -> ImageTexture:
	return _pintar([
		{"d": func(p): return _caja(p, Vector2(16, 32.5), Vector2(9.0, 3.2), 1.2), "col": MANGA},
		{"d": func(p): return _caja(p, Vector2(16, 28.1), Vector2(8.4, 2.6), 1.0), "col": CAMISA},
		{"d": func(p): return _caja(p, Vector2(16, 20), Vector2(8, 7), 4.0), "col": PIEL},
		{"d": func(p): return _caps(p, Vector2(10, 13.5), Vector2(22.5, 13.5), 2.8), "col": PIEL},
		{"d": func(p): return _caps(p, Vector2(7.5, 19), Vector2(12.5, 23), 2.4), "col": PIEL},
	], [[Vector2(13.5, 11.5), Vector2(13.5, 15.5)], [Vector2(17, 11.5), Vector2(17, 15.5)], [Vector2(20.5, 11.5), Vector2(20.5, 15.5)]])


static func _marcador() -> ImageTexture:
	var amarillo := Color(0.98, 0.84, 0.25)
	return _pintar([
		{"d": func(p): return _poli(p, [Vector2(2, 30), Vector2(4, 22), Vector2(10, 28)]), "col": Color(0.95, 0.85, 0.3)},
		{"d": func(p): return _caps(p, Vector2(8, 24), Vector2(24, 8), 4.6), "col": amarillo},
		{"d": func(p): return _caps(p, Vector2(21, 11), Vector2(27, 5), 4.8), "col": Color(0.25, 0.25, 0.28)},
	])


## Con la lupa o la lámpara el cristal ya marca dónde miras: el cursor desaparece.
static func _mira() -> ImageTexture:
	_tamano()
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


static func _sello() -> ImageTexture:
	var madera := Color(0.6, 0.38, 0.18)
	return _pintar([
		{"d": func(p): return _caja(p, Vector2(16, 26), Vector2(9, 3), 1.0), "col": Color(0.2, 0.18, 0.16)},
		{"d": func(p): return _caja(p, Vector2(16, 21.5), Vector2(8, 2.5), 1.0), "col": Color(0.86, 0.68, 0.3)},
		{"d": func(p): return _caps(p, Vector2(16, 10), Vector2(16, 18), 2.4), "col": madera},
		{"d": func(p): return _circ(p, Vector2(16, 8), 5.2), "col": madera},
	])


static func _alfiler() -> ImageTexture:
	return _pintar([
		{"d": func(p): return _caps(p, Vector2(13, 12), Vector2(13, 29), 0.9), "col": Color(0.8, 0.8, 0.84)},
		{"d": func(p): return _circ(p, Vector2(13, 8), 6.2), "col": Color(0.85, 0.16, 0.14)},
	])


static func _tex(nombre: String) -> ImageTexture:
	if not _cache.has(nombre):
		var t: ImageTexture
		match nombre:
			"flecha": t = _flecha()
			"mano": t = _mano()
			"mano_abierta": t = _mano_abierta()
			"puno": t = _puno()
			"marcador": t = _marcador()
			"mira": t = _mira()
			"sello": t = _sello()
			"alfiler": t = _alfiler()
		_cache[nombre] = t
	return _cache[nombre]


## Registra todos los cursores (al abrir el título y el escritorio).
static func aplicar() -> void:
	if _candado:
		return
	Input.set_custom_mouse_cursor(_tex("flecha"), Input.CURSOR_ARROW, _px(Vector2(3, 2)))
	Input.set_custom_mouse_cursor(_tex("mano"), Input.CURSOR_POINTING_HAND, _px(Vector2(13, 2)))
	Input.set_custom_mouse_cursor(_tex("mano_abierta"), Input.CURSOR_DRAG, _px(Vector2(15, 14)))
	Input.set_custom_mouse_cursor(_tex("puno"), Input.CURSOR_CAN_DROP, _px(Vector2(16, 16)))
	Input.set_custom_mouse_cursor(_tex("mira"), Input.CURSOR_CROSS, Vector2(T, T) / 2.0)
	Input.set_custom_mouse_cursor(_tex("alfiler"), Input.CURSOR_HELP, _px(Vector2(13, 29)))


## Con el hilo rojo en la mano, el cursor es el ALFILER de la tienda INCLINADO como un lápiz en la mano
## (`herramientas/pintar_cursor_hilo.py`; la punta de la aguja, abajo a la izquierda, es el punto de clic). Va en
## TODAS las formas de cursor y queda con CANDADO: mientras el hilo está en la mano nadie lo cambia (
## La mesa, al repintarse, volvía a poner la mano sobre el texto y el sobre). Al soltar, vuelve todo.
const PUNTA_HILO := Vector2(3, 47)
static var _candado := false


static func hilo(si: bool) -> void:
	if si:
		var t: Texture2D = load("res://art/objetos/cursor_hilo.png")
		if t == null:
			return
		_candado = true
		for forma in range(Input.CURSOR_HELP + 1):
			Input.set_custom_mouse_cursor(t, forma, PUNTA_HILO)
	else:
		_candado = false
		for forma in range(Input.CURSOR_HELP + 1):
			Input.set_custom_mouse_cursor(null, forma)
		aplicar()


## En modo subrayar, la mano que señala pasa a ser el marcador (es lo que muestra el texto al pasar
## sobre una frase).
static func marcando(si: bool) -> void:
	if _candado:
		return
	if si:
		Input.set_custom_mouse_cursor(_tex("marcador"), Input.CURSOR_POINTING_HAND, _px(Vector2(3, 29)))
	else:
		Input.set_custom_mouse_cursor(_tex("mano"), Input.CURSOR_POINTING_HAND, _px(Vector2(13, 2)))
