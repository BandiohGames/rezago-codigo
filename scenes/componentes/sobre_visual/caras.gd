extends "res://scenes/componentes/sobre_visual/franqueo.gd"
## SOBRE_VISUAL, capa 4: las caras del sobre: frente, frente con ventana, dorso con sus lacres, el sobre nuevo y el corte.

## El corte del abrecartas: la ranura llega exactamente hasta donde está la hoja. Por encima queda la
## tira cortada, que se levanta un poco detrás del cuchillo (más cuanto más lejos de la hoja, como el
## papel que se curva). Cortada entera y desprendida, queda el borde abierto con sus fibras.
func _dibujo_corte(w: float, k: float) -> void:
	if corte_x <= 0.0:
		return
	var y := 1.7 * k
	if tira_fuera:
		# V3 (21-oct, Esteban: «parece un PNG pegado encima»): el corte le quita la tira al sobre de verdad (el
		# cuerpo, la impresión y el borde ya empiezan en `_arriba`); aquí solo queda la BOCA: la cara de atrás arriba,
		# la de adelante un pelo más abajo con su filo de papel claro y apenas irregular, y entre ambas la abertura
		# oscura en forma de lente (más abierta al medio, cerrada en las puntas), con una sombra fina adentro.
		var filo := PackedVector2Array()
		var fondo_boca := PackedVector2Array()
		var x := 0.5
		while x <= w - 0.5:
			var u := (x - 0.5) / maxf(w - 1.0, 1.0)
			var abre := (0.15 + 0.85 * sin(u * PI)) * k                    # cuánto se separan las caras (poco: la franja se ve)
			filo.append(Vector2(x, y + abre + _rasgado(x / k) * 0.12 * k))
			fondo_boca.append(Vector2(x, y))
			x += 0.8 * k
		var boca := fondo_boca.duplicate()
		for i in range(filo.size() - 1, -1, -1):
			boca.append(filo[i])
		# (20-oct, Esteban: «se ve una esquina aparte que no continúa con el borde del sobre») la abertura es oscura al
		# medio y se desvanece hacia las puntas: ahí se ve el papel (y su impresión) de punta a punta
		var oscuro := papel.darkened(0.62)
		var cols_boca := PackedColorArray()
		for i in boca.size():
			var xi: float = (boca[i] as Vector2).x
			var e := pow(sin(clampf(xi / maxf(w, 1.0), 0.0, 1.0) * PI), 0.45)
			cols_boca.append(Color(oscuro, e * (0.7 if franjas else 1.0)))
		draw_polygon(boca, cols_boca)                                       # el adentro del sobre
		if con_carta and asoma > 0.0 and not nuevo:
			# la carta sale POR LA BOCA (Esteban: «sale por detrás del sobre, no de donde corté»): entre las dos
			# caras se ve la hoja, más oscura hacia el filo, que la tapa; arriba sigue la que dibuja `_carta_asomada`
			var x0 := w * 0.1
			var x1 := w * 0.9
			var hoja := PackedVector2Array()
			var cols := PackedColorArray()
			for q in filo:
				if q.x >= x0 and q.x <= x1:
					hoja.append(Vector2(q.x, y - 0.5))
					cols.append(papel_carta.darkened(0.04))
			for i in range(filo.size() - 1, -1, -1):
				if filo[i].x >= x0 and filo[i].x <= x1:
					hoja.append(filo[i])
					cols.append(papel_carta.darkened(0.2))
			if hoja.size() > 3:
				draw_polygon(hoja, cols)
				draw_line(Vector2(x0, y - 0.5), Vector2(x0, y + 1.5 * k), papel_carta.darkened(0.32), 1.0)
				draw_line(Vector2(x1, y - 0.5), Vector2(x1, y + 1.5 * k), papel_carta.darkened(0.32), 1.0)
		var sombra := PackedVector2Array()
		for q in filo:
			sombra.append(q + Vector2(0, -0.25 * k))
		draw_polyline(sombra, Color(0.2, 0.12, 0.05, 0.16), 0.4 * k, true)   # la sombra del filo, pegada a él (fina, cálida)
		_filo_fibras(filo, k)
		return
	var xc := w * clampf(corte_x, 0.0, 1.0)
	# la tira: el mismo borde del sobre, que se curva hacia arriba detrás de la hoja. Su borde de abajo queda en el
	# corte (tapa por completo lo que había ahí: no hay tira doble) y se levanta el de arriba
	var arriba := PackedVector2Array()
	var abajo := PackedVector2Array()
	var pasos := maxi(int(xc / (2.0 * k)), 2)
	for j in pasos + 1:
		var px := xc * j / pasos
		var lejos := clampf((xc - px) / (28.0 * k), 0.0, 1.0)
		var alza := tira_alza * k * (0.15 + 1.0 * lejos * lejos)
		arriba.append(Vector2(px, -alza))
		abajo.append(Vector2(px, y))
	var banda := arriba.duplicate()
	for j in range(abajo.size() - 1, -1, -1):
		banda.append(abajo[j])
	draw_colored_polygon(banda, papel.lightened(0.06))
	if franjas:   # la impresión va con la tira (y se corta con ella)
		_franjas_banda(-tira_alza * k * 1.2, y, xc, k, banda)
	# la ranura: una línea fina oscura y, justo encima, el canto claro del papel recién cortado
	var ranura := PackedVector2Array()
	var xr := 0.0
	while xr < xc:
		ranura.append(Vector2(xr, y + _rasgado(xr / k) * k * 0.12))   # un corte, casi recto
		xr += 0.8 * k
	ranura.append(Vector2(xc, y))
	if ranura.size() > 1:
		draw_polyline(ranura, Color(0.16, 0.1, 0.05, 0.6), 0.6 * k, true)
		var canto := PackedVector2Array()
		for q in ranura:
			canto.append(q + Vector2(0, -0.45 * k))
		_filo_fibras(canto, k)


