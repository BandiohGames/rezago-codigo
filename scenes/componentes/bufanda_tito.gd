extends Control
## LA BUFANDA DE TITO (21-oct): una cinta de tela que cuelga del hombro por el brazo y se mueve con él. Ya no va pintada en la imagen de la
## manga: es su propia textura (`art/objetos/bufanda_manga.png`, la de la tienda enderezada: `herramientas/pintar_bufanda_manga/`) y se dibuja
## sobre una cadena de nodos con inercia (verlet). Cada nodo busca su lugar de reposo sobre el brazo con un resorte, así que cuando la mano baja
## o se detiene la tela se queda atrás, se mece y se asienta; los flecos, con el resorte más flojo, se balancean más.
##
## Va de hijo de la manga (mismo origen). Las posiciones se simulan en coordenadas GLOBALES, así lo que se mueve la manga lo siente la tela.

const Estilo := preload("res://scenes/componentes/estilo.gd")

const TEX_CUERPO := 262.0      # lo que miden las tres franjas juntas en la textura (px); a los lados quedan los márgenes
const FILAS_CUERPO := 2000.0   # las filas de tela antes de los nudos
const FILAS_FLECO := 108.0     # y las del fleco, hasta el final de la textura
const TRAMOS := 16             # tramos de tela
const TRAMOS_FLECO := 3        # y de fleco
const COLUMNAS := 4            # divisiones a lo ancho (la tela se curva: el sombreado va por vértice)
const ANCHO := 198.0           # lo que mide de ancho la tela, en px de la imagen de la manga (724×2172): más ancha que antes
const Y_ARRIBA := -170.0       # de dónde cuelga (sobre el borde de la imagen: nace en el hombro)
const Y_NUDO := 1500.0         # y dónde quedan los nudos del fleco
const LARGO_FLECO := 140.0     # lo que cuelga el fleco
const ALTO_IMAGEN := 2172.0

## La tela va apoyada en el brazo: hacia arriba y abajo lo sigue casi pegada (resorte duro) y hacia los lados queda suelta (resorte blando),
## así que cuando la mano sube o baja no se pliega: se mece de lado, como aleteando, y los flecos se atrasan y rebotan.
const RESORTE_X := 44.0        # qué tanto vuelve a su lugar de lado (1/s²)
const RESORTE_Y := 150.0       # y de arriba abajo
const RESORTE_FLECO_X := 28.0  # los flecos, más sueltos
const RESORTE_FLECO_Y := 60.0
const GRAVEDAD := 120.0        # los flecos se dejan caer (se asientan un par de px más abajo de su reposo)
const ALETEO := 0.11           # cuánto empuja de lado el movimiento de la mano a lo que cuelga libre
const HEREDA := 0.92           # la parte del movimiento del brazo que la tela acompaña de inmediato
const RETIENE := 0.012         # la velocidad que le queda a un nodo después de un segundo (el roce con el aire y con la manga)
const SUBPASOS := 2

var _esc := 1.0                # px de la manga por px de su imagen
var _tex: Texture2D
var _p := PackedVector2Array()         # posición de cada nodo (globales)
var _q := PackedVector2Array()         # y en el paso anterior
var _reposo := PackedVector2Array()    # su lugar sobre el brazo (locales a la manga, en px de la manga)
var _largos := PackedFloat32Array()    # lo que mide cada tramo
var _v := PackedFloat32Array()         # la fila de la textura que cae en cada nodo
var _t := 0.0
var _base_antes := Vector2.ZERO        # dónde estaba la manga el cuadro anterior (su velocidad mueve la tela)
var _primera := true           # en el primer cuadro la manga ya está en su lugar: ahí se acomoda la tela (antes no se sabe dónde está)


func armar(esc: float) -> void:
	_esc = esc
	_tex = Estilo.objeto("bufanda_manga")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reposo.clear()
	_v.clear()
	for i in range(TRAMOS + TRAMOS_FLECO + 1):
		var y: float
		var fila: float
		if i <= TRAMOS:
			y = lerpf(Y_ARRIBA, Y_NUDO, float(i) / TRAMOS)
			fila = float(i) / TRAMOS * FILAS_CUERPO
		else:
			var j := float(i - TRAMOS) / TRAMOS_FLECO
			y = Y_NUDO + j * LARGO_FLECO
			fila = FILAS_CUERPO + j * FILAS_FLECO
		_reposo.append(_camino(y) * _esc)
		_v.append(fila)
	_largos.clear()
	for i in range(_reposo.size() - 1):
		_largos.append(_reposo[i].distance_to(_reposo[i + 1]))
	var base := global_position
	_p.clear()
	_q.clear()
	for r in _reposo:
		_p.append(base + r)
		_q.append(base + r)
	set_process(true)


