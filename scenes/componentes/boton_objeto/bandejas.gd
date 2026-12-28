extends "res://scenes/componentes/boton_objeto/iconos.gd"
## BOTON_OBJETO, capa 4: la ENTRADA (el montón de sobres) y la caja de SOBRES NUEVOS.

## LA BANDEJA DE ENTRADA (Esteban: que tenga el mismo cariño que el cajón de salida): una bandeja de
## madera de oficina, vista desde arriba, con las cartas de la noche TIRADAS boca arriba en un montón, cada
## una ladeada a su manera y con su aspecto de verdad (su papel, su estampilla, el ribete de correo aéreo, el
## matasellos y la dirección a mano). La de arriba es la próxima: al pasar el ratón se levanta y se corre
## hacia la mesa (adonde va). Frente con el mismo portaetiquetas de bronce que el cajón y la cuenta a lápiz.
func _bandeja(_d: Vector2) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var w := size.x
	var h := size.y
	Dibujo.caja(self, Rect2(3, 7, w - 4.0, h - 6.0), Color(0, 0, 0, 0.35), 4.0)
	var madera := Color(0.44, 0.29, 0.17)
	Dibujo.madera_pieza(self, Rect2(1, 3, w - 2.0, h - 5.0), madera, 3.0)
	# el piso de la bandeja, hundido: la pared de atrás y la de la derecha en sombra (la lámpara, arriba a la izq.)
	var piso := Rect2(6, 7, w - 12.0, h - 27.0)
	Dibujo.degradado_v(self, piso, madera.darkened(0.3), madera.darkened(0.08))
	draw_rect(Rect2(piso.position, Vector2(piso.size.x, 3.0)), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(Vector2(piso.end.x - 3.0, piso.position.y), Vector2(3.0, piso.size.y)), Color(0, 0, 0, 0.25))
	draw_line(piso.position + Vector2(0, piso.size.y), piso.end, Color(1, 0.88, 0.65, 0.18), 1.0)
	# las cartas, tiradas: de la de abajo (la última) a la de arriba (la próxima)
	var n := pila.size()
	for i in n:
		var c: Dictionary = pila[i]
		if str(c.get("id", "")) == oculta:
			continue
		var arriba := i == n - 1
		var alza := _alza if arriba else 0.0
		var tam := CARTA_BANDEJA
		var pose := _pose_en_bandeja(i, n, c, alza)
		var azar: RandomNumberGenerator = pose[3]
		var centro: Vector2 = pose[0]
		var ang: float = pose[1]
		var esc: float = pose[2]
		draw_set_transform(centro + Vector2(1.6 + 3.5 * alza, 2.0 + 3.5 * alza), ang, Vector2(esc, esc))
		Dibujo.caja(self, Rect2(-tam / 2.0, tam), Color(0, 0, 0, 0.26 - 0.08 * alza), 2.5 + 2.0 * alza)
		draw_set_transform(centro, ang, Vector2(esc, esc))
		var t := _sobre_real(str(c.get("id", "")))
		if t:   # (Esteban: «verlas tal cual son»): el sobre de verdad de esa carta, en chico
			draw_texture_rect(t, Rect2(-tam / 2.0, tam), false)
		else:
			_carta_boca_arriba(Rect2(-tam / 2.0, tam), c, azar)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# el frente: una tabla con el portaetiquetas y, encima, la cuenta a lápiz en un papelito
	var fr := Rect2(1, h - 20.0, w - 2.0, 19.0)
	Dibujo.madera_pieza(self, fr, Color(0.5, 0.33, 0.2), 3.0)
	draw_line(fr.position + Vector2(3, 0.8), Vector2(fr.end.x - 3.0, fr.position.y + 0.8), Color(1, 0.88, 0.65, 0.35), 1.0)
	Dibujo.portaetiqueta(self, Rect2(fr.position + Vector2(fr.size.x * 0.5 - 30.0, 3.5), Vector2(60, 12)), tr("ENTRADA"))
	if cuenta > 0:
		var pc := Rect2(w - 30.0, h - 30.0, 22.0, 16.0)
		draw_set_transform(pc.position + pc.size / 2.0, 0.08, Vector2.ONE)
		Dibujo.papel(self, Rect2(-pc.size / 2.0, pc.size), Color("efe8d4"), 9, "arrancada", 0.2)
		var fm := Estilo.fuente(Estilo.F_ELISEO)
		if fm:
			draw_string(fm, Vector2(-pc.size.x / 2.0, 4.5), "%d" % cuenta, HORIZONTAL_ALIGNMENT_CENTER, pc.size.x, 14, Color(0.25, 0.25, 0.3, 0.9))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _sobre_real(id: String) -> Texture2D:
	if id == "":
		return null
	if not _sobres_vp.has(id):
		var c: Dictionary = Juego.carta(id)
		if c.is_empty():
			return null
		var vp := SubViewport.new()
		vp.size = Vector2i(CARTA_BANDEJA * 4.0)
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(vp)
		var v: Control = load("res://scenes/componentes/sobre_visual.gd").new()
		v.size = Vector2(vp.size)
		v.aplicar(c)
		v.rotation = 0.0
		v.sombra = false
		var so: Dictionary = c.get("sobre", {})
		v.fuente = Estilo.fuente_carta(c)
		v.tinta = Color(Estilo.tinta(str(c.get("letra", ""))))
		v.titulo = ""
		v.principal = str(so.get("frente", "")).replace(" / ", "\n")
		var extra: Array = []
		for k in ["membrete", "inscripcion"]:
			if so.has(k):
				extra.append(str(so[k]).replace("_", " "))
		v.secundario = "\n".join(extra)
		vp.add_child(v)
		_sobres_vp[id] = vp
		if not get_tree().process_frame.is_connected(queue_redraw):   # se dibuja cuando el sobre esté listo
			get_tree().process_frame.connect(queue_redraw, CONNECT_ONE_SHOT)
	var t: ViewportTexture = (_sobres_vp[id] as SubViewport).get_texture()
	return t


