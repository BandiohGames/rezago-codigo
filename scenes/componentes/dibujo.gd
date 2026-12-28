extends RefCounted
## DIBUJO: pinceles de vector para todo lo que se pinta por código (latón, lacre, cuero…).
## Cada función recibe el CanvasItem donde dibujar (un Control en su `_draw`). Nada de lógica.
## Si algún día hay un artista, cada objeto del escritorio se puede cambiar por un sprite
## sin tocar nada más: todos se piden por nombre a `boton_objeto.gd` / `sobre_visual.gd`.

const Estilo := preload("res://scenes/componentes/estilo.gd")
# latón envejecido (el de antes, c9a24b, era un amarillo de botón; el latón viejo es más oliva y sordo)
const LATON := Color("b8954c")
const LATON_CLARO := Color("e8d08e")
const LATON_OSCURO := Color("6a4e1c")
const CUERO := Color("5b3720")
const MADERA_OSCURA := Color("3a2616")
const TINTA := Color("1c1612")


## LA PESTAÑA DE SEPARADOR (Esteban: «que parezcan pestañas de libreta de verdad, de una sola pieza con la
## hoja, sin borde grueso»): la lengüeta de cartulina de un separador índice. Lados apenas inclinados, esquinas de
## arriba redondeadas, SIN contorno; el volumen lo dan la luz (un filo claro arriba) y la sombra (un lado en sombra,
## y la elegida no tiene nada abajo: es la misma pieza que su hoja). Las de atrás son más bajas, un poco más oscuras
## y se meten bajo la hoja (una sombra blanda abajo). Devuelve el rectángulo donde va el texto (la parte que se ve).
## `alto_visible`: cuánto asoma la pestaña sobre la hoja.
## `solape`: cuántos px de abajo del control quedan ENCIMA de la hoja (las de atrás bajaban sobre la
## hoja y el rayado les pasaba por encima: se veía un bulto en la unión). Las de atrás terminan justo en el borde de
## la hoja, con la sombra que la hoja les echa; la elegida baja hasta tapar el borde y se funde. `contorno`: un filo
## (para las de madera, que siguen el canto del tablero).
static func pestana(ci: CanvasItem, w: float, h: float, color: Color, elegida: bool, hover: float = 0.0,
		solape: float = 0.0, contorno: Color = Color(0, 0, 0, 0)) -> Rect2:
	var arriba := (0.0 if elegida else 2.5) - hover * 1.2
	var pie := h + (1.5 if elegida else 0.0)
	if not elegida and solape > 0.0:
		pie = h - solape
	var r := 4.0
	var inc := 2.5
	var pts := forma_pestana(w, h, elegida, hover, solape)
	if not elegida:   # su sombra blanda en lo de atrás
		var sh := PackedVector2Array()
		for q in pts:
			sh.append(q + Vector2(1.2, 0.0))
		ci.draw_colored_polygon(sh, Color(0, 0, 0, 0.18))
	var base := color if elegida else color.darkened(0.06).lightened(0.08 * hover)
	ci.draw_colored_polygon(pts, base)
	var g := Estilo.grano_papel()
	if g:
		var uvs := PackedVector2Array()
		for q in pts:
			uvs.append(q / 96.0)
		ci.draw_colored_polygon(pts, Color(1, 1, 1, 0.45), uvs, g)
	# la luz: el filo de arriba claro, el lado derecho en sombra suave
	var filo := PackedVector2Array()
	for q in pts.slice(1, pts.size() - 1):
		filo.append(q + Vector2(0, 0.8))
	ci.draw_polyline(filo, Color(1, 1, 1, 0.35), 0.8, true)
	var pie_lado := minf(pie, h - solape) if solape > 0.0 else pie   # la sombra del lado no entra en la hoja
	ci.draw_line(Vector2(w - inc * 0.6, arriba + r), Vector2(w - 0.3, pie_lado), Color(0, 0, 0, 0.12), 1.0, true)
	if contorno.a > 0.0:
		ci.draw_polyline(pts, contorno, 1.0, true)
	if not elegida:   # se mete bajo la hoja: la sombra que la hoja le echa, justo sobre el borde
		degradado_v(ci, Rect2(0, pie - 3.5, w, 3.5), Color(0, 0, 0, 0), Color(0.15, 0.08, 0.02, 0.3))
	return Rect2(Vector2(inc, arriba), Vector2(w - inc * 2.0, h - arriba))


