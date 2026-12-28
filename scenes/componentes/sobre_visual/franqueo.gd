extends "res://scenes/componentes/sobre_visual/marcas.gd"
## SOBRE_VISUAL, capa 3: el franqueo: estampillas con su motivo, timbres de goma y de rezago, matasellos.

## Las estampillas y timbres, ilustrados (Esteban, 18-oct): un PNG por cada tipo, con su lienzo cuadrado y su margen
## transparente (el lado más largo del dibujo mide 0,875 del lienzo). Se dibujan sin deformar, centrados donde iba la estampilla
## de antes; la bolsita de la Pincoya, su hilo y la cinta de «dos de cincuenta» son parte del dibujo (no se recortan).
const ESTAMPILLAS_PNG := {
	"motivo_retrato": "retrato", "motivo_velero": "velero", "motivo_volcan": "volcan", "motivo_moai": "moai",
	"motivo_condor": "condor", "motivo_faro": "de_1979", "motivo_copihue": "copihue", "dibujada_a_lapiz": "lapiz", "sello_de_goma_radio": "radio_aurora",
	"de_1979": "de_1979", "autoadhesivo_de_un_avion": "avion", "sello_OFICIO_N_218/96": "franquicia",
	"pegada_con_un_hilito_de_lana_azul": "linaza", "franqueo_pagado": "franqueo_pagado",
	"dos_estampillas_de_cincuenta": "dos_de_cincuenta", "pegada_un_poco_torcida": "torcida",
}
## Los que el correo NO timbra (sin matasellos): el lápiz, los timbres de goma y el franqueo de empresa.
const SIN_MATASELLOS := ["dibujada_a_lapiz", "sello_de_goma_radio", "sello_OFICIO_N_218/96", "franqueo_pagado"]
const LIENZO := 0.875
const ESCALA_SOBRE := 1.3   # cuánto más grande que el hueco de antes se dibuja la estampilla ilustrada en el sobre
const Cromo := preload("res://scenes/componentes/cromo.gd")
## Solo en el álbum: hacia dónde se inclina la estampilla (el cursor la mira), de -1 a 1 en cada eje. En un sobre, siempre cero.
var inclinacion := Vector2.ZERO
## En el álbum la estampilla se ve ENTERA (con la bolsita de la Pincoya, que sobresale), sin igualar el tamaño del cuerpo.
var entera := false
## Solo en el álbum: cuánto se agranda la estampilla al pasar el cursor (se dibuja más grande, no se escala el nodo).
var ampliar := 1.0
## Cuando el dibujo trae algo fuera de la estampilla, dónde está el centro de su cuerpo (en el lienzo, de 0 a 1) y cuánto
## hay que agrandarlo para que mida lo mismo que las demás (cuerpo medido en el PNG: 416×492 de 534×671).
const CUERPO := {
	"pegada_con_un_hilito_de_lana_azul": {"centro": Vector2(0.3965, 0.3828), "escala": 1.364},
}


## El id con que se colecciona la estampilla de este sobre (el mismo de `estampilla_de`).
func id_de_estampilla() -> String:
	return tipo_estampilla if tipo_estampilla != "" else "motivo_" + str(MOTIVOS[(_semilla / 3) % MOTIVOS.size()])


func tiene_png() -> bool:
	return tipo_estampilla != "sin_estampilla" and ESTAMPILLAS_PNG.has(id_de_estampilla())


## Dibuja la estampilla ilustrada centrada en `r` (el hueco de siempre: 17×21 unidades): el lado más largo del dibujo mide
## como el alto del hueco. Con una sombra corta, pegada al papel.
func _estampilla_png(r: Rect2, k: float) -> void:
	var tex: Texture2D = _texs.get(id_de_estampilla())
	if tex == null:
		return
	# el lado más largo del cuerpo de TODAS las estampillas mide lo mismo (1,3 veces el hueco de antes: así se reconoce
	# el dibujo). Algunas traen algo más (la bolsita de la Pincoya): su cuerpo se centra y se escala aparte.
	var cuerpo: Dictionary = {} if entera else CUERPO.get(id_de_estampilla(), {})
	var lado := r.size.y * ESCALA_SOBRE / LIENZO * float(cuerpo.get("escala", 1.0)) * ampliar
	var centro: Vector2 = cuerpo.get("centro", Vector2(0.5, 0.5))
	var caja := Rect2(r.get_center() - centro * lado, Vector2(lado, lado))
	Cromo.textura(self, tex, caja, inclinacion, Vector2(0.5, 0.8) * k)   # (con su sombra corta; inclinada si es la del álbum bajo el cursor)


