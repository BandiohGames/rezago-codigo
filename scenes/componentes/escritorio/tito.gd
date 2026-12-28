extends "res://scenes/componentes/escritorio/hilo.gd"
## EL ESCRITORIO, capa 4: Tito (la manga, los recados ensartados en el pinche) y el té.

## Cada noche empieza con una taza llena y caliente (y el reloj en las 22:30).
func _te_nuevo() -> void:
	_min_reloj = INICIO_NOCHE
	_calor = 1.0
	_avisado_frio = false
	_poner_tooltip_taza()
	_te_nivel = 1.0
	if _taza:
		_taza.agua = Juego.sin_once()   # (Esteban) sin la once no hay té: solo agua caliente, que no despeja
		_taza.nivel = _te_nivel
		_taza.calor = 1.0
		_taza.queue_redraw()
	_poner_pan()


## (D4) El pan en el platillo, y el clic que lo alcanza. (26-oct, Esteban: «no queda claro que puedes darle tu pan a Tito») Ya no
## se arrastra ni se guarda en una servilleta: el pan queda en el platillo; si lo dejas, Tito baja la mano y se lo lleva cuando le
## pides la tercera pista (`_manga_pan`) y su recado te da las gracias; si prefieres, te lo comes con el té.
var _pan_con_tito := false   # la mano de Tito va hacia el platillo: el pan sigue a la vista hasta que lo toma


func _poner_pan() -> void:
	if _taza == null:
		return
	_taza.pan = Juego.pan_disponible() or _pan_con_tito
	_taza.pan_tito = false
	_taza.queue_redraw()
	if _btn_pan:
		var r: Rect2 = _taza.rect_pan()
		_btn_pan.position = _taza.position + r.position
		_btn_pan.size = r.size
		_btn_pan.visible = _taza.pan and not _de_manana and not _pan_con_tito
		_btn_pan.tooltip_text = tr("Pan amasado, todavía tibio: un clic para ver qué hacer con él")


## Tito baja la mano, se lleva el pan del platillo y sube con él (su «gracias» viene en el recado de la pista).
func _manga_pan() -> void:
	if _taza == null or _de_manana:
		_pan_con_tito = false
		_poner_pan()
		return
	var m := Recados.Manga.new()
	add_child(m)
	move_child(m, _halo.get_index())
	m.z_index = 7
	var r: Rect2 = _taza.rect_pan()
	var dedos := _taza.position + r.position + r.size * 0.5
	var pan := TextureRect.new()   # el pan que se lleva en los dedos
	pan.texture = Estilo.objeto("pan_amasado")
	pan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pan.size = Vector2(26.0, 16.0)
	if pan.texture:
		pan.size.y = 26.0 * pan.texture.get_height() / float(pan.texture.get_width())
	pan.z_index = 7
	pan.visible = false
	add_child(pan)
	m.poner_dedos(dedos + Vector2(0, -380))
	var tw := create_tween()
	tw.tween_method(func(y: float): m.poner_dedos(Vector2(dedos.x, y)), dedos.y - 380, dedos.y, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_pan_con_tito = false
		_poner_pan()
		pan.visible = true
		Audio.play("papel", -8.0, 0.1))
	tw.tween_interval(0.3)
	var sube := func(y: float) -> void:
		m.poner_dedos(Vector2(dedos.x, y))
		pan.position = Vector2(dedos.x, y) - pan.size * 0.5
	tw.tween_method(sube, dedos.y, dedos.y - 400, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		m.queue_free()
		pan.queue_free())


## (D4) Clic en el pan: comérselo con el té, o dejarlo ahí para que Tito se lo lleve.
func _clic_pan() -> void:
	if not Juego.pan_disponible() or _panel != null:
		return
	var queda := tr("Le dura hasta mañana.") if Juego.pan_hasta > Juego.noche else tr("Es su última noche.")
	var p := PanelConfirmar.new(tr("Pan amasado, todavía tibio. %s\n\nSi te lo comes con el té, cada sorbo caliente despeja más rato esta noche. Si lo dejas ahí, Tito baja la mano y se lo lleva cuando le pidas la tercera pista de una carta, y esa carta no pierde la propina.") % queda,
		tr("COMÉRMELO CON EL TÉ"), tr("DEJÁRSELO A TITO"))
	p.si.connect(_comer_pan)
	p.no.connect(_cerrar_panel)
	_abrir_panel(tr("El pan amasado"), p, Vector2(360, 150), "papel")


