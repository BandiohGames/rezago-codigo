extends "res://scenes/componentes/mesa/sellar.gd"
## LA MESA DE LECTURA, capa 3: mirar: la lupa, las zonas del sobre, las frases que se marcan y lo que se ve.

## Qué lado del sobre (o la hoja) hay bajo el punto global `g`, y en qué punto 0..1: [lado, punto] o [].
func _lado_y_punto(g: Vector2) -> Array:
	# (playtest 15-oct: «lo encuentra infinitamente», «con el sobre en grande no me deja anotar»): el sobre traído al
	# centro está ENCIMA de la hoja; antes se preguntaba primero por la hoja, y la lupa examinaba lo de abajo
	if _sobre_grande:
		var sg := _btn_sobre.get_global_transform().affine_inverse() * g
		if Rect2(Vector2.ZERO, _btn_sobre.size).has_point(sg):
			return ["dorso" if _volteado else "frente", sg / _btn_sobre.size]
	if _capa_lupa.visible and _fondo_carta.visible:
		var l := _capa_lupa.get_global_transform().affine_inverse() * g
		if Rect2(Vector2.ZERO, _capa_lupa.size).has_point(l):
			return ["hoja", l / _capa_lupa.size]
	var s := _btn_sobre.get_global_transform().affine_inverse() * g
	if Rect2(Vector2.ZERO, _btn_sobre.size).has_point(s):
		return ["dorso" if _volteado else "frente", s / _btn_sobre.size]
	return []


## ¿Hay algo por descubrir bajo el cristal? (solo lo que aún no se ha examinado)
func _zona_bajo(g: Vector2) -> String:
	if carta_id == "" or ocupada():
		return ""
	var herr := "uv" if _uv else "lupa"
	var lp := _lado_y_punto(g)
	if lp.is_empty():
		return ""
	var zona := zona_en(Juego.zonas_de_lupa(carta_id, herr), lp[0], lp[1], _puntos_dibujados(herr))
	if zona != "" and zona in Juego.estados[carta_id][herr]:
		return ""
	for z in Juego.zonas(carta_id, herr):   # (19-oct) lo que ya está en las notas (se vio a simple vista): no hay nada que «cargar»
		if z["zona"] == zona and _ya_anotado(str(z.get("hecho", ""))):
			return ""
	return zona


## (19-oct, Esteban: «la mancha azul se anotó al instante, pero la lupa seguía cargando algo») Un dato que ya está en
## las notas (por ejemplo, la huella que se ve a simple vista) no es algo pendiente para la lupa.
func _ya_anotado(hecho: String) -> bool:
	return hecho != "" and not hecho.begins_with("rec:") and Juego.hechos.has(hecho)


func _examinar_en(g: Vector2) -> void:
	var lp := _lado_y_punto(g)
	if lp.is_empty():
		return
	var r := _usar_lupa(lp[0], lp[1])
	_lente.destello()
	if not r.is_empty() and r.get("nuevo", false) and not r.get("recuerdo", false):   # (los recuerdos no van a la libreta)
		_ficha_vuela(g, r)


## Dónde está (0..1 en su cara) la marca de una zona: la misma cuenta con que se dibuja (`SobreVisual`
## `_dibujo_marcas`, `MarcasHoja`), así lo que se lee calza encima de lo que se ve.
static func punto_zona(zona: String) -> Vector2:
	var u: Dictionary = ZONAS_UI.get(zona, {"lado": "frente", "rects": [Rect2(0, 0, 1, 1)]})
	var r: Rect2 = u["rects"][0]
	var c := r.position + r.size * Vector2(0.32, 0.5)
	if u["lado"] == "hoja":
		return r.position + r.size * 0.5
	if "matasellos" in zona:
		return Vector2(0.68, 0.18)
	if "estampilla" in zona:   # el centro de la estampilla (SobreVisual: 17×21 en la esquina de arriba a la derecha)
		return Vector2(0.87, 0.21)
	if "solapa" in zona:
		return c + Vector2(0.05, 0.0)
	if "mancha" in zona:
		return c + Vector2(0.12, 0.0)
	if u["lado"] == "dorso" and not zona.ends_with("2"):
		return Vector2(0.72, 0.78)
	return c