## Los dibujos ya cargados (id → textura). Se cargan al asignar el tipo de estampilla, nunca dentro del `_draw`: una
## textura que se carga por primera vez DENTRO del dibujo sale en blanco (se comprobó con las estampillas y con la chinche).
static var _texs: Dictionary = {}


func _al_cambiar_estampilla() -> void:
	if tipo_estampilla == "sin_estampilla":
		return
	var id := id_de_estampilla()
	if ESTAMPILLAS_PNG.has(id) and not _texs.has(id):
		_texs[id] = load("res://art/estampillas/%s.png" % ESTAMPILLAS_PNG[id])


## Lo que va pegado en la esquina (la estampilla o el timbre que la reemplaza), en `r`. Devuelve true si es algo que
## el correo timbra (lleva matasellos). Separado del sobre para dibujar cada estampilla sola en el álbum.
## `adorno`: lo que va cosido encima (la lana de Hortensia); el sobre lo pone aparte, sobre el matasellos.
func dibujar_pegado(r: Rect2, k: float, _adorno: bool = true) -> bool:
	if tipo_estampilla == "sin_estampilla" or not tiene_png():   # nunca se mandó: ni estampilla ni matasellos
		return false
	_estampilla_png(r, k)
	return not (tipo_estampilla in SIN_MATASELLOS)


## La estampilla de una carta como coleccionable: su tipo especial (la de 1979, la del avión, la de goma de la
## radio…) o, si es una común, su motivo («motivo_condor»). "" = nada que coleccionar (sin estampilla).
static func estampilla_de(c: Dictionary) -> String:
	var te := str(c.get("sobre", {}).get("estampilla", "")).get_slice(" ", 0)
	if te == "sin_estampilla":
		return ""
	if te != "":
		return te
	return "motivo_" + str(MOTIVOS[(absi(hash(str(c.get("id", "")))) / 3) % MOTIVOS.size()])


## El timbre violeta de NO ENTREGADA, abajo a la derecha, con los motivos y el que corresponde marcado con una cruz a
## lápiz y las iniciales del cartero de la ruta. Torcido y cargado de un lado, como se timbra con apuro.
func _timbre_rezago(w: float, h: float, k: float) -> void:
	if motivo_rezago == "" or dorso:
		return
	var violeta := Color(0.38, 0.2, 0.52, 0.66)
	var r := Rect2(w * 0.6, h * 0.52, w * 0.36, h * 0.4)
	draw_set_transform_matrix(_m * Transform2D(-0.07, r.get_center()))
	var q := Rect2(-r.size / 2.0, r.size)
	draw_rect(q, violeta, false, 1.0 * k)
	draw_rect(q.grow(-1.4 * k), Color(violeta.r, violeta.g, violeta.b, 0.4), false, 0.5 * k)
	var f: Font = Estilo.fuente(Estilo.F_MAQUINA)
	var marcado := MOTIVOS_REZAGO.find(motivo_rezago)
	if f:
		var tt := int(maxf(4.4 * k, 3.0))
		draw_string(f, Vector2(q.position.x, q.position.y + 5.6 * k), tr("NO ENTREGADA"), HORIZONTAL_ALIGNMENT_CENTER, q.size.x, int(tt * 0.82), violeta)
		draw_line(q.position + Vector2(2.0, 7.4) * k, Vector2(q.end.x - 2.0 * k, q.position.y + 7.4 * k), Color(violeta.r, violeta.g, violeta.b, 0.5), 0.5 * k)
		var tm := int(maxf(2.9 * k, 3.0))
		for i in MOTIVOS_REZAGO.size():
			var y := q.position.y + (10.6 + i * 4.3) * k
			var caja := Rect2(q.position.x + 2.2 * k, y - 2.6 * k, 2.6 * k, 2.6 * k)
			draw_rect(caja, violeta, false, 0.5 * k)
			draw_string(f, Vector2(caja.end.x + 1.4 * k, y), tr(MOTIVOS_REZAGO[i]), HORIZONTAL_ALIGNMENT_LEFT, q.size.x - 7.0 * k, tm, violeta)
			if i == marcado:   # la cruz a lápiz, que se sale de la cajita
				var grafito := Color(0.25, 0.25, 0.3, 0.85)
				draw_line(caja.position + Vector2(-0.6, -0.8) * k, caja.end + Vector2(0.8, 0.6) * k, grafito, 0.8 * k)
				draw_line(Vector2(caja.end.x + 0.6 * k, caja.position.y - 0.9 * k), Vector2(caja.position.x - 0.4 * k, caja.end.y + 0.7 * k), grafito, 0.8 * k)
		var fm: Font = Estilo.fuente(Estilo.F_MANO)
		if fm:   # las iniciales del cartero
			draw_string(fm, Vector2(q.end.x - 9.0 * k, q.end.y - 1.6 * k), "J.P.", HORIZONTAL_ALIGNMENT_LEFT, -1, int(maxf(4.0 * k, 3.0)), Color(0.25, 0.25, 0.3, 0.8))
	draw_set_transform_matrix(_m)