## Dónde queda la carta i (de n) en el montón de la bandeja: [centro local, ángulo, escala, su azar ya usado].
func _pose_en_bandeja(i: int, n: int, c: Dictionary, alza: float) -> Array:
	var azar := RandomNumberGenerator.new()
	azar.seed = absi(str(c.get("id", "")).hash())
	var arriba := i == n - 1
	var lado := -1.0 if i % 2 == 0 else 1.0   # tiradas a un lado y al otro: que asome cada una
	var centro := Vector2(size.x * 0.5 - 6.0 + lado * azar.randf_range(4.0, 15.0), 9.0 + CARTA_BANDEJA.y * 0.5 + azar.randf_range(-2.0, 3.0))
	centro += Vector2(5.0, -2.5) * alza                                   # hacia la mesa
	var ang := lado * azar.randf_range(0.05, 0.2) * (0.4 if arriba else 1.0)
	return [centro, ang, 1.0 + 0.05 * alza, azar]


## La pose (en global) de una carta del montón: adonde aterriza la que viene volando del saco.
## { centro, angulo, ancho } — {} si no está en la pila.
func pose_carta(id: String) -> Dictionary:
	for i in pila.size():
		if str(pila[i].get("id", "")) == id:
			var p := _pose_en_bandeja(i, pila.size(), pila[i], 0.0)
			var g := get_global_transform()
			return {"centro": g * (p[0] as Vector2), "angulo": float(p[1]), "ancho": CARTA_BANDEJA.x * g.get_scale().x}
	return {}