## El contorno de `pestana` (de abajo a la izquierda, por arriba, a abajo a la derecha).
static func forma_pestana(w: float, h: float, elegida: bool, hover: float = 0.0, solape: float = 0.0) -> PackedVector2Array:
	var arriba := (0.0 if elegida else 2.5) - hover * 1.2
	var pie := h + (1.5 if elegida else 0.0)   # la elegida baja un pelo más: se junta con la hoja sin costura
	if not elegida and solape > 0.0:
		pie = h - solape
	var r := 4.0
	var inc := 2.5     # cuánto se cierran los lados
	var pts := PackedVector2Array()
	pts.append(Vector2(0, pie))
	for k in 7:   # la esquina izquierda, redondeada
		var a := PI + PI * 0.5 * k / 6.0
		pts.append(Vector2(inc + r, arriba + r) + Vector2(cos(a), sin(a)) * r)
	for k in 7:   # la derecha
		var a := PI * 1.5 + PI * 0.5 * k / 6.0
		pts.append(Vector2(w - inc - r, arriba + r) + Vector2(cos(a), sin(a)) * r)
	pts.append(Vector2(w, pie))
	return pts


## Escribe `texto` centrado de verdad en `r` (los centrados a ojo fallaban): a lo ancho por el ancho del
## texto, y a lo alto por la ALTURA DE LAS MAYÚSCULAS (no por la línea entera, que incluye el espacio para las
## colitas de abajo y las tildes de arriba y deja todo corrido).
## (19-oct, idiomas) El tamaño de letra con que `texto` cabe en `ancho`: el pedido, o más chico hasta `minimo` (en alemán o
## en ruso los rótulos son bastante más largos que en español; en chino, más cortos).
static func tam_que_cabe(f: Font, texto: String, ancho: float, tam: int, minimo: int = 4) -> int:
	if f == null or ancho <= 0.0:
		return tam
	var t := tam
	while t > minimo and f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > ancho:
		t -= 1
	return t


static func texto_centrado(ci: CanvasItem, f: Font, texto: String, r: Rect2, tam: int, color: Color) -> void:
	tam = tam_que_cabe(f, texto, r.size.x, tam)
	if f == null:
		return
	var w := f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var cap := tinta_de(f, "H", tam)   # [arriba, abajo] de la tinta de una mayúscula, desde la línea de base
	var base := r.position.y + r.size.y / 2.0 + (cap.y - cap.x) / 2.0 - cap.y
	ci.draw_string(f, Vector2(r.position.x + (r.size.x - w) / 2.0, base), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)


## La tinta de un carácter: Vector2(desde_la_base_hacia_arriba, hacia_abajo) en px (negativo = arriba), medida en su
## imagen (los tamaños del glifo en la fuente no siempre coinciden con lo que se dibuja). Se guarda.
static var _tintas: Dictionary = {}
static func tinta_de(f: Font, ch: String, tam: int) -> Vector2:
	var clave := "%s|%s|%d" % [f.get_rid(), ch, tam]
	if _tintas.has(clave):
		return _tintas[clave]
	var asc := f.get_ascent(tam)
	var desc := f.get_descent(tam)
	var res := Vector2(-asc * 0.7, 0.0)   # por si no se puede medir: lo típico
	var tex := TextServerManager.get_primary_interface()
	var ts := f.get_rids()
	if not ts.is_empty():
		var idx := tex.font_get_glyph_index(ts[0], tam, ch.unicode_at(0), 0)
		var off: Vector2 = tex.font_get_glyph_offset(ts[0], Vector2i(tam, 0), idx)
		var sz: Vector2 = tex.font_get_glyph_size(ts[0], Vector2i(tam, 0), idx)
		if sz.y > 0.0:
			res = Vector2(off.y, off.y + sz.y)
	_tintas[clave] = res
	return res


static func degradado_v(ci: CanvasItem, r: Rect2, arriba: Color, abajo: Color) -> void:
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	ci.draw_polygon(pts, PackedColorArray([arriba, arriba, abajo, abajo]))


static func degradado_h(ci: CanvasItem, r: Rect2, izq: Color, der: Color) -> void:
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	ci.draw_polygon(pts, PackedColorArray([izq, der, der, izq]))


## Caja de esquinas redondas con borde y sombra (usa un StyleBoxFlat al vuelo).
static func caja(ci: CanvasItem, r: Rect2, color: Color, radio: float = 3.0, borde: Color = Color(0, 0, 0, 0),
		ancho: int = 1, sombra: float = 0.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(radio))
	if borde.a > 0.0:
		sb.border_color = borde
		sb.set_border_width_all(ancho)
	if sombra > 0.0:
		sb.shadow_color = Color(0, 0, 0, 0.4)
		sb.shadow_size = int(sombra)
		sb.shadow_offset = Vector2(0, 1)
	ci.draw_style_box(sb, r)


