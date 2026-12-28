extends Control
## LA SEÑAL del tutor (19-oct, Esteban: «que las flechas apunten donde corresponde; más moderno, vistoso e
## intuitivo»): señala UNA cosa a la vez, a la manera de Tito (su lápiz pasta azul, su letra en un papelito):
##   · el HALO (`halo.gd`) alrededor del objeto: brilla, respira y le cruza un reflejo;
##   · una FLECHA a mano, de un solo trazo (un único polígono: sin uniones más oscuras), que sale del papelito y
##     termina en el borde del objeto: se calcula con su rectángulo real, así que apunta siempre a lo que es, aunque
##     la mesa se corra; se mece apenas hacia él;
##   · para lo que se ARRASTRA, un dedo fantasma muestra el gesto: aprieta, lleva, suelta (con su rastro de puntos).
## No decide nada: el tutor (`escritorio/tutor.gd`) le dice qué señalar. Va encima de todo y no ataja clics.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const Halo := preload("res://scenes/componentes/halo.gd")
const F_TITO := "res://art/fonts/kalam.ttf"
const C_PASTA := Color("1e3a8c")
const TAM_LETRA := 11
const ANCHO_MAX := 168.0
const LEJOS := 40.0          # del borde del objeto al papelito
const FLECHA_MAX := 64.0     # (Esteban: «la flecha súper larga se ve mal») más lejos que esto, el papelito no se va
const QUIETA := 0.25         # (Esteban: «el mensaje acompaña el movimiento del sobre») aparece cuando el objeto llegó

var _id := ""
var _objetivo: Callable      # () -> Rect2 en coordenadas globales (vacío: no hay qué señalar ahora)
var _texto := ""
var _op: Dictionary = {}
var _a := 0.0                # 0..1: aparece y se va con fundido
var _t := 0.0
var _r := Rect2()            # el objetivo, en coordenadas locales
var _papel := Rect2()
var _halo: Control
var _hoja: Control           # el papelito (ver `_dibujar_hoja`)
var _r_antes := Rect2()      # el objetivo el cuadro anterior (global), para saber si se está moviendo
var _quieta := 0.0           # segundos que lleva quieto
var _trasluz := 1.0          # (Esteban: «tapa la carta») con el mouse encima, el papelito se vuelve casi transparente


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # (Esteban: «la hoja con la textura bugeada») el grano, en mosaico
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_halo = Halo.new()
	_halo.visible = false
	add_child(_halo)
	_hoja = Control.new()
	_hoja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hoja.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_hoja.draw.connect(_dibujar_hoja)
	add_child(_hoja)


## Señala lo que devuelve `objetivo` con `texto`. Opciones: objeto (su silueta) o formas (() -> Array), radio, margen, lado
## ("izq", "der", "arriba", "abajo"; si no, donde haya lugar), sin_halo, gesto (() -> [desde, hasta] globales), tapar
## (() -> Rect2 global donde el halo no brilla).
func mostrar(id: String, objetivo: Callable, texto: String, op: Dictionary = {}) -> void:
	if id == _id:   # (la misma señal: no vuelve a aparecer, pero sigue a lo que cambie)
		_objetivo = objetivo
		_texto = texto
		_op = op
		_halo.formas = op.get("formas", Callable())
		_halo.tapar = op.get("tapar", Callable())
		return
	_id = id
	_objetivo = objetivo
	_texto = texto
	_op = op
	_a = 0.0
	_t = 0.0
	_halo.margen = float(op.get("margen", 10.0))
	_halo.radio = float(op.get("radio", 4.0))
	_halo.brillo = float(op.get("brillo", 1.0))   # (lo claro sobre claro, como las pestañas, necesita más)
	_halo.objeto = op.get("objeto", null)          # su silueta exacta (una copia del objeto)
	_halo.formas = op.get("formas", Callable())    # o su forma, recalculada a cada cuadro
	_halo.tapar = op.get("tapar", Callable())      # donde no va la luz
	set_process(true)


func ocultar() -> void:
	_id = ""


func activa() -> String:
	return _id


