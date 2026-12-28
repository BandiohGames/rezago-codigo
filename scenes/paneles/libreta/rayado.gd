extends Control
## El rayado de la hoja, a la medida exacta de la letra: cada línea cae bajo un renglón. Se corre con el texto
## cuando la página se baja (`desplazado`).

const MARGEN_X := 22.0      # donde empieza la letra (pasado el margen rojo)


var paso := 18.0          # alto de un renglón (el de la letra)
var base := 14.0          # dónde cae la primera línea (bajo el primer renglón)
var desplazado := 0.0

func _draw() -> void:
	var y := fposmod(base - desplazado, paso)
	if y < 3.0:   # Ninguna raya pegada al borde de arriba: ahí se junta la pestaña elegida
		y += paso
	while y < size.y - 1.0:
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.35, 0.5, 0.75, 0.32), 0.8)
		y += paso
	draw_line(Vector2(MARGEN_X - 4.0, 0), Vector2(MARGEN_X - 4.0, size.y), Color(0.75, 0.2, 0.2, 0.42), 0.8)   # el margen rojo