## Dónde (0..1 de la hoja) DIBUJA MarcasHoja la marca de una zona de la hoja: ahí lee la lupa. (playtest 15-oct: «el
## barquito y la motita solo se anotan con clic»): la lupa leía en el centro de la zona y el dibujo estaba corrido, así
## que centrada sobre el dibujo no leía nada. Las mismas cuentas que `MarcasHoja._draw`.
static func punto_hoja(zona: String, texto: String, s: Vector2 = CARTA_SIZE) -> Vector2:
	var u: Dictionary = ZONAS_UI.get(zona, {"lado": "hoja", "rects": [Rect2(0, 0, 1, 1)]})
	var r: Rect2 = u["rects"][0]
	var t := texto.to_lower()
	if "pliegues" in zona and "pintura azul" in t:   # la motita, al 62 % del primer pliegue
		return Vector2(0.62, r.position.y + r.size.y * 0.5)
	if "firma" in zona and "lancha" in t:            # el dibujito de la lancha, a la derecha de la firma
		return r.position + r.size * Vector2(0.7, 0.45)
	if "papelito" in zona and ("boleto" in t or "giro" in t):   # (26-oct) el CENTRO del boleto (a la derecha) o del giro (a la izquierda), con las cuentas de MarcasHoja
		# (antes el punto caía ~12 px más abajo: la lupa se cargaba sin fin y no encontraba nada)
		var ancho := r.size.x * s.x
		if "boleto" in t:
			var w := ancho * 0.62
			return Vector2(s.x * 0.68, s.y - ancho * 0.31 - 16.0 + 6.0 + w * 0.25) / s
		var wg := ancho * 0.94
		return Vector2(s.x * 0.04 + wg * 0.5, s.y - ancho * 0.376 - 16.0 + 6.0 + wg * 0.2) / s
	if "taza" in zona:                                # el aro de la taza
		return r.position + r.size * Vector2(0.4, 0.5)
	if not ("pliegues" in zona or "esquina" in zona or "papelito" in zona or "firma" in zona or "foto" in zona or "sobrecito" in zona):
		return r.position + r.size * Vector2(0.55, 0.5)   # un garabato
	return r.position + r.size * 0.5


## (26-oct, Esteban: «el recuadro de la lupa queda muy arriba, no apunta a la boleta») el boleto y el giro están pegados al PIE de la
## hoja (en px), pero la zona era una fracción del alto, que sube con las cartas largas: el rectángulo de verdad, en 0..1 de la hoja.
static func rect_papelito(texto: String, s: Vector2) -> Rect2:
	var t := texto.to_lower()
	var c := punto_hoja("hoja.papelito", texto, s) * s
	var ancho := (ZONAS_UI["hoja.papelito"]["rects"][0] as Rect2).size.x * s.x
	var w := ancho * (0.62 if "boleto" in t else 0.94)
	var h := w * (0.5 if "boleto" in t else 0.4)
	return Rect2((c - Vector2(w, h) * 0.62) / s, Vector2(w, h) * 1.24 / s)


## Lo escondido de una zona, como se LEE en el cristal: { texto, estilo }. El texto es lo citado ("…"); si no
## cita nada pero nombra algo en mayúsculas (un matasellos), eso; si no, "" (basta la marca aumentada).
static func lectura(zona: String, texto: String, herr: String, clave: String = "") -> Dictionary:
	var k := clave if clave != "" else texto   # (con qué letra se lee: por el original; lo que dice, por la traducción)
	var dicho := SobreVisual.cita(texto)
	if dicho == "":
		var rx := RegEx.new()
		rx.compile("\\b[A-ZÁÉÍÓÚÑ]{4,}\\b")
		var m := rx.search(texto)
		if m:
			dicho = m.get_string()
	var estilo := "lapiz"
	if herr == "uv":
		estilo = "uv"
	elif "borrad" in k:   # una nota borrada con goma: queda el surco, el grafito apenas
		estilo = "borrado"
	elif "máquina" in k or "maquina" in k:
		estilo = "maquina"
	elif "lápiz" in k and SobreVisual.cita(k) != "":   # (lo anotado a lápiz junto a un matasellos)
		estilo = "lapiz"
	elif "timbre" in k or "matasellos" in zona or "RECIBIDO" in k or "sello" in zona:
		estilo = "timbre"
	return {"texto": dicho, "estilo": estilo}