## El canto de papel que deja el corte: una línea clara apenas irregular y unas pocas fibras sueltas (fijas por sobre).
func _filo_fibras(filo: PackedVector2Array, k: float) -> void:
	if filo.size() < 2:
		return
	var claro := papel.lightened(0.35)
	draw_polyline(filo, Color(claro, 0.3), 0.22 * k, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = _semilla + 77
	var largo := filo[filo.size() - 1].x - filo[0].x
	for f in int(largo / (12.0 * k)):
		var q: Vector2 = filo[rng.randi_range(0, filo.size() - 1)]
		var d := Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.3, 0.6)) * k
		draw_line(q, q + d, Color(claro, rng.randf_range(0.3, 0.6)), 0.25 * k, true)


## El perfil de una orilla rasgada a mano (en px de diseño): varias ondas suaves sumadas, fijas.
static func _rasgado(x: float) -> float:
	return sin(x * 0.9) * 0.35 + sin(x * 2.3 + 1.3) * 0.22 + sin(x * 5.7 + 2.1) * 0.14 + sin(x * 11.3 + 0.4) * 0.07


const DESFASE := 0.35   # (px de diseño) cuánto más arriba va la franja de la solapa de atrás
const ARISTA := Color(0.2, 0.12, 0.05, 0.3)     # el borde de la solapa: translúcido y cálido, como las costuras
const CONTACTO := Color(0.25, 0.14, 0.05, 0.14) # su sombra de contacto, estrecha, sobre la pieza de abajo

## El color de la franja de correo aéreo que pasa por `x` (rojo y azul alternados, de 9 px de diseño).
func _col_franja(x: float, k: float) -> Color:
	var i := int(floor(x / (9.0 * k)))
	return franja_color if i % 2 == 0 else Color("2f5a9a") if franja_color.r > 0.5 else Color("b23a3a")


## (21-oct) Las franjas son TINTA impresa en el papel: color apagado y algo transparente (se ve lo de abajo: el tono,
## el desgaste), con el grano del papel encima; sin contorno, relieve ni sombra propios.
func _tinta(x: float, k: float) -> Color:
	return Color(_col_franja(x, k).lerp(papel.darkened(0.15), 0.25), 0.8)


## Imprime las franjas en la banda [y0, y1] hasta `ancho`; con `recorte`, solo dentro de esa pieza de papel.
func _franjas_banda(y0: float, y1: float, ancho: float, k: float, recorte := PackedVector2Array()) -> void:
	if y1 <= y0:
		return
	var paso := 9.0 * k
	for i in int(ceil(ancho / paso)):
		var x0 := i * paso
		var x1 := minf(x0 + paso, ancho)
		var r := PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])
		var partes: Array = [r] if recorte.is_empty() else Geometry2D.intersect_polygons(r, recorte)
		for p in partes:
			if p.size() >= 3:
				_imprimir(p, (x0 + x1) * 0.5, k)