func _comer_pan() -> void:
	Juego.comer_pan()
	SessionLog.log_event("PAN", "comido con el té")
	Audio.play("sorbo", -4.0, 0.05)
	_cerrar_panel()
	_poner_pan()
	_aviso(tr("Pan amasado con té. Esta noche, cada sorbo caliente despeja más rato."), 2.4)


## Un sorbo de té: el nivel baja, suena la taza y el vapor se aviva. Si está caliente, despeja:
## durante un minuto y medio la lupa y la lámpara UV encuentran el doble de rápido.
func _sorber() -> void:
	if _te_nivel <= 0.02:
		_aviso(tr("La taza está vacía. Tito podría traer otra: el citófono.") if _tes_hoy < TES_POR_NOCHE else tr("La taza está vacía, y el termo de Tito también."))
		return
	_te_nivel = maxf(_te_nivel - 0.2, 0.0)
	_taza.nivel = _te_nivel
	Audio.play("sorbo", 0.0, 0.04)
	if _vapor_p:
		_vapor_p.speed_scale = 3.5
		create_tween().tween_property(_vapor_p, "speed_scale", 1.0, 1.6)
	if _taza.agua:   # sin la once: agua caliente, nada más
		SessionLog.log_event("TE", "sorbo de agua · queda %d%%" % int(_te_nivel * 100))
		_aviso(tr("Agua caliente, nada más. Sin té no despeja: falta lo de la casa."))
		return
	if _calor > TE_TIBIO:
		# con el pan amasado comido (D4), despeja la mitad más
		_concentrado_hasta = Time.get_ticks_msec() + int((150000 if Juego.activo("te_hoja") else 90000)
			* (1.5 if Juego.pan_estado == "comido" else 1.0))
		_mesa.concentrado(true)
		SessionLog.log_event("TE", "sorbo caliente · queda %d%%" % int(_te_nivel * 100))
		_aviso(tr("Un sorbo de té caliente. Te despeja: la lupa encuentra más rápido un rato.") if _te_nivel > 0.02
			else tr("El último sorbo, todavía caliente. Te despeja un rato."))
	else:
		SessionLog.log_event("TE", "sorbo frío · queda %d%%" % int(_te_nivel * 100))
		_aviso(tr("El té se enfrió: ya no despeja. Tito podría traer otro."))


func hablar_tito() -> void:
	var lista: Array = []
	var tt: Dictionary = Datos.tito
	var con_pan := false
	if carta_en_mesa != "":
		var e: Dictionary = Juego.estados.get(carta_en_mesa, {})
		var niveles: Array = Juego.peldanos_de_tito(carta_en_mesa)
		if not niveles.is_empty() and int(e.get("pistas", 0)) >= niveles.size():
			lista = [str(tt.get("ya_dijo_todo", ""))]
		else:
			var p := Juego.pista_de_tito(carta_en_mesa, true)
			if not p.is_empty():
				var texto: String = p["texto"]
				if p.get("con_pan", false):   # el pan amasado del almacén: Tito se lo lleva (te da las gracias) y la pista no cuesta
					con_pan = true
					texto = str(tt.get("con_pan", "")) + " " + texto
				lista = [texto]
				if p["hay_mas"]:
					var clave := "otra_cuesta" if p["el_siguiente_cuesta"] else ("otra_pan" if p.get("el_siguiente_con_pan", false) else "otra_normal")
					lista.append(str(tt.get(clave, "")))
				SessionLog.log_event("AYUDA", "tito · %s · peldaño %d" % [carta_en_mesa, p["peldano"]])
	if lista.is_empty():
		if Juego.noche == 1 and not Datos.recados_larga(1).is_empty() and _llamadas_sin_carta == 0:
			lista = Datos.recados_larga(1).duplicate()
		else:
			var frases: Array = tt.get("sin_carta", [])
			if not frases.is_empty():
				var k := _llamadas_sin_carta if _llamadas_sin_carta < frases.size() else 1 + (_llamadas_sin_carta - 1) % (frases.size() - 1)
				lista = [frases[k]]
		_llamadas_sin_carta += 1
	SessionLog.log_event("PANEL_ABIERTO", "tito")
	Audio.play("contestan", -10.0, 0.05)   # el murmullo de Tito por el citófono (sin voz real)
	# el té: si está frío o se acabó, Tito lo dice en el recado y lo cambia; con carta en la mesa, «de
	# paso». Dos tazas por noche; después, el termo está vacío (y también lo dice).
	var trae_te := false
	if _calor < 0.55 or _te_nivel < 0.3:
		if _tes_hoy < TES_POR_NOCHE:
			trae_te = true
			if carta_en_mesa != "":
				lista.append(str(tt.get("agua_de_paso" if Juego.sin_once() else "te_de_paso", "")))
			else:
				lista = [str(tt.get("agua_pedido" if Juego.sin_once() else "te_pedido", ""))]
				_llamadas_sin_carta -= 1   # pedir té no cuenta como llamarlo por nada
		else:
			lista.append(str(tt.get("te_no_queda", "")))
	var r := _recados(lista, 1.4)
	if con_pan:   # el pan sigue en el platillo hasta que su mano lo toma, cuando ya dejó el recado
		_pan_con_tito = true
		get_tree().create_timer(2.6).timeout.connect(_manga_pan, CONNECT_ONE_SHOT)
	_poner_pan()
	if trae_te and r != null:
		r.cerrado.connect(_manga_te, CONNECT_ONE_SHOT)