func _matasellos(pm: Vector2, k: float) -> void:
	var ciudad := ""
	var fecha := ""
	if matasellos != "":
		var partes := matasellos.split(" ", false)
		var i := 0
		var nombre: Array = []
		while i < partes.size() and not partes[i].is_valid_int() and not partes[i] in ["ENE", "FEB", "MAR", "ABR", "MAY", "JUN", "JUL", "AGO", "SEP", "OCT", "NOV", "DIC"]:
			nombre.append(partes[i])
			i += 1
		ciudad = " ".join(nombre)
		fecha = " ".join(partes.slice(i))
	var of: Dictionary = OFICINAS.get(ciudad, {"forma": "aro", "emblema": "corneta"})
	if ciudad == "":
		ciudad = tr("CORREOS DE CHILE")   # (las viejas que no dicen de dónde: el fechador genérico)
	var tinta_m := Color(0.16, 0.14, 0.12, 0.46)
	if str(of.get("tinta", "")) == "violeta":
		tinta_m = Color(0.32, 0.18, 0.42, 0.5)
	var f: Font = Estilo.fuente(Estilo.F_MAQUINA)
	var forma := str(of["forma"])
	var r := 9.5 * k
	var trozos := fecha.split(" ", false)
	var l1 := " ".join(trozos.slice(0, 2)) if trozos.size() >= 2 else fecha
	var l2 := " ".join(trozos.slice(2)) if trozos.size() > 2 else ""
	var tf := int(maxf(2.5 * k, 3.0))
	if forma == "maquina":   # el fechador de máquina: un recuadro con la ciudad y la fecha, y banderas de ondas largas
		var caja := Rect2(pm - Vector2(r * 1.15, r * 0.8), Vector2(r * 2.3, r * 1.6))
		draw_rect(caja, tinta_m, false, 0.9 * k)
		draw_rect(caja.grow(-1.2 * k), Color(tinta_m.r, tinta_m.g, tinta_m.b, tinta_m.a * 0.5), false, 0.5 * k)
		if f:
			draw_string(f, Vector2(caja.position.x, caja.position.y + 3.6 * k), ciudad, HORIZONTAL_ALIGNMENT_CENTER, caja.size.x, int(maxf(2.9 * k, 3.0)), tinta_m)
			draw_string(f, Vector2(caja.position.x, caja.end.y - 1.8 * k), (l1 + " " + l2).strip_edges(), HORIZONTAL_ALIGNMENT_CENTER, caja.size.x, tf, tinta_m)
		_emblema(str(of["emblema"]), caja.get_center() + Vector2(0, 0.2 * k), r * 0.42, tinta_m, k)
		for j in 5:   # las banderas: ondas largas y parejas, a la derecha (cruzan la estampilla)
			var pts := PackedVector2Array()
			for i2 in 16:
				pts.append(Vector2(caja.end.x + 1.0 * k + i2 * 2.2 * k, caja.position.y + 1.5 * k + j * (caja.size.y - 3.0 * k) / 4.0 + sin(i2 * 0.9 + j * 0.4) * 1.0 * k))
			draw_polyline(pts, Color(tinta_m.r, tinta_m.g, tinta_m.b, tinta_m.a * (1.0 - j * 0.08)), 0.8 * k)
		return
	# el marco: aro doble, octógono (las oficinas mineras) o aro de puntos (las de pueblo)
	match forma:
		"octogono":
			for rr in [r, r * 0.64]:
				var pts := PackedVector2Array()
				for i2 in 9:
					var ang := PI / 8.0 + i2 * TAU / 8.0
					pts.append(pm + Vector2.from_angle(ang) * rr / cos(PI / 8.0) * 0.96)
				draw_polyline(pts, tinta_m, (0.7 if rr == r else 0.5) * k, true)
		"puntos":
			for i2 in 28:
				draw_circle(pm + Vector2.from_angle(i2 * TAU / 28.0) * r, 0.5 * k, tinta_m)
			_aro_tinta(pm, r * 0.64, tinta_m, 0.45 * k, k, 2)
		_:
			_aro_tinta(pm, r, tinta_m, 0.6 * k, k, 1)
			_aro_tinta(pm, r * 0.64, tinta_m, 0.45 * k, k, 2)
	if f:
		var tam := int(maxf(2.7 * k, 3.0))
		# (playtest 15-oct) si la lupa tiene que leer la ciudad, a simple vista va corrida (se ve que hay letras, no
		# cuáles) y la nítida la dibuja la capa que solo ve el cristal, en el mismo aro
		var a_lupa := marcas.any(func(mk): return "matasellos" in str(mk.get("zona", "")))
		if a_lupa:
			for d in [Vector2(0.7, 0.4), Vector2(-0.6, 0.5), Vector2(0.2, -0.6), Vector2(0.9, -0.2)]:
				_texto_en_aro(f, pm + d * k, r * 0.82, ciudad, -PI / 2.0, tam, Color(tinta_m, tinta_m.a * 0.28), false)
			_oculto_aro = {"pos": pm, "r": r * 0.82, "texto": ciudad, "tam": tam, "tinta": Color(tinta_m, minf(tinta_m.a * 1.6, 0.85)), "fuente": f}
		else:
			_oculto_aro = {}
			_texto_en_aro(f, pm, r * 0.82, ciudad, -PI / 2.0, tam, tinta_m, false)
		if _capa_oculto:
			_capa_oculto.queue_redraw()
		# (18-oct) el fechador genérico ya dice «CORREOS DE CHILE» arriba: abajo va el pueblo, no «CHILE» otra vez
		if ciudad == "CORREOS DE CHILE":
			_texto_en_aro(f, pm, r * 0.82, tr("V. LAS GOLONDRINAS"), PI / 2.0, int(maxf(2.1 * k, 2.0)), tinta_m, true)
		else:
			_texto_en_aro(f, pm, r * 0.82, tr("CHILE"), PI / 2.0, tam, tinta_m, true)
		# al centro: el emblema arriba y la fecha abajo, chica
		# (18-oct) el emblema va EXACTAMENTE en el centro del aro interno; la fecha, abajo, más chica
		_emblema(str(of["emblema"]), pm, r * 0.27, tinta_m, k)
		draw_string(f, pm + Vector2(-r, 4.0 * k), l1, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(maxf(2.3 * k, 2.5)), tinta_m)
		if l2 != "":
			draw_string(f, pm + Vector2(-r, 5.9 * k), l2, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(maxf(1.9 * k, 2.0)), tinta_m)
	for j in 4:   # las ondas: cada una con su propio vaivén, que se gastan hacia la punta y se cortan donde la goma no alcanzó
		var pts: Array = []
		var fase := _ruido(j * 7 + 3) * TAU
		var amp := (0.9 + _ruido(j * 7 + 4) * 0.9) * k
		var largo := 9 + int(_ruido(j * 7 + 5) * 4.0)
		for i2 in largo:
			var t := float(i2) / float(largo - 1)
			pts.append(Vector2(pm.x + r * 1.1 + i2 * 2.5 * k,
				pm.y - 6.0 * k + j * 4.0 * k + sin(t * 4.2 + fase) * amp + (t * (_ruido(j * 7 + 6) - 0.5) * 2.4 * k)))
		_trazo_tinta(pts, tinta_m, (0.5 - j * 0.03) * k, k, j * 11)


