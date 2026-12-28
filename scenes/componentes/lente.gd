extends Control
## LENTE: la lupa (o la lámpara UV) que sigue al ratón sobre la mesa. De verdad aumenta lo que hay
## debajo (un shader lee la pantalla y la amplía dentro del círculo).
## (la lupa "no servía para nada"): ahora el cristal LEE. Lo escondido de cada detalle (la nota
## a lápiz, lo que dice bajo la mancha, el matasellos; con la UV, la tinta invisible) se escribe nítido DENTRO
## del cristal, encima de su marca (`detalles`: la mesa dice dónde está cada uno). Cuando hay algo sin leer
## bajo el cristal, el aro se entibia y suena un toque (pista, no búsqueda a ciegas); al centrarlo, el anillo
## se llena y se lee (se apunta).
##
## No decide nada: pregunta qué hay bajo el cristal a `resolver` (Callable global -> nombre de zona o "")
## y avisa con `examinar` cuando el jugador miró lo bastante.

signal examinar(centro_global: Vector2)

const Estilo := preload("res://scenes/componentes/estilo.gd")
const RADIO := 36.0   # 27 → 36, Esteban la quería más grande al usarla
const SEG_MIRAR := 0.8            # cuánto hay que mirar quieto para examinar
const VEL_QUIETO := 55.0          # px/s por debajo de los cuales se considera "quieto"

## Capas de dibujo (CanvasItem.visibility_layer): la lupa no se ve a sí misma, y lo escrito a lápiz casi
## invisible solo lo ve el cristal (la pantalla lo muestra como una sombra).
const CAPA_ESCRITO := 1 << 10
const CAPA_LENTE := 1 << 11
const ZOOM_TEXTO := 1.9   # el texto escondido se escribe en el papel al tamaño que la lupa común lo deja leer
const AMPLIO := 1.65      # la vista aumentada abarca más que el cristal: la orilla abombada mira más allá del círculo

const SHADER := """
shader_type canvas_item;
uniform sampler2D pantalla : hint_screen_texture, filter_linear;
// (playtest 14-oct, «que de verdad se acerque, nítido»): la lupa ya no estira la pantalla (se veía borrosa):
// mira por un SubViewport que vuelve a dibujar la mesa aumentada, a la resolución de la ventana
uniform sampler2D vista : filter_linear, repeat_disable;
uniform vec2 centro = vec2(0.5);
uniform float zoom = 1.9;
uniform float borde = 0.485;   // dónde empieza a apagarse el círculo (la UV: una mancha de luz blanda)
uniform vec3 tinte = vec3(1.0);
uniform float fuerza_tinte = 0.0;
uniform float luz_negra = 0.0;        // 1 = la linterna UV (7-oct, 16.ª)
uniform vec2 eje = vec2(0.72, 0.69);  // hacia dónde está la linterna (la mancha se alarga hacia allá)
uniform float tiempo = 0.0;
uniform vec2 mundo = vec2(0.0);       // dónde mira el cristal (en la mesa) y cuánto abarca: el grano queda pegado al papel
uniform float abarca = 38.0;
uniform float joyero = 0.0;           // 1 = con el lente de relojero: óptica limpia, más aumento y su escala grabada
uniform float enfoque = 1.0;          // 0..1: al tomar la lupa, la vista se acomoda (borrosa → nítida)
uniform float amplio = 1.65;          // cuánto más que el cristal dibuja la vista (ver AMPLIO)

float hash(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// las fibras del papel: ruido estirado en dos direcciones cruzadas, y el grano fino
float fibras(vec2 w) {
	mat2 r1 = mat2(vec2(0.88, 0.47), vec2(-0.47, 0.88));
	mat2 r2 = mat2(vec2(0.42, -0.91), vec2(0.91, 0.42));
	float f = ruido(r1 * w * vec2(2.4, 0.45)) * 0.45 + ruido(r2 * w * vec2(2.1, 0.4)) * 0.35;
	return f + ruido(w * 6.0) * 0.2;
}

void fragment() {
	vec2 p = UV - vec2(0.5);
	float d = length(p);
	if (luz_negra < 0.5) {
		// LA LUPA: un vidrio de verdad. Aumenta un poco más hacia el borde (como toda lupa de mano), separa los
		// colores en la orilla (la común; la de joyero es acromática) y deja ver el grano del papel.
		float r = d * 2.0;
		// (Esteban, 15-oct: «un efecto más visible a los bordes, como de zoom, ojo de pez»): el vidrio ABOMBADO. Al
		// centro aumenta más (la panza del cristal) y hacia la orilla junta cada vez más mesa en menos espacio, la
		// curva; en el canto, además, la imagen se corre de color (rojo afuera, azul adentro) y se ablanda.
		// `enfoque` < 1 al tomarla: todo borroso, que se aclara en un momento (la vista que se acomoda).
		vec2 q = p * (1.0 + mix(0.55, 0.22, joyero) * r * r);   // al centro, el aumento de siempre; la orilla junta más
		float orilla = smoothstep(0.55, 1.0, r);
		float ab = mix(0.03, 0.005, joyero) * orilla * orilla;
		float blando = 0.012 * orilla * orilla + 0.035 * (1.0 - enfoque);
		vec3 c = vec3(0.0);
		for (int i = 0; i < 5; i++) {
			vec2 o = i == 0 ? vec2(0.0) : vec2(cos(float(i) * 1.5708 + 0.4), sin(float(i) * 1.5708 + 0.4)) * blando;
			c.r += texture(vista, vec2(0.5) + (q + o) * (1.0 + ab) / amplio).r;   // la vista abarca `amplio` veces el
			c.g += texture(vista, vec2(0.5) + (q + o) / amplio).g;                // cristal: la orilla mira más allá
			c.b += texture(vista, vec2(0.5) + (q + o) * (1.0 - ab) / amplio).b;
		}
		c /= 5.0;
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		vec2 w = mundo + q * abarca;
		float fb = fibras(w * mix(1.0, 1.35, joyero));
		c *= 1.0 + (fb - 0.5) * 0.16 * smoothstep(0.35, 0.75, lum);        // el papel: fibras y grano
		c *= 1.0 + (ruido(w * 9.0) - 0.5) * 0.12 * (1.0 - smoothstep(0.2, 0.6, lum));   // la tinta, que chupó el papel
		c *= 1.04 - 0.30 * smoothstep(0.62, 1.0, r);                        // junta luz al centro; se apaga hacia el aro
		vec2 h = p - vec2(-0.17, -0.2);                                     // el reflejo de la lámpara en el vidrio
		c += vec3(1.0, 0.96, 0.88) * (exp(-dot(h, h) * 90.0) * 0.16 + exp(-dot(h, h) * 14.0) * 0.035);
		vec2 h2 = p - vec2(0.22, 0.25);
		c += vec3(1.0, 0.95, 0.85) * exp(-dot(h2, h2) * 400.0) * 0.06;
		// el canto del vidrio: un hilo de luz justo antes del aro, más vivo del lado de la lámpara, y por dentro una
		// franja apenas más oscura (el grosor del cristal)
		float lado_luz = 0.45 + 0.55 * max(dot(normalize(p + vec2(1e-4)), vec2(-0.707, -0.707)), 0.0);
		c += vec3(1.0, 0.96, 0.86) * (smoothstep(0.88, 0.95, r) - smoothstep(0.95, 0.99, r)) * 0.22 * lado_luz;
		c *= 1.0 - 0.1 * (smoothstep(0.76, 0.86, r) - smoothstep(0.86, 0.93, r));
		if (joyero > 0.5) {
			// la escala grabada del lente de relojero: una regla fina abajo, con sus rayitas cada medio milímetro
			float y0 = 0.25;
			float lin = (1.0 - smoothstep(0.0, 0.0045, abs(p.y - y0))) * step(abs(p.x), 0.27);
			float k = (p.x + 0.27) / 0.027;
			float fr = abs(fract(k + 0.5) - 0.5) * 0.027;
			float largo = (abs(fract(k / 5.0 + 0.1) - 0.1) < 0.1) ? 0.04 : 0.022;
			float tick = (1.0 - smoothstep(0.0, 0.0035, fr)) * step(abs(p.x), 0.275) * step(p.y, y0) * step(y0 - largo, p.y);
			c = mix(c, vec3(0.08, 0.1, 0.14), clamp(lin + tick, 0.0, 1.0) * 0.55);
		}
		COLOR = vec4(c, 1.0 - smoothstep(0.485, 0.5, d));
	} else {
	vec2 suv = centro + (SCREEN_UV - centro) / zoom;
	vec3 c = texture(pantalla, suv).rgb;
	if (luz_negra > 0.5) {
		// LUZ NEGRA: la mancha es una elipse (la linterna llega en ángulo), más fuerte al centro y blanda al borde.
		// Lo blanco (el papel, con sus blanqueadores) brilla lavanda; la tinta común queda casi negra; las fibras
		// del papel, motitas fluorescentes. Nada de aro.
		vec2 e = normalize(eje);
		vec2 q = vec2(dot(p, e) * 0.78, dot(p, vec2(-e.y, e.x)) * 1.08);
		float r = length(q) / 0.5;
		float haz = 1.0 - smoothstep(0.25, 1.0, r);
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		vec3 negra = mix(vec3(0.07, 0.02, 0.16), vec3(0.58, 0.36, 0.98), pow(clamp(lum, 0.0, 1.0), 1.7));   // 13-oct: violeta, no blanco frío
		vec2 celda = floor(SCREEN_UV * vec2(640.0, 360.0) * 1.5);
		float mota = step(0.993, hash(celda)) * (0.6 + 0.4 * sin(tiempo * 3.0 + hash(celda + 3.0) * 6.28));
		negra += vec3(0.55, 0.9, 1.0) * mota * haz;
		negra *= 0.92 + 0.08 * sin(tiempo * 23.0) * sin(tiempo * 7.0);   // el tubo, que titila apenas
		COLOR = vec4(negra, haz * (0.95 - 0.1 * r));
	} else {
		c = mix(c, c * tinte, fuerza_tinte);
		c *= 1.0 - 0.28 * smoothstep(0.30, 0.5, d);
		COLOR = vec4(c, 1.0 - smoothstep(borde, 0.5, d));
	}
	}
}
"""

