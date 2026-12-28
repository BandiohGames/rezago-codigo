extends Button
## Irse: una placa de madera barnizada atornillada al frente del mostrador, con la luna y las letras doradas
## (como los letreros pintados a mano de los almacenes) y debajo, a mano, cuándo se vuelve. Al pasar el ratón
## el dorado se enciende y la placa se adelanta apenas; al apretar se hunde. (antes un rectángulo
## amarillo con "A LA PENSIÓN · vuelve el viernes 5 de julio".) `text` = lo de arriba (lo leen las pruebas).

const Estilo := preload("res://scenes/componentes/estilo.gd")


var abajo := ""
var _sacudida := 0.0
var _luz := 0.0

func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for e in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(e, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))
	mouse_entered.connect(func(): Audio.play("hover", 0.0, 0.12))
	button_down.connect(func():
		Audio.play("madera_down", -4.0, 0.08)
		queue_redraw())
	button_up.connect(queue_redraw)

func sacudir() -> void:
	_sacudida = 1.0

func _process(delta: float) -> void:
	var meta := 1.0 if is_hovered() else 0.0
	var antes := _luz
	_luz = lerpf(_luz, meta, 1.0 - exp(-delta * 14.0))
	_sacudida = maxf(_sacudida - delta * 3.0, 0.0)
	if absf(antes - _luz) > 0.002 or _sacudida > 0.0:
		queue_redraw()

func _draw() -> void:
	var hundida := is_pressed()
	var dy := (1.0 if hundida else -1.0 * _luz)
	var dx := sin(_sacudida * 40.0) * 2.5 * _sacudida
	var r := Rect2(Vector2(dx, dy), size)
	# la sombra en el frente del mueble (abajo a la derecha; más corta si está hundida)
	var off := Vector2(1.0, 1.5) if hundida else Vector2(2.0, 2.5) + Vector2(0.5, 0.8) * _luz
	draw_rect(Rect2(r.position + off, r.size), Color(0, 0, 0, 0.45))
	# la tabla
	var m := Estilo.madera()
	if m:
		draw_texture_rect(m, r, true, Color(0.42, 0.26, 0.15).lightened(0.06 * _luz))
	else:
		draw_rect(r, Color("3a2414"))
	# el barniz: luz arriba, sombra abajo; los cantos biselados
	for i in 6:
		draw_rect(Rect2(r.position + Vector2(0, i * 2.0), Vector2(r.size.x, 2.0)), Color(1, 0.9, 0.7, 0.05 - i * 0.008))
	draw_line(r.position + Vector2(0, 0.5), Vector2(r.end.x, r.position.y + 0.5), Color(1, 0.9, 0.7, 0.35), 1.0)
	draw_line(r.position + Vector2(0.5, 0), Vector2(r.position.x + 0.5, r.end.y), Color(1, 0.9, 0.7, 0.22), 1.0)
	draw_line(Vector2(r.position.x, r.end.y - 0.5), r.end - Vector2(0, 0.5), Color(0, 0, 0, 0.55), 1.0)
	draw_line(Vector2(r.end.x - 0.5, r.position.y), r.end - Vector2(0.5, 0), Color(0, 0, 0, 0.45), 1.0)
	# el filete dorado de adentro
	var oro := Color("c9a24a").lerp(Color("ffe08a"), _luz)
	draw_rect(r.grow(-3.5), Color(oro, 0.55 + 0.3 * _luz), false, 0.8)
	# los cuatro tornillos de bronce, con su ranura
	for c in [Vector2(6, 6), Vector2(r.size.x - 6, 6), Vector2(6, r.size.y - 6), Vector2(r.size.x - 6, r.size.y - 6)]:
		var p: Vector2 = r.position + c
		draw_circle(p + Vector2(0.4, 0.6), 1.9, Color(0, 0, 0, 0.45))
		draw_circle(p, 1.7, Color("9a8250"))
		draw_circle(p + Vector2(-0.5, -0.5), 0.8, Color("e8d8a8"))
		draw_line(p + Vector2(-1.3, 0.9), p + Vector2(1.3, -0.9), Color("4a3a1a"), 0.6)
	# la luna (dorada) con su estrellita, a la izquierda
	var luna := r.position + Vector2(20, r.size.y / 2.0 - 1)
	# (Esteban: se notaba el círculo café que la mordía): la medialuna es el disco MENOS el que
	# la muerde, recortado de verdad; la madera se ve por el hueco
	var disco := PackedVector2Array()
	var mordida := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		disco.append(luna + Vector2(cos(a), sin(a)) * 6.0)
		mordida.append(luna + Vector2(3.2, -2.0) + Vector2(cos(a), sin(a)) * 5.2)
	for medialuna in Geometry2D.clip_polygons(disco, mordida):
		var sombra := PackedVector2Array()
		for q in medialuna:
			sombra.append(q + Vector2(0.5, 0.8))
		draw_colored_polygon(sombra, Color(0, 0, 0, 0.35))
		draw_colored_polygon(medialuna, oro)
	draw_circle(luna + Vector2(-2.9, 1.9), 1.0, Color(1, 0.95, 0.75, 0.35 + 0.3 * _luz))
	var est := luna + Vector2(7.5, -4.5)
	draw_line(est + Vector2(-1.6, 0), est + Vector2(1.6, 0), oro, 0.8)
	draw_line(est + Vector2(0, -1.6), est + Vector2(0, 1.6), oro, 0.8)
	# las letras doradas, con su sombra (pintadas a mano sobre la madera), y debajo cuándo se vuelve
	var f := Estilo.fuente(Estilo.F_MAQUINA)
	var fm := Estilo.fuente(Estilo.F_MANO)
	var x0 := r.position.x + 32.0
	var ancho := r.size.x - 40.0
	var y_t := r.position.y + (17.0 if abajo != "" else r.size.y / 2.0 + 4.0)
	draw_string(f, Vector2(x0 + 0.7, y_t + 0.9), text, HORIZONTAL_ALIGNMENT_CENTER, ancho, 11, Color(0, 0, 0, 0.6))
	draw_string(f, Vector2(x0, y_t), text, HORIZONTAL_ALIGNMENT_CENTER, ancho, 11, oro)
	draw_string(f, Vector2(x0 + 0.35, y_t), text, HORIZONTAL_ALIGNMENT_CENTER, ancho, 11, oro)
	if abajo != "":
		draw_string(fm, Vector2(x0, y_t + 13.0), abajo, HORIZONTAL_ALIGNMENT_CENTER, ancho, 10, Color(0.95, 0.88, 0.72, 0.75))