## Por dónde cae la tela cuando está quieta (px de la imagen de la manga): baja por el borde derecho, con una S suave, y se va separando
## del brazo hacia abajo, como una bufanda suelta.
func _camino(y: float) -> Vector2:
	var t := maxf(y, 0.0) / Y_NUDO
	var x := 418.0 + 36.0 * sin(t * 2.9 + 0.25) + 70.0 * pow(t, 1.6)
	if y > Y_NUDO:   # el fleco sigue la dirección en que bajaba
		x += 14.0 * (y - Y_NUDO) / LARGO_FLECO
	return Vector2(x, y)


func _process(delta: float) -> void:
	if _p.size() < 2:
		return
	var dt := minf(delta, 1.0 / 30.0)
	_t += dt
	var base := global_position
	if _primera:
		_primera = false
		_base_antes = base
		for i in _p.size():
			_p[i] = base + _reposo[i]
			_q[i] = _p[i]
		queue_redraw()
		return
	var mov := base - _base_antes
	var v_manga := mov / maxf(delta, 0.001)   # px/s: la mano baja, sube o se queda
	_base_antes = base
	# la tela va apoyada en el brazo: hereda casi todo lo que éste se mueve (si no, un salto de la mano la arrastraría de golpe y se
	# descontrolaría); lo que le queda de atraso lo corrigen los resortes
	for i in range(2, _p.size()):
		_p[i] += mov * HEREDA
		_q[i] += mov * HEREDA
	var h := dt / SUBPASOS
	var retiene := pow(RETIENE, h)
	var n := _p.size()
	for _paso in SUBPASOS:
		for i in n:
			var reposo := base + _reposo[i] + Vector2(sin(_t * 1.1 + i * 0.45) * 2.4, 0.0) * (float(i) / n)   # respira apenas
			if i < 2:   # arriba está sujeta al brazo
				_p[i] = reposo
				_q[i] = reposo
				continue
			var fleco := i > TRAMOS
			var libre := float(i) / (n - 1)   # lo de abajo cuelga más suelto
			var dx := reposo.x - _p[i].x
			var dy := reposo.y - _p[i].y
			var a := Vector2(dx * (RESORTE_FLECO_X if fleco else RESORTE_X), dy * (RESORTE_FLECO_Y if fleco else RESORTE_Y))
			if fleco:
				a.y += GRAVEDAD
			a.x += -v_manga.y * ALETEO * libre * sin(i * 0.55 + _t * 5.5)   # al subir o bajar la mano, la tela aletea
			var v := (_p[i] - _q[i]) * retiene
			_q[i] = _p[i]
			_p[i] = _p[i] + v + a * h * h
		for _it in 4:   # la tela no se estira (pero sí se afloja)
			for i in range(n - 1):
				var d := _p[i + 1] - _p[i]
				var l := d.length()
				if l <= _largos[i] or l < 0.001:
					continue
				var corr := d * ((l - _largos[i]) / l)
				if i < 2:
					_p[i + 1] -= corr
				else:
					_p[i] += corr * 0.5
					_p[i + 1] -= corr * 0.5
	queue_redraw()


