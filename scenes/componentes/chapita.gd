extends Control
## Una CHAPITA de logro (E3, PROPUESTA_LOGROS.md): una chapa de bebida de las de antes, con su falda de pliegues. Desde
## el 18-oct cada una es un PNG pintado (`art/chapitas/<id>.png`). Desde el 19-oct se dibuja como una chapa de VERDAD:
## - la luz es por píxel (shader `_LUZ`) con un mapa de relieve sacado del contorno de cada dibujo (`art/chapitas/relieve/`,
##   lo genera herramientas/relieve_chapitas.py): los pliegues brillan de un lado y se oscurecen del otro, y eso se da
##   vuelta al inclinarla. El oro brilla como metal; el esmalte, con un brillo más fino. Al dibujo del centro NO se le
##   pone relieve (la ilustración no es plasticina): solo recibe el reflejo.
## - inclinada, es una malla redonda con altura (el centro plano, la falda que cae), y debajo asoma su canto.
## La usan el tablero de logros (menú), el aviso sobre la mesa (la deja la manga de Tito) y la boleta del almacén.
## La sombra la dibuja este nodo; la chapa, su hijo `_cara` (que es el que lleva el shader).

const Estilo := preload("res://scenes/componentes/estilo.gd")
## El arte de cada chapita (Esteban, 18-oct): un PNG por logro, con su borde dorado y su esmalte. Van con `preload`: una
## textura que se carga por primera vez DENTRO de un `_draw` sale en blanco.
const TEXS := {
	"conforme": preload("res://art/chapitas/conforme.png"),
	"noche_redonda": preload("res://art/chapitas/noche_redonda.png"),
	"sin_preguntar": preload("res://art/chapitas/sin_preguntar.png"),
	"cartero_de_oficio": preload("res://art/chapitas/cartero_de_oficio.png"),
	"saco_al_dia": preload("res://art/chapitas/saco_al_dia.png"),
	"a_la_primera": preload("res://art/chapitas/a_la_primera.png"),
	"manana_tibia": preload("res://art/chapitas/manana_tibia.png"),
	"manana_nublada": preload("res://art/chapitas/manana_nublada.png"),
	"manana_lluvia": preload("res://art/chapitas/manana_lluvia.png"),
	"del_norte": preload("res://art/chapitas/del_norte.png"),
	"la_de_la_caja": preload("res://art/chapitas/la_de_la_caja.png"),
	"ser_eliseo": preload("res://art/chapitas/ser_eliseo.png"),
	"album": preload("res://art/chapitas/album.png"),
	"lata_llena": preload("res://art/chapitas/lata_llena.png"),
	"ojo_de_relojero": preload("res://art/chapitas/ojo_de_relojero.png"),
	"polo_norte": preload("res://art/chapitas/polo_norte.png"),
	"pan_pal_tito": preload("res://art/chapitas/pan_pal_tito.png"),
	"velas": preload("res://art/chapitas/velas.png"),
	"tablones": preload("res://art/chapitas/tablones.png"),   # (19-oct) provisoria: la tapa de «velas» con el puente
	"fono_1979": preload("res://art/chapitas/fono_1979.png"),
	"lo_que_borro": preload("res://art/chapitas/lo_que_borro.png"),
	"el_carnet": preload("res://art/chapitas/el_carnet.png"),
	"numero_equivocado": preload("res://art/chapitas/numero_equivocado.png"),
	"el_criptograma": preload("res://art/chapitas/el_criptograma.png")
}
const LLENO := 0.961   # el borde del dibujo ocupa esta parte del lienzo (de lado a lado)

## La malla inclinada (en radios del lienzo): más anillos donde la chapa se dobla.
const ANILLOS := [0.0, 0.3, 0.55, 0.72, 0.78, 0.82, 0.86, 0.89, 0.92, 0.95, 0.98, 1.0]
const GAJOS := 64
const ANGULO := 0.5       # radianes de giro con la inclinación al máximo (como el cromo)
const DISTANCIA := 3.2    # la «cámara», en radios del lienzo
const CAIDA := 0.09       # cuánto cae la falda (en radios)
const CANTO := 0.13       # la profundidad del borde de abajo: lo que asoma del lado que se levanta