## Una carta de la bandeja, boca arriba (el frente): su papel, el ribete si es de correo aéreo, la estampilla
## con su borde dentado, el matasellos encima y la dirección escrita a mano en renglones.
func _carta_boca_arriba(r: Rect2, c: Dictionary, azar: RandomNumberGenerator) -> void:
	var papel: Color = c.get("papel", Color("e9dcc0"))
	Dibujo.sobre(self, r, papel, azar.randi() % 50, false)
	if c.get("franjas", false):
		var largo := 4.0
		var cols := [c.get("franja_color", Color("b23a3a")), Color("2f4f93") if Color(c.get("franja_color", Color.RED)).r > 0.5 else Color("b23a3a")]
		var k := 0
		var x := r.position.x + 1.0
		while x < r.end.x - 1.0 and k < 40:
			draw_line(Vector2(x, r.position.y + 1.2), Vector2(minf(x + largo * 0.6, r.end.x - 1.0), r.position.y + 1.2), cols[k % 2], 1.6)
			draw_line(Vector2(x, r.end.y - 1.2), Vector2(minf(x + largo * 0.6, r.end.x - 1.0), r.end.y - 1.2), cols[k % 2], 1.6)
			x += largo
			k += 1
	var est := Rect2(r.end.x - 11.0, r.position.y + 3.0, 8.0, 9.5)
	draw_rect(est.grow(0.8), Color(0.97, 0.95, 0.9))
	draw_rect(est, c.get("estampilla", Color("c9824a")))
	draw_rect(Rect2(est.position + Vector2(1.5, 1.5), est.size - Vector2(3, 4)), Color(1, 1, 1, 0.18))
	draw_arc(est.position + Vector2(-1.0, est.size.y * 0.5), 5.0, -1.2, 1.2, 12, Color(0.2, 0.2, 0.25, 0.45), 0.6, true)   # matasellos
	draw_arc(est.position + Vector2(-1.0, est.size.y * 0.5), 3.4, -1.2, 1.2, 10, Color(0.2, 0.2, 0.25, 0.35), 0.5, true)
	var tinta := Color(0.1, 0.13, 0.28, 0.8)
	for k in 3:   # la dirección a mano: renglones finos, cortados en palabras
		var y := r.position.y + r.size.y * (0.5 + k * 0.14)
		var x := r.position.x + r.size.x * (0.22 + 0.03 * k)
		var fin := x + r.size.x * azar.randf_range(0.38, 0.52)
		while x < fin:
			var palabra := azar.randf_range(3.0, 8.0)
			var pts := PackedVector2Array()
			for m in 5:
				var t := float(m) / 4.0
				pts.append(Vector2(x + palabra * t, y + sin(t * 6.0 + x) * 0.35))
			draw_polyline(pts, tinta, 0.6, true)
			x += palabra + 1.8