## Un trozo de franja: la tinta y, encima, el grano del papel (alineado con el del cuerpo).
func _imprimir(p: PackedVector2Array, x: float, k: float) -> void:
	var grano := Estilo.grano_papel()
	var tam := grano.get_size()
	draw_colored_polygon(p, _tinta(x, k))
	var uv := PackedVector2Array()
	for q in p:
		uv.append(q / tam)
	draw_colored_polygon(p, Color(1, 1, 1, 0.5), uv, grano)


## Sobre de correo aéreo: franjas rojas y azules en el borde de arriba y el de abajo.
func _franjas(w: float, h: float, k: float) -> void:
	var ft := _arriba(k)   # (cortado, la franja de arriba conserva su alto completo bajo el filo)
	_franjas_banda(ft, ft + 3.0 * k, w, k)
	_franjas_banda(h - 3.0 * k, h, w, k)


func _dibujo_frente(w: float, h: float, k: float) -> void:
	if franjas:
		_franjas(w, h, k)
	var r := Rect2(w - 24.0 * k, 6.0 * k, 17.0 * k, 21.0 * k)
	if dibujar_pegado(r, k, false):   # (lo que el correo timbra lleva matasellos)
		_matasellos(Vector2(w - 40.0 * k, 17.0 * k), k)
	_timbre_rezago(w, h, k)