## Donde se puede atar el hilo: las zonas de la herramienta y, con la lupa, también lo que está a la vista (el
## cuadriculado, el sobrecito, el avión de Benjamín: se anotan solos y el hilo sale de ahí).
func _zonas_hilo(herr: String) -> Array:
	if herr != "lupa":
		return Juego.zonas(carta_id, herr)
	return Juego.zonas(carta_id, herr) + Juego.carta(carta_id).get("vista", []).map(func(z): return z.merged({"vista": true}))


## Dónde se DIBUJA el detalle de una zona del sobre (0..1): donde tiene que leer la lupa. La plumita bajo la solapa y la
## mancha sobre la dirección no van en el `punto_zona` de su franja (auditoría 25-oct: mirar la pluma leía la nota del
## dorso y mirar la mancha no leía nada): son dos hallazgos distintos, cada uno donde se ve.
func _punto_dibujado(z: Dictionary) -> Vector2:
	var zona: String = z["zona"]
	if "dorso" in zona and "plum" in str(z.get("texto_es", z.get("texto", ""))).to_lower():   # SobreVisual._pluma_bajo_solapa
		return Vector2(0.27, 0.4)
	if "mancha" in zona and _visual.punto_mancha().x >= 0.0:   # la mancha sobre la dirección
		return _visual.punto_mancha()
	return punto_zona(zona)


## Las zonas cuyo detalle se dibuja fuera de su `punto_zona`: { zona: punto 0..1 } (para `zona_en`).
func _puntos_dibujados(herr: String) -> Dictionary:
	var out := {}
	for z in Juego.zonas(carta_id, herr):
		var tz := str(z.get("texto_es", z.get("texto", "")))
		if z["zona"] == "hoja.papelito" and ("boleto" in tz.to_lower() or "giro" in tz.to_lower()) and _capa_lupa != null:
			out[z["zona"]] = rect_papelito(tz, _capa_lupa.size)   # la zona de verdad (un Rect2)
			continue
		var n := _punto_dibujado(z)
		if n != punto_zona(z["zona"]):
			out[z["zona"]] = n
	return out


## Los detalles de la carta que están en pantalla ahora (la cara que se ve), en coordenadas globales. `todas`
## (para el hilo): también las zonas ya leídas que la lupa no muestra, y lo que está a la vista. `sin_lupa`: lo de
## la hoja aunque la lupa no esté en la mano (la sombra de lo escondido sigue ahí).
func detalles_en_pantalla(herr_forzada: String = "", todas: bool = false, sin_lupa: bool = false) -> Array:
	var out: Array = []
	if carta_id == "" or ocupada():
		return out
	var herr := herr_forzada if herr_forzada != "" else ("uv" if _uv else "lupa")
	var cara := "dorso" if _volteado else "frente"
	for z in (_zonas_hilo(herr) if todas else Juego.zonas(carta_id, herr)):
		var zona: String = z["zona"]
		if zona in Juego.ZONAS_A_LA_VISTA and not todas:
			continue   # lo que dice el sobre se lee sin lupa
		var u: Dictionary = ZONAS_UI.get(zona, {"lado": "frente", "rects": [Rect2(0, 0, 1, 1)]})
		var n := _punto_dibujado(z)
		var g := Vector2.ZERO
		if u["lado"] == "hoja":
			if _sobre_grande or not ((_capa_lupa.visible or todas or sin_lupa) and _fondo_carta.visible):
				continue
			n = punto_hoja(zona, str(z.get("texto_es", z.get("texto", ""))), _capa_lupa.size)
			g = _capa_lupa.get_global_transform() * (n * _capa_lupa.size)
			if "foto" in zona:   # la foto va sujeta con un clip abajo a la derecha (MarcasHoja)
				g = _capa_lupa.get_global_transform() * pos_foto(_capa_lupa.size)
			var caja := _fondo_carta.get_global_rect()
			if not caja.has_point(g):
				continue
		else:
			if u["lado"] != cara or not _sobre_nodo.visible:
				continue
			g = _btn_sobre.get_global_transform() * (n * _btn_sobre.size)
		if z.get("vista", false):   # se ve, no se lee: solo el punto donde se ata el hilo
			out.append({"zona": zona, "pos": g, "texto": "", "estilo": "lapiz", "escrito": true, "fundamento": false, "pendiente": false, "vista": true})
			continue
		var lec := lectura(zona, Juego.texto_zona(z), herr, str(z.get("texto_es", "")))
		# lo que tapa la mancha ya lo escribe el sobre mismo (y la lupa lo lee ahí): no se escribe dos veces
		var en_papel: bool = ("papelito" in zona and ("boleto" in str(z.get("texto_es", z["texto"])).to_lower() or "giro" in str(z.get("texto_es", z["texto"])).to_lower())) or ("mancha" in zona and _visual.bajo_mancha != "" and _visual.punto_mancha().x >= 0.0)
		if "matasellos" in zona:
			en_papel = true   # (playtest 15-oct) la ciudad nítida la dibuja el sobre en su aro (SobreVisual.Oculto): no dos veces
		if "timbre" in str(z.get("texto_es", z["texto"])) and not "matasellos" in zona:
			en_papel = true   # el timbre viejo ya trae su letra (SobreVisual._timbre_gastado)
		var hecho := str(z.get("hecho", ""))
		out.append({"zona": zona, "pos": g, "texto": lec["texto"], "estilo": lec["estilo"], "escrito": en_papel,
			"fundamento": hecho != "" and not hecho.begins_with("rec:"),
			"pendiente": not (zona in Juego.estados[carta_id][herr]) and not _ya_anotado(hecho)})
	return out