## La penumbra de la UV: la luz negra se usa a oscuras; la mesa se apaga salvo la mancha.
const SHADER_PENUMBRA := """
shader_type canvas_item;
uniform vec2 centro = vec2(320.0, 180.0);
uniform float tiempo = 0.0;
uniform float fuerza = 1.0;   // 0..1: las luces se apagan de a poco al tomar la linterna (y vuelven al dejarla)
void fragment() {
	vec2 px = UV * vec2(640.0, 360.0);
	float d = length(px - centro);
	float hueco = smoothstep(22.0, 70.0, d);
	// 13-oct: donde alumbra, la luz es VIOLETA (antes el hueco dejaba ver la luz cálida de la lámpara: parecía una
	// linterna común); afuera, la penumbra
	vec3 violeta = vec3(0.36, 0.12, 0.70);
	vec3 c = mix(violeta, vec3(0.03, 0.01, 0.07), hueco);
	COLOR = vec4(c, (0.36 + 0.46 * hueco) * fuerza);   // 13-oct, 3.ª: la sala más a oscuras
}
"""
var _penumbra: ColorRect
var _escondi := false   # este lente escondió el cursor (y tiene que devolverlo)
var _fuerza_luz := 0.0   # 0..1: cuánto se apagaron las luces de la sala (sube de a poco al tomar la UV)
var _pen_mat: ShaderMaterial

var modo := "lupa":                 # "lupa" o "uv"
	set(v):
		modo = v
		_poner_modo()
var resolver := Callable()
## () -> Array de { pos (global), texto, estilo, pendiente }: los detalles en pantalla (ver la mesa).
var detalles := Callable()
## () -> lo mismo, siempre de la lupa y aunque no esté en la mano: lo escondido sigue en el papel, como una sombra.
var escondido := Callable()
## Para probar/capturar sin ratón: si x >= 0, el cristal va ahí (global) en vez de seguir al ratón.
var demo_pos := Vector2(-1, -1)
var _algo := 0.0                    # 0..1: hay algo sin leer bajo el cristal (el aro se entibia)
var _algo_antes := false
var _revelado: Control
## Lo más cercano sin leer bajo el cristal ({} si nada): un clic izquierdo lo lee al instante (ver la mesa).
var objetivo: Dictionary = {}
## () -> bool: ¿puede verse el lente ahora? (el ratón sobre la mesa y sin paneles abiertos encima)
var puede := Callable()
var progreso := 0.0                 # 0..1: el anillo de atención
## Con un sorbo de té caliente el jugador está "despejado": mira el doble de rápido y el aro brilla.
var rapidez := 1.0
var te := false   # el té está haciendo efecto (el aro, más tibio)
var _sub: SubViewport             # la mesa, dibujada otra vez y aumentada, para el cristal
var _escrito: Control             # lo escondido, escrito en el papel: nítido (solo lo ve el cristal)
var _silueta: Control             # y su sombra en la pantalla (más, con la de joyero, las marcas de dónde mirar)
var _bisel: Control               # el lente de relojero, encima del vidrio
var _vidrio: ColorRect
var _mat: ShaderMaterial
var _ultimo := Vector2.ZERO
var _mirando := 0.0
var _flash := 0.0
var _bamboleo := 0.0
var _t := 0.0
var _tween: Tween
var _lista: Array = []
var _acerca := 1.0   # 0..1: la vista acomodándose al tomar la lupa (ver `_enfocar`)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(RADIO * 2.0 + 34.0, RADIO * 2.0 + 34.0)
	z_index = 20
	pivot_offset = Vector2(RADIO, RADIO)
	top_level = true   # No lo recorta la mesa (con la UV se usa en toda la pantalla)
	visibility_layer = CAPA_LENTE   # el cristal no se dibuja dentro de sí mismo


