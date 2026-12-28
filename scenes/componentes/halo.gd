extends Control
## EL HALO (19-oct, Esteban: «el marco amarillo es demasiado simple; que el objeto mismo brille, como respirando»; y
## después: «que siga la silueta perfecta de cada objeto; que no pase por encima»): la luz que dice «esto se toca».
##
## Sigue la FORMA EXACTA de lo que señala: se dibuja una máscara (en su propio SubViewport, sin que se vea) con la
## silueta del objeto y un shader la usa para que la luz salga solo por FUERA del borde, respirando, sin tapar el
## objeto ni cortarse en recto (se apaga del todo antes del borde del recuadro). La silueta sale de:
##   · `objeto`: una COPIA del objeto (mismo script, mismas variables, mismo lugar) que se dibuja igual que él: los
##     íconos del escritorio (bandejas, lata, útiles, teléfono…) quedan con su silueta perfecta, se muevan o no;
##   · `formas` (() -> Array, en coordenadas globales): rectángulos, polígonos, círculos o pinturas para lo que es parte de un
##     dibujo más grande (el sobre de la pila, el abrecartas, la solapa que se cierra, la carta que entra);
##   · si no, el rectángulo redondeado de `rodear`.
## Lo usan la señal del tutor (`senal.gd`) y los objetos que invitan (`boton_objeto`).

const ESC := 6.0   # la máscara, al séxtuple (el doble de la pantalla a 1080p) y con MSAA: el borde, liso, sin serrucho
const _CODIGO := """
shader_type canvas_item;
render_mode blend_add;
uniform sampler2D mascara : filter_linear;
uniform vec2 px = vec2(0.01);
uniform float alcance = 10.0;
uniform float fuerza = 1.0;
uniform float brillo = 1.0;
uniform vec4 color : source_color = vec4(1.0, 0.8, 0.45, 1.0);
uniform vec4 tapa = vec4(-1.0);   // (x0, y0, x1, y1) en UV: ahí no hay luz (lo que se funde con otra cosa)

float solido(vec2 uv) {   // (19-oct, Esteban: «se ilumina el borde de la sombra de la lata») las sombras no cuentan
	return smoothstep(0.4, 0.85, texture(mascara, uv).a);
}

// (Esteban: «bordes de sierra, pixeleados»): cada píxel de pantalla son varios de la máscara; se promedian (si no,
// se toma uno solo y el borde sale en escalones)
float liso(vec2 uv) {
	vec2 e = px * 1.5;
	return 0.25 * (solido(uv + vec2(-e.x, -e.y)) + solido(uv + vec2(e.x, -e.y)) + solido(uv + vec2(-e.x, e.y)) + solido(uv + vec2(e.x, e.y)));
}

void fragment() {
	float m = liso(UV);
	float resp = 0.5 + 0.5 * sin(TIME * 2.6);
	float g = 0.0;
	float suma = 0.0;
	float filo = 0.0;
	for (int i = 0; i < 24; i++) {
		vec2 dir = vec2(cos(float(i) * 0.2618), sin(float(i) * 0.2618));
		filo = max(filo, liso(UV + dir * 3.2 * px));
		for (int k = 1; k <= 7; k++) {
			float r = float(k) / 7.0;
			float ang = float(i) * 0.2618 + float(k) * 0.131;   // cada anillo, girado medio paso: sin rayos
			vec2 d2 = vec2(cos(ang), sin(ang));
			float w = (1.0 - r) * (1.0 - r);
			g += solido(UV + d2 * r * alcance * px) * w;
			suma += w;
		}
	}
	g = g / suma;
	float fuera = 1.0 - m;
	float a = (smoothstep(0.0, 0.32, g) * (0.75 + 0.35 * resp) + clamp(filo - m, 0.0, 1.0) * (0.7 + 0.3 * resp)) * fuera;
	a = min(a * brillo, 1.0) * fuerza;
	if (tapa.z > tapa.x) {
		vec2 e = px * 3.0;   // (un píxel de pantalla de borde suave)
		float dentro = smoothstep(tapa.x - e.x, tapa.x + e.x, UV.x) * (1.0 - smoothstep(tapa.z - e.x, tapa.z + e.x, UV.x))
			* smoothstep(tapa.y - e.y, tapa.y + e.y, UV.y) * (1.0 - smoothstep(tapa.w - e.y, tapa.w + e.y, UV.y));
		a *= 1.0 - dentro;
	}
	COLOR = vec4(color.rgb * a, a);
}
"""
static var _shader: Shader

var margen := 12.0
var fuerza := 1.0:
	set(v):
		fuerza = v
		(material as ShaderMaterial).set_shader_parameter("fuerza", v)
var radio := 4.0                 # el redondeado del rectángulo por defecto
var brillo := 1.0:               # cuánto más fuerte que lo normal (se suma a `fuerza`, que es el fundido)
	set(v):
		brillo = v
		(material as ShaderMaterial).set_shader_parameter("brillo", v)
var objeto = null:               # un Control (o un Array de ellos): su copia da la silueta
	set(v):
		if typeof(v) != typeof(objeto) or v != objeto:
			objeto = v
			_rehacer_clon()
var formas: Callable             # () -> Array de { rect, radio } | { poli } | { circulo: [c, r] } | { tex, en, xform } (globales)
var tapar: Callable              # () -> Rect2 global donde NO va la luz (la pestaña elegida se funde con su hoja: el
                                 # halo no la cierra por abajo); vacío o inválido: luz por todo el contorno
