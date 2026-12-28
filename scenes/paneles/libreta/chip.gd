extends Control
## Un trocito de cinta de enmascarar pegado en la hoja, con algo escrito a mano: así se ven los controles de la
## libreta (los números de las casas, «anterior», «siguiente», «ver en el mapa»). La cinta elegida es del color
## de su calle. Al pasarle el mouse se levanta un poco y su sombra crece; apagada, se ve gastada.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const C_TINTA := Color("1c3d6e")
const C_PAPEL := Color("f5ecd2")
const C_CINTA_PAPEL := Color(0.96, 0.93, 0.83)   # la cinta de enmascarar de los controles


signal pulsado
var texto := ""
var color := C_CINTA_PAPEL
var elegido := false
var activo := true:
	set(v):
		activo = v
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if v else Control.CURSOR_ARROW
		queue_redraw()
var tam := 11
var icono := ""          # "pin": un alfiler de mapa antes del texto
var semilla := 0         # para que cada trocito quede un poco distinto (ángulo, bordes)
var hover := 0.0:
	set(v):
		hover = v
		queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func(): if activo: create_tween().tween_property(self, "hover", 1.0, 0.08))
	mouse_exited.connect(func(): create_tween().tween_property(self, "hover", 0.0, 0.14))

func ancho() -> float:
	var f := Estilo.fuente(Estilo.F_ELISEO)
	return maxf((f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x if f else 20.0) + 10.0 + (8.0 if icono != "" else 0.0), 22.0)

func _gui_input(e: InputEvent) -> void:
	if activo and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		pulsado.emit()
		accept_event()

func _draw() -> void:
	var alza := hover * 1.2
	var giro := (float(semilla % 5) - 2.0) * 0.012
	draw_set_transform(size / 2.0 + Vector2(0, -alza), giro, Vector2.ONE)
	var w := size.x - 2.0
	var h := size.y - 3.0
	var o := Vector2(-w / 2.0, -h / 2.0)
	# el borde rasgado de los extremos: un zigzag chico
	var pts := PackedVector2Array()
	var k := 0
	var y := 0.0
	while y <= h:
		pts.append(o + Vector2(1.2 if (k + semilla) % 2 == 0 else 0.0, y))
		y += 2.4
		k += 1
	pts.append(o + Vector2(0.6, h))
	y = h
	k = 0
	while y >= 0.0:
		pts.append(o + Vector2(w - (1.2 if (k + semilla) % 2 == 1 else 0.0), y))
		y -= 2.4
		k += 1
	pts.append(o + Vector2(w - 0.6, 0))
	var sombra := PackedVector2Array()
	for p in pts:
		sombra.append(p + Vector2(0.8, 1.0 + alza * 1.4))
	draw_colored_polygon(sombra, Color(0, 0, 0, (0.14 + 0.16 * hover) * (1.0 if activo else 0.5)))
	var base := color if elegido else color.lerp(C_CINTA_PAPEL, 0.6)
	if not activo:
		base = base.lerp(C_PAPEL, 0.6)
	draw_colored_polygon(pts, Color(base.lightened(0.08 * hover), 0.93))
	draw_line(o + Vector2(2, 2.2), o + Vector2(w - 2, 2.2), Color(1, 1, 1, 0.25), 0.6)       # el brillo de la cinta
	draw_line(o + Vector2(2, h - 1.5), o + Vector2(w - 2, h - 1.5), Color(0, 0, 0, 0.06), 0.6)
	var f := Estilo.fuente(Estilo.F_ELISEO)
	var tinta := Color("2a1d0a") if elegido else C_TINTA
	if not activo:
		tinta = Color(tinta, 0.3)
	elif hover > 0.0:
		tinta = tinta.lerp(Color(0.65, 0.15, 0.1), hover)
	var x := o.x + 5.0
	if icono == "pin":   # un alfiler de mapa: la cabeza roja y la aguja
		draw_line(Vector2(x + 2.5, o.y + h * 0.5), Vector2(x + 2.5, o.y + h - 2.0), Color(0.3, 0.3, 0.3, 0.9 if activo else 0.3), 0.8)
		draw_circle(Vector2(x + 2.5, o.y + h * 0.42), 2.4, Color(0.75, 0.15, 0.1, 1.0 if activo else 0.3))
		draw_circle(Vector2(x + 1.8, o.y + h * 0.36), 0.7, Color(1, 1, 1, 0.5))
		x += 8.0
	if f:
		draw_string(f, Vector2(x, o.y + h * 0.5 + tam * 0.36), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, tinta)
	if elegido:   # «aquí estás»: subrayado doble a lápiz
		var tw := f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x if f else 10.0
		draw_line(Vector2(x - 1, o.y + h - 1.6), Vector2(x + tw + 1, o.y + h - 2.0), Color(tinta, 0.8), 0.8)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