# --------------------------------------------------------------- la nota amarilla

func _clic_nota(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_nota_alternar(not _nota_abierta)
		accept_event()


## Agranda la nota (clic) o la deja en su sitio. Agrandada, se ve por encima de lo demás y se lee entera.
func _nota_alternar(abrir: bool) -> void:
	if _fondo_visor == null or abrir == _nota_abierta:
		return
	_nota_abierta = abrir
	var r := NOTA_ABIERTA if abrir else NOTA_CERRADA
	_fondo_visor.z_index = 70 if abrir else 0
	Audio.play("papel_tap", -8.0, 0.1)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_fondo_visor, "position", r.position, 0.18)
	tw.tween_property(_fondo_visor, "size", r.size, 0.18)
	tw.tween_property(_fondo_visor, "rotation", 0.0 if abrir else -0.025, 0.18)
	_visor.size = r.size - Vector2(8.0 + (16.0 if abrir else 0.0), 10)
	Estilo.poner_fuente(_visor, Estilo.F_ELISEO, 12 if abrir else 10)
	_visor.scroll_active = abrir
	_ajustar_nota()


## Un clic fuera de la nota agrandada la guarda.
func _input(ev: InputEvent) -> void:
	if _nota_abierta and ev is InputEventMouseButton and ev.pressed and not _fondo_visor.get_global_rect().has_point(ev.global_position):
		_nota_alternar(false)