func _dibujo_frente_ventana(w: float, h: float, k: float) -> void:
	var hsh := absi(empresa.hash())
	var tinta_i: Color = LOGOS[hsh % LOGOS.size()]
	var f: Font = Estilo.fuente(Estilo.F_MAQUINA)
	var nombre := empresa.get_slice(" — ", 0)
	var sub := empresa.get_slice(" — ", 1) if empresa.contains(" — ") else ""
	if f:
		var tn := int(maxf(4.0 * k, 3.0))
		draw_string(f, Vector2(8.0 * k, 9.0 * k), nombre.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w * 0.58, tn, tinta_i)
		var ancho_n := minf(f.get_string_size(nombre.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, tn).x, w * 0.58)
		draw_line(Vector2(8.0 * k, 10.6 * k), Vector2(8.0 * k + ancho_n, 10.6 * k), Color(tinta_i.r, tinta_i.g, tinta_i.b, 0.7), 0.5 * k)
		var tsub := int(maxf(2.8 * k, 3.0))
		if sub != "":
			draw_string(f, Vector2(8.0 * k, 14.2 * k), sub, HORIZONTAL_ALIGNMENT_LEFT, w * 0.58, tsub, Color(tinta_i.r, tinta_i.g, tinta_i.b, 0.75))
		draw_string(f, Vector2(8.0 * k, 17.6 * k), tr("Casilla %d — San Carlos") % (100 + hsh % 900), HORIZONTAL_ALIGNMENT_LEFT, w * 0.58, tsub, Color(tinta_i.r, tinta_i.g, tinta_i.b, 0.55))
	var rojo := Color(0.62, 0.16, 0.14, 0.85)
	if kraft:
		# la franqueadora: el recuadro dentado con el valor y el fechador redondo al lado, en rojo
		var fq := Rect2(w - 26.0 * k, 5.0 * k, 19.0 * k, 14.0 * k)
		draw_rect(fq, rojo, false, 0.8 * k)
		draw_circle(Vector2(fq.position.x - 7.0 * k, fq.get_center().y), 5.6 * k, Color(rojo.r, rojo.g, rojo.b, 0.0))
		draw_arc(Vector2(fq.position.x - 7.0 * k, fq.get_center().y), 5.6 * k, 0.0, TAU, 20, rojo, 0.6 * k)
		if f:
			draw_string(f, Vector2(fq.position.x, fq.position.y + 5.4 * k), tr("CHILE"), HORIZONTAL_ALIGNMENT_CENTER, fq.size.x, int(maxf(2.8 * k, 3.0)), rojo)
			draw_string(f, Vector2(fq.position.x, fq.position.y + 11.0 * k), "$ %d" % (90 + (hsh % 5) * 20), HORIZONTAL_ALIGNMENT_CENTER, fq.size.x, int(maxf(4.0 * k, 3.0)), rojo)
			draw_string(f, Vector2(fq.position.x - 12.6 * k, fq.get_center().y + 1.0 * k), tr("JUL 96"), HORIZONTAL_ALIGNMENT_CENTER, 11.2 * k, int(maxf(2.3 * k, 2.0)), rojo)
		# la etiqueta blanca pegada, un poco torcida
		var vr := rect_ventana(w, h, k)
		draw_set_transform_matrix(_m * Transform2D(-0.025, vr.get_center()))
		var et := Rect2(-vr.size / 2.0, vr.size)
		draw_rect(Rect2(et.position + Vector2(0.8, 1.0) * k, et.size), Color(0, 0, 0, 0.15))
		draw_rect(et, Color("f4f1e8"))
		draw_rect(et, Color(0.4, 0.35, 0.3, 0.35), false, 0.5 * k)
		draw_set_transform_matrix(_m)
		return
	# el franqueo pagado, impreso
	var fp := Rect2(w - 33.0 * k, 5.0 * k, 26.0 * k, 15.0 * k)
	draw_rect(fp, rojo, false, 0.8 * k)
	draw_rect(fp.grow(-1.4 * k), Color(rojo.r, rojo.g, rojo.b, 0.5), false, 0.5 * k)
	if f:
		var tp := int(maxf(2.7 * k, 3.0))
		draw_string(f, Vector2(fp.position.x, fp.position.y + 4.6 * k), tr("FRANQUEO"), HORIZONTAL_ALIGNMENT_CENTER, fp.size.x, tp, rojo)
		draw_string(f, Vector2(fp.position.x, fp.position.y + 8.4 * k), tr("PAGADO"), HORIZONTAL_ALIGNMENT_CENTER, fp.size.x, tp, rojo)
		draw_string(f, Vector2(fp.position.x, fp.position.y + 12.4 * k), tr("CORREOS DE CHILE"), HORIZONTAL_ALIGNMENT_CENTER, fp.size.x, int(maxf(2.0 * k, 2.0)), Color(rojo.r, rojo.g, rojo.b, 0.75))
	# la ventana: papel mantequilla, un poco más claro y frío, con su borde pegado y un reflejo
	var vr := rect_ventana(w, h, k)
	draw_rect(vr, Color(0.95, 0.96, 0.97, 0.9))
	Dibujo.degradado_v(self, vr, Color(1, 1, 1, 0.22), Color(0.8, 0.85, 0.9, 0.12))
	draw_rect(vr, Color(0.55, 0.55, 0.58, 0.45), false, 0.6 * k)
	draw_rect(vr.grow(1.1 * k), Color(0.3, 0.25, 0.2, 0.08), false, 1.2 * k)   # el pegamento alrededor
	draw_line(vr.position + Vector2(vr.size.x * 0.62, 0), vr.position + Vector2(vr.size.x * 0.82, vr.size.y), Color(1, 1, 1, 0.35), 1.6 * k)
	# las barritas de la franqueadora (el código de la máquina), abajo a la derecha
	var bx := w - 38.0 * k
	for i in 22:
		var alto := (3.4 if (hsh >> (i % 20)) & 1 else 1.8) * k
		draw_rect(Rect2(bx + i * 1.4 * k, h - 6.0 * k - alto, 0.7 * k, alto), Color(0.15, 0.15, 0.2, 0.75))