const _LUZ := """
shader_type canvas_item;
uniform sampler2D relieve : filter_linear_mipmap;
uniform vec2 inclinacion = vec2(0.0);
uniform float angulo = 0.5;
uniform float brillo = 0.0;

vec3 girar(vec3 v, float ay, float ax) {   // la chapa gira (z hacia quien mira; la misma cuenta que la malla)
	v = vec3(v.x * cos(ay) + v.z * sin(ay), v.y, v.z * cos(ay) - v.x * sin(ay));
	return vec3(v.x, v.y * cos(ax) + v.z * sin(ax), v.z * cos(ax) - v.y * sin(ax));
}

void fragment() {
	vec4 rel = texture(relieve, UV);
	vec3 n = vec3(rel.rg * 2.0 - 1.0, 0.0);
	n.z = sqrt(max(1.0 - dot(n.xy, n.xy), 0.0));
	float ay = inclinacion.x * angulo;
	float ax = inclinacion.y * angulo;
	n = girar(n, ay, ax);
	// la lámpara está cerca (arriba a la izquierda) y el ojo también: cada punto la ve desde otro lado, así que el
	// reflejo es una mancha que recorre la chapa al inclinarla, no un fogonazo que la quema entera
	vec3 p0 = vec3((UV - 0.5) * 2.0, 0.0);
	vec3 p = girar(p0, ay, ax);
	vec3 lampara = vec3(-2.0, -2.6, 3.5);
	vec3 luz = normalize(lampara - p);
	vec3 ojo = normalize(vec3(0.0, 0.0, 3.2) - p);
	float d = max(dot(n, luz), 0.0);
	float d0 = normalize(lampara - p0).z;   // plana y quieta: igual al dibujo
	float sombra = clamp((0.35 + 0.65 * d) / (0.35 + 0.65 * d0), 0.45, 1.22);
	float metal = rel.b;
	sombra = mix(mix(1.0, sombra, 0.55), sombra, metal);   // el esmalte no se oscurece ni se aclara tanto como el oro
	float sp = max(dot(n, normalize(luz + ojo)), 0.0);
	vec3 base = COLOR.rgb;
	vec3 reflejo = metal * pow(sp, 18.0) * 0.75 * (base * 1.25 + 0.08) + (1.0 - metal) * pow(sp, 46.0) * 0.38 * vec3(1.0);
	vec3 rgb = base * sombra + reflejo;
	rgb = mix(rgb, vec3(1.0, 0.97, 0.85), 0.45 * brillo);
	COLOR = vec4(rgb, COLOR.a);
}
"""
static var _shader: Shader
static var _relieves := {}

var logro: Dictionary = {}:
	set(v):
		logro = v
		_actualizar()
var brillo := 0.0:   # 0..1: recién llegada, destella un momento
	set(v):
		brillo = v
		_actualizar()
var inclinacion := Vector2.ZERO:   # de -1 a 1: hacia dónde la mira el cursor (en el tablero)
	set(v):
		inclinacion = v
		_actualizar()
var radio := 0.0:      # si es cero, el que cabe en el nodo
	set(v):
		radio = v
		_actualizar()
var levanta := 0.0:    # 0..1: levantada del corcho (su sombra se aleja)
	set(v):
		levanta = v
		queue_redraw()
var _cara: Cara


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cara = Cara.new()
	_cara.chapita = self
	_cara.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cara.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # el dibujo se achica mucho: con mipmaps se ve nítido
	_cara.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cara)
	resized.connect(_actualizar)
	_actualizar()


func _r() -> float:
	return radio if radio > 0.0 else minf(size.x, size.y) / 2.0 - 2.0


func _actualizar() -> void:
	queue_redraw()
	if _cara == null:
		return
	var rel: Texture2D = relieve_de(str(logro.get("id", "")))
	if rel != null and TEXS.has(str(logro.get("id", ""))):
		if not (_cara.material is ShaderMaterial):
			if _shader == null:
				_shader = Shader.new()
				_shader.code = _LUZ
			var m := ShaderMaterial.new()
			m.shader = _shader
			m.set_shader_parameter("angulo", ANGULO)
			_cara.material = m
		var mat := _cara.material as ShaderMaterial
		mat.set_shader_parameter("relieve", rel)
		mat.set_shader_parameter("inclinacion", inclinacion)
		mat.set_shader_parameter("brillo", brillo)
	else:
		_cara.material = null
	_cara.queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var r := _r()
	var e := clampf(levanta, 0.0, 1.0)
	draw_circle(c + Vector2(r * 0.12, r * 0.2), r * 1.0, Color(0, 0, 0, 0.32))   # su sombra
	if e > 0.0:
		draw_circle(c + Vector2(r * 0.14, r * 0.3), r * 1.0, Color(0, 0, 0, 0.18 * e))   # al levantarse, su sombra se aleja


## El relieve de una chapita (cargado una vez, fuera de `_draw`).
static func relieve_de(id: String) -> Texture2D:
	if not _relieves.has(id):
		var ruta := "res://art/chapitas/relieve/%s.png" % id
		_relieves[id] = load(ruta) if ResourceLoader.exists(ruta) else null
	return _relieves[id]