## Chapa de latón. v2 (lo aprendido en la tienda: nada de "rectángulo amarillo"): latón envejecido,
## CEPILLADO (rayitas horizontales finas), con la luz de la lámpara (arriba a la izquierda): el bisel claro
## arriba y a la izquierda, oscuro abajo y a la derecha; su sombra corta sobre lo que la sostiene. Las placas
## grandes (rótulos, botones) llevan además un filete grabado y dos tornillos en las puntas.
static func laton(ci: CanvasItem, r: Rect2, radio: float = 3.0, brillo: float = 1.0) -> void:
	var placa := r.size.y >= 11.0 and r.size.x >= 30.0
	if r.size.y >= 6.0:   # la sombra en la superficie
		caja(ci, Rect2(r.position + Vector2(0.8, 1.2), r.size), Color(0, 0, 0, 0.35), radio)
	caja(ci, r, LATON_OSCURO, radio)
	var dentro := r.grow(-0.8)
	var sb := StyleBoxFlat.new()
	sb.bg_color = LATON.lightened(0.10 * brillo - 0.06)
	sb.set_corner_radius_all(int(maxf(radio - 1.0, 0.0)))
	ci.draw_style_box(sb, dentro)
	var claro := Color(LATON_CLARO.r, LATON_CLARO.g, LATON_CLARO.b, 0.5 * brillo)
	degradado_v(ci, Rect2(dentro.position + Vector2(1, 0.8), Vector2(dentro.size.x - 2, dentro.size.y * 0.55)), claro, Color(claro, 0.0))
	degradado_v(ci, Rect2(dentro.position + Vector2(1, dentro.size.y * 0.6), Vector2(dentro.size.x - 2, dentro.size.y * 0.4 - 0.8)),
		Color(0.25, 0.16, 0.03, 0.0), Color(0.25, 0.16, 0.03, 0.22))
	if r.size.y >= 6.0:   # el cepillado: rayitas finas, unas claras y otras oscuras, fijas
		var y := dentro.position.y + 1.6
		var i := 0
		while y < dentro.end.y - 1.0 and i < 60:
			var c := Color(1, 0.95, 0.8, 0.07) if i % 3 == 0 else Color(0.3, 0.2, 0.05, 0.05)
			ci.draw_line(Vector2(dentro.position.x + 1.5 + float(i * 7 % 5), y), Vector2(dentro.end.x - 1.5 - float(i * 3 % 4), y), c, 0.5)
			y += 1.1 + float(i % 2) * 0.4
			i += 1
	# el bisel: luz arriba y a la izquierda, sombra abajo y a la derecha
	ci.draw_line(Vector2(dentro.position.x + radio * 0.5, dentro.position.y + 0.4), Vector2(dentro.end.x - radio * 0.5, dentro.position.y + 0.4), Color(1, 0.96, 0.8, 0.55 * brillo), 0.8)
	ci.draw_line(Vector2(dentro.position.x + 0.4, dentro.position.y + radio * 0.5), Vector2(dentro.position.x + 0.4, dentro.end.y - radio * 0.5), Color(1, 0.96, 0.8, 0.3 * brillo), 0.8)
	ci.draw_line(Vector2(dentro.position.x + radio * 0.5, dentro.end.y - 0.4), Vector2(dentro.end.x - radio * 0.5, dentro.end.y - 0.4), Color(0.22, 0.14, 0.03, 0.7), 0.9)
	ci.draw_line(Vector2(dentro.end.x - 0.4, dentro.position.y + radio * 0.5), Vector2(dentro.end.x - 0.4, dentro.end.y - radio * 0.5), Color(0.22, 0.14, 0.03, 0.5), 0.8)
	if placa:
		ci.draw_rect(dentro.grow(-2.2), Color(0.25, 0.16, 0.04, 0.35), false, 0.6)                 # el filete grabado
		ci.draw_rect(Rect2(dentro.position + Vector2(2.2, 2.9), dentro.size - Vector2(4.4, 4.4)), Color(1, 0.95, 0.75, 0.18), false, 0.5)
		if r.size.x >= 44.0:
			for c in [Vector2(r.position.x + 4.2, r.position.y + r.size.y / 2.0), Vector2(r.end.x - 4.2, r.position.y + r.size.y / 2.0)]:
				tornillo(ci, c, minf(1.7, r.size.y * 0.14))


## Un tornillo de bronce con su ranura (y su sombrita).
static func tornillo(ci: CanvasItem, c: Vector2, rr: float = 1.7) -> void:
	ci.draw_circle(c + Vector2(0.35, 0.5), rr + 0.2, Color(0, 0, 0, 0.4))
	ci.draw_circle(c, rr, Color("8a7040"))
	ci.draw_circle(c + Vector2(-0.4, -0.4), rr * 0.5, Color("e2d0a0"))
	ci.draw_line(c + Vector2(-rr * 0.8, rr * 0.55), c + Vector2(rr * 0.8, -rr * 0.55), Color("3a2a10"), 0.55)


