extends Control
## Lo que la lupa puede leer en la hoja, dibujado discreto encima del texto (pliegues con polvo, una
## esquina doblada, un papelito, un garabato junto a la firma…). Las zonas UV NO se dibujan: son ocultas.

const FOTO_RECUERDO := preload("res://art/recuerdos/foto.png")
const PAPELITO := preload("res://art/recuerdos/w_papelito.png")
const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const SobreVisual := preload("res://scenes/componentes/sobre_visual.gd")


## Lo que es del PAPEL mismo (los pliegues con su polvillo, el aro de una taza) va BAJO la tinta;
## lo pegado o escrito encima (papelito, foto, garabatos) va sobre ella. Dos capas de esta clase.
const BAJO_LA_TINTA := ["pliegues", "taza"]
var bajo := false
var marcas: Array = []:   # [{ zona, rect: Rect2 0..1 }]
	set(v):
		marcas = v
		queue_redraw()

## El texto ORIGINAL (español) de una marca: con él se decide qué se dibuja (un «boleto», una «lancha»…). En otro idioma el
## `texto` ya viene traducido y no tendría esas palabras; lo que se escribe en el papel sí usa el traducido (`cita`).
func _clave(mk: Dictionary) -> String:
	return str(mk.get("clave", mk.get("texto", "")))