## Lo que queda en el corcho donde iría una chapita que todavía no tienes.
## (26-oct, Esteban: «que siga la silueta real de las chapas y no sea un círculo») Se dibuja el contorno de su PNG (la
## chapa tiene falda de pliegues), con una línea fina y definida. `resaltada`: el cursor está encima.
static func dibujar_hueco(ci: CanvasItem, c: Vector2, r: float, id: String = "", resaltada: bool = false) -> void:
	var sil := _silueta(id)
	var linea := Color(1, 0.95, 0.8, 0.7) if resaltada else Color(0.16, 0.1, 0.05, 0.6)
	if sil.size() < 3:   # (sin arte propio: el círculo de siempre)
		ci.draw_circle(c, r * 0.95, Color(1, 0.95, 0.85, 0.12))
		ci.draw_arc(c, r * 0.95, 0.0, TAU, 40, linea, 0.3, true)
		return
	var med := r / LLENO
	var pts := PackedVector2Array()
	for v in sil:
		pts.append(c + v * med)
	ci.draw_colored_polygon(pts, Color(0.1, 0.06, 0.03, 0.2))
	pts.append(pts[0])
	ci.draw_polyline(pts, linea, 0.3, true)


static var _siluetas := {}   # id → contorno exterior del PNG, en -1..1 del lienzo


## El contorno exterior (el polígono más grande de lo opaco) de una chapita, sacado una sola vez de la transparencia de su PNG.
static func _silueta(id: String) -> PackedVector2Array:
	if _siluetas.has(id):
		return _siluetas[id]
	var out := PackedVector2Array()
	var tex: Texture2D = TEXS.get(id)
	var img: Image = tex.get_image() if tex else null
	if img != null:
		if img.is_compressed():
			img.decompress()
		var bm := BitMap.new()
		bm.create_from_image_alpha(img, 0.5)
		var mejor := 0.0
		for pol in bm.opaque_to_polygons(Rect2i(Vector2i.ZERO, img.get_size()), 1.5):
			var area := 0.0
			for i in pol.size():
				area += (pol[i] as Vector2).cross(pol[(i + 1) % pol.size()])
			if absf(area) > mejor:
				mejor = absf(area)
				out = PackedVector2Array()
				for v in pol:
					out.append(((v as Vector2) / Vector2(img.get_size()) - Vector2(0.5, 0.5)) * 2.0)
	_siluetas[id] = out
	return out


## La chapa misma (con el shader de luz puesto).
class Cara extends Control:
	var chapita: Control

	func _draw() -> void:
		var c := size / 2.0
		var r: float = chapita._r()
		var l: Dictionary = chapita.logro
		var tex: Texture2D = TEXS.get(str(l.get("id", "")))
		if tex == null:   # (sin arte propio: un esmalte liso de su color; todas las chapitas del juego traen el suyo)
			draw_circle(c, r, Color("8d8a80"))
			draw_circle(c, r * 0.86, Color(str(l.get("color", "#7a4a22"))))
			if chapita.brillo > 0.0:
				draw_circle(c, r * 0.86, Color(1, 0.97, 0.85, 0.45 * chapita.brillo))
			return
		var med := r / LLENO   # medio lado del lienzo
		var inc: Vector2 = chapita.inclinacion
		if inc.length_squared() < 0.0001:
			draw_texture_rect(tex, Rect2(c - Vector2(med, med), Vector2(med, med) * 2.0), false)
			return
		_malla(tex, c, med, inc, CANTO, Color(0.42, 0.33, 0.18))   # el canto: la misma chapa, más abajo y oscura
		_malla(tex, c, med, inc, 0.0, Color.WHITE)

	## La chapa como malla redonda girada y vista en perspectiva. `hondo`: cuánto más abajo (el canto).
	func _malla(tex: Texture2D, c: Vector2, med: float, inc: Vector2, hondo: float, col: Color) -> void:
		var ay := inc.x * ANGULO
		var ax := inc.y * ANGULO
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var cols := PackedColorArray()
		for ri in ANILLOS.size():
			var rho: float = ANILLOS[ri]
			var w := -hondo - CAIDA * smoothstep(0.84, 0.98, rho)   # hacia quien mira: la falda cae
			for g in (1 if ri == 0 else GAJOS):
				var a := TAU * g / GAJOS
				var x := cos(a) * rho
				var y := sin(a) * rho
				# el mismo giro que la normal del shader (y, cuando la inclinación es a la derecha, el borde derecho se hunde)
				var x1 := x * cos(ay) + w * sin(ay)
				var w1 := w * cos(ay) - x * sin(ay)
				var y2 := y * cos(ax) + w1 * sin(ax)
				var w2 := w1 * cos(ax) - y * sin(ax)
				var s := DISTANCIA / (DISTANCIA - w2)
				pts.append(c + Vector2(x1, y2) * s * med)
				uvs.append(Vector2(0.5 + x * 0.5, 0.5 + y * 0.5))
				cols.append(col)
		var idx := PackedInt32Array()
		for g in GAJOS:   # el centro: un abanico
			idx.append_array([0, 1 + g, 1 + (g + 1) % GAJOS])
		for ri in range(1, ANILLOS.size() - 1):
			var a0 := 1 + (ri - 1) * GAJOS
			var a1 := a0 + GAJOS
			for g in GAJOS:
				var g1 := (g + 1) % GAJOS
				idx.append_array([a0 + g, a1 + g, a1 + g1, a0 + g, a1 + g1, a0 + g1])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())