## Un número «al azar» pero siempre el mismo para este sobre (de 0 a 1): la tinta no cambia entre cuadros.
func _ruido(i: int) -> float:
	return fposmod(sin(float(i + _semilla) * 12.9898) * 43758.5453, 1.0)


## Un trazo de tinta de goma: tramos cortos con el grosor y la fuerza algo distintos, que se aflojan hacia el final y a
## veces casi se pierden (la plancha no apoya parejo). `pts` son los puntos del recorrido.
func _trazo_tinta(pts: Array, col: Color, ancho: float, k: float, sem: int) -> void:
	var n := pts.size()
	var cols := PackedColorArray()
	for i in n:
		var t := float(i) / float(maxi(n - 1, 1))
		cols.append(Color(col.r, col.g, col.b, col.a * lerpf(1.0, 0.3, t * t) * (0.85 + 0.15 * sin(float(i) * 1.3 + sem))))
	draw_polyline_colors(PackedVector2Array(pts), cols, maxf(ancho, 0.4 * k), true)   # (una sola polilínea: sin cortes ni marcas en las uniones)


## Un aro de fechador: casi redondo, pero con el radio y la fuerza de la tinta algo irregulares (más cargado de un lado).
func _aro_tinta(c: Vector2, rad: float, col: Color, ancho: float, k: float, sem: int) -> void:
	var pasos := 72
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var carga := _ruido(sem * 13) * TAU
	for i in pasos:
		var a := float(i) / float(pasos) * TAU
		pts.append(c + Vector2.from_angle(a) * (rad + sin(a * 2.0 + sem) * 0.09 * k))
		cols.append(Color(col.r, col.g, col.b, col.a * (0.8 + 0.2 * cos(a - carga))))
	draw_polyline_colors(pts, cols, ancho, true)   # (una sola polilínea, suave)