## LA CAJA DE SOBRES NUEVOS: una caja de cartón abierta, vista desde arriba, con las solapas dobladas
## hacia atrás y el fajo de sobres en blanco de la oficina adentro; del fajo se ve el grosor, hoja por hoja,
## por el costado. Al pasar el ratón (o cuando toca usarlo: `invitar`), el de arriba asoma fuera de la caja.
## Frente de cartón con el mismo portaetiquetas de bronce.
func _sobres(_d: Vector2) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var w := size.x
	var h := size.y
	var dim := 0.55 if disabled else 1.0
	var gris := Color(dim, dim, dim)
	Dibujo.caja(self, Rect2(3, 9, w - 4.0, h - 8.0), Color(0, 0, 0, 0.35), 4.0)
	var carton := Color("a07e4a") * gris
	# las solapas de atrás, dobladas hacia afuera (más claras: les da la lámpara)
	draw_colored_polygon(PackedVector2Array([Vector2(8, 7), Vector2(w - 8.0, 7), Vector2(w - 16.0, 1), Vector2(16, 1)]), carton.lightened(0.12))
	draw_line(Vector2(16, 1.3), Vector2(w - 16.0, 1.3), Color(1, 0.95, 0.8, 0.3 * dim), 0.8)
	Dibujo.carton(self, Rect2(2, 6, w - 4.0, h - 10.0), carton)
	# adentro: el fondo en sombra y las paredes de cartón (la izquierda con luz, la derecha y la de atrás en sombra)
	var den := Rect2(7, 10, w - 14.0, h - 36.0)
	draw_rect(den, Color("4a3820") * gris)
	draw_rect(Rect2(den.position, Vector2(den.size.x, 3.0)), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(Vector2(den.end.x - 3.0, den.position.y), Vector2(3.0, den.size.y)), Color(0, 0, 0, 0.25))
	# el fajo: hojas apiladas; del costado y de abajo se ve el grosor, hoja por hoja
	var fajo := Rect2(den.position + Vector2(5, 3), Vector2(den.size.x - 12.0, den.size.y - 3.0))
	for k in 6:
		var off := Vector2(0.5, 0.9) * float(5 - k)
		draw_rect(Rect2(fajo.position + off, fajo.size), Color("e6dfca").darkened(0.05 * float(5 - k)) * gris)
		draw_line(fajo.position + off + Vector2(0, fajo.size.y), fajo.position + off + fajo.size, Color(0.45, 0.38, 0.26, 0.35), 0.5)
	# el de arriba: asoma al pasar el ratón; si toca usarlo, se ofrece solo de vez en cuando
	var ofrece := 0.0
	if invitar and not disabled:
		ofrece = maxf(0.0, sin(Time.get_ticks_msec() / 1000.0 * 2.2)) * 0.35
		queue_redraw()
	var sale := maxf(_alza, ofrece)
	var r := Rect2(fajo.position + Vector2(1.0 * sale, -6.0 * sale), fajo.size)
	Dibujo.caja(self, Rect2(r.position + Vector2(1.2 + 2.0 * sale, 1.6 + 2.5 * sale), r.size), Color(0, 0, 0, 0.18 + 0.1 * sale), 2.0 + 2.0 * sale)
	Dibujo.sobre(self, r, Color("eee8d6").lightened(0.04 * sale) * gris, 21, false)
	var azul := Color(0.2, 0.3, 0.45, 0.7 * dim)
	var cb := r.position + Vector2(8, 7)
	draw_arc(cb, 3.0, PI * 0.15, PI * 1.85, 12, azul, 1.0)
	draw_line(cb + Vector2(3, 1), cb + Vector2(7.5, 3), azul, 1.0)
	draw_line(r.position + Vector2(14, 6), r.position + Vector2(44, 6), Color(azul.r, azul.g, azul.b, 0.45), 1.0)
	draw_line(r.position + Vector2(14, 9), r.position + Vector2(36, 9), Color(azul.r, azul.g, azul.b, 0.3), 1.0)
	draw_rect(Rect2(r.end.x - 15.0, r.position.y + 3.0, 11.0, 9.0), Color(0.75, 0.25, 0.2, 0.35 * dim), false, 0.8)   # franqueo pagado
	for k in 3:   # las líneas para la dirección
		draw_line(Vector2(r.position.x + r.size.x * 0.3, r.position.y + 21.0 + k * 6.0), Vector2(r.position.x + r.size.x * 0.9, r.position.y + 21.0 + k * 6.0), Color(0.4, 0.35, 0.25, 0.25), 1.0)
	# el frente de la caja: cartón con la marca impresa y el portaetiquetas
	var fr := Rect2(1, h - 24.0, w - 2.0, 23.0)
	Dibujo.carton(self, fr, Color("a68450") * gris)
	draw_line(fr.position + Vector2(3, 0.8), Vector2(fr.end.x - 3.0, fr.position.y + 0.8), Color(1, 0.92, 0.7, 0.3 * dim), 1.0)
	Dibujo.portaetiqueta(self, Rect2(fr.position + Vector2(fr.size.x * 0.5 - 38.0, 5.5), Vector2(76, 12)), tr("SOBRES NUEVOS"), 7, dim)
	var fm := Estilo.fuente(Estilo.F_MAQUINA)
	if fm:   # la marca impresa de la caja, en tinta desvaída
		draw_string(fm, fr.position + Vector2(5, 20.5), tr("CORREOS · 100 u."), HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color(0.55, 0.15, 0.12, 0.45 * dim))
