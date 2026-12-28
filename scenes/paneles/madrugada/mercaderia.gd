extends Button
const TimbreComprado := preload("res://scenes/paneles/madrugada/timbre_comprado.gd")
## Un producto en el mostrador: el dibujo (pintado si existe; si no, el de la boleta antigua) y su letrerito
## de cartón con el precio a mano. Es un Button: `pressed` compra. Al pasar el ratón se levanta apenas.
## Comprado se queda donde estaba, en blanco y negro y con el timbre COMPRADO encima (pedido de
## Esteban: fuera el canasto; como el catálogo de Red Dead, lo que ya tienes se ve apagado y marcado).

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Almacen := preload("res://scenes/paneles/almacen.gd")
const Hud := preload("res://scenes/componentes/hud.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")


const SHADER_GRIS := "shader_type canvas_item;\nuniform float gris = 0.0;\nvoid fragment() {\n\tfloat l = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));\n\tCOLOR.rgb = mix(COLOR.rgb, vec3(l) * vec3(1.0, 0.97, 0.92) * 0.92, gris);\n}\n"
var producto: Dictionary = {}
var vendido := false
var caro := false
var _alza := 0.0
var _sacudida := 0.0
var _salto := 0.0       # el saltito al comprarlo (0..1..0)
var _gris := 0.0
var _animando := false
var _ic: Control
var _timbre: Control

## (Esteban: «en el pan amasado usa el diseño de los recuerdos») el pan es la misma pintura de la lata de recuerdos,
## recortada a su silueta (la pintura trae aire alrededor)
const PAN_RECUERDO := preload("res://art/recuerdos/pan.png")
const PAN_SILUETA := Rect2(159, 41, 720, 556)
static var _pan: AtlasTexture

## (19-oct) Los productos pintados por Esteban (`items de la tienda/`, recortados a su silueta en `art/tienda/`). Son de
## la tienda: la lupa de joyero de aquí no es la de la mesa.
const PINTURAS := {
	"once": preload("res://art/tienda/once.png"),
	"velas": preload("res://art/tienda/velas.png"),
	"pilas": preload("res://art/tienda/pilas.png"),
	"lupa_joyero": preload("res://art/tienda/lupa_joyero.png"),
	"bufanda": preload("res://art/tienda/bufanda.png"),
	"colecta": preload("res://art/tienda/colecta.png"),
	"geranios": preload("res://art/tienda/geranios.png"),
}

func _pintado() -> Texture2D:
	var id := str(producto.get("id", ""))
	if id == "pan":
		if _pan == null:
			_pan = AtlasTexture.new()
			_pan.atlas = PAN_RECUERDO
			_pan.region = PAN_SILUETA
		return _pan
	if PINTURAS.has(id):
		return PINTURAS[id]
	return Estilo.objeto(id)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # las pinturas son grandes y se achican mucho
	var sh := Shader.new()
	sh.code = SHADER_GRIS
	var mat := ShaderMaterial.new()
	mat.shader = sh
	material = mat
	_ic = Almacen.Icono.new()
	_ic.id = str(producto.get("id", ""))
	_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ic.use_parent_material = true
	add_child(_ic)
	_timbre = TimbreComprado.new()
	_timbre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timbre.visible = false
	add_child(_timbre)
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for e in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(e, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))
	mouse_entered.connect(func(): if not vendido: Audio.play("hover", 0.0, 0.12))
	_sincronizar()

var _vaiven := 0.0      # el temblor del letrerito (resorte chico)
var _vaiven_v := 0.0
## El tamaño de cada cosa respecto de la bolsa de la once (creíbles entre sí: las pilas y la lupa chicas, aunque se
## entiendan; la maceta y la bolsa, lo más grande del mostrador).
const ESCALA := {"once": 0.98, "pan": 0.74, "velas": 0.8, "pilas": 0.56, "lupa_joyero": 0.52, "bufanda": 0.74, "colecta": 0.7, "geranios": 0.92}
## (Esteban: «las pilas, la lupa y la colecta se tapan demasiado con la etiqueta») lo chico va un poco más atrás en el
## mostrador (más arriba en la pantalla): asoma entero por encima del cartón
const ATRAS := {"pilas": 9.0, "lupa_joyero": 6.0, "colecta": 5.0}

func sacudir() -> void:
	_sacudida = 1.0
	_vaiven_v += 1.2

## Ya comprado al abrir (o tras `_repintar`): apagado y con el timbre, sin animación.
func _sincronizar() -> void:
	if not is_inside_tree() or _animando or _timbre == null:
		return
	_gris = 1.0 if vendido else 0.0
	(material as ShaderMaterial).set_shader_parameter("gris", _gris)
	_timbre.visible = vendido
	_poner_timbre()
	queue_redraw()

func _poner_timbre() -> void:
	# (revisión de la tienda: «el timbre dentro de la etiqueta, pequeño y sin tapar el objeto») sobre el precio, que
	# una vez comprado ya no importa; el objeto queda a la vista (el gris ya dice que está vendido)
	var pie := _pie_etiqueta()
	_timbre.size = Vector2(44, 13)
	_timbre.pivot_offset = _timbre.size / 2.0
	_timbre.position = pie + Vector2(0, -8.5).rotated(_giro_etiqueta()) - _timbre.size / 2.0
	_timbre.rotation = _giro_etiqueta() - 0.1

