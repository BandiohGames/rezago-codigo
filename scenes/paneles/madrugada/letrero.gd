extends Control
## El letrero del almacén: una tabla pintada a mano, con su marco, dos clavos y las letras en dos colores.

const Estilo := preload("res://scenes/componentes/estilo.gd")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.35))
	var m := Estilo.madera()
	if m:
		draw_texture_rect(m, r, true, Color(0.62, 0.38, 0.22))
	draw_rect(r, Color("3a2412"), false, 2.0)
	draw_rect(r.grow(-3), Color(0.95, 0.85, 0.6, 0.25), false, 1.0)
	for c in [Vector2(7, size.y / 2), Vector2(size.x - 7, size.y / 2)]:
		draw_circle(c + Vector2(0.5, 0.8), 2.2, Color(0, 0, 0, 0.4))
		draw_circle(c, 2.0, Color("9a8a70"))
		draw_circle(c + Vector2(-0.5, -0.6), 0.8, Color("e8e0cc"))
	# las letras: ALMACÉN arriba, chico; el nombre en letra de rotulista (Yesteryear), dorado con su borde
	# oscuro y su sombra; abajo, a los lados, lo que vende (como en los letreros de verdad)
	var f := Estilo.fuente(Estilo.F_MAQUINA)
	var fl := Estilo.fuente(Estilo.F_LETRERO)
	var almacen := tr("ALMACÉN")
	var ideogramas: bool = TranslationServer.get_locale().substr(0, 2) in ["zh", "ja", "ko"]
	if not ideogramas:   # (en alfabetos con letras, el rótulo va con las letras abiertas)
		almacen = " ".join(Array(almacen.split("")).filter(func(c): return c != " "))
	draw_string(f, Vector2(0, 11), almacen, HORIZONTAL_ALIGNMENT_CENTER, size.x, 7, Color("f3e3b8"))
	var y := 32.0
	draw_string(fl, Vector2(1.2, y + 1.6), tr("Donde la Nena"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color(0, 0, 0, 0.45))
	draw_string_outline(fl, Vector2(0, y), tr("Donde la Nena"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, 3, Color("3a1e0c"))
	draw_string(fl, Vector2(0, y), tr("Donde la Nena"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color("e8c45a"))
	draw_string(fl, Vector2(-0.4, y - 0.6), tr("Donde la Nena"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color(1, 0.95, 0.75, 0.35))   # el brillo del dorado
	# abajo, de punta a punta, los rubros del almacén separados por un puntito (repartidos al ancho)
	var chica := Color(0.95, 0.88, 0.7, 0.72)
	var rubros := [tr("ABARROTES"), tr("FIAMBRERÍA"), tr("PAN AMASADO"), tr("CONFITES"), tr("BEBIDAS"), tr("HELADOS"), tr("GAS")]
	var tam_l := 5
	var anchos: Array = []
	var suma := 0.0
	for w in rubros:
		var a := f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_l).x
		anchos.append(a)
		suma += a
	var libre := size.x - 24.0
	while rubros.size() > 2 and (libre - suma) / float(rubros.size() - 1) < 7.0:   # si no cabe, se saca el último
		suma -= anchos.pop_back()
		rubros.pop_back()
	var hueco := (libre - suma) / float(rubros.size() - 1)
	var x := 12.0
	for i in rubros.size():
		draw_string(f, Vector2(x, 41.5), rubros[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam_l, chica)
		x += anchos[i]
		if i < rubros.size() - 1:
			draw_circle(Vector2(x + hueco / 2.0, 39.6), 0.9, Color("e8c45a"))
			x += hueco