func _process(delta: float) -> void:
	_t += delta
	if size != get_viewport_rect().size:   # (toda la pantalla: el papelito se acomoda dentro de ella)
		position = Vector2.ZERO
		size = get_viewport_rect().size
	var r := Rect2()
	if _id != "" and _objetivo.is_valid():
		r = _objetivo.call()
	var hay := r.size.x > 0.5 and r.size.y > 0.5
	if hay and (r.position.distance_to(_r_antes.position) > 0.6 or r.size.distance_to(_r_antes.size) > 0.6):
		_quieta = 0.0   # todavía viene en camino (o se está moviendo): ni brillo ni papelito hasta que llegue
	else:
		_quieta += delta
	_r_antes = r
	if _a <= 0.0 and _quieta < QUIETA:
		hay = false
	_a = move_toward(_a, 1.0 if hay else 0.0, delta / (0.35 if hay else 0.18))
	var encima := _papel.has_point(get_local_mouse_position())
	_trasluz = move_toward(_trasluz, 0.12 if encima else 1.0, delta / 0.15)
	if hay:
		var inv := get_global_transform().affine_inverse()
		_r = Rect2(inv * r.position, (inv.basis_xform(r.size)).abs())
		_halo.rodear(_r)
	_halo.visible = _a > 0.0 and not _op.get("sin_halo", false)
	_halo.objeto = _op.get("objeto", null) if _halo.visible else null   # (la copia vive solo mientras se ve)
	_halo.fuerza = _a
	if _a <= 0.0 and _id == "":
		_halo.visible = false
		set_process(false)
	queue_redraw()
	_hoja.modulate.a = _a * _trasluz if _texto != "" else 0.0
	_hoja.queue_redraw()


func _draw() -> void:
	if _a <= 0.0:
		return
	var f: Font = Estilo.fuente(F_TITO)
	if _texto != "" and f != null:
		_papel = _donde_papel(f)
		if _op.get("lado", "") != "dentro":
			_flecha(_papel, _r)
	if _op.has("gesto") and (_op["gesto"] as Callable).is_valid():
		var g: Array = (_op["gesto"] as Callable).call()
		if g.size() == 2:
			var inv := get_global_transform().affine_inverse()
			_dedo(inv * (g[0] as Vector2), inv * (g[1] as Vector2))


## El papelito con su texto, en su propio nodo (`_hoja`): así el papel entero (sombra y grano incluidos) se aclara
## con el modulate del nodo, sobre la flecha.
func _dibujar_hoja() -> void:
	var f: Font = Estilo.fuente(F_TITO)
	if _texto == "" or f == null or _hoja.modulate.a <= 0.01:
		return
	Dibujo.papel(_hoja, _papel, Color(0.97, 0.94, 0.84), _texto.hash(), "lisa", 0.25)
	_hoja.draw_multiline_string(f, _papel.position + Vector2(8, 5 + f.get_ascent(TAM_LETRA)), _texto, HORIZONTAL_ALIGNMENT_CENTER,
		_papel.size.x - 16, TAM_LETRA, -1, C_PASTA)


## Dónde va el papelito: al lado del objeto donde haya más lugar (o el que se pidió), sin salirse de la pantalla y
## (Esteban: «tapa un poco la carta, y a lo mejor hay que releerla») sin tapar lo que se pide `evitar` ni el objeto:
## si el lado pedido lo tapa, se corre hacia afuera; si igual tapa, prueba los otros lados; si todos tapan, el que menos.
func _donde_papel(f: Font) -> Rect2:
	var t := f.get_multiline_string_size(_texto, HORIZONTAL_ALIGNMENT_CENTER, ANCHO_MAX, TAM_LETRA)
	var tam := Vector2(minf(t.x, ANCHO_MAX) + 16.0, t.y + 10.0)
	var lugar := {"izq": _r.position.x, "der": size.x - _r.end.x, "arriba": _r.position.y * 1.6, "abajo": (size.y - _r.end.y) * 1.6}
	var lados: Array = lugar.keys()
	lados.sort_custom(func(a, b): return lugar[a] > lugar[b])
	var pedido: String = _op.get("lado", "")
	if pedido != "":
		lados.erase(pedido)
		lados.push_front(pedido)
	if pedido == "dentro":
		return _papel_en(pedido, tam)
	var evitar: Array = [_r.grow(2.0)]
	if _op.has("evitar") and (_op["evitar"] as Callable).is_valid():
		var inv := get_global_transform().affine_inverse()
		for e in (_op["evitar"] as Callable).call():
			if (e as Rect2).has_area():
				evitar.append(Rect2(inv * (e as Rect2).position, (e as Rect2).size))
	# cada lado, en su lugar y corrido; gana el que menos tapa, pero sin alejarse: una flecha larga se ve peor que
	# tapar un poco (y tapar el objeto mismo, mucho peor que tapar la carta)
	var mejor := Rect2()
	var menos := INF
	for lado in lados:
		var propio := _papel_en(lado, tam)
		for r: Rect2 in [propio, _correr(propio, lado, evitar)]:
			var costo := r.intersection(evitar[0]).get_area() * 5.0
			for e in evitar.slice(1):
				costo += r.intersection(e).get_area()
			costo += maxf(_distancia(r, _r) - FLECHA_MAX, 0.0) * 400.0
			costo += lados.find(lado) * 0.5   # a igual costo, el lado pedido (o el de más lugar)
			if costo < menos:
				menos = costo
				mejor = r
	return mejor