var _vp: SubViewport
var _lienzo: Node2D
var _trazos: Node2D
var _clones: Array = []          # [[original, copia]]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _shader == null:
		_shader = Shader.new()
		_shader.code = _CODIGO
	var m := ShaderMaterial.new()
	m.shader = _shader
	material = m
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_2d = Viewport.MSAA_4X   # los polígonos (papeles, pestañas) con su borde suavizado
	_vp.size = Vector2i(8, 8)
	add_child(_vp)
	_lienzo = Node2D.new()
	_vp.add_child(_lienzo)
	_trazos = Trazos.new()
	_trazos.halo = self
	_lienzo.add_child(_trazos)
	m.set_shader_parameter("mascara", _vp.get_texture())


## Rodea `r` (en las coordenadas del padre).
func rodear(r: Rect2) -> void:
	position = r.position - Vector2(margen, margen)
	size = r.size + Vector2(margen, margen) * 2.0
	var t := Vector2i(maxi(int(size.x * ESC), 8), maxi(int(size.y * ESC), 8))
	if _vp.size != t:
		_vp.size = t
	(material as ShaderMaterial).set_shader_parameter("px", Vector2(1.0 / t.x, 1.0 / t.y))
	(material as ShaderMaterial).set_shader_parameter("alcance", margen * ESC * 0.8)


func _process(_d: float) -> void:
	if not visible:
		return
	# lo de afuera (coordenadas globales) a la máscara: lo local del halo, al doble
	var a_local := get_global_transform().affine_inverse()
	_lienzo.transform = Transform2D(0.0, Vector2(ESC, ESC), 0.0, Vector2.ZERO) * a_local
	for par in _clones:
		if is_instance_valid(par[0]) and is_instance_valid(par[1]):
			_copiar(par[0], par[1])
	_trazos.queue_redraw()
	var tapa := Vector4(-1, -1, -1, -1)
	var rt: Rect2 = tapar.call() if tapar.is_valid() else Rect2()
	if rt.has_area() and size.x > 0.0 and size.y > 0.0:
		var p0 := a_local * rt.position
		var p1 := a_local * rt.end
		tapa = Vector4(p0.x / size.x, p0.y / size.y, p1.x / size.x, p1.y / size.y)
	(material as ShaderMaterial).set_shader_parameter("tapa", tapa)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


# --- la copia del objeto
func _rehacer_clon() -> void:
	for par in _clones:
		if is_instance_valid(par[1]):
			par[1].queue_free()
	_clones.clear()
	var lista: Array = objeto if objeto is Array else ([objeto] if objeto != null else [])
	for o in lista:
		if o == null or not is_instance_valid(o) or o.get_script() == null:
			continue
		var c: Control = (o.get_script() as Script).new()
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_copiar(o, c)
		_lienzo.add_child(c)
		for h in c.get_children():   # (lo que arma en su `_ready` y no es su dibujo: partículas, halos…)
			if h is CPUParticles2D or h is GPUParticles2D or h.get_script() == get_script():
				h.queue_free()
		_clones.append([o, c])


const _NO_COPIAR := ["invitar", "insignia", "_halo", "_acompanantes", "_bucle_te", "_chispas"]

func _copiar(o: Control, c: Control) -> void:
	for p in o.get_property_list():
		if not (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) or p["name"] in _NO_COPIAR:
			continue
		var v = o.get(p["name"])
		if v is Node or v is Callable or v is Signal:
			continue
		c.set(p["name"], v)
	for n in ["size", "text", "disabled", "button_pressed", "self_modulate"]:
		if n in o:
			c.set(n, o.get(n))
	for m in o.get_meta_list():
		c.set_meta(m, o.get_meta(m))
	c.set_meta("silueta", true)   # (lo que dibuja distinto para la silueta: el vidrio de la lupa cuenta como lleno)
	var gt := o.get_global_transform()
	c.position = gt.origin
	c.rotation = gt.get_rotation()
	c.scale = gt.get_scale()
	c.pivot_offset = Vector2.ZERO   # (el giro ya viene en la transformación global: con pivote se corría)
	c.queue_redraw()


## Lo que dibuja las `formas` (o el rectángulo por defecto) en la máscara, en coordenadas globales.
class Trazos extends Node2D:
	var halo: Control

	func _draw() -> void:
		if not halo._clones.is_empty():
			return
		var fs: Array = halo.formas.call() if halo.formas.is_valid() else []
		if fs.is_empty():   # el rectángulo de `rodear`, en global
			var r: Rect2 = halo.get_global_rect().grow(-halo.margen)
			fs = [{"rect": r, "radio": halo.radio}]
		for f in fs:
			if f.has("tex"):   # una pintura (su silueta exacta): `en` es su rectángulo, `xform` lo lleva a global
				draw_set_transform_matrix(f["xform"])
				draw_texture_rect(f["tex"], f["en"], false)
				draw_set_transform_matrix(Transform2D.IDENTITY)
			elif f.has("poli"):
				var pts: PackedVector2Array = f["poli"]
				if pts.size() >= 3:
					draw_colored_polygon(pts, Color.WHITE)
					var cerrado := pts.duplicate()   # el borde, suavizado (el polígono solo queda serruchado)
					cerrado.append(pts[0])
					draw_polyline(cerrado, Color.WHITE, 0.6, true)
			elif f.has("circulo"):
				draw_circle(f["circulo"][0], f["circulo"][1], Color.WHITE)
			elif f.has("rect"):
				var r: Rect2 = f["rect"]
				var rad := minf(float(f.get("radio", 0.0)), minf(r.size.x, r.size.y) / 2.0)
				if rad <= 0.5:
					draw_rect(r, Color.WHITE)
				else:
					var sb := StyleBoxFlat.new()
					sb.bg_color = Color.WHITE
					sb.set_corner_radius_all(int(rad))
					sb.anti_aliasing = true
					draw_style_box(sb, r)
