extends "res://scenes/componentes/boton_objeto/base.gd"
## BOTON_OBJETO, capa 2: los útiles de la mesa (lupa, marcador, UV, hilo) y la equis.

## La silueta que deja un útil cuando lo tienes en la mano.
func _hueco_util(forma: PackedVector2Array) -> void:
	draw_colored_polygon(forma, Color(0, 0, 0, 0.16))
	var cerrada := forma.duplicate()
	cerrada.append(forma[0])
	draw_polyline(cerrada, Color(1, 0.9, 0.6, 0.35), 1.0)


func _rotulo_util(t: String) -> void:
	_cinta(t, Vector2(size.x / 2.0, size.y - 4.5), 7, button_pressed)


## (19-oct, Esteban: «el dibujo que queda en la mesa cuando uso un útil no calza para nada») La HUELLA del útil que
## está en la mano: su misma silueta (`art/objetos/<útil>_huella.png`, de `preparar_utiles.py`): el cuero apenas más
## oscuro donde descansa y un filo claro en el contorno. Se dibuja exactamente donde va el útil.
func _huella(nombre: String) -> bool:
	var t := Estilo.objeto(nombre)
	var h := Estilo.objeto(nombre + "_huella")
	if t == null or h == null:
		return false
	var r := _util_rect(t, 0.85 if nombre == "util_hilo" else 1.0)
	draw_texture_rect(h, r, false)
	return true


## La lupa de la bandeja: con la lupa de joyero comprada, la pintura con el lente de relojero puesto.
func _nombre_lupa() -> String:
	if Juego.activo("lupa_joyero") and Estilo.objeto("util_lupa_joyero") != null:
		return "util_lupa_joyero"
	return "util_lupa"


## Un útil pintado (art/objetos/util_*.png) dentro del botón, arriba y centrado, levantado `d` al pasar.
## Devuelve false si no hay pintura (se dibuja el de código).
func _util_pintado(nombre: String, d: Vector2) -> bool:
	var t := Estilo.objeto(nombre)
	if t == null:
		return false
	var r := _util_rect(t, 0.85 if nombre == "util_hilo" else 1.0)   # (Esteban: «el hilo, un poquito más pequeño»)
	draw_texture_rect(t, Rect2(r.position + d, r.size), false)
	return true


## (19-oct, la pintura nueva de Esteban: grande y con su propia proporción) Dónde va el útil dentro del botón: entero,
## sin deformarlo, en una caja apenas más angosta que el botón (Esteban: «muy encimados»: cada uno en su casilla, con
## aire entre uno y otro), centrada en los 32 de alto de arriba.
func _util_rect(t: Texture2D, escala := 1.0) -> Rect2:
	var caja := Vector2(size.x - 1.0, 30.0) * escala
	var k := minf(caja.x / t.get_size().x, caja.y / t.get_size().y)
	var tam := t.get_size() * k
	return Rect2(Vector2((size.x - tam.x) / 2.0, -1.0 + (30.0 - tam.y) / 2.0), tam)


## El carrete de hilo rojo con su aguja (pintado). En la mano: queda la marca donde estaba.
func _util_hilo(d: Vector2) -> void:
	if button_pressed:
		if not _huella("util_hilo"):
			draw_circle(Vector2(size.x / 2.0, 12.0), 8.0, Color(0, 0, 0, 0.14))
		_rotulo_util(text)
		return
	_util_pintado("util_hilo", d)
	_rotulo_util(text)


## El vidrio de cada lupa pintada (centro y radio, en px de la textura; los mide `preparar_utiles.py`).
const VIDRIO := {"util_lupa": [Vector2(63.1, 66.9), 63.5], "util_lupa_joyero": [Vector2(64.7, 62.4), 55.8]}