func _mostrar_cursor() -> void:
	if _escondi:
		_escondi = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _exit_tree() -> void:
	_mostrar_cursor()
	for e in [_escrito, _silueta]:
		if is_instance_valid(e):
			e.queue_free()


## Al tomarla, la lupa se acerca: crece desde el 75 % hasta su tamaño.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_mostrar_cursor()   # se dejó la herramienta: vuelve el cursor
		_lista = []
		_redibujar_escritos()
		if _sub:
			_sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree():
		scale = Vector2(0.75, 0.75)
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		# y la vista se acomoda: el aumento sube desde ×1 y lo borroso se aclara (antes, un corte seco)
		_acerca = 0.0
		create_tween().tween_property(self, "_acerca", 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_fuerza_luz = 0.0   # Al tomar la UV, las luces se apagan de a poco
	elif what == NOTIFICATION_VISIBILITY_CHANGED and _penumbra and modo == "uv" and _fuerza_luz > 0.01 and get_parent():
		# al dejarla, las luces vuelven de a poco: una copia de la penumbra se desvanece sola
		var copia := ColorRect.new()
		copia.top_level = true
		copia.size = _penumbra.size
		copia.mouse_filter = Control.MOUSE_FILTER_IGNORE
		copia.z_index = z_index - 1
		copia.material = _pen_mat.duplicate()
		get_parent().add_child.call_deferred(copia)
		var tw := copia.create_tween()
		tw.tween_method(func(v: float): (copia.material as ShaderMaterial).set_shader_parameter("fuerza", v), _fuerza_luz, 0.0, 0.45)
		tw.tween_callback(copia.queue_free)
		_fuerza_luz = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # (19-oct) la pintura nueva viene grande
	_vidrio = ColorRect.new()
	_vidrio.size = Vector2(RADIO * 2.0, RADIO * 2.0)
	_vidrio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_vidrio.material = _mat
	_vidrio.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW   # lo revelado, solo dentro del cristal
	add_child(_vidrio)
	_revelado = Revelado.new()   # la tinta UV: en toda la pantalla (lo que brilló se apaga de a poco, también fuera del haz)
	_revelado.lente = self
	_revelado.top_level = true
	_revelado.position = Vector2.ZERO
	_revelado.size = Vector2(640, 360)
	_revelado.z_as_relative = false
	_revelado.z_index = z_index + 1
	add_child(_revelado)
	_bisel = Bisel.new()
	_bisel.lente = self
	_bisel.size = size
	add_child(_bisel)
	# la mesa aumentada: el mismo mundo, dibujado otra vez con más resolución (ver `_enfocar`)
	_sub = SubViewport.new()
	_sub.world_2d = get_viewport().world_2d
	_sub.canvas_cull_mask = 1 | CAPA_ESCRITO
	_sub.disable_3d = true
	_sub.transparent_bg = false
	_sub.msaa_2d = get_viewport().msaa_2d
	_sub.canvas_item_default_texture_filter = get_viewport().canvas_item_default_texture_filter
	_sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_sub.size = Vector2i(8, 8)
	add_child(_sub)
	_mat.set_shader_parameter("vista", _sub.get_texture())
	get_tree().root.canvas_cull_mask &= ~CAPA_ESCRITO   # la pantalla no ve lo escondido: solo el cristal
	_escrito = Escrito.new()
	_escrito.lente = self
	_escrito.visibility_layer = CAPA_ESCRITO
	_silueta = Escrito.new()
	_silueta.lente = self
	_silueta.silueta = true
	get_parent().add_child.call_deferred(_silueta)
	get_parent().add_child.call_deferred(_escrito)
	_penumbra = ColorRect.new()
	_penumbra.top_level = true
	_penumbra.position = Vector2.ZERO
	_penumbra.size = Vector2(640, 360)
	_penumbra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_penumbra.show_behind_parent = true   # Bajo la linterna y el haz, sobre la mesa (con z -1 quedaba detrás de todo)
	var shp := Shader.new()
	shp.code = SHADER_PENUMBRA
	_pen_mat = ShaderMaterial.new()
	_pen_mat.shader = shp
	_penumbra.material = _pen_mat
	_penumbra.visible = false
	add_child(_penumbra)
	_poner_modo()
	_ultimo = get_global_mouse_position()


## (D5) Con la lupa de joyero (el lente de relojero enganchado al aro) se ve más grande.
func zoom() -> float:
	if modo == "uv":
		return 1.0
	return 2.7 if Juego.activo("lupa_joyero") else 1.9


## Cuántos píxeles de verdad hay por cada uno de la mesa (640×360 estirado a la ventana).
func _escala_ventana() -> float:
	var v := Vector2(DisplayServer.window_get_size())
	return maxf(1.0, minf(v.x / 640.0, v.y / 360.0))


## El SubViewport mira la mesa en `m`, aumentada `zoom()` veces, a la resolución de la ventana: nítido.
func _enfocar(m: Vector2) -> void:
	var s := _escala_ventana()
	var n := int(ceil(RADIO * 2.0 * s * AMPLIO))
	if _sub.size != Vector2i(n, n):
		_sub.size = Vector2i(n, n)
	var z := lerpf(1.0, zoom(), _acerca)
	var k := z * s
	_sub.oversampling_override = k   # la letra se rasteriza al tamaño al que se ve (si no, se ve borrosa)
	_sub.canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, Vector2(n, n) / 2.0 - m * k)
	_mat.set_shader_parameter("mundo", m)
	_mat.set_shader_parameter("abarca", RADIO * 2.0 / z)
	_mat.set_shader_parameter("enfoque", _acerca)
	_mat.set_shader_parameter("joyero", 1.0 if Juego.activo("lupa_joyero") else 0.0)


