extends "res://scenes/componentes/boton_objeto/utiles.gd"
## BOTON_OBJETO, capa 3: los objetos de la derecha del escritorio: libreta, mapa, guía, lata, radio, té y campana.

## La lata de galletas de los recuerdos (pintada con herramientas/pintar_recuerdos.py), con su cinta. Viva: la tapa
## se levanta y se ladea, y se ve adentro (la sombra y la esquina de un papel).
func _lata(d: Vector2) -> void:
	var cuerpo := Estilo.objeto("lata_cuerpo")
	var tapa := Estilo.objeto("lata_tapa")
	if cuerpo and tapa:
		var tam_p := Vector2(cuerpo.get_width(), cuerpo.get_height()) / 2.0
		var o := Vector2((size.x - tam_p.x) / 2.0, size.y - tam_p.y - 4.0) + d
		draw_texture_rect(cuerpo, Rect2(o, tam_p), false)
		var a := _vivo()
		if a > 0.01:   # la sombra de la tapa sobre la boca abierta
			draw_set_transform(o + Vector2(tam_p.x * 0.5 + 1.5, tam_p.y * 0.42), 0.0, Vector2(1.0, 0.45))
			draw_circle(Vector2.ZERO, 20.0, Color(0, 0, 0, 0.18 * minf(a, 1.0)))
		var giro := -0.22 * a
		var centro := o + Vector2(tam_p.x * 0.5, tam_p.y * 0.4)
		draw_set_transform(centro + Vector2(-17.0 * a, -11.0 * a), giro, Vector2.ONE)   # se levanta por un lado: se ve adentro
		draw_texture_rect(tapa, Rect2(o - centro, tam_p), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_rotulo(text)
		return
	var t := Estilo.objeto("lata")
	if t:
		var tam := Vector2(t.get_width(), t.get_height()) / 2.0
		draw_texture_rect(t, Rect2(Vector2((size.x - tam.x) / 2.0, size.y - tam.y - 6.0) + d, tam), false)
	else:
		_laton(d)
	_rotulo(text)


## La libreta de Eliseo, cerrada sobre la mesa y un poco girada: tapa dura de cuero gastado con su grosor de páginas,
## esquineros de latón y una etiqueta de papel con "Ruta 14" escrita a mano. El lápiz descansa AL LADO, sobre la mesa
## (Esteban: encima de la tapa parecía un sticker y se iba con ella al abrirla).
## Viva: la tapa gira sobre el lomo como una tapa dura de verdad. Vista desde arriba (con la mesa un poco inclinada
## hacia quien mira), el borde libre se acorta y se levanta hacia la cámara; se ve el canto del cartón, la primera
## hoja aparece debajo y la tapa le hace sombra.
func _libreta(d: Vector2) -> void:
	if _icono_pintado("libreta", d):
		return
	var c := Vector2(size.x / 2.0 - 7.0, 24.0)
	# (el lápiz, al lado: es un nodo hijo, el mismo lápiz de la interfaz; ver _ready)
	# la libreta
	draw_set_transform(c, -0.10, Vector2.ONE)
	_sombra(PackedVector2Array([Vector2(-22, -19), Vector2(25, -15), Vector2(25, 21), Vector2(-19, 21)]), Vector2.ZERO)
	var base := Transform2D(-0.10, c + d)
	draw_set_transform_matrix(base)
	# el canto de las hojas (grosor) y la tapa: los mismos dibujos del traslado (Traslado.canto_libreta / tapa_libreta)
	Traslado.canto_libreta(self, 44.0, 38.0, 1.0)
	var a := _vivo()
	var ang := deg_to_rad(40.0) * clampf(a, 0.0, 1.15)
	var co := cos(ang)
	var si := sin(ang)
	const INCLINA := 0.32   # cuánto sube en pantalla lo que se levanta hacia la cámara
	if a > 0.01:
		# la primera hoja, debajo de la tapa (Esteban: «se ve como una hoja separada, toda iluminada»): está
		# bajo la tapa levantada, así que va en penumbra; le llega algo de luz solo por la abertura, a la derecha
		# (Esteban: «sigue teniendo luz donde no debería, una línea que conecta con el borde de la tapa»):
		# antes la luz crecía hacia la derecha en TODA la hoja, así que la franja que deja ver la tapa al subir (abajo,
		# entre el lomo y su borde) quedaba clara y se cortaba en seco en el borde. Ahora: todo lo que está debajo de
		# la tapa va en penumbra pareja, y solo lo de afuera de su borde recibe la luz de la abertura.
		var abierto := clampf(si / sin(deg_to_rad(40.0)), 0.0, 1.0)
		var hondo := Color("7a6748").lerp(Color("9a8664"), abierto * 0.5)   # (penumbra, no negro)
		var orilla_luz := Color("8f7a58").lerp(Color("cdbf98"), abierto)
		var borde_hoja := -22.0 + 44.0 * co
		_poli([Vector2(-21, -18), Vector2(borde_hoja, -18), Vector2(borde_hoja, 18.5), Vector2(-21, 18.5)], [hondo, hondo, hondo.darkened(0.08), hondo.darkened(0.08)])
		# afuera de la tapa: empieza tan oscuro como lo de abajo (la sombra que hace la tapa) y se aclara hacia el canto;
		# una sola transición, sin corte en el borde
		var media := hondo.lerp(orilla_luz, 0.55)
		var mitad := minf(borde_hoja + 1.5 + 4.0 * si, 21.5)
		_poli([Vector2(borde_hoja, -18), Vector2(mitad, -18), Vector2(mitad, 18.5), Vector2(borde_hoja, 18.5)], [hondo, media, media.darkened(0.1), hondo.darkened(0.08)])
		_poli([Vector2(mitad, -18), Vector2(22, -18), Vector2(22, 18.5), Vector2(mitad, 18.5)], [media, orilla_luz, orilla_luz.darkened(0.12), media.darkened(0.1)])
		for i in 5:   # el canto de las hojas, que asoma en la abertura
			draw_line(Vector2(21.4 - i * 0.7, -17.5), Vector2(21.4 - i * 0.7, 18), Color(0.3, 0.22, 0.12, 0.22), 0.5)
		# (la sombra de la tapa sobre la hoja ya va en el degradé de arriba)
	# la tapa: girada sobre el lomo (x = -22). Cada punto se acorta hacia el lomo y sube según cuánto se levantó.
	var tapa := base * Transform2D(Vector2(co, -INCLINA * si), Vector2(0, 1), Vector2(22.0 * co - 22.0, -22.0 * INCLINA * si))
	if a > 0.01:   # el canto del cartón en el borde libre (se ve al levantarse), en coordenadas de la libreta
		var giro := Transform2D(Vector2(co, -INCLINA * si), Vector2(0, 1), Vector2(22.0 * co - 22.0, -22.0 * INCLINA * si))
		var p0 := giro * Vector2(22, -19)
		var p1 := giro * Vector2(22, 19)
		_poli([p0, p1, p1 + Vector2(0.6, 1.6 * si), p0 + Vector2(0.6, 1.6 * si)], [Color("3a200c"), Color("2a1608"), Color("2a1608"), Color("3a200c")])
	draw_set_transform_matrix(tapa)
	Traslado.tapa_libreta(self, 44.0, 38.0, 0.12 * minf(a, 1.0))
	# la cinta marcapáginas, que asoma por abajo (de las hojas: no se mueve con la tapa)
	draw_set_transform_matrix(base)
	_poli([Vector2(-7, 19), Vector2(-4, 19), Vector2(-4, 26), Vector2(-5.5, 24), Vector2(-7, 26)], [Color("a02a2a"), Color("8a2020"), Color("8a2020"), Color("6a1818"), Color("8a2020")])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_rotulo(text.get_slice("\n", 0))


## El plano del barrio doblado en acordeón y entreabierto: cuatro paneles de papel que alternan luz y sombra según
## hacia dónde mira cada cara; lo impreso (calles, canal, plaza) sigue de un panel al otro; una chinche clavada.
## Viva (Esteban: «no se estira como lo haría un mapa de papel»): el papel no se estira; se ABRE. Cada
## panel mide lo mismo, pero al abrirse queda menos inclinado: se ve más ancho, las crestas de los dobleces bajan
## hacia la mesa y las caras se parecen más en luz. Lo impreso va pegado a cada panel (se ensancha con su panel).
func _mapa(d: Vector2) -> void:
	if _icono_pintado("mapa", d):
		return
	if foto_mapa != null:   # El mapa doblado con su portada, igual que cuando viaja al atril
		var tam := Traslado.tam_icono_mapa(float(foto_mapa.get_width()) / float(foto_mapa.get_height()))
		var c := Vector2(size.x / 2.0, 25.0)
		draw_set_transform(c, -0.06, Vector2.ONE)
		_sombra(PackedVector2Array([-tam / 2.0, Vector2(tam.x / 2.0, -tam.y / 2.0), tam / 2.0 + Vector2(2, 1), Vector2(-tam.x / 2.0, tam.y / 2.0)]), Vector2.ZERO, 0.3)
		Traslado._actual = Transform2D(-0.06, c + d)
		draw_set_transform_matrix(Traslado._actual)
		# al pasar el mouse, la portada se levanta apenas (un asomo de lo de adentro)
		# al pasar el mouse, la esquina se levanta más (como cuando uno lo va a tomar)
		var pw := tam.x
		Traslado.dibujar_mapa(self, foto_mapa, -tam / 2.0, pw, tam.y, 0.0, 0.0, 0.25 + 0.75 * clampf(_vivo(), 0.0, 1.0))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_rotulo(text.get_slice("\n", 0))
		return
	var c := Vector2(size.x / 2.0, 25.0)
	var a := _vivo()
	const PANEL := 15.9                           # el ancho de verdad de cada panel
	const INCLINA := 0.35                         # cuánto sube en pantalla lo que se levanta de la mesa
	var phi := deg_to_rad(lerpf(35.0, 13.0, clampf(a, 0.0, 1.15)))   # la inclinación de cada panel
	var ancho := PANEL * cos(phi)
	var cresta := PANEL * sin(phi) * INCLINA   # cuánto suben en pantalla los dobleces de arriba
	var total := ancho * 4.0
	var xs: Array = []
	var sube: Array = []
	for i in 5:
		xs.append(-total / 2.0 + i * ancho)
		sube.append(cresta if i % 2 == 1 else 0.0)
	draw_set_transform(c, -0.06, Vector2.ONE)
	_sombra(PackedVector2Array([Vector2(-total / 2.0, -17), Vector2(total / 2.0, -17), Vector2(total / 2.0, 17), Vector2(-total / 2.0, 17)]), Vector2.ZERO, 0.28)
	draw_set_transform(c + d, -0.06, Vector2.ONE)
	# una cara mira a la lámpara (izquierda) y la otra no; la diferencia baja al abrirse
	var contraste := sin(phi) / sin(deg_to_rad(35.0))
	for i in 4:
		var lado := 1.0 if i % 2 == 0 else -1.0
		var tono := 0.06 * contraste * lado
		var arriba_c := Color("e6d9b4").lightened(maxf(tono, 0.0)).darkened(maxf(-tono, 0.0) * 1.6)
		var abajo_c := Color("d8c99f").lightened(maxf(tono, 0.0)).darkened(maxf(-tono, 0.0) * 1.6)
		_poli([Vector2(xs[i], -17.0 - sube[i]), Vector2(xs[i + 1], -17.0 - sube[i + 1]), Vector2(xs[i + 1], 17.0 - sube[i + 1]), Vector2(xs[i], 17.0 - sube[i])],
			[arriba_c, arriba_c.darkened(0.03), abajo_c, abajo_c.darkened(0.03)])
		if i > 0:   # el doblez: una arista apenas marcada
			draw_line(Vector2(xs[i], -17.0 - sube[i]), Vector2(xs[i], 17.0 - sube[i]), Color(0.45, 0.35, 0.2, 0.12 + 0.12 * contraste), 0.6)
	var contorno := PackedVector2Array()
	for i in 5:
		contorno.append(Vector2(xs[i], -17.0 - sube[i]))
	for i in range(4, -1, -1):
		contorno.append(Vector2(xs[i], 17.0 - sube[i]))
	contorno.append(contorno[0])
	draw_polyline(contorno, Color(0.42, 0.33, 0.2, 0.28), 0.5, true)
	# del papel a la pantalla: u en [-26, 26] (el plano como si estuviera cerrado) → su panel y su lugar en él
	var en := func(u: float, v: float) -> Vector2:
		var t: float = clampf((u + 26.0) / 13.0, 0.0, 3.999)
		var i := int(t)
		var f: float = t - i
		var x: float = lerpf(xs[i], xs[i + 1], f)
		var y: float = v - lerpf(sube[i], sube[i + 1], f)
		return Vector2(x, y)
	var calle := Color("8a6a40")
	for v in [-6.0, 7.0]:
		var pts := PackedVector2Array()
		for k in 21:
			pts.append(en.call(-24.0 + k * 2.4, v))
		draw_polyline(pts, calle, 1.4)
	draw_polyline(PackedVector2Array([en.call(-4.0, -14.0), en.call(-4.0, 14.0)]), calle, 1.4)
	var canal := PackedVector2Array()
	for k in 9:
		canal.append(en.call(18.0 + sin(k * 1.3) * 1.2, -16.0 + k * 4.0))
	draw_polyline(canal, Color("5e8fbd"), 2.4)
	_poli([en.call(-22.0, 10.0), en.call(-10.0, 10.0), en.call(-10.0, 15.0), en.call(-22.0, 15.0)],
		[Color("a8c48a"), Color("98b47a"), Color("98b47a"), Color("a8c48a")])
	for p in [Vector2(-20, -11), Vector2(-14, -11), Vector2(-9, -11), Vector2(4, 0), Vector2(9, 0), Vector2(-20, 2)]:
		var q0: Vector2 = en.call(p.x, p.y)
		var q1: Vector2 = en.call(p.x + 2.6, p.y)
		draw_rect(Rect2(q0, Vector2(maxf(q1.x - q0.x, 1.5), 2.6)), Color("7a5a3a"))
	# la chinche
	var pa: Vector2 = en.call(7.0, -7.0)
	var ch := Estilo.objeto("chinche")
	if ch:
		var tc := ch.get_size() * 0.5 * 0.6
		draw_texture_rect(ch, Rect2(pa + Vector2(1.0, 3.0) - Vector2(7.0, 17.5) * 0.6, tc), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_rotulo(text.get_slice("\n", 0))


## La guía telefónica de 1979: un libro gordo, cerrado, en tapa amarilla. Se ve la tapa y, unido a
## ella, el canto de las páginas (a la derecha y abajo, en papel de diario con su rayado), el lomo
## redondeado a la izquierda y las esquinas un poco gastadas.
func _guia(d: Vector2) -> void:
	var c := Vector2(size.x / 2.0 - 2.0, 21.0)
	var g := 5.0     # el grosor del libro
	var base := PackedVector2Array([Vector2(-19, -20), Vector2(17 + g, -20 + g), Vector2(17 + g, 22 + g), Vector2(-19, 22 + g * 0.4)])
	draw_set_transform(c, 0.0, Vector2.ONE)
	_sombra(base, Vector2(0, 4))
	draw_set_transform(c + d, 0.0, Vector2.ONE)
	# el canto de las páginas, pegado a la tapa
	_poli([Vector2(17, -20), Vector2(17 + g, -20 + g * 0.6), Vector2(17 + g, 22 + g * 0.6), Vector2(17, 22)],
		[Color("eee4c4"), Color("cfc29a"), Color("b9ad86"), Color("ddd2ae")])
	_poli([Vector2(-17, 22), Vector2(17, 22), Vector2(17 + g, 22 + g * 0.6), Vector2(-17 + g, 22 + g * 0.6)],
		[Color("ddd2ae"), Color("ddd2ae"), Color("b9ad86"), Color("c9bd96")])
	for i in 7:
		var t := (i + 1) / 8.0
		draw_line(Vector2(17 + g * t, -20 + g * 0.6 * t), Vector2(17 + g * t, 22 + g * 0.6 * t), Color(0.55, 0.48, 0.32, 0.35), 0.5)
	# la tapa amarilla
	_poli([Vector2(-19, -20), Vector2(17, -20), Vector2(17, 22), Vector2(-19, 22)], [Color("f2cf55"), Color("e2b636"), Color("c09420"), Color("d9ab2c")])
	draw_polyline(PackedVector2Array([Vector2(-19, -20), Vector2(17, -20), Vector2(17, 22), Vector2(-19, 22), Vector2(-19, -20)]), Color("6a4c0c"), 1.0)
	# el lomo redondeado
	_poli([Vector2(-19, -20), Vector2(-14, -20), Vector2(-14, 22), Vector2(-19, 22)], [Color("b88a1a"), Color("e2b636"), Color("c09420"), Color("8a6410")])
	draw_line(Vector2(-14, -19), Vector2(-14, 21), Color(0, 0, 0, 0.18), 1.0)
	# la banda negra con el título
	draw_rect(Rect2(-14, -6, 31, 12), Color("1c1612"))
	draw_line(Vector2(-14, -6), Vector2(17, -6), Color(1, 1, 1, 0.1), 1.0)
	_texto(tr("GUÍA"), Vector2(-14, 3.2), 8, Color("f4e6b0"), 31.0, HORIZONTAL_ALIGNMENT_CENTER)
	_texto(tr("TELEFÓNICA"), Vector2(-14, -10.0), 5, Color("5a4208"), 31.0, HORIZONTAL_ALIGNMENT_CENTER)
	_texto("1979", Vector2(-14, 17.0), 8, Color("5a4208"), 31.0, HORIZONTAL_ALIGNMENT_CENTER)
	# una esquina gastada (se ve el cartón)
	_poli([Vector2(17, 22), Vector2(13, 22), Vector2(17, 18)], [Color("b89a5a"), Color("d9ab2c"), Color("d9ab2c")])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_rotulo(text.get_slice("\n", 0))


## La radio de tubos del Eliseo: el MISMO dibujo que su panel (`RadioDibujo`), sin los letreros.
func _radio(d: Vector2) -> void:
	# al pasar el ratón la aguja BARRE el dial de lado a lado, despacio, buscando emisora (antes apenas temblaba)
	var busca := sin(Time.get_ticks_msec() * 0.0042) * 0.07 * _alza
	RadioDibujo.frente(self, Rect2(d + Vector2(0, 1), size - Vector2(0, 1)), {"sintonia": sintonia + busca, "encendida": activo,
		"senal": 1.0, "calor": 1.0, "t": Time.get_ticks_msec() / 1000.0, "detalle": false, "pilas": Juego.activo("pilas"), "volumen": Audio.ajuste_musica})


## CERRAR TURNO. v2 (lo aprendido en la tienda: nada de rectángulo amarillo): una placa de madera
## barnizada atornillada, como IR A DORMIR, con la CAMPANILLA DE MOSTRADOR de verdad a la izquierda (cúpula
## de metal con su reflejo, el botoncito arriba y la base negra) y las letras doradas pintadas a mano. Al
## pasar el ratón el dorado se enciende; al apretar se hunde (y el botoncito de la campanilla baja).
func _campana(d: Vector2) -> void:
	var dim := 0.85 if disabled else 1.0   # deshabilitada: la madera igual; el dorado, apagado
	var hundida := is_pressed() and not disabled
	draw_set_transform(d, 0.0, Vector2.ONE)
	var r := Rect2(1, 1, size.x - 2.0, size.y - 2.0)
	draw_rect(Rect2(r.position + Vector2(1.5, 2.0), r.size), Color(0, 0, 0, 0.45))
	var m := Estilo.madera()
	if m:
		draw_texture_rect(m, r, true, Color(0.42, 0.26, 0.15).lightened(0.06 * _alza) * Color(dim, dim, dim))
	else:
		draw_rect(r, Color("3a2414"))
	for i in 5:   # el barniz: luz arriba
		draw_rect(Rect2(r.position + Vector2(0, i * 2.0), Vector2(r.size.x, 2.0)), Color(1, 0.9, 0.7, 0.05 - i * 0.009))
	draw_line(r.position + Vector2(0, 0.5), Vector2(r.end.x, r.position.y + 0.5), Color(1, 0.9, 0.7, 0.35), 1.0)
	draw_line(Vector2(r.position.x, r.end.y - 0.5), r.end - Vector2(0, 0.5), Color(0, 0, 0, 0.55), 1.0)
	draw_line(Vector2(r.end.x - 0.5, r.position.y), r.end - Vector2(0.5, 0), Color(0, 0, 0, 0.45), 1.0)
	var oro := Color("8a7650") if disabled else Color("c9a24a").lerp(Color("ffe08a"), _alza)
	draw_rect(r.grow(-3.0), Color(oro, 0.45 + 0.3 * _alza), false, 0.7)
	for c in [Vector2(5, 5), Vector2(r.size.x - 4, 5), Vector2(5, r.size.y - 4), Vector2(r.size.x - 4, r.size.y - 4)]:
		Dibujo.tornillo(self, r.position + c, 1.4)
	# la campanilla de mostrador de verdad, pintada (el ícono a tiza "no se entendía");
	# al apretar, baja un pelito (el botón)
	var camp := Estilo.objeto("campanilla")
	if camp:
		var cc := Vector2(21, size.y / 2.0 + 0.5) + (Vector2(0, 0.8) if hundida else Vector2.ZERO)
		draw_texture_rect(camp, Rect2(cc - Vector2(13, 10), Vector2(26, 20)), false, Color(0.7, 0.7, 0.7) if disabled else Color.WHITE)
	# las letras doradas, con su sombra
	var x0 := 38.0
	var ancho := size.x - x0 - 6.0
	var y := size.y / 2.0 + 4.0
	var al := HORIZONTAL_ALIGNMENT_CENTER
	_texto(text, Vector2(x0 + 0.7, y + 0.9), 10, Color(0, 0, 0, 0.6), ancho, al)
	_texto(text, Vector2(x0, y), 10, oro * Color(dim, dim, dim), ancho, al)
	_texto(text, Vector2(x0 + 0.3, y), 10, oro * Color(dim, dim, dim), ancho, al)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _radio_adentro(alto: float) -> float:
	for i in range(1, TAZA_ADENTRO.size()):
		var a: Vector2 = TAZA_ADENTRO[i - 1]
		var b: Vector2 = TAZA_ADENTRO[i]
		if alto <= b.x:
			return lerpf(a.y, b.y, clampf((alto - a.x) / maxf(b.x - a.x, 0.001), 0.0, 1.0))
	return (TAZA_ADENTRO[-1] as Vector2).y


func _taza_pintada(d: Vector2) -> bool:
	var t := Estilo.objeto("taza")
	if t == null:
		return false
	draw_texture_rect(t, Rect2(d, Vector2(62, 46)), false)
	var ce := cos(deg_to_rad(TAZA_ELEV))
	var se := sin(deg_to_rad(TAZA_ELEV))
	var borde_alto: float = (TAZA_ADENTRO[-1] as Vector2).x
	var borde_r: float = (TAZA_ADENTRO[-1] as Vector2).y
	var borde_y := TAZA_BASE.y - borde_alto * ce
	if nivel > 0.02:
		var alto := 1.6 + 10.8 * nivel
		var r_te := _radio_adentro(alto) - 0.4
		var cy := TAZA_BASE.y - alto * ce
		var arriba := PackedVector2Array()
		var abajo := PackedVector2Array()
		for i in 29:
			var x := lerpf(-r_te, r_te, i / 28.0)
			var ht := r_te * se * sqrt(maxf(1.0 - pow(x / r_te, 2.0), 0.0))      # la superficie del té
			var hb := borde_r * se * sqrt(maxf(1.0 - pow(x / borde_r, 2.0), 0.0))  # el borde de adelante
			var top := cy - ht
			var bot := minf(cy + ht, borde_y + hb - 0.6)
			if top < bot:
				arriba.append(d + Vector2(TAZA_BASE.x + x, top))
				abajo.append(d + Vector2(TAZA_BASE.x + x, bot))
		if arriba.size() > 2:
			abajo.reverse()
			arriba.append_array(abajo)
			var te := Color("5e3010").lerp(Color("9a5a22"), 0.35 + 0.65 * calor)
			if agua:   # agua caliente: casi no tiñe la loza
				te = Color(0.86, 0.84, 0.78, 0.55)
			draw_colored_polygon(arriba, te)
			var orilla := arriba.duplicate()   # el menisco, más oscuro donde el té toca la loza
			orilla.append(arriba[0])
			draw_polyline(orilla, te.darkened(0.35), 0.7, true)
			var a := _vivo()
			var giro_te := _giro_cuchara()
			if calor > 0.4:   # el reflejo de la lámpara en el té caliente, arriba a la izquierda (al revolver, da vueltas)
				var orbita := Vector2(-0.35, -0.35).rotated(giro_te * 0.5)
				draw_set_transform(d + Vector2(TAZA_BASE.x + r_te * orbita.x, cy + r_te * se * orbita.y), 0.0, Vector2(1.0, se))
				draw_circle(Vector2.ZERO, r_te * 0.28, Color(1, 0.85, 0.55, 0.25 * calor))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if _vel_te > 2.0:   # la estela que deja la cuchara: un arco corto que la sigue (mientras gira rápido)
				draw_set_transform(d + Vector2(TAZA_BASE.x, cy), 0.0, Vector2(1.0, se))
				draw_arc(Vector2.ZERO, r_te * 0.45, giro_te - 1.9, giro_te - 0.15, 12, Color(1, 0.86, 0.6, 0.16 * minf(_vel_te / 7.5, 1.0)), 0.9, true)
				draw_arc(Vector2.ZERO, r_te * 0.45, giro_te - 1.6, giro_te - 0.15, 10, te.darkened(0.3), 0.6, true)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_cucharita(d, nivel)
	var panes := Estilo.objeto("pan_amasado")
	if pan and panes:   # el pan amasado del almacén, en el platillo, a la derecha de la taza
		var rp := rect_pan()
		if pan_tito:   # (D4) guardado para Tito: sobre una servilleta de papel doblada en triángulo
			var s0 := d + rp.position + Vector2(-3.0, rp.size.y * 0.35)
			var serv := PackedVector2Array([s0, s0 + Vector2(rp.size.x + 5.0, -2.0), s0 + Vector2(rp.size.x * 0.6, rp.size.y * 0.75)])
			draw_colored_polygon(Transform2D(0.0, Vector2(0.8, 1.2)) * serv, Color(0, 0, 0, 0.25))
			draw_colored_polygon(serv, Color("f2efe6"))
			draw_line(serv[0].lerp(serv[1], 0.5), serv[2], Color(0.75, 0.72, 0.65), 0.6)   # el doblez
		draw_texture_rect(panes, Rect2(d + rp.position, rp.size), false)
	return true


## (D4) Dónde está el pan en el platillo (local de la taza, sin el hundido al pulsar): ahí se le hace clic.
func rect_pan() -> Rect2:
	var panes := Estilo.objeto("pan_amasado")
	var t_pan := Vector2(28.0, 28.0 * panes.get_height() / panes.get_width()) if panes else Vector2(28, 18)
	return Rect2(Vector2(36.0, 41.0 - t_pan.y), t_pan)


## La altura (en la caja de la taza) del borde de ADELANTE en la columna `x`: lo que queda más abajo, la loza lo tapa.
func _borde_delante(x: float) -> float:
	var ce := cos(deg_to_rad(TAZA_ELEV))
	var se := sin(deg_to_rad(TAZA_ELEV))
	var borde_alto: float = (TAZA_ADENTRO[-1] as Vector2).x
	var borde_r: float = (TAZA_ADENTRO[-1] as Vector2).y
	var u := clampf((x - TAZA_BASE.x) / borde_r, -1.0, 1.0)
	return TAZA_BASE.y - borde_alto * ce + borde_r * se * sqrt(1.0 - u * u)


func _giro_cuchara() -> float:
	return _fase_te   # unas 1,2 vueltas por segundo revolviendo (ver _process)


## La cucharita (del tamaño de una cucharita de verdad al lado de esta taza, y revolviendo como se
## revuelve). En reposo, acostada en el platillo, adelante a la izquierda. Al pasar el mouse entra a la taza casi
## parada: la pala queda bajo el té y el mango sale hacia arriba (un poco ladeado hacia quien mira); toda la cuchara
## da vueltas, la punta del mango menos que la pala, como cuando la mueve una mano.
func _cucharita(d: Vector2, nivel_te: float) -> void:
	var s := smoothstep(0.0, 1.0, _cuchara)
	var arco := Vector2(-2.0, -9.0) * sin(PI * s)   # en el camino se levanta (no se arrastra por el borde)
	var ce := cos(deg_to_rad(TAZA_ELEV))
	var se := sin(deg_to_rad(TAZA_ELEV))
	var alto := 1.6 + 10.8 * maxf(nivel_te, 0.15)
	var centro := Vector2(TAZA_BASE.x, TAZA_BASE.y - alto * ce)
	var r_giro := _radio_adentro(alto) * 0.45
	var g := _giro_cuchara()
	var orbita := Vector2(cos(g), sin(g) * se)
	# en reposo: la pala en el platillo y el mango hacia la izquierda, apoyado en la mesa
	var pala_reposo := Vector2(25.0, 38.0)
	var punta_reposo := Vector2(1.0, 33.5)
	# revolviendo: la pala en el té, girando; el mango casi vertical (en pantalla, hacia arriba)
	var pala_giro := centro + orbita * r_giro
	var punta_giro := centro + Vector2(-6.0, -17.0) + orbita * r_giro * 0.35
	var pala := pala_reposo.lerp(pala_giro, s) + arco
	var punta := punta_reposo.lerp(punta_giro, s) + arco
	var plata := Color("c4c8ce")
	var dir := (punta - pala).normalized()
	var nrm := dir.orthogonal()
	if s < 0.9:   # la pala, mientras no está bajo el té: un óvalo hondo con su brillo
		var al := clampf((0.9 - s) / 0.15, 0.0, 1.0)
		draw_set_transform(d + pala, dir.angle() + PI, Vector2(1.0, 0.62))
		draw_circle(Vector2(1.0, 1.6), 5.0, Color(0, 0, 0, 0.22 * al))
		draw_circle(Vector2.ZERO, 5.0, Color(plata.darkened(0.25), al))
		draw_circle(Vector2(0.4, 0.3), 4.0, Color(plata.darkened(0.05), al))
		draw_circle(Vector2(-1.4, -1.0), 1.8, Color(1, 1, 1, 0.45 * al))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif pala.y < _borde_delante(pala.x) - 0.5:   # donde entra al té: una onda chica (si no la tapa la loza)
		draw_set_transform(d + pala, 0.0, Vector2(1.0, se))
		draw_arc(Vector2.ZERO, 3.2, g + 0.6, g + 3.8, 12, Color(1, 0.9, 0.7, 0.35), 0.7, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# el mango: angosto junto a la pala, más ancho hacia la punta (que es redonda), con su sombra y su brillo
	var desde := pala + dir * (4.6 if s < 0.9 else 0.0)
	if s >= 0.9:   # con poco té la pala baja hondo: lo que queda detrás de la pared de adelante no se ve
		for i in 16:
			if desde.y <= _borde_delante(desde.x):
				break
			desde = desde.lerp(punta, 1.0 / float(16 - i))
	if s < 0.35:   # acostado: su sombra en el platillo y la mesa
		draw_line(d + desde + Vector2(1.0, 1.6), d + punta + Vector2(1.0, 1.6), Color(0, 0, 0, 0.22 * (1.0 - s / 0.35)), 2.4)
	draw_colored_polygon(PackedVector2Array([d + desde + nrm * 0.7, d + punta + nrm * 1.6, d + punta - nrm * 1.6, d + desde - nrm * 0.7]), plata.darkened(0.22))
	draw_circle(d + punta, 1.7, plata.darkened(0.15))
	draw_line(d + desde + nrm * 0.25, d + punta + nrm * 0.6, Color(1, 1, 1, 0.6), 0.6)


## Una taza de té sobre su platillo: porcelana crema de perfil suave, franja azul y el té al borde.
func _taza(d: Vector2) -> void:
	if _taza_pintada(d):
		return
	var w := size.x
	var h := size.y
	var cx := w / 2.0 - 3.0
	# el posavasos de corcho, apoyado en la mesa: la taza tiene su lugar
	draw_set_transform(Vector2(cx + 1.0, h - 6.0), 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2(2.0, 3.0), 28.0, Color(0, 0, 0, 0.35))
	draw_circle(Vector2.ZERO, 27.5, Color("6e4a28"))
	draw_circle(Vector2(0, -1.0), 26.0, Color("a37445"))
	for i in 40:   # el granulado del corcho
		var a := i * 2.399
		var r := 4.0 + fmod(i * 7.3, 21.0)
		draw_circle(Vector2(cos(a), sin(a)) * r + Vector2(0, -1.0), 0.9, Color("7d5530") if i % 2 == 0 else Color("c0915c"))
	draw_arc(Vector2(0, -1.0), 24.5, 0.0, TAU, 40, Color(0.3, 0.18, 0.08, 0.35), 1.2)
	# platillo (óvalo con sombra y un hundido)
	draw_set_transform(Vector2(cx, h - 7.0), 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2(1.5, 3.0), 23.0, Color(0, 0, 0, 0.30))
	draw_circle(Vector2.ZERO, 22.0, Color("aaa08a"))
	draw_circle(Vector2(0, -1.2), 20.2, Color("e9e2cf"))
	draw_circle(Vector2(0, -1.2), 12.0, Color("d6cdb6"))
	draw_set_transform(d, 0.0, Vector2.ONE)
	var panes := Estilo.objeto("pan_amasado")
	if pan and panes:   # los panes amasados del almacén, en el platillo, asomando por detrás de la taza
		var t_pan := Vector2(26.0, 26.0 * panes.get_height() / panes.get_width())   # con su proporción, sin estirar
		draw_texture_rect(panes, Rect2(Vector2(cx + 2.0, h - 6.0 - t_pan.y) + d, t_pan), false)
	elif pan:   # dos panes amasados en el plato, asomando a los lados de la taza
		for pp in [Vector2(cx + 18.0, h - 10.0), Vector2(cx - 19.0, h - 9.0)]:
			draw_set_transform(d + pp, 0.15 if pp.x > cx else -0.2, Vector2(1.0, 0.62))
			draw_circle(Vector2(1.0, 2.0), 7.5, Color(0, 0, 0, 0.3))
			for i in 5:
				var t := i / 4.0
				draw_circle(Vector2(-1.2, -1.5) * t, 7.5 - t * 2.2, Color("a8682a").lerp(Color("e8b066"), t))
			draw_arc(Vector2(-1.0, 0.5), 3.5, PI * 1.1, PI * 1.9, 6, Color("8a5020"), 1.0, true)   # el corte del pan
			draw_circle(Vector2(-2.5, -2.8), 1.3, Color(1, 0.95, 0.8, 0.35))
		draw_set_transform(d, 0.0, Vector2.ONE)
	# el cuerpo: un cuenco redondeado (perfil por raíz cuadrada: ancho arriba, curva abajo)
	var y0 := 11.0
	var y1 := h - 12.0
	# su sombra sobre el platillo, corrida abajo a la derecha (la lámpara está arriba a la izquierda):
	# es lo que hace que la taza ESTÉ en el platillo y no flote encima
	draw_set_transform(d + Vector2(cx + 2.5, y1 + 1.5), 0.0, Vector2(1.0, 0.3))
	for i in 3:
		draw_circle(Vector2.ZERO, 10.5 + i * 2.0, Color(0, 0, 0, 0.16 - i * 0.04))
	draw_set_transform(d, 0.0, Vector2.ONE)
	var alto := y1 - y0
	var der := PackedVector2Array()
	for i in 15:
		var u := i / 14.0
		der.append(Vector2(15.0 * sqrt(maxf(1.0 - pow(u, 2.3) * 0.86, 0.0)), y0 + alto * u))
	var cuerpo := PackedVector2Array()
	for p in der:
		cuerpo.append(Vector2(cx - p.x, p.y))
	for i in range(der.size() - 1, -1, -1):
		cuerpo.append(Vector2(cx + der[i].x, der[i].y))
	var colores := PackedColorArray()
	for p in cuerpo:
		var u := clampf((p.x - (cx - 15.0)) / 30.0, 0.0, 1.0)
		colores.append(Color("f2ebdb").lerp(Color("9e957f"), pow(u, 1.1)))   # porcelana tibia, no blanco puro
	draw_polygon(cuerpo, colores)
	# franja azul con filetes, siguiendo la curva
	for franja in [[0.16, 0.30, Color("3f6aa8")], [0.34, 0.37, Color("3f6aa8")]]:
		var pa := PackedVector2Array()
		for i in 5:
			var u: float = lerpf(franja[0], franja[1], i / 4.0)
			pa.append(Vector2(cx - 15.0 * sqrt(1.0 - pow(u, 2.3) * 0.86), y0 + alto * u))
		for i in range(4, -1, -1):
			var u2: float = lerpf(franja[0], franja[1], i / 4.0)
			pa.append(Vector2(cx + 15.0 * sqrt(1.0 - pow(u2, 2.3) * 0.86), y0 + alto * u2))
		draw_colored_polygon(pa, franja[2])
	# brillo a la izquierda
	var br := PackedVector2Array()
	for i in 8:
		var u := 0.12 + i * 0.07
		br.append(Vector2(cx - 15.0 * sqrt(1.0 - pow(u, 2.3) * 0.86) + 2.6, y0 + alto * u))
	draw_polyline(br, Color(1, 1, 1, 0.7), 1.3, true)
	# el pie
	draw_set_transform(d + Vector2(cx, y1 + 0.5), 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, 7.5, Color("d2c9b2"))
	draw_set_transform(d, 0.0, Vector2.ONE)
	# el asa: una oreja con grosor (sombra por dentro, luz por fuera arriba) que nace y muere en la taza
	var ac := Vector2(cx + 15.0, y0 + 9.5)
	draw_arc(ac + Vector2(0.6, 0.8), 6.4, -PI * 0.55, PI * 0.6, 20, Color(0, 0, 0, 0.25), 3.6, true)
	draw_arc(ac, 6.4, -PI * 0.55, PI * 0.6, 20, Color("a39a83"), 3.6, true)
	draw_arc(ac, 6.4, -PI * 0.5, PI * 0.1, 12, Color("f6f1e4"), 1.6, true)
	draw_arc(ac, 4.6, -PI * 0.45, PI * 0.5, 14, Color(0.35, 0.3, 0.22, 0.35), 0.8, true)   # el canto de adentro
	draw_line(Vector2(cx + 13.4, y0 + 3.6), Vector2(cx + 15.6, y0 + 3.4), Color("3f6aa8"), 1.0)   # la franja azul sigue en el asa
	# el borde, el interior de porcelana y el té, que baja con cada sorbo (vista un poco desde arriba:
	# al bajar, el borde de adelante tapa cada vez más y se ve más pared blanca por dentro)
	draw_set_transform(d + Vector2(cx, y0), 0.0, Vector2(1.0, 0.26))
	draw_circle(Vector2.ZERO, 15.6, Color("cfc7b2"))
	draw_circle(Vector2.ZERO, 14.8, Color("f7f2e4"))
	draw_circle(Vector2.ZERO, 13.4, Color("ddd5c0"))           # la pared de adentro
	draw_arc(Vector2.ZERO, 15.2, 0.0, TAU, 40, Color("c9a24b"), 0.9, true)   # el filete dorado del borde
	draw_arc(Vector2.ZERO, 15.2, PI * 1.05, PI * 1.55, 14, Color(1, 0.95, 0.7, 0.9), 0.9, true)
	draw_set_transform(d, 0.0, Vector2.ONE)
	var boca_r := 13.4
	var ry := 0.26
	if nivel > 0.02:
		var baja := (1.0 - nivel) * 5.5            # cuánto bajó la superficie (px)
		var r_te := 12.6 * (1.0 - (1.0 - nivel) * 0.22)
		var arriba := PackedVector2Array()
		var abajo := PackedVector2Array()
		for i in 25:
			var x := lerpf(-r_te, r_te, i / 24.0)
			var hb := boca_r * ry * sqrt(maxf(1.0 - pow(x / boca_r, 2.0), 0.0))   # la boca
			var ht := r_te * ry * sqrt(maxf(1.0 - pow(x / r_te, 2.0), 0.0))       # la superficie
			var top := maxf(-hb, baja - ht)
			var bot := minf(hb, baja + ht)
			if top < bot:
				arriba.append(Vector2(cx + x, y0 + top))
				abajo.append(Vector2(cx + x, y0 + bot))
		if arriba.size() > 2:
			abajo.reverse()
			arriba.append_array(abajo)
			var te := Color("6e3a14").lerp(Color("a8672a"), 0.4 + 0.6 * calor)
			if agua:
				te = Color(0.86, 0.84, 0.78, 0.55)
			draw_colored_polygon(arriba, te)
			var orilla := arriba.duplicate()   # el menisco: donde el té toca la porcelana, un tono más oscuro
			orilla.append(arriba[0])
			draw_polyline(orilla, te.darkened(0.3), 0.7, true)
			if calor > 0.5 and nivel > 0.4:   # el brillo de la lámpara en el té caliente
				draw_set_transform(d + Vector2(cx - 3.5, y0 + baja - 0.4), 0.0, Vector2(1.0, ry))
				draw_circle(Vector2.ZERO, 3.8, Color(1, 0.85, 0.55, 0.28 * calor))
				draw_set_transform(d, 0.0, Vector2.ONE)
	else:   # vacía: solo queda el aro del té en el fondo
		draw_set_transform(d + Vector2(cx, y0 + 2.6), 0.0, Vector2(1.0, ry * 0.6))
		draw_arc(Vector2.ZERO, 7.0, 0.0, PI, 12, Color(0.5, 0.3, 0.12, 0.45), 1.6)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
