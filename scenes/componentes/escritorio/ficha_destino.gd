extends Control
## La ficha de cartón donde va escrito el destino: del ancho del texto, con su ojal de metal a la izquierda
## (se dibuja DETRÁS de la etiqueta: `show_behind_parent`).

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")


var hilos := 0          # cuántos hilos rojos hay atados (0..2)
var con_equis := false  # la ✕ de quitar el alfiler está a la derecha de los ojales: el timbre se corre
var extra_x := 0.0      # lo que ocupan los papelitos de las llamadas (D2): el timbre va después
var revision := "":     # "", "calzan" o "no_calza" (la revisión por lote, con los dos)
	set(v):
		if v != revision and v != "":
			golpe = 1.0   # El timbre CAE (antes aparecía chico y nadie lo veía)
			create_tween().tween_property(self, "golpe", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		revision = v
var golpe := 0.0:
	set(v):
		golpe = v
		queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Dónde están los dos ojales del fundamento (local de la etiqueta del destino).
func ojal(k: int) -> Vector2:
	var l := get_parent() as Label
	var f := l.get_theme_font("font") if l else null
	var ancho := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x if f else 120.0
	return Vector2(ancho + 12.0 + 9.0 * k, (l.size.y if l else 14.0) / 2.0)

func _draw() -> void:
	Dibujo.sin_recorte(self)   # mide 0: sin esto, bajo la lupa no se veía el cartón
	var l := get_parent() as Label
	if l == null or l.text == "":
		return
	var f := l.get_theme_font("font")
	var ancho := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x if f else 120.0
	var r := Rect2(Vector2(-12, -2), Vector2(ancho + 18.0 + 22.0, l.size.y + 3.0))
	Dibujo.papel(self, r, Color("d8c69c"), 5, "lisa", 0.15)
	var o := r.position + Vector2(5.0, r.size.y / 2.0)   # el ojal
	draw_circle(o + Vector2(0.3, 0.4), 2.4, Color(0, 0, 0, 0.3))
	draw_circle(o, 2.2, Dibujo.LATON_OSCURO)
	draw_circle(o, 1.5, Dibujo.LATON.lightened(0.1))
	draw_circle(o, 0.9, Color("26302a"))
	# Los DOS ojales del fundamento, a la derecha: vacíos, o con la chinche del hilo atado
	for k in 2:
		var c := ojal(k)
		draw_circle(c + Vector2(0.3, 0.4), 2.3, Color(0, 0, 0, 0.25))
		draw_circle(c, 2.1, Color("b9a578"))
		draw_circle(c, 1.2, Color("3a2e1c"))
		if k < hilos:   # el hilo pasa por el ojal: su nudo (el hilo y la colita los dibuja la capa de hilos)
			draw_circle(c + Vector2(0.4, 0.6), 1.8, Color(0, 0, 0, 0.25))
			draw_circle(c, 1.6, Color("8e1612"))
	if revision != "":   # la revisión por lote: un TIMBRE de goma, verde COINCIDE o rojo NO CUADRA
		# (Esteban: «mejor contraste»): estampado sobre una tira de papel claro (antes, directo sobre el
		# cartón: la tinta casi no se leía), tinta cargada, doble borde grueso y letra en negrita
		var bien := revision == "calzan"
		var tinta := Color("1f6b2e") if bien else Color("b3201a")
		var p := ojal(1) + Vector2((68 if con_equis else 46) + extra_x, -1)
		var k := 1.0 + 1.3 * golpe
		draw_set_transform(p, -0.10 if bien else 0.08, Vector2(k, k))
		var tira := Rect2(-38, -11.5, 76, 23)
		draw_rect(Rect2(tira.position + Vector2(1.2, 1.8), tira.size), Color(0, 0, 0, 0.3 * (1.0 - golpe)))
		draw_rect(tira, Color(0.96, 0.93, 0.84, 1.0 - golpe))
		var caja := Rect2(-34, -8.5, 68, 17)
		var alfa := 0.95 * (1.0 - 0.5 * golpe)
		draw_rect(caja, Color(tinta, alfa), false, 1.8)
		draw_rect(caja.grow(-2.8), Color(tinta, alfa * 0.8), false, 0.9)
		for t in 9:   # la tinta no carga pareja: unas motas claras sobre el borde
			var q := caja.position + Vector2(caja.size.x * fmod(t * 0.37, 1.0), 0.0 if t % 2 == 0 else caja.size.y)
			draw_circle(q, 0.7, Color(0.96, 0.93, 0.84, 0.7 * (1.0 - golpe)))
		var fb := Estilo.fuente(Estilo.F_UI_NEGRITA)
		if fb:
			var texto := tr("COINCIDE") if bien else tr("NO CUADRA")
			draw_string(fb, Vector2(-34, 4.0), texto, HORIZONTAL_ALIGNMENT_CENTER, 68, 11, Color(tinta, alfa))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