## Frente de un sobre nuevo de la oficina: membrete impreso arriba a la izquierda (corneta postal y
## "CORREO NACIONAL"), recuadro de franquicia arriba a la derecha (no lleva estampilla) y nada más: la
## dirección la escribe el funcionario (es el `principal`).
func _dibujo_frente_nuevo(w: float, h: float, k: float) -> void:
	var azul := Color(0.2, 0.3, 0.45, 0.75)
	var c := Vector2(10.0 * k, 9.0 * k)
	draw_arc(c, 3.6 * k, PI * 0.15, PI * 1.85, 14, azul, 1.1 * k)      # la corneta de correos
	draw_line(c + Vector2(3.4 * k, 1.0 * k), c + Vector2(9.0 * k, 3.5 * k), azul, 1.1 * k)
	draw_circle(c + Vector2(10.0 * k, 4.0 * k), 1.4 * k, azul)
	var f: Font = Estilo.fuente(Estilo.F_MAQUINA)
	if f:
		draw_string(f, Vector2(22.0 * k, 9.5 * k), tr("CORREO NACIONAL"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(maxf(4.8 * k, 4.0)), azul)
		draw_string(f, Vector2(22.0 * k, 14.0 * k), tr("Oficina Villa Las Golondrinas"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(maxf(3.4 * k, 3.0)), Color(azul.r, azul.g, azul.b, 0.6))
	if f:   # (sin recuadro: ahí arriba a la derecha cae el primer sello)
		draw_string(f, Vector2(22.0 * k, 18.0 * k), tr("FRANQUEO PAGADO"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(maxf(3.0 * k, 3.0)), Color(0.55, 0.2, 0.2, 0.6))


## Dorso de un sobre nuevo: es un BOLSILLO. Arriba se ve un poco del interior (en sombra); la carta va
## dentro, sobre ese interior; encima, la cara del bolsillo con su borde recto y la muesca para el
## pulgar, y las costuras de las solapas de los lados. La solapa de arriba, abierta, queda tendida por
## encima del sobre (se dibuja antes: `_solapa_levantada`); al cerrarse se dobla sobre el bolsillo.
func _dibujo_dorso_nuevo(w: float, h: float, k: float, cx: float) -> void:
	var boca := h * 0.05   # (Esteban: el hueco entre la tapa y el bolsillo se veía demasiado grande)
	Dibujo.degradado_v(self, Rect2(0, 0, w, h * 0.35), papel.darkened(0.42), papel.darkened(0.22))
	if con_carta and asoma > 0.0:   # el borde de arriba del sobre, DETRÁS de la carta que entra
		draw_line(Vector2(0.5, 0.5), Vector2(w - 0.5, 0.5), papel.darkened(0.45), 1.0)
		draw_line(Vector2(1, 1.5), Vector2(w - 1, 1.5), Color(1, 1, 1, 0.35), 1.0)
	if capa == 0 and con_carta and asoma > 0.0:
		_carta_asomada(w, h, k)
	# la cara del bolsillo, con la muesca del pulgar al centro del borde
	var rm := w * 0.075
	var pts := PackedVector2Array([Vector2(0, boca), Vector2(cx - rm, boca)])
	for i in 13:
		var a := PI - PI * i / 12.0
		pts.append(Vector2(cx + cos(a) * rm, boca + sin(a) * rm * 0.75))
	pts.append_array(PackedVector2Array([Vector2(w, boca), Vector2(w, h), Vector2(0, h)]))
	draw_colored_polygon(pts, papel.lightened(0.04 + 0.08 * brillo))
	var filo := pts.slice(0, 15)
	filo.append(Vector2(w, boca))
	filo[0].x = 1.0   # el trazo no asoma por los cantos del sobre
	filo[filo.size() - 1].x = w - 1.0
	var sombra := PackedVector2Array()
	for q in filo:
		sombra.append(q + Vector2(0, -0.8))
	draw_polyline(sombra, Color(0, 0, 0, 0.35), 1.2, true)
	draw_polyline(filo, papel.darkened(0.3), 0.9, true)
	# las costuras de las solapas de los lados (pegadas)
	draw_line(Vector2(w * 0.03, h), Vector2(w * 0.13, boca + 1.0), papel.darkened(0.18), 1.0)
	draw_line(Vector2(w * 0.97, h), Vector2(w * 0.87, boca + 1.0), papel.darkened(0.18), 1.0)
	# la solapa doblándose / cerrada: un triángulo que baja desde el borde de arriba sobre el bolsillo
	if flap < 0.5:
		var f := flap * 2.0
		var apex := lerpf(h * 0.48, 0.0, f)
		draw_colored_polygon(PackedVector2Array([Vector2(0, 1.5 * k), Vector2(w, 1.5 * k), Vector2(cx, apex + 3.0 * k)]), Color(0, 0, 0, 0.2))
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(cx, apex)]), papel.lightened(0.02).lerp(papel.darkened(0.25), f * 0.5))
		draw_polyline(PackedVector2Array([Vector2(1.0, 0.8), Vector2(cx, apex), Vector2(w - 1.0, 0.8)]), papel.darkened(0.42), 1.0, true)


