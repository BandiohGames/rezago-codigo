extends RefCounted
## CROMO (Esteban, 18-oct): una textura que se agranda y se INCLINA hacia donde está el cursor, como los cromos de Steam.
## No hay 3D de verdad: la textura se dibuja como una malla de cuadritos cuyas esquinas se giran y se proyectan con
## perspectiva (un cuadrito solo se estiraría en diagonal). El lado que se aleja se achica y se oscurece un poco.
## `inclinacion`: de -1 a 1 en cada eje (hacia dónde apunta el cursor respecto del centro: a la derecha = el borde
## derecho se hunde). Con (0, 0) sale idéntico a un `draw_texture_rect`.

const PASOS := 8          # cuadritos por lado
const ANGULO := 0.5       # radianes de giro con la inclinación al máximo
const DISTANCIA := 3.2    # la «cámara» (en medios lados de la textura): más lejos, menos perspectiva


## Dibuja `tex` en `caja` inclinada. `sombra`: desplazamiento de su sombra (cero, sin sombra).
## `grosor` (px, 0 = plano): el canto de una tarjeta (26-oct, Esteban: «un ligero grosor» para el carnet de Tito). Es una extrusión de
## verdad: el mismo dibujo repetido hacia el fondo, y con la inclinación el fondo se corre con la perspectiva, así el canto se ve del
## lado que se hunde (hacia el cursor). Siempre hay un filo fino por los cuatro lados y la cámara «mira desde arriba» un poco, para
## que el de abajo se vea también en reposo.
const _CANTO := Color(0.74, 0.66, 0.5)
const _CANTO_HONDO := Color(0.36, 0.3, 0.22)
const _CAPAS := 5

static func textura(ci: CanvasItem, tex: Texture2D, caja: Rect2, inclinacion: Vector2, sombra: Vector2 = Vector2.ZERO, grosor: float = 0.0) -> void:
	if tex == null:
		return
	if grosor <= 0.0 and inclinacion.length_squared() < 0.0001:   # plana y quieta: un solo dibujo
		if sombra != Vector2.ZERO:
			ci.draw_texture_rect(tex, Rect2(caja.position + sombra, caja.size), false, Color(0, 0, 0, 0.22))
		ci.draw_texture_rect(tex, caja, false)
		return
	var ay := inclinacion.x * ANGULO
	var ax := inclinacion.y * ANGULO
	var med := caja.size / 2.0
	var uvs: Array = []
	var pts := _puntos(caja, ay, ax, 0.0, uvs)
	var cols: Array = []
	for j in PASOS + 1:
		for i in PASOS + 1:
			var x := (float(i) / PASOS - 0.5) * 2.0
			var y := (float(j) / PASOS - 0.5) * 2.0
			var luz := clampf(1.0 - 0.3 * maxf(x * sin(ay) + y * sin(ax), 0.0), 0.6, 1.0)
			cols.append(Color(luz, luz, luz, 1.0))
	if sombra != Vector2.ZERO:
		_malla(ci, tex, pts, cols, uvs, sombra + Vector2(0, grosor), true)
	if grosor > 0.0:
		var dd := grosor / maxf(med.x, 1.0)   # el grosor en «medios lados»
		for k in range(_CAPAS, 0, -1):
			var t := float(k) / _CAPAS
			var fondo := _puntos(caja, ay, ax, dd * t, [])
			var cc: Color = _CANTO_HONDO.lerp(_CANTO, 1.0 - t * 0.85)
			var cols_k: Array = []
			for c: Color in cols:
				cols_k.append(Color(c.r * cc.r, c.g * cc.g, c.b * cc.b, 1.0))
			_malla(ci, tex, fondo, cols_k, uvs, Vector2(0, grosor * 0.6 * t), false)
		var filo: Array = []
		for c: Color in cols:
			filo.append(Color(c.r * _CANTO.r, c.g * _CANTO.g, c.b * _CANTO.b, 1.0))
		for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			_malla(ci, tex, pts, filo, uvs, d * maxf(grosor * 0.5, 1.2), false)
	_malla(ci, tex, pts, cols, uvs, Vector2.ZERO, false)


## Los vértices de la malla: con `hondo` (en medios lados) se empujan hacia el fondo (la cara de atrás), con su perspectiva.
static func _puntos(caja: Rect2, ay: float, ax: float, hondo: float, uvs: Array) -> Array:
	var centro := caja.get_center()
	var med := caja.size / 2.0
	var pts: Array = []
	for j in PASOS + 1:
		for i in PASOS + 1:
			var u := float(i) / PASOS
			var v := float(j) / PASOS
			var x := (u - 0.5) * 2.0
			var y := (v - 0.5) * 2.0
			var z := x * sin(ay) + y * sin(ax)
			var px := x * cos(ay) + hondo * sin(ay)
			var py := y * cos(ax) + hondo * sin(ax)
			var s := DISTANCIA / (DISTANCIA + z + hondo)
			pts.append(centro + Vector2(px, py) * s * med)
			if uvs.is_empty() or uvs.size() < pts.size():
				uvs.append(Vector2(u, v))
	return pts


static func _malla(ci: CanvasItem, tex: Texture2D, pts: Array, cols: Array, uvs: Array, desp: Vector2, oscura: bool) -> void:
	var n := PASOS + 1
	for j in PASOS:
		for i in PASOS:
			var a := j * n + i
			var q := PackedVector2Array([pts[a] + desp, pts[a + 1] + desp, pts[a + n + 1] + desp, pts[a + n] + desp])
			var c4 := PackedColorArray([cols[a], cols[a + 1], cols[a + n + 1], cols[a + n]])
			if oscura:
				c4 = PackedColorArray([Color(0, 0, 0, 0.22), Color(0, 0, 0, 0.22), Color(0, 0, 0, 0.22), Color(0, 0, 0, 0.22)])
			ci.draw_primitive(q, c4, PackedVector2Array([uvs[a], uvs[a + 1], uvs[a + n + 1], uvs[a + n]]), tex)


## El destello de la lámpara sobre algo redondo (una chapita): una mancha blanda que se corre al lado contrario de
## donde apunta el cursor, más fuerte cuanto más inclinada.
static func destello(ci: CanvasItem, c: Vector2, r: float, inclinacion: Vector2) -> void:
	var f := minf(inclinacion.length(), 1.0)
	if f < 0.02:
		return
	var p := c - inclinacion.limit_length(1.0) * r * 0.32
	for q in 6:
		ci.draw_circle(p, r * (0.5 - q * 0.07), Color(1, 1, 1, 0.045 * f))


## Hacia dónde apunta el cursor respecto de un centro, de -1 a 1 (con `radio` como el borde).
static func hacia(raton: Vector2, centro: Vector2, radio: float) -> Vector2:
	return ((raton - centro) / maxf(radio, 1.0)).limit_length(1.0)


## El tamaño al agrandarse: `p` va de 0 a 1 a velocidad constante y se suaviza (arranca y llega despacio, sin tirón).
static func crecer(p: float, hasta: float) -> float:
	return lerpf(1.0, hasta, smoothstep(0.0, 1.0, p))


## Un paso de la animación: la inclinación y el tamaño van tras su objetivo, suave (independiente de los cuadros por segundo).
static func seguir(actual: Vector2, objetivo: Vector2, delta: float, rapidez: float = 14.0) -> Vector2:
	return actual.lerp(objetivo, 1.0 - exp(-rapidez * delta))
