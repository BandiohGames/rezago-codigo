extends Control
## Una pestaña de cartón de la hoja: la elegida es del mismo papel que la página y se funde con ella (lleva arriba
## una franja del color de su calle); las otras son de cartulina de color, un poco más bajas, y se meten debajo
## del borde de la hoja (con la sombra que les hace). Al pasarle el mouse, sube un poco.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const C_PAPEL := Color("f5ecd2")


signal pulsada
var texto := ""
var color := Color("c8b48a")
var elegida := false:
	set(v):
		elegida = v
		queue_redraw()
var tam := 11
var en_lomo := 0.0   # la primera: cuánto entra en la sombra del lomo de la hoja (de su borde izquierdo a donde se aclara)
var hover := 0.0:
	set(v):
		hover = v
		queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func(): create_tween().tween_property(self, "hover", 1.0, 0.1))
	mouse_exited.connect(func(): create_tween().tween_property(self, "hover", 0.0, 0.15))

func ancho(t: int) -> float:
	var f := Estilo.fuente(Estilo.F_ELISEO)
	return (f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x if f else 30.0) + 10.0

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		pulsada.emit()
		accept_event()

func _draw() -> void:
	# (Esteban: «parecen stickers; el texto pisa la hoja»): la forma común de pestaña de separador, de una
	# pieza con la hoja; la elegida, del papel de la página con la franja de su calle; el texto, en la parte que se ve
	var col_p := C_PAPEL if elegida else color.lerp(C_PAPEL, 0.3)
	var t := Dibujo.pestana(self, size.x, size.y, col_p, elegida, hover, 3.0)
	if elegida:   # la franja de color de su calle, arriba
		draw_rect(Rect2(t.position.x + 2.0, t.position.y + 1.2, t.size.x - 4.0, 2.0), color)
	if elegida and en_lomo > 0.0:
		_sombra_lomo()
	var fe := Estilo.fuente(Estilo.F_ELISEO)
	if fe:
		Dibujo.texto_centrado(self, fe, texto, Rect2(t.position + Vector2(0, 1.5 if elegida else 0.0), t.size), tam,
			Color("2a1d0a") if elegida else Color(0.22, 0.16, 0.06, 0.8))
	return
	var arriba := (0.0 if elegida else 3.0) - hover * 1.5
	var w := size.x
	var b := size.y if elegida else size.y - 3.0     # la elegida baja hasta meterse en la hoja
	var pts := PackedVector2Array([Vector2(0, b), Vector2(0.6, arriba + 4.0), Vector2(1.6, arriba + 1.5), Vector2(3.5, arriba + 0.2),
		Vector2(w - 3.5, arriba + 0.2), Vector2(w - 1.6, arriba + 1.5), Vector2(w - 0.6, arriba + 4.0), Vector2(w, b)])
	var uvs := PackedVector2Array()
	for q in pts:
		uvs.append(q / 96.0)
	var sombra := PackedVector2Array()
	for q in pts:
		sombra.append(q + Vector2(1.0, -0.2))
	draw_colored_polygon(sombra, Color(0, 0, 0, 0.28))
	var grano := Estilo.grano_papel()
	if elegida:
		draw_colored_polygon(pts, C_PAPEL.lightened(0.04 * hover))
		draw_colored_polygon(pts, Color(1, 1, 1, 0.5), uvs, grano)
		# la franja de color arriba: así se sabe en qué calle estás
		var franja := PackedVector2Array([Vector2(0.9, arriba + 3.4), Vector2(1.6, arriba + 1.5), Vector2(3.5, arriba + 0.2),
			Vector2(w - 3.5, arriba + 0.2), Vector2(w - 1.6, arriba + 1.5), Vector2(w - 0.9, arriba + 3.4)])
		draw_colored_polygon(franja, color)
		var borde := PackedVector2Array(Array(pts).slice(0, pts.size()))
		draw_polyline(borde, Color(0.35, 0.27, 0.15, 0.45), 0.7, true)
		draw_line(Vector2(0.5, b - 0.5), Vector2(w - 0.5, b - 0.5), C_PAPEL, 1.6)   # sin costura con la hoja
	else:
		var base := color.lerp(C_PAPEL, 0.3).darkened(0.08)
		draw_colored_polygon(pts, base.lightened(0.1 * hover))
		draw_colored_polygon(pts, Color(1, 1, 1, 0.35), uvs, grano)
		Dibujo.degradado_v(self, Rect2(1, arriba + 1.0, w - 2.0, 4.0), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0))   # el canto, con luz
		draw_polyline(pts, color.darkened(0.45), 0.7, true)
		Dibujo.degradado_v(self, Rect2(0, b - 3.0, w, 3.0), Color(0, 0, 0, 0), Color(0.15, 0.08, 0.02, 0.35))   # se mete bajo la hoja
	var f := Estilo.fuente(Estilo.F_ELISEO)
	if f:
		var tw := f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		var tinta := Color("2a1d0a") if elegida else Color(0.22, 0.16, 0.06, 0.8)
		draw_string(f, Vector2((w - tw) / 2.0, arriba + 12.0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, tinta)


## (Esteban: «la primera pestaña necesita la sombra que tiene la hoja en esa zona, para que se sienta unida») La hoja
## se oscurece hacia el lomo (`hojas.gd`: un degradé de 16 px y la luz del pliegue a los 9): la pestaña elegida que está
## encima sigue el mismo degradé, recortado a su forma, en tiras de un píxel.
func _sombra_lomo() -> void:
	var forma := Dibujo.forma_pestana(size.x, size.y, true, hover, 3.0)
	var x0 := -en_lomo   # dónde empieza la hoja, en las coordenadas de la pestaña
	for i in 16:
		var tira := PackedVector2Array([Vector2(x0 + i, -2.0), Vector2(x0 + i + 1.0, -2.0), Vector2(x0 + i + 1.0, size.y + 3.0), Vector2(x0 + i, size.y + 3.0)])
		var c := Color(0.3, 0.2, 0.1, 0.3 * (1.0 - (i + 0.5) / 16.0))
		for pz in Geometry2D.intersect_polygons(forma, tira):
			draw_colored_polygon(pz, c)
	var x9 := x0 + 9.0
	var corte := Geometry2D.intersect_polygons(forma, PackedVector2Array([Vector2(x9 - 0.6, -2.0), Vector2(x9 + 0.6, -2.0), Vector2(x9 + 0.6, size.y + 3.0), Vector2(x9 - 0.6, size.y + 3.0)]))
	for pz in corte:   # donde la hoja se levanta
		draw_colored_polygon(pz, Color(1, 1, 1, 0.22))