func _dibujo_dorso(w: float, h: float, k: float, cx: float) -> void:
	var punta := h * 0.56
	# (21-oct) los pliegues son sombra TRANSLÚCIDA: sobre el papel da lo mismo que antes (darkened(x) = negro con
	# alfa x), pero sobre la impresión oscurece su color (rojo más oscuro, azul más oscuro) en vez de una raya gris
	var arista := ARISTA
	# Por detrás un sobre son cuatro solapas: las de abajo y los lados quedan pegadas (sus costuras
	# forman una X con la de arriba) y la de arriba es la que se abre.
	var cruce := Vector2(cx, h * CRUCE)
	draw_colored_polygon(PackedVector2Array([Vector2(0, h), Vector2(w, h), cruce]), papel.lightened(0.035))
	var impresa := franjas and flap == 0.0   # (21-oct) las franjas también por detrás, impresas en cada solapa
	if impresa:   # (abajo y en las esquinas de arriba; las costuras y la solapa van encima)
		_franjas(w, h, k)
	draw_line(Vector2(0.5, h - 0.5), cruce, Color(0, 0, 0, 0.24), 1.0)
	draw_line(Vector2(w - 0.5, h - 0.5), cruce, Color(0, 0, 0, 0.24), 1.0)
	if flap < 0.5:
		var f := flap * 2.0
		var apex := lerpf(punta, 0.0, f)       # al abrirse, la punta sube hasta el borde
		# (21-oct) la solapa despegada con vapor: su propio borde queda irregular y pegado al cuerpo, sin la sombra
		# continua de una solapa que se levanta (la única sombra es la del tramo alzado, en `_marca_vapor`)
		var vapor := f == 0.0 and _hay_vapor()
		if not vapor:
			draw_colored_polygon(_bajo_corte(PackedVector2Array([Vector2(0, 1.5 * k), Vector2(w, 1.5 * k), Vector2(cx, apex + 3.0 * k)]), k), Color(0, 0, 0, 0.16))   # sombra de la solapa
		var borde := _borde_vapor(w, cx, apex, k) if vapor else PackedVector2Array([Vector2(0, 0.5), Vector2(cx, apex), Vector2(w, 0.5)])
		var top := _arriba(k)
		if top > 0.0 and not vapor and apex > top:   # cortado: la arista de la solapa nace en la línea del corte
			var dx := cx * (top + 0.5) / apex
			borde = PackedVector2Array([Vector2(dx, top + 0.5), Vector2(cx, apex), Vector2(w - dx, top + 0.5)])
		var tri := PackedVector2Array([Vector2(0, 0)]) + borde + PackedVector2Array([Vector2(w, 0)]) if vapor else PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(cx, apex)])
		tri = _bajo_corte(tri, k)
		if impresa and not vapor:   # la sombra de contacto, muy fina, justo bajo el borde de la solapa
			var contacto := PackedVector2Array()
			for q in borde:
				contacto.append(q + Vector2(0, 0.45 * k))
			draw_polyline(contacto, CONTACTO, 0.45 * k, true)
		draw_colored_polygon(tri, papel.lightened(0.02).lerp(papel.darkened(0.3), f * 0.5))
		if impresa:   # la franja de arriba, sobre la solapa: recortada por su borde y un pelo más arriba que la de
			# las piezas de abajo (son dos papeles superpuestos: al encontrarse queda un desfase mínimo)
			_franjas_banda(_arriba(k), _arriba(k) + (3.0 - DESFASE) * k, w, k, tri)
		draw_polyline(borde, arista, 1.0)


## Lo que queda de una pieza bajo la línea de corte (si el sobre ya perdió su tira).
func _bajo_corte(poly: PackedVector2Array, k: float) -> PackedVector2Array:
	var top := _arriba(k)
	if top <= 0.0:
		return poly
	var r := PackedVector2Array([Vector2(-1, top), Vector2(size.x + 1, top), Vector2(size.x + 1, size.y + 1), Vector2(-1, size.y + 1)])
	var partes := Geometry2D.intersect_polygons(poly, r)
	return partes[0] if not partes.is_empty() else PackedVector2Array()


## El lacre va ENCIMA de todo lo que hay en la solapa (la goma, las marcas): se dibuja después de `_dibujo_marcas`.
func _lacres_dorso(h: float, k: float, cx: float) -> void:
	if (flap < 0.1) or (flap >= 0.5 and lacre_roto > 0.0 and lacre_roto < 1.0):
		_lacres(cx, h * 0.56, k)


## El lacre del remitente (entero o partido en dos). Es una imagen pintada (`art/objetos/lacres/`): la general, o la del emblema que
## fija `sello:` en el sobre de la carta. Cada sobre lo lleva girado a su manera (un sello de cera no cae siempre derecho).
const LACRE_LADO := 18.7      # lo que mide de lado la imagen del lacre, en px de diseño (la cera misma, unos 17,5)