## La lupa: aro de latón con su vidrio (un reflejo de la ventana) y mango de madera torneada.
func _util_lupa(d: Vector2) -> void:
	var c := Vector2(size.x / 2.0 - 4.0, 12.0)
	var dir := Vector2(0.72, 0.69)
	var fin := c + dir * 21.0
	if button_pressed:
		if not _huella(_nombre_lupa()):
			var pts := PackedVector2Array()
			for i in 20:
				var a := TAU * i / 20.0
				pts.append(c + Vector2(cos(a), sin(a)) * 9.5)
			_hueco_util(pts)
			draw_line(c + dir * 9.0, fin, Color(0, 0, 0, 0.16), 4.5)
		_rotulo_util(text)
		return
	var lupa := _nombre_lupa()
	if _util_pintado(lupa, d):
		var t := Estilo.objeto(lupa)
		if has_meta("silueta") and t != null:   # en la silueta del halo, el vidrio (transparente) es parte de la lupa
			var ur := _util_rect(t)
			var k := ur.size.x / t.get_size().x
			var vidrio: Array = VIDRIO[lupa]
			draw_circle(ur.position + d + (vidrio[0] as Vector2) * k, float(vidrio[1]) * k, Color.WHITE)
		if lupa == "util_lupa":   # (la pintura con joyero ya trae el lente puesto)
			_lupa_joyero_al_lado(d)
		_rotulo_util(text)
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_circle(c + Vector2(1.2, 2.2), 10.0, Color(0, 0, 0, 0.22))                        # sombra de contacto
	draw_line(c + dir * 9.0 + Vector2(1.2, 2.2), fin + Vector2(1.2, 2.2), Color(0, 0, 0, 0.22), 4.5)
	draw_set_transform(d, 0.0, Vector2.ONE)
	draw_line(c + dir * 8.5, c + dir * 12.0, Dibujo.LATON_OSCURO, 4.0)                      # la virola
	draw_line(c + dir * 12.0, fin, Color("6b3e1c"), 4.2)                                    # el mango
	draw_line(c + dir * 12.5 + Vector2(-0.8, -0.6), fin + Vector2(-0.8, -0.6), Color(1, 0.8, 0.55, 0.35), 1.0)
	draw_circle(fin, 2.2, Color("4a2a10"))
	draw_circle(c, 8.0, Color(0.72, 0.84, 0.9, 0.55))                                      # el vidrio
	draw_arc(c, 5.0, PI * 1.05, PI * 1.55, 8, Color(1, 1, 1, 0.75), 1.2, true)             # el reflejo
	draw_arc(c, 8.6, 0.0, TAU, 28, Dibujo.LATON_OSCURO, 2.6, true)                         # el aro
	draw_arc(c, 8.6, PI, PI * 1.5, 12, Dibujo.LATON.lightened(0.3), 1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_lupa_joyero_al_lado(d, c + d, 8.0)
	_rotulo_util(text)


## La lupa de joyero del almacén, encajada DENTRO del aro de la lupa (como en la mano: el barril negro moleteado
## con su filo cromado). (Esteban: «se pone en una esquina y ya, ni siquiera en la misma perspectiva»)
func _lupa_joyero_al_lado(d: Vector2, c := Vector2(-1, -1), r := 0.0) -> void:
	if not Juego.activo("lupa_joyero"):
		return
	if r <= 0.0:   # la lupa pintada: el vidrio está en (63, 67) de la pintura (200 de ancho), con radio 63 (preparar_utiles.py)
		var t := Estilo.objeto("util_lupa")
		if t == null:
			return
		var ur := _util_rect(t)
		var k := ur.size.x / t.get_size().x
		c = ur.position + d + Vector2(63.1, 66.9) * k
		r = 63.5 * k * 0.9
	draw_arc(c, r * 0.8, 0.0, TAU, 40, Color("141418"), r * 0.3, true)
	for i in 28:
		var u := Vector2.from_angle(TAU * i / 28.0)
		draw_line(c + u * r * 0.67, c + u * r * 0.93, Color(0.42, 0.43, 0.48, 0.8), 0.4, true)
	draw_arc(c, r * 0.64, 0.0, TAU, 40, Color(0.66, 0.69, 0.74), 0.6, true)
	draw_arc(c, r * 0.64, PI, PI * 1.6, 12, Color(1, 1, 1, 0.9), 0.6, true)


## El marcador amarillo (de los de punta biselada) con su tapa, y una pasada de prueba en el secante.
func _util_marcador(d: Vector2) -> void:
	var c := Vector2(size.x / 2.0, 14.0)
	var ang := -0.55
	var cuerpo := PackedVector2Array([Vector2(-15, -3.5), Vector2(8, -3.5), Vector2(8, 3.5), Vector2(-15, 3.5)])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_line(Vector2(5, size.y - 11.0), Vector2(17, size.y - 13.0), Color(0.95, 0.85, 0.3, 0.30), 3.0)   # la rayita de prueba
	if button_pressed:
		if not _huella("util_marcador"):
			draw_set_transform(c, ang, Vector2.ONE)
			_hueco_util(PackedVector2Array([Vector2(-17, -4), Vector2(15, -4), Vector2(15, 4), Vector2(-17, 4)]))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_rotulo_util(text)
		return
	draw_set_transform(c, ang, Vector2.ONE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _util_pintado("util_marcador", d):
		_rotulo_util(text)
		return
	draw_set_transform(c, ang, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(-16, -2.5), Vector2(16, -2.5), Vector2(16, 6.5), Vector2(-16, 6.5)]), Color(0, 0, 0, 0.22))
	draw_set_transform(c + d, ang, Vector2.ONE)
	_poli([cuerpo[0], cuerpo[1], cuerpo[2], cuerpo[3]], [Color("f7e26a"), Color("f2d24a"), Color("c9a520"), Color("d9b830")])
	_poli([Vector2(8, -4), Vector2(15, -4), Vector2(15, 4), Vector2(8, 4)], [Color("e0b820"), Color("caa018"), Color("8a6a08"), Color("a6820c")])   # la tapa
	draw_line(Vector2(9, -4.5), Vector2(15, -4.5), Color("6a5006"), 1.2)                    # el clip
	_poli([Vector2(-15, -3), Vector2(-19, -1.2), Vector2(-19, 1.8), Vector2(-15, 3)], [Color("8a7a50"), Color("f2d95c"), Color("c9a520"), Color("6a5a30")])   # la punta
	draw_line(Vector2(-14, -2.6), Vector2(7, -2.6), Color(1, 1, 1, 0.45), 0.8)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_rotulo_util(text)


