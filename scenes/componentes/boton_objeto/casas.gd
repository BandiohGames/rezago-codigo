extends "res://scenes/componentes/boton_objeto/bandejas.gd"
## BOTON_OBJETO, capa 5: las casas del mapa, con su ícono y el símbolo del sector.

## Una casa del plano, vista desde arriba como en un catastro: el techo a cuatro aguas (las limatesas
## en diagonal y la cumbrera al medio) lavado con el color de su sector, el número en una cartela, el
## símbolo del sector en una esquina (para quien no distingue colores) y, si es un lugar público,
## su seña: la cruz de la parroquia, la bandera de la escuela, el toldo de un local, el sobre de Correos.
## La parroquia San Francisco (bloque 5,; Esteban: «es una casa más con una parte arriba, no se entiende
## que es una iglesia»): fachada blanca con frontón, el campanario al centro con su chapitel de pizarra y la cruz,
## la campana en el arco, el rosetón, la puerta en arco, ventanas altas en arco a los lados y la escalinata.
func _iglesia(d: Vector2) -> void:
	var w := size.x
	var h := size.y
	var brillo := 0.18 * _alza
	var tinta := Color("3a2a14")
	var muro := Color("f1ebdc").lightened(brillo)
	var cx := w / 2.0
	draw_colored_polygon(PackedVector2Array([Vector2(3.0, 12.5), Vector2(w + 1.0, 12.5), Vector2(w + 1.0, h + 1.2), Vector2(3.0, h + 1.2)]), Color(0.25, 0.15, 0.05, 0.25))
	draw_set_transform(d, 0.0, Vector2.ONE)
	# la nave: el frontón (la fachada triangular, del color del muro) con su borde de tejas
	var front := PackedVector2Array([Vector2(1.5, 12.0), Vector2(cx, 5.5), Vector2(w - 1.5, 12.0), Vector2(w - 1.5, h - 1.5), Vector2(1.5, h - 1.5)])
	draw_colored_polygon(front, muro)
	draw_polyline(PackedVector2Array([Vector2(0.8, 12.4), Vector2(cx, 5.0), Vector2(w - 0.8, 12.4)]), Color("9a4a30"), 1.2)
	front.append(front[0])
	draw_polyline(front, tinta, 0.7, true)
	for lado: float in [-1.0, 1.0]:   # ventanas altas en arco
		var vx := cx + lado * (w * 0.33)
		draw_rect(Rect2(vx - 1.0, 15.0, 2.0, 5.0), Color(0.35, 0.42, 0.55))
		draw_circle(Vector2(vx, 15.0), 1.0, Color(0.35, 0.42, 0.55))
	# el campanario, al centro y adelante
	var torre := Rect2(cx - 4.2, 1.0, 8.4, h - 2.5)
	draw_rect(torre, muro.darkened(0.03))
	draw_rect(Rect2(torre.position.x, torre.position.y, 1.4, torre.size.y), Color(0, 0, 0, 0.08))   # su sombra de un lado
	draw_rect(torre, tinta, false, 0.7)
	draw_colored_polygon(PackedVector2Array([Vector2(torre.position.x - 0.8, 1.0), Vector2(cx, -4.5), Vector2(torre.end.x + 0.8, 1.0)]), Color("5f6670").lightened(brillo))
	draw_polyline(PackedVector2Array([Vector2(torre.position.x - 0.8, 1.0), Vector2(cx, -4.5), Vector2(torre.end.x + 0.8, 1.0)]), tinta, 0.6)
	draw_line(Vector2(cx, -8.0), Vector2(cx, -4.5), tinta, 0.9)          # la cruz
	draw_line(Vector2(cx - 1.5, -6.8), Vector2(cx + 1.5, -6.8), tinta, 0.9)
	draw_rect(Rect2(cx - 2.0, 3.2, 4.0, 3.2), Color(0.2, 0.17, 0.15))     # el arco del campanario, con la campana
	draw_circle(Vector2(cx, 3.2), 2.0, Color(0.2, 0.17, 0.15))
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 1.1, 5.9), Vector2(cx, 3.3), Vector2(cx + 1.1, 5.9)]), Color("d9a23a"))
	draw_circle(Vector2(cx, 10.8), 1.9, Color(0.55, 0.3, 0.32))            # el rosetón
	for k in 4:
		var a := k * PI / 4.0
		draw_line(Vector2(cx, 10.8) + Vector2(cos(a), sin(a)) * 1.9, Vector2(cx, 10.8) - Vector2(cos(a), sin(a)) * 1.9, Color(0.95, 0.85, 0.6, 0.8), 0.4)
	draw_arc(Vector2(cx, 10.8), 1.9, 0, TAU, 12, tinta, 0.5)
	var puerta := Rect2(cx - 2.2, h - 7.5, 4.4, 6.0)                       # la puerta en arco
	draw_rect(puerta, Color("6a3e22"))
	draw_circle(Vector2(cx, puerta.position.y), 2.2, Color("6a3e22"))
	draw_line(Vector2(cx, puerta.position.y - 1.0), Vector2(cx, puerta.end.y), Color(0, 0, 0, 0.3), 0.4)
	draw_rect(Rect2(cx - 4.0, h - 1.5, 8.0, 1.0), Color("cfc6b2"))           # la escalinata
	draw_rect(Rect2(cx - 5.0, h - 0.6, 10.0, 0.9), Color("bfb6a2"))
	# el número, en una placa al pie de la nave (el que se lee)
	var f := _fuente()
	if f:
		var ancho := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x + 3.0
		var placa := Rect2(1.5, h - 8.5, ancho, 6.0)
		draw_rect(placa, Color(0.99, 0.97, 0.9))
		draw_rect(placa, Color(tinta.r, tinta.g, tinta.b, 0.7), false, 0.5)
		_texto(text, Vector2(placa.position.x, placa.end.y - 1.0), 6, tinta, placa.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _casa(d: Vector2) -> void:
	if icono == "iglesia":
		_iglesia(d)
		return
	# (bloque 5; Esteban: el mapa «súper geométrico, recto»): la casa vista de frente, como se dibuja a mano
	# en un plano de reparto: techo de tejas a dos aguas (o el toldo del local, la torre de la parroquia, la
	# bandera de la escuela), muros del color de su calle, puerta, ventana y el número en su placa, grande. Los
	# trazos tiemblan un pelito (cada casa a su manera) y nada es un rectángulo perfecto.
	var w := size.x
	var h := size.y
	var brillo := 0.18 * _alza
	var tinta := Color("3a2a14")
	var sem := float(absi(hash(text)) % 97)
	var tiembla := func(v: Vector2, k: int) -> Vector2:
		return v + Vector2(sin(sem + k * 1.7), cos(sem * 0.7 + k * 2.3)) * 0.35
	var alero := 7.5                       # dónde termina el techo y empieza el muro
	# la sombra en el papel
	draw_colored_polygon(PackedVector2Array([Vector2(3.5, alero + 1.5), Vector2(w + 0.5, alero + 1.5), Vector2(w + 0.5, h + 1.2), Vector2(3.5, h + 1.2)]), Color(0.25, 0.15, 0.05, 0.25))
	draw_set_transform(d, 0.0, Vector2.ONE)
	var muro := tinte.lerp(Color("f3ead2"), 0.42).lightened(brillo)
	var m := PackedVector2Array([tiembla.call(Vector2(2.2, alero), 0), tiembla.call(Vector2(w - 2.2, alero), 1),
		tiembla.call(Vector2(w - 2.0, h - 0.6), 2), tiembla.call(Vector2(2.0, h - 0.6), 3)])
	draw_colored_polygon(m, muro)
	draw_colored_polygon(PackedVector2Array([m[0], m[1], m[1] + Vector2(0, 1.6), m[0] + Vector2(0, 1.6)]), Color(0, 0, 0, 0.12))   # la sombra del alero
	m.append(m[0])
	draw_polyline(m, tinta, 0.8, true)
	# el techo
	var locales := {"toldo": Color("b23a3a"), "panaderia": Color("d9a23a"), "botilleria": Color("3f7a4a"), "almacen": Color("b23a3a"), "kiosco": Color("2f5a9a")}
	match icono:
		"toldo", "panaderia", "botilleria", "almacen", "kiosco":   # el local: techo plano y el toldo a rayas, cada uno su color
			var losa := PackedVector2Array([tiembla.call(Vector2(1.2, alero - 2.0), 4), tiembla.call(Vector2(w - 1.2, alero - 2.0), 5), Vector2(w - 1.2, alero), Vector2(1.2, alero)])
			draw_colored_polygon(losa, Color("b9a684").lightened(brillo))
			losa.append(losa[0])
			draw_polyline(losa, tinta, 0.8, true)
			for i in int((w - 4.0) / 2.6):
				var x := 2.4 + i * 2.6
				draw_colored_polygon(PackedVector2Array([Vector2(x, alero), Vector2(x + 2.6, alero), Vector2(x + 2.9, alero + 3.2), Vector2(x + 0.3, alero + 3.2)]),
					locales[icono] if i % 2 == 0 else Color("f3ead2"))
			draw_line(Vector2(2.4, alero + 3.2), Vector2(w - 2.0, alero + 3.2), tinta, 0.6)
		_:   # tejas a dos aguas
			var tejas := Color("a8573a").lerp(Color("c27a4a"), fmod(sem, 5.0) / 5.0).lightened(brillo)
			var t := PackedVector2Array([tiembla.call(Vector2(0.6, alero + 0.4), 6), tiembla.call(Vector2(w / 2.0, 1.2), 7), tiembla.call(Vector2(w - 0.6, alero + 0.4), 8)])
			draw_colored_polygon(t, tejas)
			for k in 3:   # hileras de tejas
				var yk := 2.6 + k * 1.7
				var ancho_k := (yk - 1.2) / (alero - 0.8) * (w / 2.0 - 0.6)
				draw_line(Vector2(w / 2.0 - ancho_k, yk), Vector2(w / 2.0 + ancho_k, yk), Color(0.3, 0.12, 0.05, 0.35), 0.5)
			t.append(t[0])
			draw_polyline(t, tinta, 0.8, true)
			if icono in ["", "se_vende"]:   # una chimenea en las casas
				draw_rect(Rect2(w * 0.68, 2.2, 1.8, 2.6), Color("8a4a30"))
	match icono:
		"iglesia":   # la parroquia: muros blancos y su campanario con la cruz
			draw_rect(Rect2(w / 2.0 - 2.4, -5.5, 4.8, 7.0), Color("efe8d8").lightened(brillo))
			draw_rect(Rect2(w / 2.0 - 2.4, -5.5, 4.8, 7.0), tinta, false, 0.6)
			draw_colored_polygon(PackedVector2Array([Vector2(w / 2.0 - 3.0, -5.5), Vector2(w / 2.0, -8.5), Vector2(w / 2.0 + 3.0, -5.5)]), Color("8a4a30"))
			draw_arc(Vector2(w / 2.0, -2.8), 1.1, PI, TAU, 8, tinta, 0.6)   # la campana
			draw_line(Vector2(w / 2.0, -12.0), Vector2(w / 2.0, -8.5), tinta, 0.8)
			draw_line(Vector2(w / 2.0 - 1.3, -10.8), Vector2(w / 2.0 + 1.3, -10.8), tinta, 0.8)
		"panaderia":   # el humo del horno, que no para en toda la noche
			draw_rect(Rect2(w * 0.72, alero - 4.6, 1.8, 2.8), Color("8a4a30"))
			for k in 2:
				draw_arc(Vector2(w * 0.72 + 1.2 + k * 1.2, alero - 6.0 - k * 2.2), 1.2, PI * 0.2, PI * 1.3, 8, Color(0.5, 0.5, 0.5, 0.55), 0.6)
		"botilleria":   # la botella en el letrero
			draw_rect(Rect2(1.0, alero - 6.2, 3.0, 4.0), Color("f3ead2"))
			draw_rect(Rect2(2.0, alero - 5.8, 1.0, 3.4), Color("2f5a3a"))
		"almacen":   # los cajones de fruta en la vereda
			for k in 2:
				var cj := Rect2(-1.6 + k * 3.4, h - 3.0, 3.0, 2.6)
				draw_rect(cj, Color("a8784a"))
				draw_line(cj.position + Vector2(0, 1.3), cj.position + Vector2(3.0, 1.3), tinta, 0.4)
				draw_circle(cj.position + Vector2(1.5, -0.3), 0.8, Color("c2462e") if k == 0 else Color("e0a52e"))
		"kiosco":   # las revistas colgadas al frente
			for k in 4:
				draw_rect(Rect2(3.0 + k * 2.4, alero + 3.6, 1.8, 2.4), [Color("c23a3a"), Color("2f5a9a"), Color("e0b23a"), Color("3f7a4a")][k])
		"se_vende":   # el letrero en un palo, en el antejardín: la casa de Eliseo
			draw_line(Vector2(w + 1.0, h - 0.5), Vector2(w + 1.0, h - 7.0), Color("6a4526"), 0.7)
			draw_rect(Rect2(w - 4.5, h - 10.5, 10.0, 4.4), Color("f3ead2"))
			draw_rect(Rect2(w - 4.5, h - 10.5, 10.0, 4.4), Color("a01818"), false, 0.5)
			var fs := _fuente()
			if fs:
				draw_string(fs, Vector2(w - 4.5, h - 7.2), tr("SE VENDE"), HORIZONTAL_ALIGNMENT_CENTER, 10.0, 3, Color("a01818"))
		"sede":   # el diario mural de la junta de vecinos
			draw_rect(Rect2(1.0, h - 7.0, 4.0, 3.0), Color("6a4526"))
			draw_rect(Rect2(1.5, h - 6.5, 3.0, 2.0), Color("efe3c6"))
		"cruz":   # la parroquia: su cruz en lo alto
			draw_line(Vector2(w / 2.0, -2.2), Vector2(w / 2.0, 1.6), tinta, 0.9)
			draw_line(Vector2(w / 2.0 - 1.4, -1.1), Vector2(w / 2.0 + 1.4, -1.1), tinta, 0.9)
		"bandera", "escuela":   # la escuela: la bandera en su mástil
			draw_line(Vector2(w - 3.0, -2.0), Vector2(w - 3.0, 3.5), tinta, 0.7)
			draw_rect(Rect2(w - 2.6, -2.0, 3.4, 1.1), Color("2f5a9a"))
			draw_rect(Rect2(w - 2.6, -0.9, 3.4, 1.1), Color("c23a3a"))
		"correo":   # la oficina: el sobre colgado del alero
			draw_rect(Rect2(w - 6.5, alero + 0.6, 4.6, 3.2), Color("f3ead2"))
			draw_polyline(PackedVector2Array([Vector2(w - 6.5, alero + 0.6), Vector2(w - 4.2, alero + 2.2), Vector2(w - 1.9, alero + 0.6)]), tinta, 0.5)
	# la puerta, y una ventana a cada lado (bajo la placa del número)
	var puerta := Rect2(w * 0.5 - 1.5, h - 4.4, 3.0, 3.8)
	draw_rect(puerta, Color("6a4526").darkened(0.1))
	draw_rect(puerta, tinta, false, 0.5)
	if not (icono in locales):
		for lado: float in [-1.0, 1.0]:
			var ven := Rect2(w * 0.5 + lado * 5.6 - 1.4, h - 4.6, 2.8, 2.6)
			draw_rect(ven, Color(0.38, 0.45, 0.55))
			draw_rect(ven, Color(0.97, 0.94, 0.86), false, 0.5)
		if int(fmod(sem, 2.0)) == 0:   # algunas, con su jardinera bajo la ventana
			for k in 3:
				draw_circle(Vector2(w * 0.5 - 7.0 + k * 1.1, h - 1.6), 0.6, [Color("c2462e"), Color("e0b23a"), Color("c2462e")][k])
			draw_line(Vector2(w * 0.5 - 7.6, h - 1.0), Vector2(w * 0.5 - 4.6, h - 1.0), Color("6a4526"), 0.8)
	# el símbolo de la calle, chico, en la esquina (para quien no distingue el color)
	_simbolo(Vector2(w - 3.6, h - 3.2), 1.2, Color(tinta.r, tinta.g, tinta.b, 0.7))
	# el número, en su placa: lo que más se tiene que leer
	var f := _fuente()
	if f:
		var tam := 7
		var ancho := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + 3.0
		var placa := Rect2(w * 0.5 - ancho / 2.0 - 2.0, alero + 1.6, ancho, 6.6)
		if icono in locales:
			placa.position.y = alero + 3.8
		draw_rect(placa, Color(0.99, 0.97, 0.9))
		draw_rect(placa, Color(tinta.r, tinta.g, tinta.b, 0.7), false, 0.5)
		_texto(text, Vector2(placa.position.x, placa.end.y - 1.1), tam, tinta, placa.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## El símbolo de un sector, chiquito, en tinta.
func _simbolo(c: Vector2, r: float, col: Color) -> void:
	match simbolo:
		"circulo":
			draw_circle(c, r, col)
		"triangulo":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r * 0.8), c + Vector2(-r, r * 0.8)]), col)
		"cuadrado":
			draw_rect(Rect2(c - Vector2(r, r) * 0.85, Vector2(r, r) * 1.7), col)
		"rombo":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)
		"estrella":
			var pts := PackedVector2Array()
			for i in 10:
				var ang := -PI / 2.0 + i * PI / 5.0
				pts.append(c + Vector2(cos(ang), sin(ang)) * (r if i % 2 == 0 else r * 0.45))
			draw_colored_polygon(pts, col)