func _draw() -> void:
	var s := size
	var tinta := Color(0.3, 0.26, 0.2, 0.32)
	for mk in marcas:
		var zona: String = mk["zona"]
		if "cuadricul" in _clave(mk):   # (a la vista) la hoja de cuaderno: la cuadrícula bajo la tinta
			if bajo:
				_cuadricula(s)
				continue
		var es_del_papel := BAJO_LA_TINTA.any(func(z): return z in zona) or ("papelito" in zona and "boleto" in _clave(mk))   # (el boleto, bajo la barra de la hoja)
		if es_del_papel != bajo:
			continue
		var r: Rect2 = mk["rect"]
		var px := Rect2(r.position * s, r.size * s)
		if "pliegues" in zona:   # el doblez marcado (sombra y luz) y un polvillo blanco acumulado en él
			for rr in mk.get("rects", [r]):
				var y: float = (rr.position.y + rr.size.y * 0.5) * s.y
				draw_line(Vector2(4, y), Vector2(s.x - 4, y), Color(0.35, 0.28, 0.18, 0.12), 1.0)   # (suave: se leía como tachado)
				draw_line(Vector2(4, y + 1), Vector2(s.x - 4, y + 1), Color(1, 1, 1, 0.18), 1.0)
				# (Esteban: los puntos blancos se veían raros): el polvo de un doblez de verdad
				# es PELUSA gris: una franja apenas más sucia a lo largo del pliegue, motas alargadas de
				# tamaños distintos (más juntas en tramos) y unas hebritas finas
				Dibujo.degradado_v(self, Rect2(4, y - 1.5, s.x - 8, 1.5), Color(0.5, 0.47, 0.42, 0.0), Color(0.5, 0.47, 0.42, 0.10))
				Dibujo.degradado_v(self, Rect2(4, y + 1.0, s.x - 8, 1.5), Color(0.5, 0.47, 0.42, 0.10), Color(0.5, 0.47, 0.42, 0.0))
				for i in 22:
					var t := fmod(i * 0.137 + sin(i * 1.7) * 0.05, 0.84)
					var x := s.x * (0.08 + t)
					var dy := sin(i * 2.3) * 1.2
					var largo := 1.2 + fmod(i * 0.61, 1.0) * 2.2
					var gris := Color(0.5, 0.47, 0.42, 0.10 + 0.10 * fmod(i * 0.37, 1.0))   # (20-oct) más tenue y oscura: antes se leía como manchas blancas
					draw_set_transform(Vector2(x, y + dy), sin(i * 0.9) * 0.4, Vector2(1.0, 0.45))
					draw_circle(Vector2.ZERO, largo, gris)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
					if i % 5 == 0:   # una hebrita
						draw_polyline(PackedVector2Array([Vector2(x, y + dy), Vector2(x + 2.0, y + dy - 1.2), Vector2(x + 4.0, y + dy - 0.6)]),
							Color(0.55, 0.53, 0.5, 0.35), 0.4, true)
				# (auditoría): lo que dice la pista se VE en el pliegue, cada cosa con su material
				var t := str(mk.get("clave", mk.get("texto", ""))).to_lower()
				if "pintura azul" in t:   # (20-oct) un salpicón de pintura azul, UNO solo (la lupa lee en el primer pliegue): gotas de varios tamaños
					if rr != (mk.get("rects", [r]) as Array)[0]:
						continue
					var p0 := Vector2(s.x * 0.62, y)
					# (dx, dy, radio): la gota madre, las hijas y unas diminutas que salieron disparadas
					for g in [[0.0, 0.0, 1.9], [3.2, -1.6, 1.1], [-2.8, 1.8, 0.9], [5.6, 1.4, 0.6], [-5.0, -1.2, 0.5], [1.4, 3.2, 0.5]]:
						var p: Vector2 = p0 + Vector2(g[0], g[1])
						var rad: float = g[2]
						draw_circle(p + Vector2(0.4, 0.5), rad + 0.2, Color(0, 0, 0, 0.16))
						draw_circle(p, rad, Color(0.16, 0.32, 0.64, 0.92))
						draw_circle(p + Vector2(0.2, 0.25), rad * 0.62, Color(0.12, 0.26, 0.55, 0.7))   # el espesor: más oscura al centro
						draw_circle(p + Vector2(-rad * 0.3, -rad * 0.3), rad * 0.28, Color(1, 1, 1, 0.55))   # el brillo de la pintura fresca
				elif "sal" in t:   # granitos de sal: cristales blancos con brillo
					for i in 9:
						var p := Vector2(s.x * (0.4 + i * 0.025 + sin(i * 2.7) * 0.01), y + sin(i * 1.9) * 1.0)
						draw_rect(Rect2(p - Vector2(0.6, 0.6), Vector2(1.2, 1.2)), Color(0.98, 0.98, 1.0, 0.85))
						draw_rect(Rect2(p - Vector2(0.6, 0.6), Vector2(1.2, 1.2)), Color(0.6, 0.6, 0.65, 0.4), false, 0.3)
				elif "polvo blanco" in t or "harina" in t:   # harina: polvo blanco fino, que se esparce del pliegue
					Dibujo.degradado_v(self, Rect2(s.x * 0.15, y - 2.5, s.x * 0.6, 2.5), Color(1, 1, 1, 0.0), Color(1, 0.99, 0.95, 0.4))
					Dibujo.degradado_v(self, Rect2(s.x * 0.15, y, s.x * 0.6, 2.5), Color(1, 0.99, 0.95, 0.4), Color(1, 1, 1, 0.0))
		elif "esquina" in zona and "estrellita" in _clave(mk):   # la estrellita de la profesora, en la esquina
			_estrellita(px.get_center())   # (20-oct) justo donde se ata el hilo (`punto_hoja`: el centro de la zona)
		elif "esquina" in zona:   # la esquina doblada
			var e := Vector2(px.end.x, px.position.y)
			draw_colored_polygon(PackedVector2Array([e, e + Vector2(-12, 0), e + Vector2(0, 12)]), Color(0.75, 0.68, 0.52, 0.9))
			draw_line(e + Vector2(-12, 0), e + Vector2(0, 12), Color(0.4, 0.32, 0.2, 0.5), 1.0)
		elif "papelito" in zona and "boleto" in _clave(mk):
			_boleto(Rect2(s.x * 0.68 - px.size.x * 0.31, s.y - px.size.x * 0.31 - 16.0, px.size.x, px.size.y))   # (26-oct, Esteban) al pie, centrado en el hueco de la derecha (junto a la firma); su propio clip lo prende a la hoja
		elif "papelito" in zona and "giro" in _clave(mk):
			_giro(Rect2(s.x * 0.04, s.y - px.size.x * 0.376 - 16.0, px.size.x, px.size.y), SobreVisual.cita(str(mk.get("texto", ""))))
		elif "papelito" in zona:   # (20-oct) el papelito de Pincel: el MISMO de la caja de Recuerdos (`art/recuerdos/w_papelito.png`), con su clip
			# Esteban: «si un recuerdo se ve distinto en la carta que en la lata, manda el de la lata». Lo que dice se lee con la
			# lupa (la escribe el lente sobre el papel, ver `Mirar.detalles_en_pantalla`).
			var w := px.size.x * 0.94
			var h := w * float(PAPELITO.get_height()) / float(PAPELITO.get_width())
			var c := Vector2(px.position.x + px.size.x * 0.5, px.position.y + px.size.y * 0.5)
			draw_set_transform(c, -0.03, Vector2.ONE)
			var caja := Rect2(-w / 2.0, -h / 2.0, w, h)
			draw_texture_rect(PAPELITO, Rect2(caja.position + Vector2(1.2, 1.6), caja.size), false, Color(0, 0, 0, 0.18))   # su sombra
			draw_texture_rect(PAPELITO, caja, false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_clip(c + Vector2(-w * 0.3, -h * 0.5 + 2.0))
		elif "foto" in zona:   # La foto de VERDAD (9×13 cm: casi la mitad del ancho de la hoja), al final
			if zona.ends_with("dorso"):
				continue   # el dorso es de la misma foto (solo lo lee la UV)
			# (v2: más chica y sin agrandar la hoja: sujeta con un clip abajo a la derecha)
			# al pie, a la izquierda, en su lugar al final del texto; el clip que la prende al borde de la hoja va
			# fuera de la hoja (`mesa/clip_foto.gd`: la hoja recortaría su vuelta)
			var foto: Texture2D = FOTO_RECUERDO   # (20-oct) la MISMA foto de la caja de Recuerdos: si se ven distintas, manda la de la caja
			var c := Vector2(42.0, s.y - 44.0)   # (= MesaLectura.pos_foto)
			var r_foto := Rect2(Vector2(-33, -35), Vector2(66, 70))   # la foto de la caja es casi cuadrada (el PNG trae margen transparente: se recorta al papel)
			draw_set_transform(c, -0.035, Vector2.ONE)
			for k in 3:   # la sombra en la hoja: blanda, más lejos abajo a la derecha
				draw_rect(Rect2(r_foto.position + Vector2(0.6 + k * 0.6, 0.9 + k * 0.8), r_foto.size), Color(0, 0, 0, 0.1 - k * 0.025))
			if foto:
				draw_texture_rect_region(foto, r_foto, Rect2(40, 55, 655, 700))
			else:
				draw_rect(r_foto, Color("f1ead8"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif "taza" in zona:   # el aro de una taza, a escala real (~5 cm: un cuarto del ancho de la carta)
			var cc := px.position + px.size * Vector2(0.4, 0.5)
			var rr := s.x * 0.17
			# (20-oct, Esteban: «más grande, proporcional a una hoja de carta; se veían rajas raras») un aro de café de verdad: de
			# ~7 cm (un tercio del ancho de la carta), el contorno ondula apenas, el té se juntó en el borde y dejó la línea
			# oscura (más cargada de un lado, casi sin marca donde se levantó la taza), el centro quedó apenas teñido
			var aro := PackedVector2Array()
			for i in 73:
				var a := TAU * i / 72.0
				aro.append(cc + Vector2.from_angle(a) * (rr + sin(a * 2.0 + 0.7) * 1.1 + sin(a * 3.0) * 0.5))
			var interior := aro.duplicate()
			interior.remove_at(72)
			draw_colored_polygon(interior, Color(0.55, 0.38, 0.18, 0.06))                    # el té que se secó adentro
			for k in 3:
				var cols := PackedColorArray()
				var pts := PackedVector2Array()
				for i in 73:
					var a := TAU * i / 72.0
					var carga := 0.5 + 0.5 * cos(a - 0.9)
					if a > 3.9 and a < 4.8:
						carga *= 0.2
					cols.append(Color(0.46, 0.28, 0.1, (0.5 - k * 0.14) * (0.35 + 0.65 * carga)))
					pts.append(cc + (aro[i] - cc) * (1.0 - k * 1.2 / rr))
				draw_polyline_colors(pts, cols, 2.2 - k * 0.6, true)
			var gota := cc + Vector2.from_angle(0.9) * (rr + 1.6)   # una gota que se escurrió por fuera
			draw_circle(gota, 1.2, Color(0.46, 0.28, 0.1, 0.26))
			if "hojita" in _clave(mk):   # pegada en el aro, una hojita de té seca (de cerca se reconoce)
				_hojita_te(cc + Vector2.from_angle(-0.5) * rr)
		elif "sobrecito" in zona:   # (D9) el sobre chico de Eliseo para la Rosa: se ve, no se abre (no es tuyo)
			_sobrecito(px)
		elif "firma" in zona and "lancha" in _clave(mk):   # el dibujito de una lancha junto a la firma, con su ola
			var c := px.position + px.size * Vector2(0.7, 0.45)
			# (26-oct, Esteban: «borroso, con la línea gruesa y partes que no se unen») una lancha de lapicera fina: casco, mástil, vela y
			# banderín CERRADOS y unidos en sus puntas, con un poco de relleno claro y dos ondas de agua
			var azul := Color(0.12, 0.22, 0.45, 0.85)
			var relleno := Color(0.12, 0.22, 0.45, 0.1)
			var casco := PackedVector2Array([c + Vector2(-9, 0), c + Vector2(9, 0), c + Vector2(6.2, 4.2), c + Vector2(-6.2, 4.2)])
			draw_colored_polygon(casco, relleno)
			draw_polyline(casco + PackedVector2Array([c + Vector2(-9, 0)]), azul, 0.6, true)
			var vela := PackedVector2Array([c + Vector2(0.8, -10), c + Vector2(0.8, -1.2), c + Vector2(7.2, -1.2)])
			draw_colored_polygon(vela, relleno)
			draw_polyline(vela + PackedVector2Array([c + Vector2(0.8, -10)]), azul, 0.6, true)
			draw_line(c + Vector2(0, 0), c + Vector2(0, -10.6), azul, 0.6, true)
			draw_polyline(PackedVector2Array([c + Vector2(0, -10.6), c + Vector2(-3.2, -9.4), c + Vector2(0, -8.4)]), azul, 0.5, true)
			for fila in 2:
				var ola := PackedVector2Array()
				for i in 10:
					ola.append(c + Vector2(-10.5 + i * 2.3 + fila * 1.6, 6.4 + fila * 2.2 + sin(i * 1.5 + fila) * 0.7))
				draw_polyline(ola, Color(azul, 0.65), 0.5, true)
		elif "firma" in zona:
			pass   # la firma ya está en la carta: la lupa la mira, no hay nada que agregar
		else:   # un garabato
			var c := px.position + px.size * Vector2(0.55, 0.5)
			var g := PackedVector2Array()
			for i in 10:
				g.append(c + Vector2(i * 2.0 - 9.0, sin(i * 1.9) * 2.5))
			draw_polyline(g, tinta, 1.0)


## La hoja de cuaderno: cuadritos celestes de 5 mm y el margen rojo a la izquierda.
func _cuadricula(s: Vector2) -> void:
	var paso := s.x / 36.0
	var celeste := Color(0.35, 0.55, 0.78, 0.16)
	var x := paso
	while x < s.x:
		draw_line(Vector2(x, 0), Vector2(x, s.y), celeste, 0.6)
		x += paso
	var y := paso
	while y < s.y:
		draw_line(Vector2(0, y), Vector2(s.x, y), celeste, 0.6)
		y += paso
	draw_line(Vector2(paso * 3.0, 0), Vector2(paso * 3.0, s.y), Color(0.8, 0.25, 0.25, 0.3), 0.8)


## El tick de corrección, en lápiz rojo, rápido: el trazo corto, el largo que se afina y sube.
## (playtest 15-oct, D-2: «el tick rojo no convence; darle personalidad a la carta de Tiza»): la estrellita que una
## profesora dibuja en las tareas: cinco puntas de un solo trazo, en tinta roja de corregir, un poco chueca (hecha
## rápido, a mano), con una pasada de relleno que no alcanza a cubrirla entera.
func _estrellita(c: Vector2) -> void:
	# (20-oct, Esteban: «la típica estrella que se ganaban los alumnos por buen comportamiento») la estrellita autoadhesiva
	# dorada de la profesora, algo torcida, con su brillo de papel metálico y el borde levantado
	draw_set_transform(c, -0.14, Vector2.ONE)
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var r := 10.5 if i % 2 == 0 else 4.9
		pts.append(Vector2(cos(a), sin(a)) * r)
	var sombra := PackedVector2Array()
	for q in pts:
		sombra.append(q + Vector2(0.7, 1.0))
	draw_colored_polygon(sombra, Color(0, 0, 0, 0.22))
	draw_colored_polygon(pts, Color(0.9, 0.7, 0.14))
	var centro := PackedVector2Array()
	for q in pts:
		centro.append(q * 0.62)
	draw_colored_polygon(centro, Color(0.98, 0.84, 0.32, 0.9))   # la cara más clara, como metal bruñido
	var cerrado := pts.duplicate()
	cerrado.append(pts[0])
	draw_polyline(cerrado, Color(0.62, 0.43, 0.06, 0.85), 0.7, true)   # el canto
	for k in 5:   # los pliegues de brillo, de cada punta al centro
		var a2 := -PI / 2.0 + k * TAU / 5.0
		draw_line(Vector2.ZERO, Vector2(cos(a2), sin(a2)) * 9.5, Color(0.75, 0.52, 0.08, 0.35), 0.5)
	draw_circle(Vector2(-2.6, -3.4), 1.3, Color(1, 1, 0.9, 0.55))   # el destello
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Una hojita de té seca: chica, café verdoso, arrugada, con la vena del medio.
func _hojita_te(c: Vector2) -> void:
	draw_set_transform(c, 0.7, Vector2.ONE)
	var hoja := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		hoja.append(Vector2(-3.0 + 6.0 * t, -sin(t * PI) * 1.3 + sin(t * 9.0) * 0.18))
	for i in range(12, -1, -1):
		var t := float(i) / 12.0
		hoja.append(Vector2(-3.0 + 6.0 * t, sin(t * PI) * 1.1 + sin(t * 7.0) * 0.18))
	var sombra := PackedVector2Array()
	for q in hoja:
		sombra.append(q + Vector2(0.4, 0.5))
	draw_colored_polygon(sombra, Color(0, 0, 0, 0.18))
	draw_colored_polygon(hoja, Color(0.3, 0.25, 0.12))
	draw_line(Vector2(-3.0, 0), Vector2(3.0, 0), Color(0.5, 0.42, 0.22, 0.8), 0.3)
	draw_line(Vector2(-3.0, 0), Vector2(-4.0, 0.4), Color(0.3, 0.25, 0.12), 0.4)   # el cabito
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## El boleto de colectivo: un papelito rosado de la línea 18, pegado con cinta adhesiva, con los días del mes impresos en
## una tira y uno picado (el 26). De lejos, un boleto; de cerca, se lee qué día.
func _boleto(px: Rect2) -> void:
	var w := px.size.x * 0.62
	var h := w * 0.5
	var c := Vector2(px.position.x + w * 0.5, px.position.y + 6.0 + h * 0.5)
	draw_set_transform(c, -0.03, Vector2.ONE)
	var r := Rect2(-w / 2.0, -h / 2.0, w, h)
	draw_rect(Rect2(r.position + Vector2(1.2, 1.6), r.size), Color(0, 0, 0, 0.16))
	draw_rect(r, Color("efc9c4"))
	draw_rect(r.grow(-1.5), Color(0.55, 0.2, 0.2, 0.4), false, 0.5)
	var f: Font = Estilo.fuente(Estilo.F_MAQUINA)
	var tinta := Color(0.45, 0.12, 0.14, 0.85)
	if f:
		draw_string(f, Vector2(r.position.x, r.position.y + 8.0), tr("LÍNEA 18"), HORIZONTAL_ALIGNMENT_CENTER, w, 7, tinta)
		draw_string(f, Vector2(r.position.x, r.position.y + 13.0), tr("BOLETO $ 150"), HORIZONTAL_ALIGNMENT_CENTER, w, 4, tinta)
		# la tira de los días (los últimos de junio); el picado deja un agujero redondo en el 26
		var dias := [22, 23, 24, 25, 26, 27, 28, 29, 30]
		var paso := (w - 6.0) / dias.size()
		for i in dias.size():
			var x := r.position.x + 3.0 + paso * (i + 0.5)
			var y := r.end.y - 4.0
			draw_string(f, Vector2(x - paso / 2.0, y), str(dias[i]), HORIZONTAL_ALIGNMENT_CENTER, paso, 3, tinta)
			if dias[i] == 26:
				var hoyo := Vector2(x, y - 4.2)
				draw_circle(hoyo + Vector2(0.3, 0.4), 1.5, Color(0, 0, 0, 0.25))
				draw_circle(hoyo, 1.4, Color("ece3c6"))   # se ve la hoja de abajo
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# (26-oct, Esteban: «reemplaza el clip por una cinta adhesiva») un trozo de cinta translúcida sobre el canto de arriba, con los
	# extremos cortados en diente y su brillo en el borde
	draw_set_transform(c + Vector2(w * 0.04, -h * 0.5 - 1.6), 0.09, Vector2.ONE)
	var cinta := Rect2(-w * 0.19, -3.4, w * 0.38, 6.8)
	draw_rect(Rect2(cinta.position + Vector2(0.5, 0.9), cinta.size), Color(0, 0, 0, 0.1))
	draw_rect(cinta, Color(0.93, 0.89, 0.72, 0.58))
	draw_line(cinta.position, Vector2(cinta.end.x, cinta.position.y), Color(1, 0.98, 0.88, 0.55), 0.5)
	draw_line(Vector2(cinta.position.x, cinta.end.y), cinta.end, Color(0.55, 0.48, 0.3, 0.3), 0.5)
	for lado in [cinta.position.x, cinta.end.x]:
		for i in 4:
			var y := cinta.position.y + cinta.size.y * (i + 0.5) / 4.0
			draw_line(Vector2(lado, y - 0.9), Vector2(lado + (0.9 if lado < 0.0 else -0.9), y), Color(0.85, 0.82, 0.7, 0.8), 0.9)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## El giro postal: un formulario verde claro del Correo, con el monto y, en la línea de abajo, a nombre de quién (la
## letra chica: de cerca).
func _giro(px: Rect2, dicho: String) -> void:
	var w := px.size.x * 0.94
	var h := w * 0.4
	var c := Vector2(px.position.x + w * 0.5, px.position.y + 6.0 + h * 0.5)
	draw_set_transform(c, -0.02, Vector2.ONE)
	var r := Rect2(-w / 2.0, -h / 2.0, w, h)
	draw_rect(Rect2(r.position + Vector2(1.2, 1.6), r.size), Color(0, 0, 0, 0.16))
	draw_rect(r, Color("d9e6cf"))
	draw_rect(r.grow(-1.5), Color(0.2, 0.4, 0.25, 0.45), false, 0.5)
	var f: Font = Estilo.fuente(Estilo.F_MAQUINA)
	var tinta := Color(0.15, 0.32, 0.2, 0.9)
	if f:
		draw_string(f, Vector2(r.position.x + 4.0, r.position.y + 7.0), tr("CORREOS DE CHILE"), HORIZONTAL_ALIGNMENT_LEFT, w - 8.0, 3, tinta)
		draw_string(f, Vector2(r.position.x + 4.0, r.position.y + 7.0), tr("GIRO POSTAL"), HORIZONTAL_ALIGNMENT_RIGHT, w - 8.0, 5, tinta)
		draw_string(f, Vector2(r.position.x + 4.0, r.position.y + 18.0), "$ 8.400", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.12, 0.12, 0.16, 0.9))
		draw_line(Vector2(r.position.x + 4.0, r.end.y - 4.0), Vector2(r.end.x - 4.0, r.end.y - 4.0), Color(tinta, 0.4), 0.4)
	var fm: Font = Estilo.fuente(Estilo.F_ELISEO)
	if fm and dicho != "":   # a mano, chico, sobre la línea
		draw_string(fm, Vector2(r.position.x + 4.0, r.end.y - 5.0), dicho, HORIZONTAL_ALIGNMENT_LEFT, w - 8.0, 4, Color(0.2, 0.2, 0.3, 0.85))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## El clip que prende el papel a la hoja (por arriba): el mismo clip pintado de Recuerdos y de la foto
## (`herramientas/pintar_clip.py`), con su borde en `p`. (20-oct, Esteban: «reemplazar el clip por el que ya tenemos»)
func _clip(p: Vector2) -> void:
	var atras := Estilo.objeto("clip_atras")
	var frente := Estilo.objeto("clip_frente")
	if atras == null or frente == null:
		return
	const ESC := 0.62
	var tam := Vector2(14, 38) * ESC
	var r := Rect2(p + Vector2(-7.0, -9.0) * ESC, tam)
	draw_texture_rect(atras, r, false)
	draw_texture_rect(frente, Rect2(r.position + Vector2(-0.6, 0.7), tam), false, Color(0, 0, 0, 0.3))   # su sombra
	draw_texture_rect(frente, r, false)


## (D9, playtest 14-oct) El sobre chico que venía adentro de la carta de Eliseo: amarillento, cerrado con una tira de
## cinta de embalaje, con «Para la Rosa» en su letra de imprenta apretada. Abajo a la derecha de la hoja, al lado de
## la firma (sin tapar nada), un poco torcido, como si se hubiera deslizado al desdoblarla.
func _sobrecito(px: Rect2) -> void:
	var w := minf(px.size.x * 0.85, 80.0)
	var h := w * 0.58
	var c := px.position + Vector2(px.size.x * 0.52, px.size.y * 0.5)
	draw_set_transform(c, 0.09, Vector2.ONE)
	var r := Rect2(-w / 2.0, -h / 2.0, w, h)
	draw_rect(Rect2(r.position + Vector2(1.5, 2.2), r.size), Color(0, 0, 0, 0.2))
	draw_rect(r, Color("e8d7a8"))
	draw_rect(r, Color(0.5, 0.4, 0.22, 0.4), false, 0.6)
	# la solapa, cerrada (de frente se adivina por el papel que se trasluce), y la cinta que la sella
	draw_polyline(PackedVector2Array([r.position, Vector2(0, -h * 0.05), Vector2(r.end.x, r.position.y)]), Color(0.5, 0.4, 0.22, 0.22), 0.6, true)
	draw_rect(Rect2(-w * 0.18, -h / 2.0 - 2.0, w * 0.36, 6.0), Color(0.93, 0.86, 0.6, 0.55))
	draw_line(Vector2(-w * 0.18, -h / 2.0 - 1.4), Vector2(w * 0.18, -h / 2.0 - 1.4), Color(1, 1, 1, 0.35), 0.6)
	var f: Font = Estilo.fuente(Estilo.F_IMPRENTA)
	if f:
		draw_string(f, Vector2(-w / 2.0, h * 0.18), tr("Para la Rosa"), HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color(0.13, 0.12, 0.14, 0.9))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