## Comprarlo: un saltito (se levanta y cae con un golpe), se apaga a blanco y negro y el timbre cae encima.
func comprar_anim() -> void:
	_animando = true
	var tw := create_tween()
	tw.tween_method(_poner_salto, 0.0, 1.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(_poner_salto, 1.0, 0.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): Audio.play("madera_down", -10.0, 0.1))
	tw.tween_callback(_golpe_timbre)
	tw.tween_method(_poner_gris, 0.0, 1.0, 0.22)
	tw.tween_callback(func(): _animando = false)

func _poner_salto(v: float) -> void:
	_salto = v
	queue_redraw()

func _poner_gris(v: float) -> void:
	_gris = v
	(material as ShaderMaterial).set_shader_parameter("gris", v)

func _golpe_timbre() -> void:
	_poner_timbre()
	_timbre.visible = true
	_timbre.scale = Vector2(1.7, 1.7)
	_timbre.modulate.a = 0.0
	var t2 := create_tween().set_parallel(true)
	t2.tween_property(_timbre, "scale", Vector2.ONE, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.06)
	t2.tween_property(_timbre, "modulate:a", 1.0, 0.06).set_delay(0.06)
	t2.chain().tween_callback(func():
		Audio.play("sello", -4.0, 0.05)
		_sacudida = 0.35)

func _process(delta: float) -> void:
	var meta := 1.0 if is_hovered() and not vendido else 0.0
	var antes := _alza
	_alza = lerpf(_alza, meta, 1.0 - exp(-delta * 16.0))
	_vaiven_v += (antes - _alza) * 4.0                     # al pasar, el letrerito tiembla apenas
	var pasos := ceili(delta / (1.0 / 240.0))   # subpasos fijos: estable aunque un cuadro tarde
	var dt := delta / float(maxi(pasos, 1))
	for _i in pasos:
		_vaiven_v += (-_vaiven * 260.0 - _vaiven_v * 16.0) * dt
		_vaiven += _vaiven_v * dt
	_sacudida = maxf(_sacudida - delta * 3.0, 0.0)
	if absf(antes - _alza) > 0.002 or _sacudida > 0.0 or absf(_vaiven) > 0.001 or absf(_vaiven_v) > 0.01:
		queue_redraw()
	if not _animando and _timbre and _timbre.visible != vendido:
		_sincronizar()

## El letrerito del precio: un cartón doblado en dos, de pie sobre el mostrador frente al producto, escrito a plumón
## (como en el almacén del barrio). (19-oct, revisión de la tienda) Sencillo: papel crema limpio, todos del mismo alto y
## sobre la misma línea, apenas girados; solo el NOMBRE y, debajo y más grande, el PRECIO (negro si alcanza, gris si
## no: el rojo queda para «le faltan…» en la ficha). Cuánto dura y qué hace lo dice la ficha de la Nena. Al pasar el
## mouse, el nombre se subraya en rojo (y el objeto brilla: ver `silueta_global`).
const ETIQUETA := Vector2(56, 24)
const PAPEL := Color("efe4c8")

func _giro_etiqueta() -> float:
	return (float(absi(hash(str(producto.get("id", "")))) % 100) / 100.0 - 0.5) * 0.018 + _vaiven

func _pie_etiqueta() -> Vector2:
	return Vector2(size.x / 2.0, 63.0)

