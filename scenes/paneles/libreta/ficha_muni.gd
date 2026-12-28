extends Control
## (D7, playtest 14-oct) Villa El Canal no es letra de Eliseo (ya había muerto): son las fichas de empadronamiento
## de la municipalidad, a máquina, que llegaron con el plano en la noche 5. Una hoja de oficio suelta, metida en
## la libreta (un poco torcida, tapa el rayado), con el membrete impreso y el timbre de goma violeta. Lo escrito lo
## pone la libreta encima, en letra de máquina.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")

const PAPEL := Color("f1f0e8")
const TINTA_TIMBRE := Color(0.42, 0.22, 0.55, 0.75)
var semilla := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (auditoría 17-oct, A-22) el grano del papel es una textura pequeña: en una hoja de este tamaño, sin repetirse,
	# se estiraba en rayas horizontales
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	Dibujo.papel(self, r, PAPEL, 70 + semilla, "lisa", 0.2)
	# el membrete impreso, arriba a la izquierda: el escudo (con su franja y su estrella) y la línea de la repartición
	var esc := Vector2(14, 13)
	var tinta := Color(0.25, 0.25, 0.3, 0.85)
	var escudo := PackedVector2Array([esc + Vector2(-6, -7), esc + Vector2(6, -7), esc + Vector2(6, 1), esc + Vector2(0, 7.5), esc + Vector2(-6, 1), esc + Vector2(-6, -7)])
	draw_polyline(escudo, tinta, 1.1, true)
	draw_line(esc + Vector2(-6, -2.5), esc + Vector2(6, -2.5), tinta, 0.8)   # la franja del escudo
	draw_circle(esc + Vector2(0, -4.8), 1.1, tinta)                          # la estrella, en chico
	draw_line(Vector2(6, 26), Vector2(size.x - 6, 26), Color(0.25, 0.25, 0.3, 0.45), 0.6)
	draw_line(Vector2(6, 28), Vector2(size.x - 6, 28), Color(0.25, 0.25, 0.3, 0.25), 0.4)   # filete doble, de formulario impreso
	var imp := Estilo.fuente(Estilo.F_MAQUINA)
	if imp:   # lo impreso en el formulario, tenue: el número de formulario arriba a la derecha y el pie
		draw_string(imp, Vector2(size.x - 62, 39), tr("FORM. E-12 / 96"), HORIZONTAL_ALIGNMENT_RIGHT, 56, 4, Color(0.3, 0.3, 0.35, 0.5))
		draw_string(imp, Vector2(8, size.y - 5), tr("ORIGINAL: ARCHIVO D.O.M. · COPIA: JUNTA DE VECINOS"), HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.62, 4, Color(0.3, 0.3, 0.35, 0.45))
	draw_line(Vector2(6, size.y - 10), Vector2(size.x * 0.66, size.y - 10), Color(0.25, 0.25, 0.3, 0.3), 0.4)
	for hy in [0.25, 0.75]:   # los dos agujeros del archivador, a la izquierda
		draw_circle(Vector2(5, size.y * hy), 2.2, Color(0.18, 0.15, 0.1, 0.45))
		draw_circle(Vector2(5, size.y * hy), 1.2, Color(0.22, 0.38, 0.3, 0.5))
	# el timbre de goma, abajo a la derecha, rectangular de doble borde y un poco torcido
	var maq := Estilo.fuente(Estilo.F_MAQUINA)
	var c := Vector2(size.x - 44, size.y - 22)
	draw_set_transform(c, -0.12, Vector2.ONE)
	var caja := Rect2(-34, -12, 68, 24)
	draw_rect(caja, TINTA_TIMBRE, false, 1.4)
	draw_rect(caja.grow(-2.6), Color(TINTA_TIMBRE, 0.55), false, 0.7)
	if maq:
		draw_string(maq, Vector2(-32, -2), tr("MUNICIPALIDAD"), HORIZONTAL_ALIGNMENT_CENTER, 64, 6, TINTA_TIMBRE)
		draw_string(maq, Vector2(-32, 7), tr("D.O.M. · JUN 1996"), HORIZONTAL_ALIGNMENT_CENTER, 64, 5, TINTA_TIMBRE)
	for k in 7:   # la tinta no carga pareja
		draw_circle(caja.position + Vector2(caja.size.x * fmod(k * 0.41, 1.0), caja.size.y * fmod(k * 0.67, 1.0)), 0.8, Color(PAPEL, 0.7))
	draw_set_transform(Vector2.ZERO)
