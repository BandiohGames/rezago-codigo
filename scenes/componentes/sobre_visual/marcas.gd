extends "res://scenes/componentes/sobre_visual/base.gd"
## SOBRE_VISUAL, capa 2: lo que el tiempo y la gente dejan en el sobre: manchas, huellas, pintura, pluma, lápiz, tinta.

## Los sellos de goma en el frente: un recuadro de doble línea con el texto, en tinta del color del
## sello, un poco torcido y con la tinta pareja pero no perfecta (puntitos donde no cargó).
func _dibujo_tinta(w: float, h: float, k: float, m: Transform2D) -> void:
	var f: Font = Estilo.fuente(Estilo.F_MAQUINA)
	for mk in marcas_tinta:
		var col := Dibujo.color_lacre(str(mk["sello"]))
		col.a = 0.82
		var c: Vector2 = Vector2(w, h) * (mk["pos"] as Vector2)
		draw_set_transform_matrix(m * Transform2D(float(mk.get("rot", 0.0)), c))
		# del mismo tamaño que la goma de la barra (52×30 px con el sobre en el centro de la mesa); el de
		# DESCONOCIDO es el de la oficina de destino, más grande (y así su palabra larga se lee)
		var g := 1.45 if str(mk["sello"]) == "desconocido" else 1.0
		var r := Rect2(-14.4 * k * g, -8.3 * k * g, 28.8 * k * g, 16.6 * k * g)
		draw_rect(r, col, false, 1.0 * k)
		draw_rect(r.grow(-1.6 * k), col, false, 0.5 * k)
		if f:
			var t: String = {"entregar": tr("ENTREGAR"), "devolver": tr("DEVOLVER"), "rezago": tr("REZAGO"), "desconocido": tr("DESCONOCIDO")}.get(str(mk["sello"]), str(mk["sello"]).to_upper())
			draw_string(f, Vector2(r.position.x, 1.2 * k * g), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(maxf((5.0 if t.length() <= 8 else 3.9) * k * g, 3.0)), col)
			if int(mk.get("numero", 0)) > 0:   # en el cajón de salida: el número de la carta, en el mismo timbre
				draw_string(f, Vector2(r.position.x, 6.0 * k), "N° %d" % int(mk["numero"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(maxf(4.2 * k, 3.0)), col)
			else:
				draw_string(f, Vector2(r.position.x, 5.2 * k), tr("CORREO · LAS GOLONDRINAS"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(maxf(2.2 * k, 2.0)), col)
		var semilla := int(c.x * 7.0 + c.y * 13.0)
		for i in 14:   # donde la goma no cargó tinta
			var px := r.position.x + fmod(float(i * 37 + semilla), r.size.x)
			var py := r.position.y + fmod(float(i * 23 + semilla * 3), r.size.y)
			draw_circle(Vector2(px, py), 0.45 * k, Color(papel.r, papel.g, papel.b, 0.75))


## Las marcas de las zonas de lupa de la cara que se ve. Discretas: invitan a mirar de cerca.
func _dibujo_marcas(w: float, h: float, k: float) -> void:
	var cara := "dorso" if dorso else "frente"
	for mk in marcas:
		if mk["lado"] != cara:
			continue
		var zona: String = mk["zona"]
		var r: Rect2 = mk["rect"]
		var c := Vector2(w, h) * (r.position + r.size * Vector2(0.32, 0.5))
		if "estampilla" in zona or "matasellos" in zona or "remite" in zona:
			continue   # ya se dibujan con el sobre
		elif "solapa" in zona:   # lo que hay en la solapa, según su MATERIAL (solo con la solapa cerrada)
			if flap >= 0.5:
				continue
			_marca_solapa(c + Vector2(w * 0.05, 0), w, h, k, str(mk.get("clave", mk.get("texto", ""))).to_lower())   # (el material, por el original: en otro idioma el texto ya viene traducido)
		elif "mancha" in zona:   # una mancha, según de qué es
			if _mancha_pos.x >= 0.0:   # la que tapa la dirección: encima de lo que tapa, de su tamaño
				if mk["lado"] == "frente" and not dorso:
					_marca_mancha(_mancha_pos, _mancha_r / 12.0, "agua")
				continue
			var t := str(mk.get("clave", mk.get("texto", ""))).to_lower()
			if "urgente" in t:   # el chiste de la Municipalidad: el URGENTE, grande y al revés, arriba; el café, abajo
				_timbre_urgente(Vector2(w * 0.28, h * 0.19), k)
				_marca_mancha(Vector2(w * 0.2, h * 0.8), k, t)
				continue
			_marca_mancha(c + Vector2(w * 0.12, 0), k, t)
		else:   # según lo que dice la pista, no según el nombre de la zona
			var t := str(mk.get("clave", mk.get("texto", "")))
			var donde := c + Vector2(-6.0 * k, 0)
			if mk["lado"] == "dorso" and not zona.ends_with("2"):   # por detrás, a la derecha del lacre: no pisa el lacre ni el remitente
				donde = Vector2(w * 0.6, h * 0.76)
			if "plum" in t:   # una plumita rojiza atrapada bajo la solapa (solo con la solapa cerrada)
				if flap < 0.05 and dorso:
					_pluma_bajo_solapa(w, h, k)
			elif "timbre" in t:   # un timbre de goma viejo, casi sin tinta
				_timbre_gastado(c, k, cita(t))
			elif "borrad" in t:   # lo que la goma no alcanzó a sacar (justo donde la lupa lee la nota: ver MesaLectura.punto_zona)
				_borrado(Vector2(w * 0.72, h * 0.78) if mk["lado"] == "dorso" else c, k)
			else:   # unas líneas a lápiz, con letra de verdad (se lee con la lupa)
				_lapiz(donde, k, t)


## (auditoría: «comprobar que pintura, tinta de diario, agua y lápiz se distingan cuando intervienen en una
## deducción»): antes toda marca de solapa era una huella de pintura azul y toda mancha era de agua. Ahora el
## material sale de lo que dice la pista, y cada uno se ve como es.
func _marca_solapa(c: Vector2, w: float, h: float, k: float, t: String) -> void:
	if "pintura" in t:   # Una MANCHA de pintura azul, de dedo sucio: se ve de lejos. Las crestas del pulgar,
		_mancha_pintura(c, k, Color(0.16, 0.32, 0.62))   # apenas: se distinguen de cerca, con la lupa
	elif "diario" in t:   # tinta de diario: una huella GRIS, opaca y corrida, con letras de imprenta calcadas al revés
		_huella(c, 7.5 * k, Color(0.22, 0.22, 0.24))
		var gris := Color(0.25, 0.25, 0.27, 0.22)
		for i in 3:   # el calco de una columna de diario: renglones finos y parejos, cortados
			var y := c.y - 4.0 * k + i * 2.6 * k
			var x := c.x + 6.0 * k
			while x < c.x + 18.0 * k:
				var l := (2.0 + fmod(x * 0.7 + i, 3.0)) * k
				draw_line(Vector2(x, y), Vector2(x + l, y), gris, 0.7 * k)
				x += l + 1.0 * k
		draw_colored_polygon(Dibujo.mancha(c + Vector2(9.0, 1.0) * k, 7.0 * k, 2.0, 0.3, 16), Color(0.3, 0.3, 0.32, 0.07))   # el tiznado
		var fi: Font = Estilo.fuente(Estilo.F_MAQUINA)
		if fi:   # el título de la página, calcado AL REVÉS (espejado): de lejos es gris; de cerca, letras de imprenta
			draw_set_transform_matrix(_m * Transform2D(0.0, c + Vector2(17.0, -6.0) * k).scaled_local(Vector2(-1.0, 1.0)))
			draw_string(fi, Vector2.ZERO, tr("AVISOS ECONÓMICOS"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(maxf(2.4 * k, 2.0)), Color(0.22, 0.22, 0.24, 0.45))
			draw_set_transform_matrix(_m)
	elif "avión" in t or "avion" in t:   # solo la «B.» subrayada, a lápiz (el avión ya está en la estampilla, dibujado por el niño)
		# (26-oct, Esteban: «quitaría el avión de la firma, la estampilla ya es un avión de niño») queda la inicial, centrada donde mira la lupa
		var g := Color(0.3, 0.3, 0.36, 0.8)
		var fm: Font = Estilo.fuente(Estilo.F_MANO)
		if fm:
			draw_string(fm, c + Vector2(-3.0, 3.0) * k, "B.", HORIZONTAL_ALIGNMENT_LEFT, -1, int(maxf(6.0 * k, 4.0)), g)
		draw_line(c + Vector2(-3.5, 4.5) * k, c + Vector2(3.0, 4.2) * k, g, 0.7 * k)
	elif "embalaje" in t:   # cinta de embalaje café, translúcida, puesta a mano sobre la solapa
		draw_set_transform_matrix(_m * Transform2D(0.06, Vector2(w * 0.5, h * 0.3)))
		var r := Rect2(-w * 0.32, -4.0 * k, w * 0.64, 8.0 * k)
		draw_rect(r, Color(0.72, 0.52, 0.25, 0.42))
		draw_line(r.position, Vector2(r.end.x, r.position.y), Color(1, 0.92, 0.75, 0.4), 0.6 * k)
		for i in 5:   # el borde cortado con los dientes del rollo
			draw_line(Vector2(r.end.x, r.position.y + i * r.size.y / 4.0), Vector2(r.end.x + 1.0 * k, r.position.y + (i + 0.5) * r.size.y / 4.0), Color(0.6, 0.42, 0.2, 0.45), 0.6 * k)
		draw_set_transform_matrix(_m)
	elif "vapor" in t:   # abierta con vapor y vuelta a pegar: ver `_marca_vapor`
		_marca_vapor(w, h, k)
	elif "grasa" in t:   # la mancha de grasa de moneda: redonda, oscura y algo traslúcida, del bolsillo
		# (20-oct, Esteban: «arregla la mancha de la moneda») grasa que el papel bebió: un manchón de contorno irregular que
		# se oscurece hacia adentro en capas suaves, con el borde apenas más marcado donde se secó y un lado más cargado
		# (Esteban: «por capas recuerda a una huella, y la forma no es la de una moneda») un disco REDONDO y parejo, como el
		# canto de la moneda apoyada: la grasa lo tiñe liso, con un anillo apenas más oscuro en el borde (donde el canto
		# apretó) y, adentro, un círculo más claro. Nada de contornos por capas.
		var rm := 5.0 * k
		draw_circle(c, rm, Color(0.38, 0.27, 0.12, 0.14))
		draw_arc(c, rm - 0.3 * k, 0.0, TAU, 40, Color(0.32, 0.21, 0.09, 0.26), 0.8 * k, true)
		draw_arc(c, rm * 0.72, 0.0, TAU, 36, Color(0.32, 0.21, 0.09, 0.1), 0.5 * k, true)
		draw_circle(c + Vector2(-0.8, -0.8) * k, rm * 0.4, Color(1, 0.95, 0.8, 0.05))
	else:   # algo en la solapa, sin más: un tizne gris
		draw_colored_polygon(Dibujo.mancha(c, 6.0 * k, 3.0, 0.3, 16), Color(0.3, 0.28, 0.25, 0.12))


## ¿Esta solapa se abrió con vapor? (una marca del dorso, en la solapa, que lo dice)
func _hay_vapor() -> bool:
	for mk in marcas:
		if mk["lado"] == "dorso" and "solapa" in str(mk["zona"]) and "vapor" in str(mk.get("clave", mk.get("texto", ""))).to_lower():
			return true
	return false


## El tramo del borde de la solapa con huellas (0..1 desde la esquina hasta la punta): antes de la punta, que es del lacre.
const VAPOR_DESDE := 0.04
const VAPOR_HASTA := 0.84


## El borde de la solapa despegada con vapor (esquina izquierda → punta → esquina derecha): el borde REAL, que en dos
## o tres tramos quedó corrido un pelo hacia afuera al volver a pegarlo (el papel hinchado ya no calza justo).
func _borde_vapor(w: float, cx: float, apex: float, k: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var punta := Vector2(cx, apex)
	for lado in 2:
		var esq := Vector2(0.0, 0.5) if lado == 0 else Vector2(w, 0.5)
		var afuera := (punta - esq).orthogonal().normalized() * (-1.0 if lado == 0 else 1.0)   # hacia el cuerpo del sobre
		var tramo := PackedVector2Array()
		for q in 41:
			var s := float(q) / 40.0
			var u := clampf((s - VAPOR_DESDE) / (VAPOR_HASTA - VAPOR_DESDE), 0.0, 1.0)
			var bulto := 0.0   # bultitos localizados, y nada en las puntas
			if s > VAPOR_DESDE and s < VAPOR_HASTA:
				for centro in ([0.18, 0.62] if lado == 0 else [0.3, 0.55, 0.78]):
					bulto += exp(-pow((u - centro) / 0.05, 2.0))
				bulto += 0.04 * sin(s * 53.0 + lado)
			tramo.append(esq.lerp(punta, s) + afuera * 0.3 * bulto * k)
		if lado == 1:
			tramo.reverse()
			tramo.remove_at(0)   # la punta ya está
		pts.append_array(tramo)
	return pts


## Un sobre abierto con vapor y vuelto a pegar (auditoría 17-oct, A-19; 21-oct, ajustado con Esteban): una alteración
## del PROPIO sobre, no una tira encima. El borde de la solapa es irregular (`_borde_vapor`); acá va lo que queda en él.
## A simple vista, una solapa manipulada; con la lupa, las fibras y las dos gomas. El vapor ya se secó: nada de gotas.
##  · la goma de fábrica, seca y MATE: restos a tramos que asoman justo bajo el borde, con tramos limpios entre medio;
##  · la goma nueva: dos o tres restitos translúcidos que cruzan el borde, con su menisco y un brillo chico (con lupa);
##  · el papel deformado por la humedad: una ondulación suave en UN solo tramo, con una sombra mínima;
##  · unas pocas fibras chicas, y un solo tramo apenas levantado, con la única sombra fina del efecto.
func _marca_vapor(w: float, h: float, k: float) -> void:
	var punta := Vector2(w * 0.5, h * 0.56)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1723
	for lado in 2:
		var esq := Vector2(0.0, 0.5) if lado == 0 else Vector2(w, 0.5)
		var a: Vector2 = esq.lerp(punta, VAPOR_DESDE)
		var b: Vector2 = esq.lerp(punta, VAPOR_HASTA)
		var t := (b - a).normalized()
		var n := (b - a).orthogonal().normalized() * (1.0 if lado == 0 else -1.0)   # hacia adentro de la solapa
		var sem := lado * 2.7
		# 1) la goma vieja, mate: una tira de ancho variable justo bajo el borde, que se apaga en los tramos limpios
		# (continua: en trocitos sueltos salía rayada, como un peine)
		var pasos := 70
		var arriba := PackedVector2Array()
		var abajo := PackedVector2Array()
		var tintas := PackedColorArray()
		for q in pasos + 1:
			var u := float(q) / pasos
			var ruido := sin(u * 17.0 + sem) * 0.6 + sin(u * 41.0 + sem * 3.1) * 0.4
			var carga := clampf((ruido + 0.1) / 0.7, 0.0, 1.0)   # 0 = tramo limpio
			var medio: Vector2 = a.lerp(b, u) - n * (0.75 + 0.15 * sin(u * 9.0 + sem)) * k
			var media := (0.15 + 0.35 * carga) * k
			arriba.append(medio + n * media)
			abajo.append(medio - n * media)
			tintas.append(Color(0.62, 0.47, 0.22, 0.34 * carga))
		for q in pasos:
			draw_polygon(PackedVector2Array([arriba[q], arriba[q + 1], abajo[q + 1], abajo[q]]),
				PackedColorArray([tintas[q], tintas[q + 1], tintas[q + 1], tintas[q]]))
		# 2) la goma nueva: restitos translúcidos que cruzan el borde. Se distinguen de la vieja por ser claros y
		# brillantes: un menisco fino alrededor y un punto de luz chico (lo que la lupa encuentra)
		var restos: Array = [0.27, 0.7] if lado == 0 else [0.45]
		for u in restos:
			var c: Vector2 = a.lerp(b, u) - n * 0.2 * k
			draw_set_transform_matrix(_m * Transform2D(t.angle(), c).scaled_local(Vector2(rng.randf_range(2.2, 3.2), 1.0)))
			draw_circle(Vector2.ZERO, 0.8 * k, Color(1, 0.97, 0.86, 0.2))
			draw_arc(Vector2.ZERO, 0.8 * k, 0.0, TAU, 20, Color(0.55, 0.42, 0.2, 0.22), 0.12 * k, true)   # el menisco
			draw_set_transform_matrix(_m)
			draw_circle(c + t * 0.6 * k - n * 0.15 * k, 0.22 * k, Color(1, 1, 1, 0.5))   # el brillo, localizado
		# 3) el papel deformado: una ondulación suave en un solo tramo (solapa derecha), con sombra mínima
		if lado == 1:
			var luz := PackedVector2Array()
			var sombra := PackedVector2Array()
			var c_luz := PackedColorArray()
			var c_sombra := PackedColorArray()
			for q in 25:
				var v := float(q) / 24.0
				var pb: Vector2 = a.lerp(b, lerpf(0.42, 0.68, v)) + n * (1.6 + 0.35 * sin(v * TAU * 1.5)) * k
				var env := sin(v * PI)   # nace y muere suave
				luz.append(pb)
				sombra.append(pb - n * 0.5 * k)
				c_luz.append(Color(1, 0.98, 0.9, 0.2 * env))
				c_sombra.append(Color(0.4, 0.3, 0.15, 0.1 * env))
			draw_polyline_colors(sombra, c_sombra, 0.5 * k, true)
			draw_polyline_colors(luz, c_luz, 0.45 * k, true)
		# 4) las fibras: pocas y chicas, del color del papel, donde el borde se corrió
		var puntos: Array = [0.18, 0.62] if lado == 0 else [0.3]
		for u0 in puntos:
			for i in 2:
				var p0: Vector2 = a.lerp(b, u0 + rng.randf_range(-0.015, 0.015)) - n * 0.4 * k
				var dir := (-n + t * rng.randf_range(-0.5, 0.5)).normalized()
				var largo := rng.randf_range(0.5, 0.9) * k
				var dobla := dir.orthogonal() * rng.randf_range(-0.25, 0.25) * k
				draw_polyline(PackedVector2Array([p0, p0 + dir * largo * 0.5 + dobla * 0.6, p0 + dir * largo + dobla]), Color(papel.lightened(0.12), 0.7), 0.13 * k, true)
		# 5) el tramo levantado (uno solo, en la solapa izquierda): la única sombra fina, y luz en el canto
		if lado == 0:
			var sombra := PackedVector2Array()
			var c_sombra := PackedColorArray()
			var canto := PackedVector2Array()
			var c_canto := PackedColorArray()
			for q in 13:
				var v := float(q) / 12.0
				var alza := sin(v * PI)   # sube en el medio, pegado en los extremos
				var pb: Vector2 = a.lerp(b, lerpf(0.36, 0.48, v))
				sombra.append(pb - n * (0.4 + 0.5 * alza) * k)
				c_sombra.append(Color(0.2, 0.13, 0.05, 0.35 * alza))
				canto.append(pb - n * 0.12 * alza * k)
				c_canto.append(Color(1, 1, 0.95, 0.5 * alza))
			draw_polyline_colors(sombra, c_sombra, 0.7 * k, true)
			draw_polyline_colors(canto, c_canto, 0.4 * k, true)


func _marca_mancha(cm: Vector2, k: float, t: String) -> void:
	if "té" in t or "taza" in t:   # el aro de una taza de té: anillo ámbar, más cargado de un lado
		var rr := 9.0 * k
		draw_circle(cm, rr, Color(0.6, 0.42, 0.18, 0.05))
		for i in 3:
			draw_arc(cm, rr - i * 0.6 * k, 0.4 + i * 0.1, TAU - 0.5, 40, Color(0.52, 0.34, 0.14, 0.3 - i * 0.08), (1.5 - i * 0.4) * k, true)
		return
	var col := Color(0.55, 0.45, 0.25)   # agua: centro apenas teñido, borde ondulado más oscuro
	var cuerpo := 0.10
	var borde := 0.40
	if "café" in t:   # café: café oscuro, con una gota que corrió
		col = Color(0.38, 0.22, 0.1)
		cuerpo = 0.2
		borde = 0.5
	elif "tomate" in t or "salsa" in t:   # salsa de tomate: rojo anaranjado, espesa, sin aro
		col = Color(0.75, 0.25, 0.12)
		cuerpo = 0.32
		borde = 0.2
	var pts := Dibujo.mancha(cm, 12.0 * k, 3.0, 0.16, 32)
	draw_colored_polygon(pts, Color(col.r, col.g, col.b, cuerpo))
	if "choclo" in t:   # pegado en la salsa, un granito de choclo: amarillo, gordito, con su brillo (se ve de cerca)
		var g := cm + Vector2(3.0, -2.5) * k
		draw_set_transform_matrix(_m * Transform2D(0.5, g).scaled_local(Vector2(1.0, 0.78)))
		draw_circle(Vector2(0.25, 0.35) * k, 1.25 * k, Color(0.45, 0.2, 0.05, 0.3))
		draw_circle(Vector2.ZERO, 1.2 * k, Color(0.96, 0.78, 0.25))
		draw_circle(Vector2(-0.35, -0.35) * k, 0.45 * k, Color(1, 0.97, 0.8, 0.8))
		draw_set_transform_matrix(_m)
	draw_colored_polygon(Dibujo.mancha(cm + Vector2(2, 1) * k, 7.0 * k, 5.0, 0.2, 24), Color(col.r, col.g, col.b, cuerpo * 0.6))
	pts.append(pts[0])
	draw_polyline(pts, Color(col.r * 0.8, col.g * 0.75, col.b * 0.6, borde), 1.2 * k, true)
	if "café" in t:
		draw_colored_polygon(Dibujo.mancha(cm + Vector2(10.0, 9.0) * k, 2.4 * k, 6.0, 0.2, 12), Color(col.r, col.g, col.b, 0.3))
	elif not ("tomate" in t or "salsa" in t):
		var pts2 := Dibujo.mancha(cm + Vector2(-1, 0.5) * k, 10.8 * k, 3.4, 0.16, 32)
		pts2.append(pts2[0])
		draw_polyline(pts2, Color(0.45, 0.33, 0.15, 0.15), 0.8 * k, true)


## Una huella de pulgar: óvalo de crestas (elipses concéntricas con cortes, como las de verdad) en
## pintura, más cargada al centro y que se desvanece hacia el borde.
func _mancha_pintura(c: Vector2, k: float, col: Color) -> void:
	# el arrastre del dedo: estrías finas que salen de la mancha y se apagan (la pintura se va acabando)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for j in 9:
		var y := (-3.2 + j * 0.8) * k + rng.randf_range(-0.2, 0.2) * k
		var largo := rng.randf_range(6.0, 12.0) * k
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for s in 7:
			var u := s / 6.0
			pts.append(c + Vector2(2.5 * k + largo * u, y + sin(u * 2.4 + j) * 0.5 * k + u * 1.2 * k))
			cols.append(Color(col.r, col.g, col.b, 0.32 * (1.0 - u) * (0.6 + 0.4 * rng.randf())))
		draw_polyline_colors(pts, cols, rng.randf_range(0.5, 0.9) * k, true)
	# la mancha: UNA forma irregular, en capas concéntricas de la misma forma (se carga hacia el centro y se difumina
	# hacia el borde, sin contorno)
	var forma := Dibujo.mancha(Vector2.ZERO, 1.0, 3.0, 0.16, 26)
	for capa in 10:
		var esc := (6.6 - capa * 0.52) * k
		var pts := PackedVector2Array()
		for q in forma:
			pts.append(c + Vector2(-0.12, -0.1) * k * capa + q * esc)
		draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.07 + capa * 0.012))
	draw_circle(c + Vector2(-2.0, -2.0) * k, 1.1 * k, Color(1, 1, 1, 0.14))   # el brillo de la pintura seca
	_huella(c, 4.6 * k, Color(col.darkened(0.45).r, col.darkened(0.45).g, col.darkened(0.45).b, 0.35))   # las crestas: de cerca


func _huella(c: Vector2, r: float, col: Color) -> void:
	for i in 9:
		var rr := r * (0.12 + i * 0.11)
		var a := Color(col.r, col.g, col.b, (0.62 - i * 0.05) * col.a)
		var pts := PackedVector2Array()
		var corte := 0.6 + fmod(i * 1.7, 2.4)    # dónde se interrumpe cada cresta
		for j in 26:
			var t := TAU * j / 25.0
			if absf(wrapf(t - corte, -PI, PI)) < 0.35:
				if pts.size() > 1:
					draw_polyline(pts, a, 0.9, true)
				pts = PackedVector2Array()
				continue
			var ondula := 1.0 + 0.05 * sin(t * 5.0 + i)
			pts.append(c + Vector2(cos(t) * rr * 0.78 * ondula, sin(t) * rr * ondula).rotated(0.35))
		if pts.size() > 1:
			draw_polyline(pts, a, 0.9, true)
	draw_circle(c + Vector2(r * 0.15, r * 0.1), r * 0.55, Color(col.r, col.g, col.b, 0.10))   # la mancha de pintura debajo


## El timbre URGENTE de la Municipalidad: grande, rojo, en el recuadro doble, puesto AL REVÉS (se ve de lejos).
func _timbre_urgente(c: Vector2, k: float) -> void:
	var f: Font = Estilo.fuente(Estilo.F_MAQUINA)
	var rojo := Color(0.72, 0.13, 0.1, 0.78)
	draw_set_transform_matrix(_m * Transform2D(PI - 0.07, c))
	var r := Rect2(-26.0 * k, -8.0 * k, 52.0 * k, 16.0 * k)
	draw_rect(r, rojo, false, 1.3 * k)
	draw_rect(r.grow(-1.8 * k), rojo, false, 0.6 * k)
	if f:
		draw_string(f, Vector2(r.position.x, 3.6 * k), tr("URGENTE"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(maxf(10.0 * k, 5.0)), rojo)
	for i in 18:   # donde la goma no cargó tinta
		var px := r.position.x + fmod(float(i * 37 + 11), r.size.x)
		var py := r.position.y + fmod(float(i * 23 + 5), r.size.y)
		draw_circle(Vector2(px, py), 0.5 * k, Color(papel.r, papel.g, papel.b, 0.7))
	draw_set_transform_matrix(_m)


## Un timbre de goma viejo, casi sin tinta: el recuadro se adivina y la letra, chica y comida, se lee de cerca.
func _timbre_gastado(c: Vector2, k: float, dicho: String) -> void:
	var f: Font = Estilo.fuente(Estilo.F_MAQUINA)
	var tinta := Color(0.42, 0.2, 0.52, 0.22)
	draw_set_transform_matrix(_m * Transform2D(-0.05, c))
	var r := Rect2(-20.0 * k, -6.0 * k, 40.0 * k, 12.0 * k)
	draw_rect(r, tinta, false, 0.9 * k)
	if f and dicho != "":
		var partes := dicho.split(" — ")
		for i in partes.size():
			draw_string(f, Vector2(r.position.x, r.position.y + (3.6 + i * 3.4) * k), partes[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(maxf(2.8 * k, 2.0)), tinta)
	for i in 22:   # la tinta que ya no está
		var px := r.position.x + fmod(float(i * 41 + 7), r.size.x)
		var py := r.position.y + fmod(float(i * 19 + 3), r.size.y)
		draw_circle(Vector2(px, py), 0.8 * k, Color(papel.r, papel.g, papel.b, 0.8))
	draw_set_transform_matrix(_m)


## Una nota a lápiz borrada con goma: el papel más claro y raspado donde pasó la goma, y unas migas grises. La letra
## (el surco) la escribe la capa de lo escondido, en este mismo lugar: una sombra sin la lupa, legible con ella.
func _borrado(c: Vector2, k: float) -> void:
	draw_colored_polygon(Dibujo.mancha(c, 17.0 * k, 4.0, 0.12, 24), Color(0.45, 0.45, 0.48, 0.06))   # el grafito corrido
	draw_colored_polygon(Dibujo.mancha(c, 15.0 * k, 6.0, 0.14, 24), Color(1, 1, 1, 0.22))   # la pasada de la goma
	for i in 9:   # el raspado: rayitas en el sentido de la goma
		var y := c.y - 5.0 * k + i * 1.3 * k
		draw_line(Vector2(c.x - 14.0 * k + fmod(i * 3.1, 4.0) * k, y), Vector2(c.x + 13.0 * k - fmod(i * 1.7, 5.0) * k, y + 0.4 * k), Color(1, 1, 1, 0.1), 0.6 * k)
	for i in 5:   # migas de goma
		draw_circle(c + Vector2(17.0 + i * 1.6, 4.0 + sin(i * 2.1) * 2.0) * k, (0.35 + fmod(i * 0.3, 0.3)) * k, Color(0.45, 0.42, 0.4, 0.35))


## (21-oct, Esteban) La plumita en el REVERSO, atrapada bajo la solapa, cerca de su esquina de abajo a la izquierda: el cañón
## queda escondido en la goma y la parte rojiza asoma en diagonal hacia abajo y a la izquierda, como un accidente al
## cerrar el sobre. Chica, lejos del lacre y casi sin sombra; los detalles (barbas, cañón) son para la lupa.
func _pluma_bajo_solapa(w: float, h: float, k: float) -> void:
	var tex := Estilo.objeto("pluma_gallo")   # la pluma pintada por Esteban (art/objetos/pluma_gallo.png): base abajo a la izquierda, punta arriba a la derecha
	if tex == null:
		return
	var a := Vector2(0.0, 0.0)
	var p := Vector2(w * 0.5, h * 0.56)
	var e := (p - a).normalized()
	var adentro := Vector2(e.y, -e.x)                 # hacia el lado de la solapa
	var borde := a.lerp(p, 0.6)
	var dir := Vector2(-0.72, 0.69).normalized()      # hacia abajo y a la izquierda
	var largo := 16.0 * k                              # de la base a la punta
	var sc := largo / 367.0                            # (en la textura de 320 px, base→punta mide 367 px)
	var base := borde - dir * largo * 0.2              # la base (el cañón) queda ya dentro, bajo la solapa
	draw_set_transform_matrix(_m * Transform2D(dir.angle() + 0.592, base))
	draw_texture_rect(tex, Rect2(-Vector2(7.9, 209.8) * sc, tex.get_size() * sc), false)
	draw_set_transform_matrix(_m)
	# la solapa vuelve a tapar la base: su papel, apenas pasado el borde, y el borde mismo
	var q0 := borde - e * 3.0 * k
	var q1 := borde + e * 3.0 * k
	draw_colored_polygon(PackedVector2Array([q0, q1, q1 + adentro * 3.6 * k, q0 + adentro * 3.6 * k]), papel.lightened(0.02))
	# el cañón desaparece bajo el papel con el borde limpio; de la solapa queda solo la sombra suave del pliegue, sobre la pluma
	draw_line(q0 - adentro * 0.5 * k, q1 - adentro * 0.5 * k, Color(0.25, 0.15, 0.08, 0.2), 1.1 * k, true)


## Unas líneas escritas a lápiz (grafito gris), a mano: lo que dice la zona entre comillas (pequeño:
## se adivina que hay algo escrito, se lee con la lupa). Si la zona no cita nada, unos garabatos.
static func cita(texto: String) -> String:
	var i := texto.find("\"")
	if i == -1:
		return ""
	var j := texto.find("\"", i + 1)
	return texto.substr(i + 1, (j - i - 1) if j > i else -1)


func _lapiz(p: Vector2, k: float, texto: String) -> void:
	var f: Font = Estilo.fuente(Estilo.F_ELISEO)
	var dicho := cita(texto)
	var col := Color(0.28, 0.28, 0.3, 0.75)
	if f == null or dicho == "":   # sin cita: unos garabatos
		for j in 2:
			var linea := PackedVector2Array()
			for i in 12:
				linea.append(p + Vector2(i * 2.0 * k, j * 5.0 * k + sin(i * 2.7 + j) * 1.3 * k))
			draw_polyline(linea, col, 0.8, true)
		return
	# lo que dice, la capa de lo escondido de la lupa lo escribe en el papel en su lugar (una sombra a simple
	# vista, legible con la lupa): escrito también aquí, bajo el cristal se leía dos veces, corrido