func _poner_modo() -> void:
	if _mat == null:
		return
	if modo == "uv":   # una linterna no aumenta: LUZ NEGRA (ver el shader) y la mesa en penumbra
		_mat.set_shader_parameter("zoom", 1.0)
		_mat.set_shader_parameter("luz_negra", 1.0)
	else:
		_mat.set_shader_parameter("zoom", zoom())
		_mat.set_shader_parameter("luz_negra", 0.0)
		_mat.set_shader_parameter("borde", 0.485)
		_mat.set_shader_parameter("tinte", Vector3(1.0, 1.0, 1.0))
		_mat.set_shader_parameter("fuerza_tinte", 0.0)
	queue_redraw()


## Un destello al examinar algo: el cristal brilla un instante.
func destello() -> void:
	if _tween:
		_tween.kill()
	_flash = 1.0
	_tween = create_tween()
	_tween.tween_property(self, "_flash", 0.0, 0.5)


func _process(delta: float) -> void:
	if not visible:
		return
	# (bug): fuera de la mesa o con la radio/el teléfono/el atril abiertos, el lente no se ve
	var ok: bool = demo_pos.x >= 0.0 or (puede.call() if puede.is_valid() else true)
	# Fuera de la mesa (el cajón, la libreta…) con la UV las luces vuelven de a poco. (Esteban: «se ve el cursor
	# encima de la lupa; es uno u otro»): la herramienta en la mano ES el cursor; al salir de la mesa se suelta
	# de una vez y vuelve el cursor, y al entrar el cursor se esconde y la herramienta aparece enseguida
	if modo == "uv":
		modulate.a = move_toward(modulate.a, 1.0 if ok else 0.0, delta * 7.0)
	else:
		modulate.a = move_toward(modulate.a, 1.0, delta * 14.0) if ok else 0.0
	_fuerza_luz = move_toward(_fuerza_luz, 1.0 if ok else 0.0, delta * (2.5 if ok else 5.0))
	_escondi = ok
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if ok else Input.MOUSE_MODE_VISIBLE
	var mirar_mesa := ok and modo == "lupa"
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS if mirar_mesa else SubViewport.UPDATE_DISABLED
	if _penumbra:
		_penumbra.visible = modo == "uv" and _fuerza_luz > 0.01
		_pen_mat.set_shader_parameter("fuerza", _fuerza_luz * _fuerza_luz * (3.0 - 2.0 * _fuerza_luz))
	if not ok:
		objetivo = {}
		_mirando = 0.0
		if not _lista.is_empty():
			_lista = []
			_redibujar_escritos()
		return
	_t += delta
	var m := demo_pos if demo_pos.x >= 0.0 else get_global_mouse_position()
	# el cristal queda centrado en el ratón; el mango cuelga hacia abajo y a la derecha
	global_position = m - Vector2(RADIO, RADIO)
	var vel := (m - _ultimo).length() / maxf(delta, 0.001)
	_bamboleo = lerpf(_bamboleo, clampf((m.x - _ultimo.x) * 0.05, -0.25, 0.25), 0.2)
	_ultimo = m
	var vp := get_viewport().get_visible_rect().size
	_mat.set_shader_parameter("centro", m / vp)
	_mat.set_shader_parameter("tiempo", _t)
	if mirar_mesa:
		_enfocar(m)
	if _penumbra:   # con la UV, la mesa en penumbra salvo donde alumbra la linterna
		if modo == "uv":
			_pen_mat.set_shader_parameter("centro", m)
			_pen_mat.set_shader_parameter("tiempo", _t)
	_lista = detalles.call() if detalles.is_valid() else []
	# lo más cercano sin leer dentro del cristal: el aro avisa; centrado (cerca del centro), se lee
	var cerca: Dictionary = {}
	var dist := INF
	for dt in _lista:
		if not dt["pendiente"]:
			continue
		var dd: float = (dt["pos"] as Vector2).distance_to(m)
		if dd < dist:
			dist = dd
			cerca = dt
	var hay := not cerca.is_empty() and dist < RADIO * 0.85
	objetivo = cerca if hay else {}
	if hay != _algo_antes:
		_algo_antes = hay
		if hay:
			Audio.play("lupa", -16.0, 0.15)
	_algo = lerpf(_algo, 1.0 if hay else 0.0, 1.0 - exp(-delta * 10.0))
	if hay and dist < 11.0 and vel < VEL_QUIETO * 2.0:
		_mirando = minf(_mirando + delta * rapidez * 1.6, SEG_MIRAR)
	else:
		_mirando = maxf(_mirando - delta * 1.5, 0.0)
	progreso = _mirando / SEG_MIRAR
	if progreso >= 1.0:
		_mirando = 0.0
		progreso = 0.0
		examinar.emit(cerca["pos"])
	_revelado.queue_redraw()
	_bisel.queue_redraw()
	_redibujar_escritos()
	queue_redraw()


func _redibujar_escritos() -> void:
	for e in [_escrito, _silueta]:
		if e and e.is_inside_tree():
			e.queue_redraw()


func _draw() -> void:
	var c := Vector2(RADIO, RADIO)
	var uv := modo == "uv"
	var dir := Vector2(0.72, 0.69).normalized()
	if uv:
		_dibujar_linterna(c, dir)
	else:
		_dibujar_lupa(c, dir)
	var aviso := Color(0.82, 0.7, 1.0) if uv else Color(1, 0.8, 0.45)   # la UV avisa en violeta claro; la lupa, tibio
	# (D5) un detalle fino (solo con la lupa de joyero) avisa distinto: plateado frío, como el níquel del lente
	var fino := str(objetivo.get("zona", "")).begins_with("fino.")
	if fino:
		aviso = Color(0.72, 0.88, 1.0)
	# (nada de aros de luz alrededor): los avisos los da EL PROPIO ARO de latón, que se calienta. Hay algo bajo
	# el cristal: el aro entero se pone dorado y respira apenas; con el té, un poco más; mientras se mira quieto, un
	# brillo recorre el aro hasta completar la vuelta. El hallazgo: un destello tibio dentro del vidrio, sin rayitos.
	var grosor := 3.6 if not uv else 2.2
	var tibio := _algo * (0.45 + 0.15 * sin(_t * 5.0)) + (0.15 if te else 0.0)
	if fino:   # el níquel tapa el latón casi entero: que se note que es otra cosa
		tibio = _algo * (0.8 + 0.15 * sin(_t * 3.0))
	if tibio > 0.02:
		draw_arc(c, RADIO + (0.4 if uv else 2.7), 0.0, TAU, 48, Color(aviso.lightened(0.15), clampf(tibio, 0.0, 0.95 if fino else 0.75)), grosor, true)
	if progreso > 0.0:
		draw_arc(c, RADIO + (0.4 if uv else 2.7), -PI / 2.0, -PI / 2.0 + TAU * progreso, 48, Color(0.86, 0.95, 1.0, 0.95) if fino else Color(1, 0.93, 0.7, 0.9), grosor * 0.7, true)
	if _flash > 0.0:
		draw_circle(c, RADIO - 2.0, Color(1, 0.95, 0.78, 0.35 * _flash))