func _etiqueta() -> void:
	var id := str(producto.get("id", ""))
	var w := minf(size.x - 10.0, ETIQUETA.x)
	var h := ETIQUETA.y
	draw_set_transform(_pie_etiqueta(), _giro_etiqueta(), Vector2.ONE)
	# la sombra en el mostrador y la cara de atrás que asoma arriba (el cartón está doblado)
	draw_colored_polygon(PackedVector2Array([Vector2(-w / 2 + 2, 0), Vector2(w / 2 + 2, 0), Vector2(w / 2 + 4, 2.5), Vector2(-w / 2 + 3, 2.5)]), Color(0, 0, 0, 0.26))
	draw_colored_polygon(PackedVector2Array([Vector2(-w / 2 + 1, -h), Vector2(w / 2 - 1, -h), Vector2(w / 2 - 2, -h - 2.0), Vector2(-w / 2 + 2, -h - 2.0)]), PAPEL.darkened(0.28))
	var cara := PackedVector2Array([Vector2(-w / 2 + 1, -h), Vector2(w / 2 - 1, -h), Vector2(w / 2, 0), Vector2(-w / 2, 0)])
	draw_colored_polygon(cara, PAPEL)
	var g := Estilo.grano_papel()
	if g:   # el grano, suave
		var uvs := PackedVector2Array()
		for q in cara:
			uvs.append((q + Vector2(41, 13) * float(absi(hash(id)) % 5)) / g.get_size())
		draw_polygon(cara, PackedColorArray([Color(1, 1, 1, 0.45)]), uvs, g)
	Dibujo.degradado_v(self, Rect2(-w / 2, -h, w, h), Color(1, 1, 1, 0.06), Color(0.3, 0.2, 0.1, 0.07))   # la luz de arriba
	draw_line(Vector2(-w / 2 + 1, -h), Vector2(w / 2 - 1, -h), Color(1, 0.97, 0.9, 0.7), 0.8)   # el doblez, con luz
	draw_line(Vector2(-w / 2, 0), Vector2(w / 2, 0), Color(0.3, 0.2, 0.1, 0.45), 0.8)
	var fm := Estilo.fuente(Estilo.F_MANO)
	if fm == null:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var nombre := corto(producto)
	var tam_n := 9
	while tam_n > 7 and fm.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_n).x > w - 4.0:
		tam_n -= 1
	var tinta_n := Color(0.13, 0.09, 0.05)
	draw_string(fm, Vector2(-w / 2, -h + 9.0), nombre, HORIZONTAL_ALIGNMENT_CENTER, w, tam_n, tinta_n)
	if _alza > 0.05:   # el subrayado de lo que se está mirando: un trazo de lápiz rojo, a mano
		var ancho := minf(fm.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_n).x, w - 4.0) * _alza
		var y := -h + 11.2
		draw_line(Vector2(-ancho / 2.0, y), Vector2(ancho / 2.0, y + 0.4), Color(0.72, 0.12, 0.1, 0.85), 0.9, true)
	var precio := Hud.formato_pesos(int(producto.get("precio", 0)))
	var tinta := Color(0.42, 0.38, 0.33, 0.8) if caro else Color("16110c")
	if not vendido:   # (comprado: en su lugar va el timbre)
		for d in [0.0, 0.4]:   # trazo de plumón: dos pasadas
			draw_string(fm, Vector2(-w / 2 + d, -3.0), precio, HORIZONTAL_ALIGNMENT_CENTER, w, 13, tinta)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## El nombre corto del producto, para el cartón: hasta los dos puntos o la coma («Velas», «Pan amasado»…).
static func corto(p: Dictionary) -> String:
	if p.has("corto"):
		return str(p["corto"])
	var n := str(p.get("nombre", ""))
	for corte in [":", ",", "：", "、", "，"]:   # (también los de ancho completo)
		if n.contains(corte):
			n = n.get_slice(corte, 0)
	return n.strip_edges()

## La silueta del objeto, en global, para el halo que lo ilumina al pasar el mouse (el mismo del resto del juego).
func silueta_global() -> Array:
	var pintado := _pintado()
	var r := _icono_rect()
	if pintado == null:
		return [{"rect": get_global_transform() * r, "radio": 3.0}]
	var pr := pintado.get_size()
	var k := minf(r.size.x / pr.x, r.size.y / pr.y)
	var t := pr * k
	var alza := Vector2(0, -2.5 * _alza - 7.0 * _salto)
	var donde := Rect2(Vector2(r.position.x + (r.size.x - t.x) / 2.0, r.end.y - t.y) + alza, t)
	return [{"tex": pintado, "en": donde, "xform": get_global_transform()}]

## Dónde va el dibujo: apoyado en la línea y = 42 (detrás del letrerito), del tamaño que le toca.
func _icono_rect() -> Rect2:
	var k: float = ESCALA.get(str(producto.get("id", "")), 0.7)
	var w := minf(size.x - 2.0, 60.0) * k
	var h := 42.0 * k
	var atras: float = ATRAS.get(str(producto.get("id", "")), 0.0)
	return Rect2(Vector2((size.x - w) / 2.0, 42.0 - h - atras), Vector2(w, h))

func _draw() -> void:
	var r := _icono_rect()
	var dx := sin(_sacudida * 40.0) * 3.0 * _sacudida
	var alza := Vector2(dx, -2.5 * _alza - 7.0 * _salto)
	var pintado := _pintado()
	draw_set_transform(alza, 0.0, Vector2.ONE)
	if pintado:
		var pr := pintado.get_size()
		var k := minf(r.size.x / pr.x, r.size.y / pr.y)
		var t := pr * k
		var donde := Rect2(Vector2(r.position.x + (r.size.x - t.x) / 2.0, r.end.y - t.y), t)
		var bola := Estilo.bola_suave()
		if bola:   # (las pinturas no traen sombra: la suya, blanda, en el mostrador; se aleja si el objeto se levanta)
			var sw := Vector2(t.x * 1.05, maxf(t.y * 0.3, 7.0))
			draw_texture_rect(bola, Rect2(Vector2(donde.get_center().x - sw.x / 2.0 + 1.5, donde.end.y - sw.y * 0.6) - alza * 0.6, sw), false, Color(0, 0, 0, 0.5 - 0.15 * _alza))
		draw_texture_rect(pintado, donde, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _ic:   # sin pintar todavía: el dibujo de la boleta antigua, que se levanta igual
		_ic.visible = pintado == null
		_ic.position = r.position + alza
		_ic.size = r.size
	_etiqueta()