## Una mancha irregular y cerrada (lacre, gotas, sellos): radio con ondulación suave.
static func mancha(centro: Vector2, radio: float, semilla: float = 0.0, ondas: float = 0.07, puntos: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in puntos:
		var a := TAU * i / puntos
		var r := radio * (1.0 + ondas * sin(a * 3.0 + semilla) + ondas * 0.6 * sin(a * 5.0 + semilla * 1.7))
		pts.append(centro + Vector2(cos(a), sin(a)) * r)
	return pts


static func _poligono(ci: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	if pts.size() >= 3:
		ci.draw_colored_polygon(pts, color)


## Lacre de cera. t (0..1): cuánto se ha derramado; al llegar a 1 se ve el relieve del sello.
## `emblema`: "entregar" (flecha →), "devolver" (flecha ←) o "rezago" (archivo).
static func lacre(ci: CanvasItem, c: Vector2, r: float, color: Color, t: float, emblema: String, presion: float = 1.0) -> void:
	if t <= 0.0:
		return
	var e := 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)   # sale rápido y se asienta
	var rr := r * (0.15 + 0.85 * e)
	var oscuro := color.darkened(0.38)
	_poligono(ci, mancha(c + Vector2(1.2, 1.8), rr * 1.04, 1.3), Color(0, 0, 0, 0.35))                       # sombra
	if e > 0.4:   # la gota que se escurre
		_poligono(ci, mancha(c + Vector2(rr * 0.55, rr * 0.95), rr * 0.28, 0.5, 0.07, 14), oscuro)
	_poligono(ci, mancha(c, rr, 0.0), oscuro)                                                                # borde oscuro
	_poligono(ci, mancha(c, rr * 0.9, 0.4), color)                                                           # cuerpo
	_poligono(ci, mancha(c + Vector2(-rr * 0.12, -rr * 0.16), rr * 0.55, 2.0), Color(1, 1, 1, 0.16))        # brillo
	if t < 0.999:   # la marca aparece SOLO cuando el sello aprieta (antes la cera está lisa)
		return
	# el relieve del sello: aro y emblema, una vez en claro (arriba-izquierda) y otra en oscuro
	for pasada in 2:
		var off := Vector2(-0.6, -0.6) if pasada == 0 else Vector2(0.6, 0.7)
		var col := Color(1, 1, 1, 0.28 * presion) if pasada == 0 else Color(0, 0, 0, 0.5 * presion)
		ci.draw_arc(c + off, rr * 0.68, 0.0, TAU, 28, col, 1.0)
		_emblema(ci, c + off, rr * 0.42, emblema, col)


static func _emblema(ci: CanvasItem, c: Vector2, s: float, emblema: String, col: Color) -> void:
	match emblema:
		"entregar":
			ci.draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), col, 1.2)
			ci.draw_line(c + Vector2(s, 0), c + Vector2(s * 0.3, -s * 0.6), col, 1.2)
			ci.draw_line(c + Vector2(s, 0), c + Vector2(s * 0.3, s * 0.6), col, 1.2)
		"devolver":
			ci.draw_line(c + Vector2(s, 0), c + Vector2(-s, 0), col, 1.2)
			ci.draw_line(c + Vector2(-s, 0), c + Vector2(-s * 0.3, -s * 0.6), col, 1.2)
			ci.draw_line(c + Vector2(-s, 0), c + Vector2(-s * 0.3, s * 0.6), col, 1.2)
		_:
			ci.draw_rect(Rect2(c + Vector2(-s, -s * 0.7), Vector2(s * 2.0, s * 1.4)), col, false, 1.1)
			ci.draw_line(c + Vector2(-s, -s * 0.15), c + Vector2(s, -s * 0.15), col, 1.0)
			ci.draw_line(c + Vector2(-s * 0.3, s * 0.25), c + Vector2(s * 0.3, s * 0.25), col, 1.0)


## Los tres colores de cera: entregar (verde bosque), devolver (azul tinta), rezago (rojo lacre).
static func color_lacre(sello: String) -> Color:
	match sello:
		"entregar":
			return Color("2f7a45")
		"devolver":
			return Color("2f4f93")
		_:
			return Color("a42a2a")