## La distancia entre dos rectángulos (0 si se tocan).
static func _distancia(a: Rect2, b: Rect2) -> float:
	var dx := maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var dy := maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	return Vector2(dx, dy).length()


## El papelito corrido fuera de lo que tapa, a lo largo de su lado (arriba/abajo: a lo ancho; izq/der: a lo alto).
func _correr(r: Rect2, lado: String, evitar: Array) -> Rect2:
	for e: Rect2 in evitar:
		if not r.intersects(e):
			continue
		var eje := 0 if lado in ["arriba", "abajo"] else 1
		var antes := r
		antes.position[eje] = e.position[eje] - r.size[eje] - 4.0
		var despues := r
		despues.position[eje] = e.end[eje] + 4.0
		var orden: Array = [antes, despues] if absf(antes.position[eje] - r.position[eje]) < absf(despues.position[eje] - r.position[eje]) else [despues, antes]
		for q: Rect2 in orden:
			var dentro: bool = q.position.x >= 4.0 and q.end.x <= size.x - 4.0 and q.position.y >= 22.0 and q.end.y <= size.y - 4.0
			if dentro and not evitar.any(func(o): return q.intersects(o)):
				return q
	return r


func _papel_en(lado: String, tam: Vector2) -> Rect2:
	var c := _r.get_center()
	var p := Vector2.ZERO
	match lado:
		"dentro":   # (sin flecha) al pie, por dentro
			p = Vector2(c.x - tam.x / 2.0, _r.end.y - tam.y - 10.0)
		"izq": p = Vector2(_r.position.x - LEJOS - tam.x, c.y - tam.y / 2.0 - 14.0)
		"der": p = Vector2(_r.end.x + LEJOS, c.y - tam.y / 2.0 - 14.0)
		"arriba": p = Vector2(c.x - tam.x / 2.0 + 24.0, _r.position.y - LEJOS - tam.y)
		_: p = Vector2(c.x - tam.x / 2.0 + 24.0, _r.end.y + LEJOS)
	p.x = clampf(p.x, 4.0, size.x - tam.x - 4.0)
	p.y = clampf(p.y, 22.0, size.y - tam.y - 4.0)
	return Rect2(p, tam)


## La flecha: del canto del papelito al borde del objeto, curva apenas, de un solo polígono (cuerpo que se afina y
## punta), con su sombra corta. Se mece hacia el objeto.
func _flecha(papel: Rect2, r: Rect2) -> void:
	var obj := r.grow(float(_op.get("margen", 10.0)) * 0.35)
	var c := papel.get_center()
	if obj.has_point(c):
		return
	# la punta: donde la recta del papelito al CENTRO del objeto cruza su borde (apunta al objeto, no a una esquina)
	var hacia := obj.get_center() - c
	var t_borde := 1.0
	for eje in 2:
		if absf(hacia[eje]) > 0.001:
			for lim in [obj.position[eje], obj.end[eje]]:
				var t: float = (lim - c[eje]) / hacia[eje]
				if t > 0.0 and t < t_borde:
					var q := c + hacia * t
					var otro := 1 - eje
					if q[otro] >= obj.position[otro] - 0.01 and q[otro] <= obj.end[otro] + 0.01:
						t_borde = t
	var punta := c + hacia * t_borde
	# la cola: el canto del papelito que mira al objeto
	var cola := Vector2(clampf(punta.x, papel.position.x + 10.0, papel.end.x - 10.0), clampf(punta.y, papel.position.y + 6.0, papel.end.y - 6.0))
	if punta.x < papel.position.x:
		cola.x = papel.position.x - 3.0
	elif punta.x > papel.end.x:
		cola.x = papel.end.x + 3.0
	if punta.y < papel.position.y:
		cola.y = papel.position.y - 3.0
	elif punta.y > papel.end.y:
		cola.y = papel.end.y + 3.0
	var dir := (punta - cola)
	var largo := dir.length()
	if largo < 14.0:
		return
	dir /= largo
	var meneo := dir * (sin(_t * 4.2) * 2.2 - 1.0)
	punta += meneo
	cola += meneo * 0.4
	var normal := Vector2(-dir.y, dir.x)
	var ctrl := (cola + punta) / 2.0 + normal * largo * 0.18 * (1.0 if dir.x >= 0.0 else -1.0)
	var poli := _trazo(cola, ctrl, punta)
	var sombra := PackedVector2Array()
	for q in poli:
		sombra.append(q + Vector2(0.8, 1.4))
	draw_colored_polygon(sombra, Color(0, 0, 0, 0.22 * _a))
	draw_colored_polygon(poli, Color(C_PASTA, 0.92 * _a))