func _draw() -> void:
	if _p.size() < 2 or _tex == null or _primera:
		return
	var n := _p.size()
	var base := global_position
	var loc := PackedVector2Array()
	for p in _p:
		loc.append(p - base)
	var tw := float(_tex.get_width())
	var th := float(_tex.get_height())
	var margen := (tw - TEX_CUERPO) * 0.5
	var medio := ANCHO * _esc * 0.5 * (tw / TEX_CUERPO)   # medio ancho de TODA la textura (con sus márgenes)
	# la tangente y la normal de cada nodo; donde la cinta se dobla de golpe se angosta (se ve de canto)
	var nor := PackedVector2Array()
	var ancho := PackedFloat32Array()
	for i in n:
		var a := loc[maxi(i - 1, 0)]
		var b := loc[mini(i + 1, n - 1)]
		var dir := (b - a).normalized()
		nor.append(Vector2(dir.y, -dir.x))   # hacia la derecha cuando baja: así los cuadriláteros quedan en el sentido que Godot triangula
		var giro := 0.0
		if i > 0 and i < n - 1:
			giro = absf((loc[i + 1] - loc[i]).angle_to(loc[i] - loc[i - 1]))
		ancho.append(medio * (1.0 + 0.04 * sin(i * 0.7 + _t * 0.6)) * (1.0 - clampf(giro * 1.3, 0.0, 0.4)))
	var filas: Array = []   # [columna][nodo] → punto
	for c in range(COLUMNAS + 1):
		var u := 2.0 * c / COLUMNAS - 1.0
		var col := PackedVector2Array()
		for i in n:
			col.append(loc[i] + nor[i] * ancho[i] * u)
		filas.append(col)
	# la sombra sobre la manga y la mesa (más lejos donde cuelga libre)
	for capa in 2:
		var off := Vector2(3.0, 5.0) if capa == 0 else Vector2(8.0, 12.0)
		var alfa := 0.20 if capa == 0 else 0.10
		for i in range(n - 1):
			var s := PackedVector2Array([filas[0][i] + off, filas[COLUMNAS][i] + off, filas[COLUMNAS][i + 1] + off, filas[0][i + 1] + off])
			var cs := Color(0, 0, 0, alfa)
			_cuadro(s, PackedColorArray([cs, cs, cs, cs]), PackedVector2Array(), null)
	# la tela
	for i in range(n - 1):
		var cuerpo := i < TRAMOS
		var v0 := _v[i] / th
		var v1 := _v[i + 1] / th
		for c in range(COLUMNAS):
			var pts := PackedVector2Array([filas[c][i], filas[c + 1][i], filas[c + 1][i + 1], filas[c][i + 1]])
			var uvs := PackedVector2Array([Vector2(float(c) / COLUMNAS, v0), Vector2(float(c + 1) / COLUMNAS, v0),
				Vector2(float(c + 1) / COLUMNAS, v1), Vector2(float(c) / COLUMNAS, v1)])
			var cols := PackedColorArray([_tono(c, i, cuerpo, tw, margen), _tono(c + 1, i, cuerpo, tw, margen),
				_tono(c + 1, i + 1, cuerpo, tw, margen), _tono(c, i + 1, cuerpo, tw, margen)])
			_cuadro(pts, cols, uvs, _tex)


## El sombreado de un vértice: el tejido se curva hacia los bordes (más oscuro), la lámpara está arriba a la izquierda y la
## cinta que se tuerce se ve más oscura (lo que mira de canto recibe menos luz). Los flecos no llevan sombreado de borde.
func _tono(c: int, i: int, cuerpo: bool, tw: float, margen: float) -> Color:
	var u := float(c) / COLUMNAS
	var ub := clampf((u * tw - margen) / TEX_CUERPO, 0.0, 1.0)
	var f := 1.0
	if cuerpo:
		f = 0.74 + 0.26 * pow(sin(PI * ub), 0.4)
	f *= 1.10 - 0.22 * ub
	var giro := 0.0
	if i > 0 and i < _p.size() - 1:
		giro = absf((_p[i + 1] - _p[i]).angle_to(_p[i] - _p[i - 1]))
	f *= 1.0 - clampf(giro * 0.9, 0.0, 0.3)
	return Color(f, f, f, 1.0)


## Un cuadrilátero de la cinta; si quedó degenerado (nodos casi juntos o cruzados) no se dibuja, en vez de llenar la consola de errores.
func _cuadro(pts: PackedVector2Array, cols: PackedColorArray, uvs: PackedVector2Array, tex: Texture2D) -> void:
	var area := 0.0
	for k in 4:
		var a := pts[k]
		var b := pts[(k + 1) % 4]
		area += a.x * b.y - b.x * a.y
	if absf(area) < 0.6:
		return
	# (un cuadrilátero que se cruza —la cinta dada vuelta— no se puede triangular: se descarta)
	var d1 := (pts[1] - pts[0]).cross(pts[2] - pts[1])
	var d2 := (pts[2] - pts[1]).cross(pts[3] - pts[2])
	var d3 := (pts[3] - pts[2]).cross(pts[0] - pts[3])
	var d4 := (pts[0] - pts[3]).cross(pts[1] - pts[0])
	if not ((d1 >= 0 and d2 >= 0 and d3 >= 0 and d4 >= 0) or (d1 <= 0 and d2 <= 0 and d3 <= 0 and d4 <= 0)):
		return
	if area < 0.0:   # el sentido que Godot triangula; si quedó al revés (la cinta se dio vuelta) se da vuelta el cuadro también
		pts = PackedVector2Array([pts[3], pts[2], pts[1], pts[0]])
		cols = PackedColorArray([cols[3], cols[2], cols[1], cols[0]])
		if not uvs.is_empty():
			uvs = PackedVector2Array([uvs[3], uvs[2], uvs[1], uvs[0]])
	draw_polygon(pts, cols, uvs, tex)