## La lupa en la mano (que calce con la de la mesa, `util_lupa`): aro de latón envejecido con
## su bisel (luz arriba a la izquierda), la virola de bronce y el mango de madera torneada con sus anillos.
func _dibujar_lupa(c: Vector2, dir: Vector2) -> void:
	# (19-oct) el marco pintado por Esteban (`lupa_mano.png`, solo el aro y el mango: el vidrio es el efecto de la lupa):
	# el aro, centrado en el lente, con su borde de adentro justo en el borde del vidrio
	# (19-oct) con la lupa de joyero, la pintura de Esteban con el lente de relojero puesto (`lupa_mano_joyero.png`)
	var joyero := Juego.activo("lupa_joyero") and Estilo.objeto("lupa_mano_joyero") != null
	var marco := Estilo.objeto("lupa_mano_joyero" if joyero else "lupa_mano")
	if marco:
		var k := RADIO / 89.25   # (las dos: el hueco del aro mide 89,25 px de radio en la textura)
		var o := c - (Vector2(127.0, 123.5) if joyero else Vector2(103.5, 103.0)) * k
		draw_circle(c + Vector2(3, 6), RADIO + 2.0, Color(0, 0, 0, 0.2))   # su sombra en la mesa
		draw_set_transform(o + Vector2(3, 6), 0.0, Vector2(k, k))
		draw_texture(marco, Vector2.ZERO, Color(0, 0, 0, 0.22))
		draw_set_transform(o, 0.0, Vector2(k, k))
		draw_texture(marco, Vector2.ZERO)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	draw_circle(c + Vector2(3, 6), RADIO + 2.0, Color(0, 0, 0, 0.2))                       # su sombra en la mesa
	var a := c + dir * (RADIO + 1.5)
	var vir := c + dir * (RADIO + 6.0)
	var b := c + dir * (RADIO + 30.0)
	draw_line(a + Vector2(2, 3), b + Vector2(2, 3), Color(0, 0, 0, 0.22), 7.5, true)
	draw_line(a, vir, Color("8a6a2a"), 5.0, true)                                              # la virola
	draw_line(a + Vector2(-0.8, -0.8), vir + Vector2(-0.8, -0.8), Color(1, 0.92, 0.7, 0.45), 1.2, true)
	draw_line(vir, b, Color("6b3e1c"), 6.6, true)                                              # el mango torneado
	for k in 4:   # los anillos del torneado
		var p := vir.lerp(b, 0.2 + k * 0.2)
		var n := Vector2(-dir.y, dir.x)
		draw_line(p - n * 3.3, p + n * 3.3, Color("4a2810"), 0.8, true)
	draw_line(vir + Vector2(-1.4, -1.4), b + Vector2(-1.4, -1.4), Color(1, 0.82, 0.55, 0.28), 1.4, true)
	draw_circle(b, 3.4, Color("5a3214"))
	draw_circle(b + Vector2(-0.8, -0.8), 1.2, Color(1, 0.85, 0.6, 0.3))
	var laton := Color("b8954c")
	draw_arc(c, RADIO + 1.0, 0.0, TAU, 48, Color("5a4218"), 5.2, true)                         # el canto oscuro
	draw_arc(c, RADIO + 0.4, 0.0, TAU, 48, laton, 3.6, true)
	draw_arc(c, RADIO + 1.4, PI * 1.0, PI * 1.6, 18, Color(1, 0.94, 0.75, 0.6), 1.3, true)    # el bisel con luz
	draw_arc(c, RADIO - 0.8, PI * 0.1, PI * 0.6, 14, Color(0.25, 0.16, 0.04, 0.5), 1.0, true) # y su sombra
	draw_arc(c, RADIO - 1.6, 0.0, TAU, 48, Color(0.3, 0.2, 0.05, 0.6), 0.8, true)
	draw_arc(c, RADIO - 6.0, PI * 1.1, PI * 1.45, 10, Color(1, 1, 1, 0.38), 2.2, true)        # el reflejo del vidrio
	draw_arc(c, RADIO - 6.0, PI * 1.55, PI * 1.62, 4, Color(1, 1, 1, 0.3), 2.2, true)