## El emblema de cada oficina, en la tinta del fechador: líneas y siluetas chicas que se reconocen por la forma.
func _emblema(cual: String, c: Vector2, s: float, col: Color, k: float) -> void:
	var lw := maxf(0.55 * k, 0.6)
	match cual:
		"ancla":
			draw_line(c + Vector2(0, -s), c + Vector2(0, s * 0.8), col, lw)
			draw_line(c + Vector2(-s * 0.45, -s * 0.55), c + Vector2(s * 0.45, -s * 0.55), col, lw)
			draw_arc(c + Vector2(0, s * 0.1), s * 0.7, PI * 0.15, PI * 0.85, 10, col, lw)
			draw_circle(c + Vector2(0, -s * 1.05), s * 0.18, col)
		"pez":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s, 0), c + Vector2(-s * 0.2, -s * 0.5), c + Vector2(s * 0.6, 0), c + Vector2(-s * 0.2, s * 0.5)]), col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.5, 0), c + Vector2(s * 1.05, -s * 0.45), c + Vector2(s * 1.05, s * 0.45)]), col)
		"pico":   # pico y pala cruzados
			draw_line(c + Vector2(-s * 0.8, s * 0.8), c + Vector2(s * 0.8, -s * 0.8), col, lw)
			draw_line(c + Vector2(s * 0.8, s * 0.8), c + Vector2(-s * 0.8, -s * 0.8), col, lw)
			draw_arc(c + Vector2(s * 0.8, -s * 0.8), s * 0.55, PI * 0.7, PI * 1.8, 8, col, lw)
			draw_rect(Rect2(c + Vector2(-s * 1.05, -s * 1.05), Vector2(s * 0.5, s * 0.4)), col)
		"castillete":   # la torre de la mina: dos patas, la rueda arriba
			draw_line(c + Vector2(-s * 0.7, s), c + Vector2(0, -s * 0.6), col, lw)
			draw_line(c + Vector2(s * 0.7, s), c + Vector2(0, -s * 0.6), col, lw)
			draw_line(c + Vector2(-s * 0.35, s * 0.2), c + Vector2(s * 0.35, s * 0.2), col, lw * 0.8)
			draw_arc(c + Vector2(0, -s * 0.75), s * 0.35, 0.0, TAU, 10, col, lw)
		"puente":   # el puente sobre el Biobío: el tablero con sus arcos
			draw_line(c + Vector2(-s * 1.1, -s * 0.2), c + Vector2(s * 1.1, -s * 0.2), col, lw)
			for i in 3:
				draw_arc(c + Vector2(-s * 0.7 + i * s * 0.7, s * 0.5), s * 0.35, PI, TAU, 8, col, lw * 0.8)
		"estrella":
			var pts := PackedVector2Array()
			for i in 10:
				pts.append(c + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (s if i % 2 == 0 else s * 0.42))
			draw_colored_polygon(pts, col)
		"araucaria":   # el tronco y las ramas en pisos, como un paraguas
			draw_line(c + Vector2(0, s), c + Vector2(0, -s * 0.6), col, lw)
			for i in 3:
				var y := -s * 0.6 + i * s * 0.45
				var a := s * (0.45 + i * 0.25)
				draw_arc(c + Vector2(0, y + s * 0.35), a, PI * 1.15, PI * 1.85, 8, col, lw)
		"volcan":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s, s * 0.7), c + Vector2(-s * 0.2, -s * 0.6), c + Vector2(s * 0.2, -s * 0.6), c + Vector2(s, s * 0.7)]), col)
			draw_circle(c + Vector2(s * 0.2, -s * 1.0), s * 0.22, Color(col.r, col.g, col.b, col.a * 0.6))
		"faro":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.35, s), c + Vector2(-s * 0.2, -s * 0.5), c + Vector2(s * 0.2, -s * 0.5), c + Vector2(s * 0.35, s)]), col)
			draw_line(c + Vector2(-s * 0.9, -s * 0.8), c + Vector2(-s * 0.35, -s * 0.65), col, lw * 0.7)
			draw_line(c + Vector2(s * 0.9, -s * 0.8), c + Vector2(s * 0.35, -s * 0.65), col, lw * 0.7)
		"portada":   # La Portada de Antofagasta: el arco de roca en el mar
			draw_arc(c + Vector2(0, s * 0.6), s * 0.85, PI, TAU, 12, col, lw * 1.6)
			draw_line(c + Vector2(-s * 1.1, s * 0.75), c + Vector2(s * 1.1, s * 0.75), col, lw * 0.7)
		"barco":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s, s * 0.2), c + Vector2(s, s * 0.2), c + Vector2(s * 0.7, s * 0.6), c + Vector2(-s * 0.7, s * 0.6)]), col)
			draw_line(c + Vector2(0, s * 0.2), c + Vector2(0, -s), col, lw)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0.4 * k, -s), c + Vector2(s * 0.7, s * 0.05), c + Vector2(0.4 * k, s * 0.05)]), col)
		"racimo":   # un racimo de uva (el valle central)
			for q in [Vector2(-0.4, -0.3), Vector2(0.0, -0.3), Vector2(0.4, -0.3), Vector2(-0.2, 0.1), Vector2(0.2, 0.1), Vector2(0.0, 0.5)]:
				draw_circle(c + q * s * 1.2, s * 0.26, col)
			draw_line(c + Vector2(0, -s * 0.65), c + Vector2(s * 0.3, -s * 1.0), col, lw)
		_:         # (18-oct) un sobrecito centrado: el contorno de una vez y la solapa SIN tocarlo (nada se pisa, nada se oscurece)
			var g := maxf(lw * 0.55, 0.4)
			var h := s * 0.7
			draw_polyline(PackedVector2Array([c + Vector2(-s, 0), c + Vector2(-s, -h), c + Vector2(s, -h), c + Vector2(s, h), c + Vector2(-s, h), c + Vector2(-s, 0)]), col, g, true)
			draw_polyline(PackedVector2Array([c + Vector2(-s + g * 1.6, -h + g * 1.6), c + Vector2(0, h * 0.05), c + Vector2(s - g * 1.6, -h + g * 1.6)]), col, g, true)


## Letras repartidas por un arco, cada una girada hacia afuera (arriba se leen de izquierda a derecha por
## fuera; abajo, `abajo` = por dentro, para que también se lean derechas).
func _texto_en_aro(f: Font, c: Vector2, r: float, txt: String, centro: float, tam: int, col: Color, abajo: bool) -> void:
	var paso := (tam * 0.62) / r
	var n := txt.length()
	paso = minf(paso, PI * 0.95 / maxf(n, 1))
	for i in n:
		var a := centro + (i - (n - 1) / 2.0) * paso * (-1.0 if abajo else 1.0)
		var pos := c + Vector2.from_angle(a) * r
		var giro := a + (PI / 2.0 if not abajo else -PI / 2.0)
		draw_set_transform_matrix(_m_actual() * Transform2D(giro, pos))
		var ch := txt.substr(i, 1)
		var wch := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		draw_string(f, Vector2(-wch / 2.0, tam * 0.35), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, col)
	draw_set_transform_matrix(_m_actual())