## Un trazo de lápiz con punta, como polígono: el cuerpo de la curva (de 2,8 a 1,8 px) y la punta (11 px de largo).
func _trazo(a: Vector2, c: Vector2, b: Vector2) -> PackedVector2Array:
	var n := 16
	var cab := 10.0
	var largo := a.distance_to(c) + c.distance_to(b)
	var t_fin := clampf(1.0 - cab / maxf(largo, 1.0), 0.2, 0.95)
	var izq := PackedVector2Array()
	var der := PackedVector2Array()
	var ult := Vector2.ZERO
	var dir_fin := Vector2.RIGHT
	for i in n + 1:
		var t := t_fin * i / n
		var p := a.lerp(c, t).lerp(c.lerp(b, t), t)
		var tg := ((c - a) * (1.0 - t) + (b - c) * t).normalized()
		var nr := Vector2(-tg.y, tg.x)
		var w := lerpf(1.4, 0.95, t / t_fin) * (1.0 + 0.08 * sin(i * 1.7))   # el pulso de la mano
		izq.append(p + nr * w)
		der.append(p - nr * w)
		ult = p
		dir_fin = tg
	var nr := Vector2(-dir_fin.y, dir_fin.x)
	var out := PackedVector2Array()
	out.append_array(izq)
	out.append(ult + nr * 4.6 - dir_fin * 1.5)
	out.append(b)
	out.append(ult - nr * 4.6 - dir_fin * 1.5)
	der.reverse()
	out.append_array(der)
	return out


## El dedo fantasma: aparece, aprieta, lleva hasta `b`, suelta (con una onda) y se va. Cada 2,6 s.
func _dedo(a: Vector2, b: Vector2) -> void:
	var ciclo := fmod(_t, 2.6)
	var mover := smoothstep(0.35, 1.55, ciclo)
	var p := a.lerp(b, mover)
	var vis := minf(smoothstep(0.0, 0.25, ciclo), 1.0 - smoothstep(1.9, 2.3, ciclo)) * _a
	if vis <= 0.0:
		return
	var apretado := smoothstep(0.15, 0.35, ciclo) * (1.0 - smoothstep(1.55, 1.75, ciclo))
	# el rastro: puntitos por donde ya pasó (separados: no se pisan)
	var largo := a.distance_to(b)
	var k := 0.0
	while k < largo * mover - 6.0:
		draw_circle(a.lerp(b, k / largo), 1.3, Color(1, 0.95, 0.82, 0.55 * vis))
		k += 7.0
	if ciclo > 1.55 and ciclo < 2.1:   # al soltar: una onda
		var o := (ciclo - 1.55) / 0.55
		draw_arc(p, 7.0 + o * 10.0, 0.0, TAU, 32, Color(1, 0.95, 0.82, (1.0 - o) * 0.7 * vis), 1.2, true)
	draw_circle(p + Vector2(1.0, 2.0), 7.0 - apretado * 1.5, Color(0, 0, 0, 0.18 * vis))
	draw_circle(p, 7.0 - apretado * 1.5, Color(1, 0.97, 0.9, 0.62 * vis))
	draw_circle(p, 3.0, Color(1, 1, 1, 0.5 * vis * apretado))