## UN PAPEL DE VERDAD (lo aprendido con el papelito de la Nena y la boleta): orillas cortadas a mano
## (irregulares, fijas por `semilla`), su sombra corrida abajo a la derecha y más lejos donde se levanta,
## grano de papel, la luz de la lámpara en degradé (claro arriba a la izquierda, tibio y oscuro abajo a la
## derecha) y una esquina de abajo que se levanta. `orilla`: "arrancada" (arriba, hoja de cuaderno),
## "dentada" (arriba y abajo, tira de máquina) o "lisa". `alzada` 0..1: cuánto se separa de la superficie.
## (la lupa redibuja la mesa en un recorte chico): un Control que dibuja FUERA de su rectángulo (o que mide 0)
## queda descartado por el recorte y no se ve bajo el cristal. Llamarlo al principio de su `_draw`.
static func sin_recorte(ci: CanvasItem) -> void:
	RenderingServer.canvas_item_set_custom_rect(ci.get_canvas_item(), true, Rect2(-4000, -4000, 8000, 8000))


static func papel(ci: CanvasItem, r: Rect2, color: Color, semilla: int = 0, orilla: String = "lisa", alzada: float = 0.3) -> void:
	var forma := forma_papel(r, semilla, orilla)
	for k in 4:   # la sombra: más lejos abajo (donde el papel se levanta)
		var sombra := PackedVector2Array()
		for q in forma:
			var t := clampf((q.y - r.position.y) / maxf(r.size.y, 1.0), 0.0, 1.0)
			sombra.append(q + Vector2(0.8 + 1.8 * t * (0.5 + alzada), 1.1 + 3.0 * t * (0.5 + alzada)) + Vector2(k, k) * 0.6)
		ci.draw_colored_polygon(sombra, Color(0, 0, 0, 0.07))
	ci.draw_colored_polygon(forma, color)
	var g := Estilo.grano_papel()
	if g:
		# (20-oct, Esteban: «la textura de la hoja de la radio está bugeada») en un papel más grande que el grano las UV pasan
		# de 1 y, sin repetición, el borde se estira en rayas: el grano se repite
		if ci.texture_repeat != CanvasItem.TEXTURE_REPEAT_ENABLED:
			ci.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		var uvs := PackedVector2Array()
		for q in forma:
			uvs.append((q + Vector2(37, 11) * float(semilla % 5)) / g.get_size())
		ci.draw_polygon(forma, PackedColorArray([Color(1, 1, 1, 0.85)]), uvs, g)
	var luz := PackedColorArray()   # la lámpara: degradé por vértice
	for q in forma:
		var d := clampf((q.x - r.position.x) / maxf(r.size.x, 1.0) * 0.45 + (q.y - r.position.y) / maxf(r.size.y, 1.0) * 0.75, 0.0, 1.0)
		luz.append(Color(0.35, 0.22, 0.08, 0.02 + 0.12 * d * d))
	ci.draw_polygon(forma, luz)
	# la esquina de abajo a la derecha, levantada: su revés claro
	var e := r.end
	ci.draw_colored_polygon(PackedVector2Array([e + Vector2(-6, 0), e + Vector2(0, -5), e + Vector2(-5, -4)]), color.darkened(0.08))
	ci.draw_polyline(forma + PackedVector2Array([forma[0]]), Color(0.5, 0.36, 0.18, 0.2), 0.7, true)


## El contorno de `papel` (para recortar cosas a la misma forma). Siempre válido: si con una semilla el
## contorno se cruza (pasa con algunas dentadas), se prueba la siguiente; en último caso, un rectángulo.
static func forma_papel(r: Rect2, semilla: int = 0, orilla: String = "lisa") -> PackedVector2Array:
	for intento in 6:
		var f := _forma_papel(r, semilla + intento * 101, orilla)
		if not Geometry2D.triangulate_polygon(f).is_empty():
			return f
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


static func _forma_papel(r: Rect2, semilla: int, orilla: String) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 + semilla * 131
	var pts := PackedVector2Array()
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	# arriba, de izquierda a derecha
	var x := x0
	var arriba := true
	while x < x1:
		var dy := 0.0
		if orilla == "dentada":
			dy = rng.randf_range(1.8, 3.2) if arriba else rng.randf_range(0.0, 0.8)
		elif orilla == "arrancada":
			dy = rng.randf_range(0.4, 2.0)
		else:
			dy = rng.randf_range(0.0, 0.35)
		pts.append(Vector2(x, y0 + dy))
		x += rng.randf_range(2.4, 4.0) if orilla != "lisa" else rng.randf_range(8.0, 14.0)
		arriba = not arriba
	pts.append(Vector2(x1, y0 + 0.6))
	pts.append(Vector2(x1 + rng.randf_range(-0.3, 0.3), (y0 + y1) / 2.0))
	pts.append(Vector2(x1 - 0.6, y1 - 5.0))
	pts.append(Vector2(x1 - 6.0, y1))   # la esquina levantada
	# abajo, de derecha a izquierda
	x = x1 - 9.0
	arriba = true
	while x > x0:
		var dy := 0.0
		if orilla == "dentada":
			dy = rng.randf_range(1.8, 3.2) if arriba else rng.randf_range(0.0, 0.8)
		else:
			dy = rng.randf_range(0.0, 0.35)
		pts.append(Vector2(x, y1 - dy))
		x -= rng.randf_range(2.4, 4.0) if orilla == "dentada" else rng.randf_range(8.0, 14.0)
		arriba = not arriba
	pts.append(Vector2(x0, y1 - 0.5))
	pts.append(Vector2(x0 + rng.randf_range(-0.3, 0.3), (y0 + y1) / 2.0))
	return pts