## La linterna de luz negra en la mano ("en la mesa es una linterna y en la mano una lupa
## morada"): la misma linterna negra de la mesa, abajo a la derecha, apuntando a la mancha de luz violeta;
## entre ambas, el cono de luz, tenue. Nada de aro: la luz se apaga blanda hacia el borde.
func _dibujar_linterna(c: Vector2, dir: Vector2) -> void:
	# (Esteban: «más grande; que apunte donde debe; el punto morado parece un sticker; marcar el cono»):
	# la linterna pintada de la mesa, más grande, girada sobre SU EJE (del cuerpo al vidrio), con la boca hacia la
	# mancha. La luz NACE del vidrio: un resplandor blando sobre él (sin bordes) y desde ahí el cono, más marcado,
	# con unos rayos tenues que titilan y el polvo que flota en el haz.
	var tex := Estilo.objeto("util_uv")
	var esc := 1.45
	var boca := c + dir * (RADIO * 1.05 + 12.0)
	var n := Vector2(-dir.y, dir.x)
	var ancho_boca := 4.0
	var cono := PackedVector2Array([boca + n * ancho_boca, boca - n * ancho_boca, c - n * RADIO * 0.8, c + n * RADIO * 0.8])
	var v0 := Color(0.62, 0.45, 1.0, 0.30)
	var v1 := Color(0.62, 0.45, 1.0, 0.0)
	draw_polygon(cono, PackedColorArray([v0, v0, v1, v1]))
	for k in 5:   # los rayos: líneas largas y tenues que salen del vidrio y se abren, titilando
		var f := (k - 2.0) / 2.0
		var fin := c + n * RADIO * 0.75 * f + dir * RADIO * 0.1
		var a := (0.10 + 0.05 * sin(_t * (6.0 + k) + k)) * (1.0 - 0.3 * absf(f))
		draw_polygon(PackedVector2Array([boca + n * f * 1.2, boca + n * (f * 1.2 + 0.8), fin + n * 3.0, fin - n * 3.0]),
			PackedColorArray([Color(0.75, 0.6, 1.0, a), Color(0.75, 0.6, 1.0, a), Color(0.75, 0.6, 1.0, 0.0), Color(0.75, 0.6, 1.0, 0.0)]))
	for k in 9:   # el polvo en el haz: motitas que flotan y se encienden al cruzar la luz
		var t := fmod(_t * (0.08 + 0.02 * k) + k * 0.37, 1.0)
		var lado := sin(_t * 0.7 + k * 2.1) * 0.6
		var p := boca.lerp(c, t) + n * lado * RADIO * 0.7 * t
		draw_circle(p, 0.6, Color(0.85, 0.8, 1.0, 0.55 * sin(t * PI)))
	if tex:
		var base := 28.0 / tex.get_size().x                                           # (el mismo largo que la pintura de antes)
		var tam := tex.get_size() * base * esc
		var eje := Vector2.from_angle(deg_to_rad(-149.5))                             # el eje del cuerpo a la boca (preparar_utiles.py)
		var boca_tex := (Vector2(27.1, 31.3) - tex.get_size() / 2.0) * base * esc   # el vidrio violeta, desde el centro del dibujo
		var giro := (-dir).angle() - eje.angle()
		var centro := boca - boca_tex.rotated(giro)
		draw_set_transform(centro + Vector2(3.0, 4.5), giro, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-tam / 2.0, tam), false, Color(0, 0, 0, 0.3))      # su sombra
		draw_set_transform(centro, giro, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-tam / 2.0, tam), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# el resplandor del vidrio: DELANTE de la cara de la linterna (hacia la mancha), aplastado como la cara vista de
	# lado; la mitad de atrás la tapa el propio cuerpo (antes un punto encima, como un sticker)
	var bola := Estilo.bola_suave()
	if bola:
		var r := 7.0 + 0.6 * sin(_t * 9.0)
		# (Esteban: «el vidrio no se ve iluminado»): el VIDRIO entero encendido (su cara, una elipse del
		# ancho de la cabeza, blanca violácea al centro) y el resplandor que sale de él hacia la mancha
		draw_set_transform(boca + dir * 0.3, (-dir).angle(), Vector2(0.45, 1.0))
		draw_texture_rect(bola, Rect2(-Vector2(6, 6), Vector2(12, 12)), false, Color(0.88, 0.78, 1.0, 0.95))
		draw_texture_rect(bola, Rect2(-Vector2(3.5, 4), Vector2(7, 8)), false, Color(1, 0.97, 1.0, 0.9))
		draw_set_transform(boca - dir * 5.0, (-dir).angle(), Vector2(0.7, 1.0))
		draw_texture_rect(bola, Rect2(-Vector2(r, r), Vector2(r, r) * 2.0), false, Color(0.62, 0.36, 1.0, 0.55))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## La tinta invisible bajo la luz negra. (Esteban, 15-oct: «mejorar cómo se revelan los mensajes con la UV y cómo
## desaparecen; ahora es un corte recto»): antes el mensaje entero aparecía de golpe al entrar al haz y se cortaba
## al salir. Ahora cada LETRA fluoresce según cuánta luz le llega (fuerte al centro de la mancha, débil en la orilla:
## un mensaje a medio alumbrar se lee a medias) y, como la tinta fluorescente de verdad, se enciende rápido pero
## no se apaga de golpe: queda un resplandor azul que se va en casi un segundo, también fuera del haz.
class Revelado extends Control:
	const Estilo := preload("res://scenes/componentes/estilo.gd")
	const SUBE := 9.0      # por segundo: lo que tarda en encenderse (casi al instante)
	const BAJA := 0.75     # segundos: lo que dura el resplandor al quitarle la luz
	var lente: Control
	var _brillo := {}      # clave del detalle -> PackedFloat32Array (una intensidad por letra)
	var _dibujo: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## Cuánta luz de la linterna llega a `pos`: la misma mancha que pinta el shader (una elipse alargada hacia la
	## linterna, fuerte al centro y blanda al borde).
	func _haz(pos: Vector2, m: Vector2) -> float:
		var p: Vector2 = (pos - m) / (lente.RADIO * 2.0)
		var e := Vector2(0.72, 0.69).normalized()
		var q := Vector2(p.dot(e) * 0.78, p.dot(Vector2(-e.y, e.x)) * 1.08)
		return 1.0 - smoothstep(0.25, 1.0, q.length() / 0.5)

	func _process(delta: float) -> void:
		_dibujo = []
		if lente == null or lente.modo != "uv":
			if not _brillo.is_empty():
				_brillo = {}
				queue_redraw()
			return
		var m: Vector2 = lente.demo_pos if lente.demo_pos.x >= 0.0 else get_global_mouse_position()
		var alumbra: bool = lente.modulate.a > 0.05 and lente.is_visible_in_tree()
		var vistos := {}
		for dt in lente._lista:
			var t: String = dt["texto"]
			if t == "" or dt.get("escrito", false) or dt["estilo"] != "uv":
				continue
			var fuente := Estilo.fuente(Estilo.F_ELISEO)
			if fuente == null:
				continue
			var tam := 10
			var ancho := 62.0
			var alto := fuente.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, ancho, tam).y
			while alto > lente.RADIO * 1.3 and tam > 6:   # lo largo se abre un poco y achica la letra (hasta 6)
				tam -= 1
				ancho = minf(ancho + 2.0, lente.RADIO * 1.75)
				alto = fuente.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, ancho, tam).y
			var pos: Vector2 = dt["pos"]
			var o := pos - Vector2(ancho / 2.0, alto / 2.0 - tam * 0.8)
			var letras: Array = Letras.disponer(fuente, t, ancho, tam)
			var clave := "%s|%d|%d" % [t, int(pos.x), int(pos.y)]
			vistos[clave] = true
			var b: PackedFloat32Array = _brillo.get(clave, PackedFloat32Array())
			if b.size() != letras.size():
				b.resize(letras.size())
				b.fill(0.0)
			var hay := false
			for i in letras.size():
				var l: Dictionary = letras[i]
				var luz: float = _haz(o + l["p"] + Vector2(l["w"] / 2.0, -tam * 0.35), m) if alumbra else 0.0
				if luz > b[i]:
					b[i] = minf(luz, b[i] + delta * SUBE)
				else:
					b[i] = maxf(luz, b[i] * exp(-delta / BAJA * 3.0))
				if b[i] > 0.01:
					hay = true
					_dibujo.append([fuente, o, l, tam, b[i], luz])
			if hay or alumbra:
				_brillo[clave] = b
		for clave in _brillo.keys():
			if not vistos.has(clave):
				_brillo.erase(clave)
		queue_redraw()

	func _draw() -> void:
		var pulso: float = 0.88 + 0.12 * sin(lente._t * 4.0) if lente else 1.0
		for d in _dibujo:
			var fuente: Font = d[0]
			var l: Dictionary = d[2]
			var tam: int = d[3]
			var b: float = d[4]
			var directa: float = d[5]
			var p: Vector2 = d[1] + l["p"] + Letras.pulso(l, tam, "uv")
			# el halo: ancho y celeste; la letra: blanca azulada donde le da la luz, y el resplandor que queda, más
			# azul y más débil (la tinta "recordando" la luz)
			var halo := Color(0.35, 0.72, 1.0, 0.2 * b * pulso)
			for k in 8:
				var a := TAU * k / 8.0
				draw_char(fuente, p + Vector2(cos(a), sin(a)) * (1.0 + 0.6 * b), l["c"], tam, halo)
			var fresca := Color(0.86, 0.96, 1.0)
			var resto := Color(0.4, 0.62, 1.0)
			var col := resto.lerp(fresca, clampf(directa * 1.4, 0.0, 1.0))
			draw_char(fuente, p, l["c"], tam, Color(col, clampf(b * 1.15, 0.0, 1.0) * Letras.presion(l, "uv")))