## La lámpara UV: una linterna negra con estrías y el vidrio morado (cuando está prendida, brilla).
func _util_uv(d: Vector2) -> void:
	var c := Vector2(size.x / 2.0 - 1.0, 14.0)
	var ang := -0.35
	if button_pressed:
		if not _huella("util_uv"):
			draw_set_transform(c, ang, Vector2.ONE)
			_hueco_util(PackedVector2Array([Vector2(-15, -4.5), Vector2(8, -4.5), Vector2(8, -6), Vector2(14, -6), Vector2(14, 6), Vector2(8, 6), Vector2(8, 4.5), Vector2(-15, 4.5)]))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_rotulo_util(text)
		return
	draw_set_transform(c, ang, Vector2.ONE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _util_pintado("util_uv", d):
		_rotulo_util(text)
		return
	draw_set_transform(c, ang, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(-14, -2), Vector2(16, -3), Vector2(16, 8), Vector2(-14, 6.5)]), Color(0, 0, 0, 0.24))
	draw_set_transform(c + d, ang, Vector2.ONE)
	_poli([Vector2(-15, -4), Vector2(8, -4), Vector2(8, 4), Vector2(-15, 4)], [Color("4a4a4e"), Color("3a3a3e"), Color("16161a"), Color("222226")])
	for i in 5:   # las estrías del mango
		draw_line(Vector2(-12 + i * 3.0, -3.5), Vector2(-12 + i * 3.0, 3.5), Color(0, 0, 0, 0.45), 0.8)
	_poli([Vector2(8, -5.5), Vector2(14, -6), Vector2(14, 6), Vector2(8, 5.5)], [Color("5a5a60"), Color("44444a"), Color("1a1a1e"), Color("2a2a2e")])   # la cabeza
	draw_rect(Rect2(14, -4.5, 1.6, 9), Color("7a4fc8"))                                      # el vidrio morado
	draw_circle(Vector2(-6, 0), 1.6, Color("9a2a2a"))                                         # el botón
	draw_line(Vector2(-14, -3.4), Vector2(13, -3.4), Color(1, 1, 1, 0.22), 0.8)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_rotulo_util(text)


func _equis(d: Vector2) -> void:
	draw_set_transform(d, 0.0, Vector2.ONE)
	var c := size / 2.0
	draw_circle(c + Vector2(0.5, 1.0), minf(size.x, size.y) / 2.0, Color(0, 0, 0, 0.3))
	draw_circle(c, minf(size.x, size.y) / 2.0 - 0.5, Dibujo.LATON)
	draw_circle(c, minf(size.x, size.y) / 2.0 - 2.0, Dibujo.LATON.lightened(0.15))
	draw_line(c + Vector2(-2.5, -2.5), c + Vector2(2.5, 2.5), Color("3a2808"), 1.3)
	draw_line(c + Vector2(2.5, -2.5), c + Vector2(-2.5, 2.5), Color("3a2808"), 1.3)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