## Viste un contenedor (PanelContainer, MarginContainer…) como un PAPEL de verdad (ver `papel`): sin caja
## de estilo; el papel se dibuja detrás de su contenido, y se repinta solo cuando cambia de tamaño.
static func vestir_papel(c: Control, color: Color, semilla: int = 0, orilla: String = "lisa", margen: float = 10.0) -> void:
	var vacio := StyleBoxEmpty.new()
	vacio.set_content_margin_all(margen)
	vacio.content_margin_top = margen + (2.0 if orilla != "lisa" else 0.0)
	c.add_theme_stylebox_override("panel", vacio)
	c.draw.connect(func(): papel(c, Rect2(Vector2.ZERO, c.size), color, semilla, orilla, 0.25))
	c.resized.connect(c.queue_redraw)


## Una tabla de madera barnizada (paneles, atril): madera, bisel con la luz de la lámpara, esquineras de
## bronce atornilladas y su sombra blanda.
static func tabla(ci: CanvasItem, r: Rect2) -> void:
	for k in 5:
		caja(ci, Rect2(r.position + Vector2(1.5, 2.5) + Vector2(k, k) * 0.9, r.size), Color(0, 0, 0, 0.09), 4.0)
	var m := Estilo.madera()
	if m:
		ci.draw_texture_rect(m, r, true, Color(0.40, 0.26, 0.16))
	else:
		ci.draw_rect(r, MADERA_OSCURA)
	degradado_v(ci, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.4)), Color(1, 0.9, 0.7, 0.07), Color(1, 0.9, 0.7, 0.0))
	degradado_v(ci, Rect2(r.position + Vector2(0, r.size.y * 0.6), Vector2(r.size.x, r.size.y * 0.4)), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.18))
	ci.draw_line(r.position + Vector2(1, 0.5), Vector2(r.end.x - 1, r.position.y + 0.5), Color(1, 0.9, 0.7, 0.35), 1.0)
	ci.draw_line(r.position + Vector2(0.5, 1), Vector2(r.position.x + 0.5, r.end.y - 1), Color(1, 0.9, 0.7, 0.18), 1.0)
	ci.draw_line(Vector2(r.position.x + 1, r.end.y - 0.5), r.end - Vector2(1, 0.5), Color(0, 0, 0, 0.6), 1.0)
	ci.draw_line(Vector2(r.end.x - 0.5, r.position.y + 1), r.end - Vector2(0.5, 1), Color(0, 0, 0, 0.45), 1.0)
	for esq in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var sx := 1.0 if esq.x <= r.position.x + 0.1 else -1.0
		var sy := 1.0 if esq.y <= r.position.y + 0.1 else -1.0
		var tri := PackedVector2Array([esq, esq + Vector2(11 * sx, 0), esq + Vector2(0, 11 * sy)])
		ci.draw_colored_polygon(tri, LATON_OSCURO)
		ci.draw_colored_polygon(PackedVector2Array([esq + Vector2(sx, sy) * 0.8, esq + Vector2(9.5 * sx, sy * 0.8), esq + Vector2(sx * 0.8, 9.5 * sy)]), LATON.lightened(0.05))
		ci.draw_line(esq + Vector2(sx, sy) * 0.8, esq + Vector2(9.5 * sx, sy * 0.8), Color(1, 0.95, 0.8, 0.5), 0.6)
		tornillo(ci, esq + Vector2(3.6 * sx, 3.6 * sy), 1.1)