## El texto escrito letra por letra, como de verdad. (Esteban, 15-oct: «que la letra chica se vea más natural y
## real»): un bloque de texto de la fuente sale perfecto, todas las letras en la misma línea y con la misma tinta.
## Aquí cada letra tiene su pulso (se sube o baja un poco y se tuerce apenas: a mano más, a máquina casi nada pero
## con los tipos desparejos) y su presión (más o menos grafito; a la cinta de la máquina le falta tinta en algunas).
## Es determinista: la misma letra sale igual en cada cuadro. La disposición (los cortes de línea) se guarda.
class Letras:
	static var _cache := {}

	static func azar(n: int, k: int) -> float:
		return fposmod(sin(n * 12.9898 + k * 78.233) * 43758.5453, 1.0)

	## Las letras de `t` cortado en líneas de `ancho` y centradas: [{c, p (su base, desde arriba a la izquierda),
	## w (su ancho), n (su número, con la semilla del texto)}].
	static func disponer(fuente: Font, t: String, ancho: float, fs: int) -> Array:
		var clave := "%s|%d|%d|%d" % [t, int(ancho), fs, fuente.get_instance_id()]
		if _cache.has(clave):
			return _cache[clave]
		var lineas: Array[String] = []
		for parrafo in t.split("\n"):
			var actual := ""
			for palabra in parrafo.split(" ", false):
				var prueba := palabra if actual == "" else actual + " " + palabra
				if actual != "" and fuente.get_string_size(prueba, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > ancho:
					lineas.append(actual)
					actual = palabra
				else:
					actual = prueba
			lineas.append(actual)
		var semilla := absi(t.hash()) % 997
		var alto := fuente.get_height(fs)
		var out: Array = []
		for i in lineas.size():
			var linea := lineas[i]
			var x0 := (ancho - fuente.get_string_size(linea, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) / 2.0
			for j in linea.length():
				var ch := linea[j]
				if ch == " ":
					continue
				var x := fuente.get_string_size(linea.substr(0, j), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if j > 0 else 0.0
				var w := fuente.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				out.append({"c": ch, "p": Vector2(x0 + x, i * alto), "w": w, "n": semilla + out.size() * 7, "x": x0 + x})
		_cache[clave] = out
		return out

	## Cuánto se corre la letra de su lugar.
	static func pulso(l: Dictionary, fs: float, estilo: String) -> Vector2:
		var n: int = l["n"]
		match estilo:
			"maquina", "timbre":   # los tipos desparejos: arriba o abajo, nunca de lado
				return Vector2(0.0, (azar(n, 2) - 0.5) * fs * 0.07)
			_:   # a mano: la línea ondula despacio y cada letra baila un poco
				var ola := sin(float(l["x"]) / fs * 0.9 + float(n % 13)) * fs * 0.035
				return Vector2((azar(n, 1) - 0.5) * fs * 0.05, (azar(n, 2) - 0.5) * fs * 0.09 + ola)

	## Cuánto se tuerce (radianes).
	static func giro(l: Dictionary, estilo: String) -> float:
		var n: int = l["n"]
		if estilo in ["maquina", "timbre"]:
			return (azar(n, 3) - 0.5) * 0.025
		return (azar(n, 3) - 0.5) * 0.11

	## Cuánta tinta (0..1, multiplica el alfa).
	static func presion(l: Dictionary, estilo: String) -> float:
		var n: int = l["n"]
		match estilo:
			"maquina":   # la cinta gastada: unas letras más claras, alguna casi sin tinta
				return (0.62 + 0.38 * azar(n, 4)) * (0.55 if azar(n, 5) < 0.07 else 1.0)
			"timbre":
				return 0.7 + 0.3 * azar(n, 4)
			"uv":
				return 0.85 + 0.15 * azar(n, 4)
			_:   # el lápiz: la mano aprieta y suelta
				return 0.68 + 0.32 * azar(n, 4)


## El lente de relojero, encajado DENTRO del aro de latón (antes iba pegado en una esquina, como un adhesivo):
## un barril negro moleteado con su filo cromado, visto desde arriba como todo lo demás. (D5, playtest 14-oct)
class Bisel extends Control:
	var lente: Control

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if lente == null or lente.modo != "lupa" or not Juego.activo("lupa_joyero"):
			return
		if Estilo.objeto("lupa_mano_joyero") != null:   # (19-oct) la pintura con joyero ya trae el lente puesto
			return
		var r: float = lente.RADIO
		var c := Vector2(r, r)
		draw_arc(c, r - 1.7, 0.0, TAU, 72, Color("141418"), 3.8, true)              # el barril
		for i in 64:   # el moleteado
			var d := Vector2.from_angle(TAU * i / 64.0)
			draw_line(c + d * (r - 3.3), c + d * (r - 0.3), Color(0.4, 0.41, 0.46, 0.75), 0.45, true)
		draw_arc(c, r - 1.7, PI * 1.05, PI * 1.55, 20, Color(1, 1, 1, 0.22), 3.0, true)   # la luz de la lámpara en el metal
		draw_arc(c, r - 3.7, 0.0, TAU, 72, Color(0.62, 0.65, 0.7), 0.8, true)       # el filo cromado
		draw_arc(c, r - 3.7, PI * 1.0, PI * 1.6, 20, Color(1, 1, 1, 0.85), 0.7, true)
		draw_arc(c, r - 4.1, PI * 0.05, PI * 0.6, 16, Color(0, 0, 0, 0.35), 0.8, true)


## Lo escondido de cada detalle (la nota a lápiz, el matasellos, lo que dice bajo la mancha), escrito DE VERDAD en
## el papel, en su lugar y a su tamaño. (Esteban: «que se vea el texto que está sobre la carta, que sin la lupa se
## vea como una silueta a lo mucho; no tiene sentido un papel dentro de la lupa»). Hay dos: el nítido va en una capa
## que solo dibuja el cristal (CAPA_ESCRITO); el otro, `silueta`, es su sombra en la pantalla y, con la lupa de
## joyero, marca dónde hay algo que sirve de fundamento.
class Escrito extends Control:
	const Estilo := preload("res://scenes/componentes/estilo.gd")
	const ESC := 4.0   # la letra se dibuja 4 veces más grande y se achica: sale nítida al aumentarla
	var lente: Control
	var silueta := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _process(_d: float) -> void:
		# sin la lupa en la mano nadie la redibuja: la sombra sigue al sobre cuando se mueve o se da vuelta
		if silueta and lente and is_instance_valid(lente) and (not lente.is_visible_in_tree() or lente._lista.is_empty()):
			queue_redraw()

	func _draw() -> void:
		RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(-4000, -4000, 8000, 8000))   # el cristal mira un recorte chico: que no lo descarte
		if lente == null or not is_instance_valid(lente):
			return
		# (PROPUESTA_LUPA: «lo chico existe aunque no tengas la lupa»): la sombra de lo escondido está siempre en el
		# papel; la lupa no lo crea, lo vuelve legible
		var mano: bool = lente.is_visible_in_tree() and lente.modo == "lupa"
		var lista: Array = lente._lista
		var a_lente: float = lente.modulate.a
		if not mano or (silueta and lista.is_empty()):   # (o la lupa está en la mano, pero fuera de la mesa)
			if not silueta or not lente.escondido.is_valid():
				return
			lista = lente.escondido.call()
			a_lente = 1.0
		var inv := get_global_transform().affine_inverse()
		var joyero := Juego.activo("lupa_joyero")
		for dt in lista:
			var pos: Vector2 = inv * (dt["pos"] as Vector2)
			if mano and silueta and joyero and dt.get("fundamento", false) and dt["pendiente"]:
				_marca(pos, a_lente)
			var t: String = dt["texto"]
			if t == "" or dt.get("escrito", false) or dt["estilo"] == "uv":
				continue
			_escribir(pos, t, str(dt["estilo"]), a_lente)

	## Las esquinitas del lente de relojero alrededor de lo que sirve: dónde pasar la lupa. (playtest 15-oct: «apenas
	## lo noté»): más grandes y gruesas, con un filo claro debajo para que se lean sobre papel claro u oscuro, y
	## respiran: se cierran y se abren despacio sobre el punto.
	func _marca(p: Vector2, a: float) -> void:
		var t := Time.get_ticks_msec() / 1000.0 * 2.6
		var pulso := 0.72 + 0.2 * sin(t)
		var col := Color(0.12, 0.26, 0.48, pulso * a)
		var luz := Color(1.0, 0.97, 0.88, 0.6 * pulso * a)
		var h := 8.0 + 1.2 * sin(t)
		var l := 3.6
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var e := p + Vector2(sx, sy) * h
				for capa in [[luz, 1.8], [col, 0.95]]:
					draw_line(e, e - Vector2(sx * l, 0), capa[0], capa[1], true)
					draw_line(e, e - Vector2(0, sy * l), capa[0], capa[1], true)

	func _escribir(p: Vector2, t: String, estilo: String, a: float) -> void:
		var fuente := Estilo.fuente(Estilo.F_MAQUINA if estilo in ["maquina", "timbre"] else Estilo.F_ELISEO)
		if fuente == null:
			return
		# los mismos tamaños que la lupa común dejaba leer (en px del cristal), llevados al papel
		var tam := 8.0 if estilo in ["maquina", "timbre"] else 10.0
		var ancho := 62.0
		var alto := fuente.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, ancho, int(tam)).y
		while alto > lente.RADIO * 1.3 and tam > 6.0:
			tam -= 1.0
			ancho = minf(ancho + 2.0, lente.RADIO * 1.75)
			alto = fuente.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, ancho, int(tam)).y
		var k: float = ESC * lente.ZOOM_TEXTO   # del cristal (px) a la letra grande que se dibuja
		var esc := 1.0 / k                      # y de vuelta al papel
		var fs := int(round(tam * ESC))
		var w := ancho * ESC
		var o := Vector2(-w / 2.0, (-alto / 2.0 + tam * 0.8) * ESC)
		var base := Transform2D(-0.025, Vector2(esc, esc), 0.0, p)
		var col: Color
		match estilo:
			"maquina":
				col = Color(0.12, 0.12, 0.16, 0.92)
			"timbre":
				col = Color(0.42, 0.2, 0.52, 0.85)
			"borrado":
				col = Color(0.4, 0.4, 0.44, 0.62)   # lo que dejó la goma: el surco y algo de grafito
			_:
				col = Color(0.3, 0.3, 0.34, 0.9)   # grafito
		if silueta:   # sin la lupa, una sombra borrosa de lo escrito: se nota que hay algo (lo borrado, apenas)
			var sombra := (0.045 if estilo == "borrado" else 0.06) * a
			for d in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3)]:
				_letras(base, fuente, o + d, t, w, fs, Color(col, sombra), estilo)
		else:
			var a_mano := not (estilo in ["maquina", "timbre"])
			if a_mano:   # el brillo del grafito
				_letras(base, fuente, o + Vector2(1.2, 1.2), t, w, fs, Color(0.95, 0.93, 0.88, 0.35), estilo)
			if estilo == "timbre":   # la tinta del timbre, que se corrió un pelo en el papel
				_letras(base, fuente, o + Vector2(0.8, 0.6), t, w, fs, Color(col, col.a * 0.25), estilo)
			_letras(base, fuente, o, t, w, fs, col, estilo)
			if a_mano:   # el grafito no cubre parejo: una segunda pasada corrida y tenue, como el trazo que vuelve
				_letras(base, fuente, o + Vector2(-0.6, 0.4), t, w, fs, Color(col, col.a * 0.22), estilo)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	## Escribe `t` letra por letra (ver Letras), cada una con su pulso, su giro y su presión.
	func _letras(base: Transform2D, fuente: Font, o: Vector2, t: String, w: float, fs: int, col: Color, estilo: String) -> void:
		for l in Letras.disponer(fuente, t, w, fs):
			var pos: Vector2 = o + l["p"] + Letras.pulso(l, fs, estilo)
			draw_set_transform_matrix(base * Transform2D(Letras.giro(l, estilo), pos))
			draw_char(fuente, Vector2.ZERO, l["c"], fs, Color(col, col.a * Letras.presion(l, estilo)))
