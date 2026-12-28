extends "res://scenes/componentes/sobre_visual/caras.gd"
## SOBRE_VISUAL: el dibujo de un sobre de la mesa (frente o dorso), con todo lo que trae la carta. Este archivo arma
## el dibujo; las partes viven en `componentes/sobre_visual/` (base → marcas → franqueo → caras).

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 4.0 or h < 4.0:
		return
	var k := w / 120.0
	var fx := maxf(absf(cos(flip * PI)), 0.02)
	var cx := w * 0.5
	# Falso 3D al dar la vuelta: el sobre se levanta de la mesa (crece un poco, su sombra se aleja y
	# se aclara), se inclina y la cara que gira se oscurece al ponerse de canto.
	var aire := sin(flip * PI)
	var elev := 1.0 + 0.10 * aire
	draw_set_transform(Vector2(cx * (1.0 - fx), 0), 0.0, Vector2(fx, 1.0))
	var solapa_atras := dorso and flap >= 0.5

	if capa != 2:
		if sombra:
			var sh := Vector2(2.5, 3.5 + 10.0 * aire) * k
			Dibujo.caja(self, Rect2(sh, Vector2(w, h) * Vector2(1.0, 1.0 - 0.06 * aire)), Color(0, 0, 0, 0.30 - 0.14 * aire), 2.0 + 3.0 * aire)
	var centro := Vector2(cx, h * 0.5)
	# Al girar, el papel se inclina hacia el lado que baja (y al pasar de canto, hacia el otro): se lee como
	# una vuelta en el aire y no como un aplastado
	var m := Transform2D(-0.05 * aire, Vector2(fx * elev, elev), 0.16 * sin(flip * TAU), Vector2.ZERO)
	m.origin = centro - m.basis_xform(centro) + Vector2(0, -6.0 * aire * k)
	_m = m
	draw_set_transform_matrix(m)

	if capa != 2:
		if solapa_atras:
			_solapa_levantada(w, h, cx)
		# la carta que sale o entra por el corte de arriba: va DETRÁS del cuerpo, que tapa lo que sigue
		# adentro (el borde de arriba es una recta: no hay nada que cruzar)
		if capa == 0 and con_carta and asoma > 0.0 and not nuevo:
			_carta_asomada(w, h, k)

	if capa != 1:
		var top := _arriba(k)   # (cortado, el sobre perdió su tira de arriba: empieza más abajo)
		var cuerpo := Rect2(0, top, w, h - top)
		Dibujo.degradado_v(self, cuerpo, papel.lightened(0.06 + 0.1 * brillo), papel.darkened(0.08))
		draw_texture_rect(Estilo.grano_papel(), cuerpo, true, Color(1, 1, 1, 0.9))
		_desgaste(w, h, k)
		# (18-oct) la estampilla ilustrada puede sobresalir del sobre (la bolsita de la Pincoya): su borde va DEBAJO de ella
		var borde_antes := not dorso and not nuevo and tiene_png()
		if borde_antes:
			draw_rect(Rect2(0.5, top + 0.5, w - 1.0, h - top - 1.0), papel.darkened(0.45), false, 1.0)
			draw_line(Vector2(1, top + 1.5), Vector2(w - 1, top + 1.5), Color(1, 1, 1, 0.35), 1.0)
		if dorso and nuevo:
			_dibujo_dorso_nuevo(w, h, k, cx)
		elif dorso:
			_dibujo_dorso(w, h, k, cx)
		elif nuevo:
			_dibujo_frente_nuevo(w, h, k)
		elif ventana or kraft:
			_dibujo_frente_ventana(w, h, k)
		else:
			_dibujo_frente(w, h, k)
		_dibujo_texto(w, h, k)
		draw_set_transform_matrix(m)   # el lacre partido deja la transformación en cero
		_dibujo_marcas(w, h, k)
		if dorso and not nuevo:
			_lacres_dorso(h, k, cx)
			draw_set_transform_matrix(m)   # (el lacre partido deja la transformación en cero)
		# el borde fino y el reborde de luz. Con la carta entrando al bolsillo, el borde de ARRIBA queda
		# detrás de la carta (lo dibuja `_dibujo_dorso_nuevo` antes que ella): si no, cruzaba la hoja como
		# una raya puesta encima (Esteban: "se ve una línea sobrepuesta de la carta")
		if dorso and nuevo and con_carta and asoma > 0.0:
			var borde := papel.darkened(0.45)
			draw_line(Vector2(0.5, 0.5), Vector2(0.5, h - 0.5), borde, 1.0)
			draw_line(Vector2(w - 0.5, 0.5), Vector2(w - 0.5, h - 0.5), borde, 1.0)
			draw_line(Vector2(0.5, h - 0.5), Vector2(w - 0.5, h - 0.5), borde, 1.0)
		elif not borde_antes:
			var bf := papel.darkened(0.45)   # borde fino (cortado, arriba no: el contorno lo da el filo; sin doble línea)
			if top > 0.0:
				draw_polyline(PackedVector2Array([Vector2(0.5, top), Vector2(0.5, h - 0.5), Vector2(w - 0.5, h - 0.5), Vector2(w - 0.5, top)]), bf, 1.0)
			else:
				draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), bf, false, 1.0)
			if not franjas and top == 0.0:   # reborde de luz (sobre la impresión se veía como un segundo contorno)
				draw_line(Vector2(1, 1.5), Vector2(w - 1, 1.5), Color(1, 1, 1, 0.35), 1.0)
		_dibujo_corte(w, k)
		if not dorso:
			_dibujo_tinta(w, h, k, m)
			draw_set_transform_matrix(m)
		if aire > 0.0:   # la cara que se aleja, en sombra (de un lado a otro), y el brillo de la lámpara que la cruza
			var lado := 1.0 if flip < 0.5 else -1.0
			var oscuro := Color(0.1, 0.06, 0.02, 0.5 * aire)
			var claro := Color(0.1, 0.06, 0.02, 0.12 * aire)
			var c0 := oscuro if lado > 0.0 else claro
			var c1 := claro if lado > 0.0 else oscuro
			draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([c0, c1, c1, c0]))
			var bx := w * fposmod(flip * 2.0, 1.0)
			var bw := w * 0.22
			var b0 := Color(1, 0.94, 0.8, 0.0)
			var b1 := Color(1, 0.94, 0.8, 0.22 * aire)
			draw_polygon(PackedVector2Array([Vector2(bx - bw, 0), Vector2(bx, 0), Vector2(bx, h), Vector2(bx - bw, h)]), PackedColorArray([b0, b1, b1, b0]))
			draw_polygon(PackedVector2Array([Vector2(bx, 0), Vector2(bx + bw, 0), Vector2(bx + bw, h), Vector2(bx, h)]), PackedColorArray([b1, b0, b0, b1]))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