## Una pieza de MADERA de verdad (la foto, teñida), con la luz de la lámpara: canto claro arriba y a la
## izquierda, oscuro abajo y a la derecha. `tono`: el tinte (más claro = madera más clara).
static func madera_pieza(ci: CanvasItem, r: Rect2, tono: Color = Color(0.5, 0.33, 0.2), radio: float = 2.0) -> void:
	caja(ci, r, Color("24160c"), radio)
	var m := Estilo.madera()
	if m:
		ci.draw_texture_rect(m, r.grow(-0.7), true, tono)
	else:
		caja(ci, r.grow(-0.7), tono, radio)
	degradado_v(ci, Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, minf(8.0, r.size.y * 0.4))), Color(1, 0.88, 0.65, 0.22), Color(1, 0.88, 0.65, 0.0))
	ci.draw_line(r.position + Vector2(radio, 0.6), Vector2(r.end.x - radio, r.position.y + 0.6), Color(1, 0.88, 0.65, 0.4), 0.8)
	ci.draw_line(Vector2(r.position.x + radio, r.end.y - 0.5), r.end - Vector2(radio, 0.5), Color(0, 0, 0, 0.55), 1.0)


## El hueco de una caja (lo de adentro): oscuro, con la sombra que deja el borde de arriba y el de la
## izquierda (la lámpara está arriba a la izquierda).
static func hueco(ci: CanvasItem, r: Rect2, color: Color = Color("1e140c")) -> void:
	caja(ci, r, color, 2.0)
	degradado_v(ci, Rect2(r.position, Vector2(r.size.x, minf(14.0, r.size.y * 0.4))), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.0))
	degradado_h(ci, Rect2(r.position, Vector2(minf(8.0, r.size.x * 0.2), r.size.y)), Color(0, 0, 0, 0.4), Color(0, 0, 0, 0.0))
	ci.draw_line(Vector2(r.position.x + 2, r.end.y - 0.5), r.end - Vector2(2, 0.5), Color(1, 0.88, 0.65, 0.12), 1.0)


## CARTÓN de caja (kraft): el papel de la foto teñido café, con la onda del corrugado apenas.
static func carton(ci: CanvasItem, r: Rect2, tono: Color = Color("a4824e")) -> void:
	caja(ci, r, tono.darkened(0.45), 2.0)
	caja(ci, r.grow(-0.7), tono, 2.0)
	var g := Estilo.grano_papel()
	if g:
		ci.draw_texture_rect(g, r.grow(-0.7), true, Color(1, 1, 1, 0.9))
	var y := r.position.y + 3.0
	while y < r.end.y - 2.0:   # el corrugado, que se nota por debajo del papel
		ci.draw_line(Vector2(r.position.x + 2, y), Vector2(r.end.x - 2, y), Color(0.3, 0.2, 0.08, 0.06), 1.0)
		y += 3.0
	degradado_v(ci, Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, minf(7.0, r.size.y * 0.4))), Color(1, 0.92, 0.75, 0.25), Color(1, 0.92, 0.75, 0.0))
	ci.draw_line(Vector2(r.position.x + 2, r.end.y - 0.5), r.end - Vector2(2, 0.5), Color(0, 0, 0, 0.45), 1.0)


## UN SOBRE de papel de verdad, visto por detrás (con la solapa) o por delante: orillas apenas
## irregulares, grano, luz de lámpara, la solapa en V con su sombrita, y el lacre si se da `lacre`.
static func sobre(ci: CanvasItem, r: Rect2, color: Color, semilla: int = 0, solapa: bool = true, lacre_col: Color = Color(0, 0, 0, 0)) -> void:
	papel(ci, r, color, semilla, "lisa", 0.15)
	if solapa:
		var c := Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.52)
		var a := r.position + Vector2(1, 1)
		var b := Vector2(r.end.x - 1, r.position.y + 1)
		ci.draw_colored_polygon(PackedVector2Array([a, b, c]), Color(1, 1, 1, 0.06))                       # la solapa, un pelo más clara
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 0.5), c + Vector2(4, 0.5), c + Vector2(0, 2.0)]), Color(0, 0, 0, 0.08))
		ci.draw_line(a, c, Color(0.42, 0.33, 0.2, 0.45), 0.8)
		ci.draw_line(b, c, Color(0.42, 0.33, 0.2, 0.45), 0.8)
		ci.draw_line(a + Vector2(0, 1.0), c + Vector2(0, 1.0), Color(0, 0, 0, 0.08), 1.0)   # la sombrita del borde
		ci.draw_line(b + Vector2(0, 1.0), c + Vector2(0, 1.0), Color(0, 0, 0, 0.08), 1.0)
		if lacre_col.a > 0.0:
			lacre(ci, c, minf(r.size.x, r.size.y) * 0.1, lacre_col, 1.0, "")