## Pone recados de Tito sobre la mesa (hacen de panel: la mesa espera hasta que se dejan en el pinche).
func _recados(lista: Array, espera: float = 0.0, carnet_en: int = -1, objetos: Array = []) -> Control:
	var limpia := lista.filter(func(x): return str(x) != "")
	if limpia.is_empty():
		return null
	_cerrar_panel()
	var r := Recados.new(limpia)
	r.z_index = 7   # (26-oct) su mano también va sobre la ficha del destino
	r.pinche = _pinche.position + _pinche.size * Vector2(0.5, 0.45)
	r.espera = espera
	r.carnet_en = carnet_en
	r.objetos = objetos
	r.esperar_a = func() -> bool:   # que la pantalla ya se vea: sin la fecha en negro ni el fundido entre noches
		var negro := _fade != null and _fade.visible and _fade.modulate.a > 0.15
		var franjas := not _franjas.is_empty() and is_instance_valid(_franjas[0]) and _franjas[0].position.y > -30.0   # (las de cine)
		return not negro and not franjas and (_cine_actual == null or not is_instance_valid(_cine_actual))
	r.lata = _btn_recuerdos.position + _btn_recuerdos.size * Vector2(0.5, 0.45)   # el carnet se guarda en la lata
	var gen := _gen_recados
	r.clavado.connect(func(texto: String):
		if gen != _gen_recados:
			return
		_recados_noche.append(texto)
		_pinche.cuantos = _recados_noche.size()
		_guardar())
	r.lata_abrir.connect(func():
		_btn_recuerdos.visible = true   # (la primera vez todavía no aparecía: sale justo para recibirlo)
		create_tween().tween_property(_btn_recuerdos, "abierta_forzada", 1.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	r.lata_cerrar.connect(func():
		var tw := create_tween()
		tw.tween_property(_btn_recuerdos, "abierta_forzada", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(Audio.play.bind("metal_tap", -6.0, 0.08)))   # el golpecito de la tapa al cerrar
	r.carnet_visto.connect(func(id: String):
		if Juego.recibir_recuerdo(id):
			_refrescar())
	r.cerrado.connect(func():
		if _panel == r:
			_panel = null)
	_poner_recados(r)
	_panel = r
	return r


## Los recados van sobre la mesa, bajo la luz de la lámpara; pero si el atril está abierto (libreta, mapa), encima
## de él: si no, quedaban tapados y no se podían leer.
func _poner_recados(r: Control) -> void:
	add_child(r)
	r.sobre_menu.connect(func(si: bool):   # (los recados tapan el botón: se le avisa que el ratón está encima)
		if _btn_menu != null and is_instance_valid(_btn_menu):
			_btn_menu.hover_forzado = si
			if si:
				_btn_menu._pasa())
	r.pide_menu.connect(func():
		var obligatorios: bool = r.traer and _panel == r
		if obligatorios:
			_panel = null   # los de la primera lectura son obligatorios: el menú se pone encima sin mandarlos al pinche
		call("abrir_menu")   # (vive en la capa de arriba)
		if _panel != null:
			_panel.z_index = 50
			if obligatorios:   # al cerrar el menú vuelven a ser «lo abierto»: el saco y el cajón siguen esperando a que se lean
				_panel.cerrado.connect(func():
					if is_instance_valid(r) and not r.is_queued_for_deletion() and _panel == null:
						_panel = r))   # (los recados van con z_index 7: el menú, por encima)
	if _atril != null and is_instance_valid(_atril) and _atril.get_index() > _halo.get_index():
		move_child(r, _atril.get_index() + 1)
	else:
		move_child(r, _halo.get_index())


## El pinche: los recados de esta noche, otra vez sobre la mesa (vuelven al clavo con un clic).
func _releer_recados() -> void:
	if _recados_noche.is_empty() or _panel != null:
		return
	var lista := _recados_noche.duplicate()   # (el historial se abre en el último que dejó Tito: el nuevo)
	# (playtest 15-oct) releer no toca la lista guardada: solo el clavo se ve vacío mientras están en la mesa
	_pinche.cuantos = 0
	_pinche.nuevos = 0
	var r := Recados.new(lista)
	r.traer = false
	r.pinche = _pinche.position + _pinche.size * Vector2(0.5, 0.45)
	r.clavado.connect(func(_texto: String):
		_pinche.cuantos = mini(_pinche.cuantos + 1, _recados_noche.size()))
	r.cerrado.connect(func():
		if _panel == r:
			_panel = null)
	_poner_recados(r)
	_panel = r


## (D3, playtest 14-oct) Al sellar una carta, Tito pasa y deja en el pinche uno de los recados que no hacían falta
## al empezar (si ya está todo sellado, los que queden). La manga baja, ensarta el papel y se va; el pinche brilla
## hasta que se leen.
func _al_timbrar_suelto(_id: String) -> void:
	if _sueltos_pendientes.is_empty() or _de_manana:
		return
	var gen := _gen_recados
	var cuantos := _sueltos_pendientes.size() if Juego.todas_timbradas() else 1
	await get_tree().create_timer(2.5).timeout   # después del sello y del sobre que se va al cajón
	if gen != _gen_recados or _sueltos_pendientes.is_empty() or Juego.noche_cerrada_ya:
		return
	var lista: Array = _sueltos_pendientes.slice(0, cuantos)
	_sueltos_pendientes = _sueltos_pendientes.slice(cuantos)
	var m := Recados.Manga.new()
	m.papelito = true
	add_child(m)
	move_child(m, _halo.get_index())
	m.z_index = 7   # (26-oct) por encima de la ficha del destino (z 5) y los avisos (z 6): la mano no se mete debajo
	var punta := _pinche.position + _pinche.size * Vector2(0.5, 0.2)
	m.poner_dedos(punta + Vector2(0, -380))
	var tw := create_tween()
	tw.tween_method(func(y: float): m.poner_dedos(Vector2(punta.x, y)), punta.y - 380, punta.y, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		if gen != _gen_recados:
			return
		m.papelito = false
		Audio.play("papel_tap", -6.0, 0.1)   # el papel entra en el clavo
		_recados_noche.append_array(lista)
		_pinche.cuantos = _recados_noche.size()
		_pinche.nuevos += lista.size()
		_guardar()
		SessionLog.log_event("RECADO_SUELTO", " / ".join(lista)))
	tw.tween_interval(0.3)
	tw.tween_method(func(y: float): m.poner_dedos(Vector2(punta.x, y)), punta.y, punta.y - 400, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(m.queue_free)


## (E3) Salió un logro. Con la noche cerrada, la chapita va clavada en la boleta de la Madrugada; si no, la manga de
## Tito baja y la deja en la columna, entre la lata y la taza. Un clic la guarda (al tablero del menú).
func _chapita_ganada(id: String) -> void:
	if Juego.noche_cerrada_ya and not _de_manana:
		if _panel != null and is_instance_valid(_panel) and _panel.has_method("clavar_chapita"):
			_panel.clavar_chapita(id)
		else:
			_chapitas_pend.append(id)
		return
	var lugar := Vector2(612.0 - (_chapitas_mesa.size() % 3) * 24.0, 256.0)   # entre la lata y la taza
	var m := Recados.Manga.new()
	add_child(m)
	move_child(m, _halo.get_index())
	m.z_index = 7   # (26-oct) por encima de la ficha del destino (z 5) y los avisos (z 6): la mano no se mete debajo
	m.poner_dedos(lugar + Vector2(0, -400))
	var tw := create_tween()
	tw.tween_method(func(y: float): m.poner_dedos(Vector2(lugar.x, y)), lugar.y - 400, lugar.y, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		var ch := Chapita.new()
		ch.logro = Logros.logro(id)
		ch.size = Vector2(30, 30)
		ch.position = lugar - ch.size / 2.0
		ch.pivot_offset = ch.size / 2.0
		ch.tooltip_text = "%s: %s" % [ch.logro.get("nombre", ""), ch.logro.get("como", "")]
		add_child(ch)
		move_child(ch, m.get_index())
		ch.mouse_filter = Control.MOUSE_FILTER_STOP
		ch.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		ch.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_guardar_chapita(ch))
		_chapitas_mesa.append(ch)
		Audio.play("metal_tap", -4.0, 0.08)
		ch.brillo = 1.0
		create_tween().tween_property(ch, "brillo", 0.0, 1.2).set_trans(Tween.TRANS_SINE))
	tw.tween_interval(0.3)
	tw.tween_method(func(y: float): m.poner_dedos(Vector2(lugar.x, y)), lugar.y, lugar.y - 420, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(m.queue_free)
	_aviso(tr("Tito te dejó una chapita: «%s».") % Logros.logro(id).get("nombre", ""), 2.6)


func _guardar_chapita(ch: Control) -> void:
	_chapitas_mesa.erase(ch)
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Audio.play("metal_tap", -8.0, 0.1)
	var tw := create_tween().set_parallel()
	tw.tween_property(ch, "scale", Vector2(0.4, 0.4), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(ch, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(ch.queue_free)


## (E4) Arrastrar la lata de lado a lado (sacudirla): suenan los recuerdos adentro. No la abre.
func _sacudir_lata(ev: InputEvent) -> void:
	if not (ev is InputEventMouseMotion) or not (ev.button_mask & MOUSE_BUTTON_MASK_LEFT):
		return
	if absf(ev.relative.x) < 2.0:
		return
	var ahora := Time.get_ticks_msec() / 1000.0
	var dir := signf(ev.relative.x)
	if dir != _lata_dir:
		_lata_vaiven = _lata_vaiven + 1 if ahora - _lata_ultimo < 0.45 else 1
		_lata_dir = dir
		_lata_ultimo = ahora
		_btn_recuerdos.rotation = 0.06 * dir
		if _lata_vaiven >= 3:
			_lata_sacudida = true
			for k in 3:   # el carnet, la llave, la arena: cosas chicas que chocan contra la lata
				get_tree().create_timer(k * 0.06).timeout.connect(Audio.play.bind(["metal_tap", "papel_tap", "metal_tap"][k], -10.0 + k * 2.0, 0.25))
			if _lata_vaiven == 3:
				SessionLog.log_event("LATA_SACUDIDA", "")
		create_tween().tween_property(_btn_recuerdos, "rotation", 0.0, 0.25).set_delay(0.15)


## Tito le cambia la taza fría por una caliente: baja su manga sobre la taza y se va (sin preguntar).
func _manga_te() -> void:
	if _taza == null or _de_manana or _tes_hoy >= TES_POR_NOCHE:
		return
	if atril_abierto() != "" or _panel != null:   # (playtest 15-oct: «deja el té detrás de la libreta»): espera a que se vea
		get_tree().create_timer(0.5).timeout.connect(_manga_te, CONNECT_ONE_SHOT)
		return
	_tes_hoy += 1
	var m := Recados.Manga.new()
	add_child(m)
	move_child(m, _halo.get_index())
	m.z_index = 7   # (26-oct) por encima de la ficha del destino (z 5) y los avisos (z 6): la mano no se mete debajo
	var dedos := _taza.position + Vector2(_taza.size.x * 0.45, _taza.size.y * 0.2)
	m.poner_dedos(dedos + Vector2(0, -380))
	var tw := create_tween()
	tw.tween_method(func(y: float): m.poner_dedos(Vector2(dedos.x, y)), dedos.y - 380, dedos.y, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_traer_te)
	tw.tween_interval(0.35)
	tw.tween_method(func(y: float): m.poner_dedos(Vector2(dedos.x, y)), dedos.y, dedos.y - 400, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(m.queue_free)


## Tito sale un momento y vuelve con una taza humeante: el té vuelve a estar caliente.
func _traer_te() -> void:
	_calor = 1.0
	_avisado_frio = false
	_poner_tooltip_taza()
	_te_nivel = 1.0
	# (playtest 15-oct: «dijo que me traía uno de la Gladys y me dio agua»): la taza decidía si era agua solo al
	# empezar la noche; si después Tito salvó la once, anunciaba té y traía agua. La taza nueva vuelve a mirar
	_taza.agua = Juego.sin_once()
	_taza.nivel = 1.0
	_taza.calor = 1.0
	Audio.play("taza", 0.0, 0.04)
	if _vapor_p:
		_vapor_p.modulate.a = 1.0
	if _taza.agua:
		_aviso(tr("Tito le cambia la taza: agua caliente, que té no queda."))
	else:
		_aviso(tr("Tito le cambia la taza. «%s»") % str(Datos.tito.get("te", "")))


func _poner_tooltip_taza() -> void:
	if _taza:
		_taza.tooltip_text = tr("Agua caliente: sin la once no hay té (no despeja)") if Juego.sin_once() else tr(TAZA_TOOLTIP)
