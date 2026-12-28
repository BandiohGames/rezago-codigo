extends Control
## El fondo: la madera del escritorio en penumbra y la primera luz azul de la mañana entrando desde la
## derecha (la ventana), con la lámpara todavía tibia a la izquierda. Nada de velo negro plano.

const Estilo := preload("res://scenes/componentes/estilo.gd")


## La pared con la estantería y el mostrador, pintados (`herramientas/pintar_almacen.py`), a la derecha.
const TIENDA := Rect2(288, 0, 352, 360)
var tienda := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # la madera en mosaico

# (Esteban: «la mesa está bugeada»): la luz de la mañana eran 24 franjas que se solapaban (rayas verticales)
# y la lámpara, 10 círculos concéntricos. Ahora todo es degradé por vértice y un resplandor suave, sin escalones.
func _draw() -> void:
	var m := Estilo.madera()
	if m:
		draw_texture_rect(m, Rect2(Vector2.ZERO, size), true, Color(0.42, 0.36, 0.32))
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color("2a1a10"))
	# la mañana: luz fría que entra por la derecha y se apaga hacia la izquierda
	var fria := Color(0.55, 0.68, 0.95, 0.0)
	var x0 := size.x * 0.35
	draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(x0, size.y)]),
		PackedColorArray([fria, Color(fria, 0.07), Color(fria, 0.07), fria]))
	# la lámpara, aún tibia, sobre la boleta
	var bola := Estilo.bola_suave()
	if bola:
		draw_texture_rect(bola, Rect2(Vector2(140, 150) - Vector2(230, 230), Vector2(460, 460)), false, Color(1.0, 0.78, 0.45, 0.12))
	# viñeta suave: los cuatro bordes oscurecen hacia afuera
	var n0 := Color(0, 0, 0, 0.0)
	var n1 := Color(0, 0, 0, 0.45)
	var b := 60.0
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w - b, b), Vector2(b, b)]), PackedColorArray([n1, n1, n0, n0]))
	draw_polygon(PackedVector2Array([Vector2(0, h), Vector2(b, h - b), Vector2(w - b, h - b), Vector2(w, h)]), PackedColorArray([n1, n0, n0, n1]))
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(b, b), Vector2(b, h - b), Vector2(0, h)]), PackedColorArray([n1, n0, n0, n1]))
	draw_polygon(PackedVector2Array([Vector2(w, 0), Vector2(w, h), Vector2(w - b, h - b), Vector2(w - b, b)]), PackedColorArray([n1, n1, n0, n0]))
	var t := Estilo.objeto("almacen_fondo") if tienda else null
	if t:
		draw_texture_rect(t, TIENDA, false)