## El nombre de una cosa en un pedacito de CINTA DE ENMASCARAR escrito a mano (como en una oficina):
## papel crema translúcido, puntas cortadas a mano, un pelito girada (fija por el texto) y su sombra.
## El PORTAETIQUETAS de bronce con su tarjeta a máquina: el mismo en las tres estaciones de la
## columna (entrada, sobres nuevos, salida), así se leen como una familia. Abierto arriba para meter la
## tarjeta, con sus dos tornillos.
static func portaetiqueta(ci: CanvasItem, r: Rect2, t: String, tam: int = 7, apagado: float = 1.0) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(1, 1.5), r.size), Color(0, 0, 0, 0.25))
	ci.draw_rect(Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 4)), Color("efe6cc") * Color(apagado, apagado, apagado))
	var f: Font = Estilo.fuente(Estilo.F_MAQUINA)
	if f:
		tam = tam_que_cabe(f, t, r.size.x - 4.0, tam)
		ci.draw_string(f, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + tam * 0.36), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, tam, Color("2b2b33"))
	for lado in [Rect2(r.position, Vector2(2.2, r.size.y)), Rect2(Vector2(r.end.x - 2.2, r.position.y), Vector2(2.2, r.size.y)),
			Rect2(Vector2(r.position.x, r.end.y - 2.2), Vector2(r.size.x, 2.2))]:
		laton(ci, lado, 0.6, apagado)
	tornillo(ci, r.position + Vector2(1.1, r.size.y * 0.5), 0.9)
	tornillo(ci, Vector2(r.end.x - 1.1, r.position.y + r.size.y * 0.5), 0.9)


## Como `capitalize()` (cada palabra con mayúscula inicial y el resto en minúscula), pero las siglas cortas quedan
## enteras: «UV» no pasa a «Uv».
static func mayusculas_iniciales(t: String) -> String:
	if TranslationServer.get_locale().begins_with("ru"):   # en ruso solo la primera palabra: «Нож для писем», no «Нож Для Писем»
		if t.length() <= 3 and t == t.to_upper():   # las siglas cortas quedan enteras («UV»)
			return t
		return t.substr(0, 1).to_upper() + t.substr(1).to_lower()
	var out: PackedStringArray = []
	for w in t.split(" "):
		if w.length() <= 2 and w == w.to_upper():
			out.append(w)
		else:
			out.append(w.substr(0, 1).to_upper() + w.substr(1).to_lower())
	return " ".join(out)


static func cinta(ci: CanvasItem, t: String, centro: Vector2, tam: int = 7, activa: bool = false) -> void:
	var f := Estilo.fuente(Estilo.F_MANO)
	if f == null:
		return
	var texto := mayusculas_iniciales(t) if TranslationServer.get_locale().begins_with("ru") else t.capitalize()
	var ancho := f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + 8.0
	var alto := float(tam) + 1.0
	var giro := (float(absi(hash(t)) % 9) - 4.0) * 0.012
	ci.draw_set_transform(centro, giro, Vector2.ONE)
	var a := -ancho / 2.0
	var b := ancho / 2.0
	var h := alto / 2.0
	var forma := PackedVector2Array([Vector2(a, -h), Vector2(a + 1.2, -h * 0.3), Vector2(a - 0.4, h * 0.2), Vector2(a + 0.8, h),
		Vector2(b, h), Vector2(b - 1.0, h * 0.4), Vector2(b + 0.5, -h * 0.1), Vector2(b - 0.6, -h)])
	var sombra := PackedVector2Array()
	for q in forma:
		sombra.append(q + Vector2(0.5, 0.8))
	ci.draw_colored_polygon(sombra, Color(0, 0, 0, 0.18))
	ci.draw_colored_polygon(forma, Color(0.93, 0.88, 0.74, 0.92) if not activa else Color(1.0, 0.92, 0.66, 0.95))
	ci.draw_line(Vector2(a + 1, -h + 0.5), Vector2(b - 1, -h + 0.5), Color(1, 1, 1, 0.35), 0.5)
	ci.draw_string(f, Vector2(a, h - 2.2), texto, HORIZONTAL_ALIGNMENT_CENTER, ancho, tam, Color(0.22, 0.2, 0.24, 0.9))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## (19-oct) Una INSIGNIA de «hay N cosas nuevas»: un sello de lacre rojo con el número en blanco (la lata, las
## pestañas). Círculos opacos uno sobre otro: nada semitransparente que se oscurezca donde se pisa.
static func insignia(ci: CanvasItem, c: Vector2, n: int) -> void:
	var t := str(n) if n < 100 else "99"
	var r := 6.5 if t.length() == 1 else 7.5
	ci.draw_circle(c + Vector2(0.5, 1.1), r, Color(0, 0, 0, 0.35))
	ci.draw_circle(c, r, Color("7e1410"))
	ci.draw_circle(c + Vector2(-0.3, -0.4), r - 1.0, Color("c42a20"))
	var f: Font = load("res://art/fonts/courier_prime_bold.ttf")
	texto_centrado(ci, f, t, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), 9, Color(1, 0.97, 0.92))