## Lo encontrado vuela como una fichita de papel desde el cristal hasta la nota de hallazgos.
func _ficha_vuela(desde_g: Vector2, r: Dictionary) -> void:
	var f := FichaHallazgo.new()
	var lec := lectura(str(r.get("zona", "")), str(r.get("texto", "")), "uv" if _uv else "lupa")
	f.texto = str(lec["texto"]) if str(lec["texto"]) != "" else "✓"
	if r.has("literal"):   # (18-oct) una frase subrayada: la fichita lleva la frase misma
		f.texto = str(r["literal"])
	f.size = Vector2(46, 14)
	add_child(f)
	f.global_position = desde_g - f.size / 2.0
	var hasta := _fondo_visor.position + Vector2(30, 18)
	var tw := create_tween()
	tw.tween_property(f, "position", f.position + Vector2(0, -10), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(f, "position", hasta, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(f, "rotation", -0.08, 0.42)
	tw.parallel().tween_property(f, "scale", Vector2(0.6, 0.6), 0.42)
	tw.tween_callback(func(): Audio.play("lapiz", -4.0, 0.06))   # el lápiz anota en las Notas
	tw.tween_property(f, "modulate:a", 0.0, 0.18)
	tw.tween_callback(f.queue_free)


## (playtest 15-oct: «una vez abrí la carta, el sobre queda más pequeño; debería poder acercarlo de nuevo»): el sobre
## chico de la esquina se levanta y vuela al centro, al tamaño de antes de abrirlo, por encima de la hoja (que se
## apaga debajo). Ahí se da vuelta con un clic y la lupa, la UV y el hilo funcionan igual.
func _traer_sobre() -> void:
	if _sobre_grande or _fase != "abierta" or ocupada():
		return
	_sobre_grande = true
	_ocupado = true
	_indice_sobre = _sobre_nodo.get_index()
	move_child(_sobre_nodo, _velo.get_index())   # justo encima del velo, que está encima de la hoja
	_velo.visible = true
	_velo.mouse_filter = Control.MOUSE_FILTER_STOP
	if _tw_alzar:
		_tw_alzar.kill()
	Audio.play("papel", -5.0, 0.12)
	SessionLog.log_event("SOBRE_TRAIDO", carta_id)
	_tween_sobre = create_tween().set_parallel(true)
	_tween_sobre.tween_method(_layout, 1.0, 0.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween_sobre.tween_method(func(e: float): _sobre_nodo.scale = Vector2.ONE * (1.0 + 0.05 * sin(PI * e)), 0.0, 1.0, 0.42)   # se levanta en el camino
	_tween_sobre.tween_method(func(e: float): _sobre_nodo.rotation = -0.06 * sin(PI * e), 0.0, 1.0, 0.42)
	_tween_sobre.tween_property(_velo, "color:a", 0.42, 0.3)
	_tween_sobre.chain().tween_callback(func():
		_sobre_nodo.scale = Vector2.ONE
		_sobre_nodo.rotation = 0.0
		_ocupado = false
		_pintar()
		_actualizar_pista())


## …y vuelve a su esquina (clic en la hoja, clic derecho o Esc).
func devolver_sobre() -> void:
	if not _sobre_grande or ocupada():
		return
	_ocupado = true
	Audio.play("papel_tap", -5.0, 0.12)
	_tween_sobre = create_tween().set_parallel(true)
	_tween_sobre.tween_method(_layout, 0.0, 1.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween_sobre.tween_method(func(e: float): _sobre_nodo.rotation = 0.05 * sin(PI * e), 0.0, 1.0, 0.38)
	_tween_sobre.tween_property(_velo, "color:a", 0.0, 0.3)
	_tween_sobre.chain().tween_callback(func():
		_sobre_nodo.rotation = 0.0
		_ocupado = false
		_sobre_a_su_lugar()
		_pintar()
		_actualizar_pista())


func sobre_grande() -> bool:
	return _sobre_grande


## Al pasar sobre el sobre chico (carta abierta), se levanta un poco: invita a tomarlo.
func _alzar_sobre(si: bool) -> void:
	if _fase != "abierta" or _sobre_grande or ocupada():
		return
	if _tw_alzar:
		_tw_alzar.kill()
	_tw_alzar = create_tween().set_parallel(true)
	_tw_alzar.tween_property(_sobre_nodo, "scale", Vector2.ONE * (1.06 if si else 1.0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tw_alzar.tween_property(_sobre_nodo, "rotation", -0.035 if si else 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## (18-oct) Lo grande, que se ve sin lupa (una huella, un dibujo en la solapa), se anota AL INSTANTE cuando el cristal
## pasa por encima: sin clic ni espera. Lo chico y escondido sigue necesitando que te quedes mirando.
func _vista_con_lupa() -> void:
	if carta_id == "" or not _lupa or ocupada() or _lente == null or not _lente.visible:
		return
	var g := get_global_mouse_position()
	var cara := "dorso" if _volteado else "frente"
	var zs: Array = []
	for d in detalles_en_pantalla("lupa", true):
		if d.get("vista", false) and (d["pos"] as Vector2).distance_to(g) <= Lente.RADIO * 0.9:
			zs.append(d["zona"])
	if zs.is_empty():
		return
	for v in Juego.ver_a_simple_vista(carta_id, zs):
		aviso.emit(tr("Apuntado en Notas."))
		_ficha_vuela(g, {"literal": str(v["texto"])})
		Audio.play("marcar", -6.0)
		_poner_marcas()
		_pintar()


## Subraya con el marcador lo escrito en el sobre (el destinatario o la dirección) para anotarlo. true si ese clic
## cayó sobre el texto del sobre (y entonces no hace nada más).
func _marcar_en_sobre() -> bool:
	if carta_id == "" or _volteado or _visual == null or _visual.nuevo:
		return false
	var zonas: Array = Juego.carta(carta_id)["lupa"].map(func(z): return z["zona"]).filter(func(z): return z in Juego.ZONAS_A_LA_VISTA)
	if zonas.is_empty():
		return false
	var p := _visual.get_local_mouse_position()
	var li := -1
	for i in _visual.rects_lineas.size():
		if (_visual.rects_lineas[i] as Rect2).grow(3.0).has_point(p):
			li = i
	if li < 0:
		return false
	var zona := ""
	if li == 0:
		zona = "sobre.destinatario" if "sobre.destinatario" in zonas else "sobre.direccion"
	else:
		zona = "sobre.direccion" if "sobre.direccion" in zonas else "sobre.destinatario"
	if not (zona in zonas):
		return false
	var r := Juego.inspeccionar(carta_id, zona, "lupa")
	Audio.play("marcar")
	if r.get("nuevo", false):
		aviso.emit(tr("Apuntado en Notas."))
		_ficha_vuela(get_global_mouse_position(), {"literal": str(r["texto"])})
	else:
		aviso.emit(tr("Eso ya lo tienes anotado."))
	_poner_marcas()
	_pintar()
	return true


## Lo que hace falta para animar el despacho desde fuera: dónde está el sobre y la carta ahora (en
## coordenadas globales) y qué lado se ve. {} si no hay nada en la mesa.
func instantanea() -> Dictionary:
	if carta_id == "":
		return {}
	var sellado := _fase == "volando"
	var abierta := _esta_abierta() and not sellado
	return {
		"carta": carta_id,
		"abierta": abierta,
		"sellado": sellado,
		"rect_sobre": Rect2(_sobre_nodo.global_position, _sobre_nodo.size),
		"rect_carta": Rect2(_fondo_carta.global_position, _fondo_carta.size) if abierta else Rect2(),
		"dorso": _volteado,
		"marcas_tinta": _visual.marcas_tinta.duplicate(),
		"textos": textos_nuevo(),
	}


## Con el hilo: qué hecho YA ENCONTRADO hay bajo este punto (global): la frase bajo el ratón (si trae un
## hecho encontrado) o la marca de algo que leyó la lupa / la UV / el sobre. { hecho, pos } o {}.
func hecho_en(g: Vector2) -> Dictionary:
	if carta_id == "" or ocupada():
		return {}
	var c := Juego.carta(carta_id)
	for herr in ["lupa", "uv"]:
		for d in detalles_en_pantalla(herr, true):
			if (d["pos"] as Vector2).distance_to(g) > 16.0:
				continue
			for z in _zonas_hilo(herr):
				if z["zona"] == d["zona"] and str(z.get("hecho", "")) != "" and Juego.hechos.has(str(z["hecho"])):
					var u: Dictionary = ZONAS_UI.get(str(d["zona"]), {"lado": "frente"})
					if u["lado"] in ["frente", "dorso"]:   # en el sobre: el hilo se ata a esa CARA
						return {"hecho": str(z["hecho"]), "pos": d["pos"], "sobre": true, "lado": u["lado"], "n": punto_zona(str(d["zona"]))}
					return {"hecho": str(z["hecho"]), "pos": d["pos"]}
	if _fondo_carta.visible and _texto.get_global_rect().has_point(g) and _hover >= 0:
		var frases := Juego.frases_de(carta_id)
		if _hover < frases.size() and _hover in frases_para_hilo():
			# una frase puede traer dos hechos (Tiza: la gata Y los niños de tercero): se ofrece primero el
			# que todavía no tiene hilo, así de la misma frase salen los dos (H01, auditoría)
			var con_hilo: Array = Juego.estados[carta_id]["fundamento"].map(func(x): return str(x).get_slice("|", 0))
			var encontrados: Array = frases[_hover]["hechos"].filter(func(h): return Juego.hechos.has(str(h)))
			for h in encontrados:
				if not (str(h) in con_hilo):
					return {"hecho": str(h), "pos": g}
			if not encontrados.is_empty():
				return {"hecho": str(encontrados[0]), "pos": g}
	return {}


func _voltear_visual() -> void:
	_visual.dorso = _volteado
	_visual.flip = 0.0
	_giro = 0.0
	var t := create_tween()
	t.tween_property(_visual, "flip", 1.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(self, "_giro", 1.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Tras varios intentos vacíos, una ayuda de oficio: dónde queda algo sin mirar (sin decir qué es).
func _ayuda_lupa(herr: String, lado: String) -> String:
	var faltan: Array = Juego.zonas_de_lupa(carta_id, herr).filter(func(z): return not (z in Juego.estados[carta_id][herr]))
	if faltan.is_empty():
		return tr("Ya miraste todo lo que se podía mirar con %s en esta carta.") % (tr("la lámpara") if herr == "uv" else tr("la lupa"))
	var lados: Array = faltan.map(func(z): return ZONAS_UI.get(z, {"lado": "frente"})["lado"])
	var otro := "dorso" if lado == "frente" else "frente"
	if lado != "hoja" and otro in lados:
		return tr("Quizás hay algo al otro lado del sobre (clic derecho para darlo vuelta).")
	if lado != "hoja" and "hoja" in lados and _fondo_carta.visible:
		return tr("Prueba en la hoja: los bordes, los pliegues, junto a la firma.")
	if lado == "hoja" and (("frente" in lados) or ("dorso" in lados)):
		return tr("En la hoja no queda nada. Mira el sobre, por delante y por detrás.")
	return tr("Hay algo en este lado. Recórrelo despacio, sobre todo los bordes.")


func _clic_capa_lupa(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	if ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:   # la rueda sigue moviendo la carta
		var barra := _texto.get_v_scroll_bar()
		barra.value += (-1.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0) * 22.0 * ev.factor
		accept_event()


## El lente se ve solo con el ratón sobre la mesa y sin nada abierto encima (radio, teléfono, atril, paneles).
func _lente_puede() -> bool:
	var esc := get_parent()
	if esc and esc.get("_panel") != null:
		return false
	# (playtest 15-oct M-3: «la única manera de quitar la UV es adivinar dónde está el cursor para atinarle al hueco»):
	# sobre la bandeja de útiles la herramienta se esconde y vuelve el cursor de siempre; un clic ahí la deja
	if (get_global_transform() * BandejaUtiles.RECT).has_point(get_global_mouse_position()):
		return false
	# (Esteban: «pasar de los sobres a la libreta no debería cancelar la UV»): la linterna también alumbra la
	# libreta abierta en el atril (ahí revela lo que Eliseo borró)
	if _uv:   # La linterna UV se ve y alumbra en TODA la pantalla (más libertad para buscar)
		return true
	return get_global_rect().has_point(get_global_mouse_position())


## Pasa la lupa (o la lámpara UV, si está activa) por el punto `p` (0..1) del objeto `lado`
## ("frente", "dorso" o "hoja").
func _usar_lupa(lado: String, p: Vector2) -> Dictionary:
	var herr := "uv" if _uv else "lupa"
	# (playtest 15-oct: «suena infinitamente en la foto»): donde hay dos zonas en el mismo lugar (la foto y sus
	# iniciales, que solo ve el joyero), primero la que falta por leer; si no, se leía siempre la primera, la otra
	# seguía pendiente y la lupa la volvía a encontrar sin fin
	var todas := Juego.zonas_de_lupa(carta_id, herr)
	var puestos := _puntos_dibujados(herr)
	var zona := zona_en(todas.filter(func(z): return not (z in Juego.estados[carta_id][herr])), lado, p, puestos)
	if zona == "":
		zona = zona_en(todas, lado, p, puestos)
	var r: Dictionary = Juego.inspeccionar(carta_id, zona, herr) if zona != "" else {}
	SessionLog.log_event(herr.to_upper(), "%s · %s · %s" % [carta_id, zona if zona != "" else "nada", r.get("hecho", "")])
	Audio.play("lupa")
	if r.is_empty():
		_vacios += 1
		if _vacios >= 4 and Ajustes.ayudas_mesa:
			_vacios = 0
			aviso.emit(_ayuda_lupa(herr, lado))
		elif zona_en(Juego.carta(carta_id).get("vista", []).map(func(v): return v["zona"]), lado, p) != "":
			aviso.emit(tr("Eso se ve a simple vista: ya está en tus notas."))   # (playtest 15-oct: decía «nada raro»)
		else:
			aviso.emit(tr("No se ve nada raro ahí."))
	else:
		_vacios = 0
		if r["nuevo"] and r.get("recuerdo", false):
			aviso.emit(tr("Eso no es una pista: es un recuerdo. Va a la lata."))
			recuerdo_encontrado.emit()
		elif r["nuevo"]:
			aviso.emit(tr("Apuntado en Notas."))
	_pintar()
	return r


## La zona declarada de la carta que cae en el punto `p` (0..1) del lado `lado`, o "".
## Primero, lo que el cristal MUESTRA: en el sobre, cada detalle se dibuja en `punto_zona`, y a veces ese punto
## cae fuera de su franja (el texto escondido del dorso va abajo a la derecha). Un clic sobre lo que se ve, cuenta.
const RADIO_A_LA_VISTA := 0.11


static func zona_en(zonas: Array, lado: String, p: Vector2, puestos: Dictionary = {}) -> String:
	if lado != "hoja":
		var mejor := ""
		var dist := RADIO_A_LA_VISTA
		for z in zonas:
			var u: Dictionary = ZONAS_UI.get(z, {"lado": "frente", "rects": [Rect2(0, 0, 1, 1)]})
			var q: Vector2 = puestos.get(z, punto_zona(z))
			if u["lado"] == lado and p.distance_to(q) < dist:
				dist = p.distance_to(q)
				mejor = z
		if mejor != "":
			return mejor
	for z in zonas:
		var u: Dictionary = ZONAS_UI.get(z, {"lado": "frente", "rects": [Rect2(0, 0, 1, 1)]})
		if u["lado"] != lado:
			continue
		if puestos.get(z) is Rect2:   # una zona con su rectángulo propio (el boleto, pegado al pie)
			if (puestos[z] as Rect2).has_point(p):
				return z
			continue
		for r in u["rects"]:
			if r.has_point(p):
				return z
	return ""


func _clic_frase(meta: Variant) -> void:
	if not _marcando:
		aviso.emit(tr("Toma el marcador (bajo el sobre) para subrayar."))
		return
	var i := int(str(meta))
	var r: Dictionary = Juego.marcar_frase(carta_id, i)
	if r["marcada"]:
		Audio.play("marcar")
		# el marcador recorre la frase de izquierda a derecha (más larga, un poco más lento)
		var largo := str(Juego.frases_de(carta_id)[i]["texto"]).length()
		if _tween_barrido:
			_tween_barrido.kill()
		_barrido = Vector2i(i, 0)
		_tween_barrido = create_tween()
		_tween_barrido.tween_method(func(n: int):
			_barrido = Vector2i(i, n)
			_repintar_texto(), 0, largo, clampf(largo * 0.006, 0.18, 0.5))
		_tween_barrido.tween_callback(func():
			_barrido = Vector2i(-1, 0)
			_repintar_texto())
	SessionLog.log_event("FRASE_MARCADA", "%s · #%d · %s · relevante=%s" % [
		carta_id, i, "subrayada" if r["marcada"] else "quitada", "sí" if r["relevante"] else "no"])
	if not r["nuevos"].is_empty():
		aviso.emit(tr("Apuntado en Notas."))
		# (18-oct) como con la lupa: lo aprendido vuela en una fichita hasta las Notas
		_ficha_vuela(get_global_mouse_position(), {"literal": str(Juego.frases_de(carta_id)[i]["texto"]).strip_edges()})
		_pintar()   # la nota amarilla aparece (o crece) con lo aprendido, aunque no se haya usado la lupa
	_repintar_texto()


func _entra_frase(meta: Variant) -> void:
	if _marcando:
		if _hover == int(str(meta)):
			return
		_hover = int(str(meta))
		_repintar_texto()
	elif _hilo:   # con el hilo, solo se ofrecen las frases que traen algo ya encontrado
		var i := int(str(meta))
		var frases := Juego.frases_de(carta_id)
		if i < frases.size() and i in frases_para_hilo() and _hover != i:
			_hover = i
			_repintar_texto()


func _sale_frase(_meta: Variant) -> void:
	if _hover != -1:
		_hover = -1
		_repintar_texto()
