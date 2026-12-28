extends Control
## La fichita de un hallazgo que vuela a la nota: un papelito con lo que se leyó.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")


var texto := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = size / 2.0
	var f := Estilo.fuente(Estilo.F_ELISEO)
	if f:
		# Si no cabe, se corta en una palabra con «…» (antes se cortaba a media palabra)
		while f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x > 100.0 and " " in texto:
			texto = texto.rsplit(" ", true, 1)[0].trim_suffix(",").trim_suffix(".") + "…"
			texto = texto.trim_suffix("……") if texto.ends_with("……") else texto
		size.x = clampf(f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 10.0, 20.0, 110.0)
	z_index = 40

func _draw() -> void:
	Dibujo.papel(self, Rect2(Vector2.ZERO, size), Color("efe6c8"), 13, "arrancada", 0.5)
	var f := Estilo.fuente(Estilo.F_ELISEO)
	if f:
		draw_string(f, Vector2(4, size.y - 3.5), texto, HORIZONTAL_ALIGNMENT_LEFT, size.x - 6.0, 8, Color(0.25, 0.25, 0.3))