func _lacres(cx: float, punta: float, k: float) -> void:
	var c := Vector2(cx, punta - 1.0 * k)
	if not lacre_viejo:
		return
	var tex: Texture2D = Estilo.objeto("lacres/" + (lacre_sello if lacre_sello != "" else "general"))
	if tex == null:
		tex = Estilo.objeto("lacres/general")
	if tex == null:   # (sin las imágenes: el de antes, dibujado)
		if lacre_roto <= 0.0:
			Dibujo.lacre(self, c, 8.5 * k, LACRE_VIEJO, 1.0, "")
		elif lacre_roto < 1.0:
			_lacre_partido(c, 8.5 * k, LACRE_VIEJO, lacre_roto)
		return
	var lado := LACRE_LADO * k
	var giro := (float((_semilla >> 3) % 1000) / 1000.0 - 0.5) * 0.6   # ±17°, fijo por carta
	if lacre_roto <= 0.0:
		draw_colored_polygon(Dibujo.mancha(c + Vector2(1.2, 1.8) * k, lado * 0.47, 1.3), Color(0, 0, 0, 0.35))   # su sombra en el papel
		draw_set_transform_matrix(_m * Transform2D(giro, c))
		draw_texture_rect(tex, Rect2(-lado * 0.5, -lado * 0.5, lado, lado), false)
		draw_set_transform_matrix(_m)
	elif lacre_roto < 1.0:
		_lacre_png_partido(c, lado, giro, tex, lacre_roto)


## Las dos mitades del lacre al romperse: se separan, giran y caen (la grieta es irregular y fija por carta).
func _lacre_png_partido(c: Vector2, lado: float, giro: float, tex: Texture2D, t: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _semilla + 31
	var grieta := PackedVector2Array()   # de arriba a abajo por el centro, en [-1, 1]
	for i in 7:
		grieta.append(Vector2(rng.randf_range(-0.12, 0.12) if i > 0 and i < 6 else 0.0, -1.0 + 2.0 * i / 6.0))
	var izq := PackedVector2Array([Vector2(-1, -1)])
	izq.append_array(grieta)
	izq.append(Vector2(-1, 1))
	var der := PackedVector2Array([grieta[0], Vector2(1, -1), Vector2(1, 1)])
	for i in range(grieta.size() - 1, 0, -1):   # de la punta de abajo de la grieta hacia arriba (sin repetir la de arriba)
		der.append(grieta[i])
	for lado_i in [-1.0, 1.0]:
		var mitad: PackedVector2Array = izq if lado_i < 0.0 else der
		var d := Vector2(lado_i * (2.0 + 7.0 * t), 10.0 * t * t) * (lado / LACRE_LADO)
		draw_set_transform_matrix(_m * Transform2D(giro + lado_i * 0.9 * t, c + d))
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for p in mitad:
			pts.append(p * lado * 0.5)
			uvs.append((p + Vector2.ONE) * 0.5)
		draw_polygon(pts, PackedColorArray([Color(1, 1, 1, 1.0 - t)]), uvs, tex)
	draw_set_transform_matrix(_m)


## (el lacre dibujado de antes: queda por si faltan las imágenes) Las dos mitades al romperse.
func _lacre_partido(c: Vector2, r: float, color: Color, t: float) -> void:
	var pts := Dibujo.mancha(Vector2.ZERO, r, 0.0)
	var izq := PackedVector2Array()
	var der := PackedVector2Array()
	for p in pts:
		if p.x <= 0.0:
			izq.append(p)
		else:
			der.append(p)
	for lado in [-1.0, 1.0]:
		var mitad: PackedVector2Array = izq if lado < 0.0 else der
		if mitad.size() < 3:
			continue
		var d := Vector2(lado * (2.0 + 7.0 * t), 10.0 * t * t)
		draw_set_transform(c + d, lado * 0.9 * t, Vector2.ONE)
		var a := 1.0 - t
		draw_colored_polygon(mitad, Color(color.darkened(0.3).r, color.darkened(0.3).g, color.darkened(0.3).b, a))
		var interna := PackedVector2Array()
		for p in mitad:
			interna.append(p * 0.86)
		draw_colored_polygon(interna, Color(color.r, color.g, color.b, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
