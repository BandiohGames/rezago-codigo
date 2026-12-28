extends "res://scenes/componentes/escritorio/correo.gd"
## EL ESCRITORIO, capa 6: la radio y el despertador (la hora de la noche, los subtítulos de lo que suena).

## (auditoría 17-oct, A-17) Mientras suena el teléfono de las 3:33 (o el de las 4:13) el reloj se queda quieto en esa hora.
## Antes el despertador saltaba al sellar una carta y lo que se veía al contestar era «las cuatro y algo»: la hora es una
## pista y tiene que verse.
var _reloj_retenido := 0.0
var _hora_retenida := 0.0


func _avanzar_reloj(delta: float) -> void:
	if _reloj == null or Juego.estados.is_empty() or _de_manana:
		return
	var total := Juego.estados.size()
	var resueltas := 0
	for id in Juego.estados:
		if Juego.estados[id]["estado"] == "timbrada":
			resueltas += 1
	var tramo := 420.0 / total
	var fin := INICIO_NOCHE + 420.0   # las 05:30
	var base := INICIO_NOCHE + tramo * resueltas
	if Juego.noche_cerrada_ya or resueltas >= total:   # (25-oct) sellada la última carta, SIEMPRE las 05:30, sean cuantas sean las cartas de la noche
		base = fin
	var antes := _min_reloj
	if _min_reloj < base:
		_min_reloj = move_toward(_min_reloj, base, delta * maxf(tramo, 30.0) / 1.2)
	elif base < fin:   # entre carta y carta el reloj sigue, despacio, sin pasarse de la hora de la carta que viene
		_min_reloj = minf(_min_reloj + delta / 4.0, base + tramo - 6.0)
	_min_reloj = minf(_min_reloj, fin) if _reloj_retenido <= 0.0 and not _tel_sonando else _min_reloj
	if antes < 24.0 * 60.0 and _min_reloj >= 24.0 * 60.0:   # pasó la medianoche: cambia el día del fechador
		_poner_fecha()
	# (E4) la noche 4, a las 3:33, el teléfono suena solo (la única vez en el juego); si nadie contesta, a las 4:13
	if Juego.noche == 4 and not Juego.noche_cerrada_ya and not Juego.misterio.has("3") and _timbres_hechos < 2:
		var hora := 27.0 * 60.0 + 33.0 if _timbres_hechos == 0 else 28.0 * 60.0 + 13.0
		if antes < hora and _min_reloj >= hora:
			_min_reloj = hora   # el reloj se detiene justo en esa hora mientras suena
			_hora_retenida = hora
			_reloj_retenido = 16.0
			_sonar_telefono()
	if _reloj_retenido > 0.0:
		_min_reloj = _hora_retenida   # firme en esa hora (también si la hora de la mesa estaba más atrás)
		_reloj_retenido -= delta
		if _tel_sonando:
			_reloj_retenido = maxf(_reloj_retenido, 1.0)   # sigue sonando: no se suelta
	elif _tel_sonando:
		_min_reloj = _hora_retenida
	if int(_min_reloj) != _reloj.minutos:
		_reloj.minutos = int(_min_reloj)
		_reloj.tooltip_text = tr("Son las %s") % _hora_texto()


func _hora_texto() -> String:   # "4:28 a. m.", "11:40 p. m." (con a. m./p. m., es turno de noche)
	var m := int(_min_reloj)
	var h := (m / 60) % 24
	var h12 := h % 12
	return "%d:%02d %s" % [12 if h12 == 0 else h12, m % 60, "a. m." if h < 12 else "p. m."]


## Clic en el despertador: la hora, y lo que falta.
func _mirar_reloj() -> void:
	var quedan := 0
	for c in Juego.cartas_de_la_noche():
		if Juego.estados[c["id"]]["estado"] != "timbrada":
			quedan += 1
	_reloj.sonando = 0.6   # le das un golpecito: tiembla un instante
	create_tween().tween_property(_reloj, "sonando", 0.0, 0.5)
	_aviso(tr("Son las %s. %s") % [_hora_texto(), tr("Quedan %d sobres por sellar.") % quedan if quedan > 1
		else (tr("Queda uno.") if quedan == 1 else tr("Ya puedes tocar la campanilla."))])


## (18-oct) Al abrir el sobre de la carta cifrada la radio se apaga SOLA, de golpe, con un clic seco y sin la estática de
## siempre: queda el silencio de la oficina. No vuelve a prenderse sola (se puede prender a mano).
func _apagar_radio_de_golpe() -> void:
	if not Audio.music_activa():
		return
	Audio.stop_music()
	Audio.radio_apagar()
	Audio.radio_apagada = true
	_radio.activo = false
	Audio.set_sintonia(0.0, 0.0)
	Audio.play("clic", -2.0, 0.0)
	_aplicar_radio()
	SessionLog.log_event("RADIO", "se apagó sola (carta cifrada)")


## La radio: prender o apagar (desde su panel o por código).
func _alternar_radio() -> void:
	Audio.play("estatica_clic", -8.0, 0.0)
	if Audio.music_activa():
		Audio.stop_music()
		Audio.radio_apagar()
		Audio.radio_apagada = true
		_radio.activo = false
		Audio.set_sintonia(0.0, 0.0)
	else:
		Audio.radio_encender(_programas_radio())
		Audio.radio_apagada = false
		_radio.activo = true
		# los tubos calientan: la escala se enciende de a poco y el sonido llega después
		_calor_radio = 0.0
		create_tween().tween_method(func(v: float):
			_calor_radio = v
			_aplicar_radio(), 0.0, 1.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_aplicar_radio()
	SessionLog.log_event("RADIO", "encendida" if _radio.activo else "apagada")


## (E4) El teléfono de la repisa suena solo: seis timbres, y tiembla en cada uno. Tomarlo mientras suena contesta
## (ver `abrir_telefono`). Suena solo el teléfono: nada de estática encima (sonaba a una voz que no se entiende).
func _sonar_telefono() -> void:
	if _tel == null or _de_manana:
		return
	_timbres_hechos += 1
	_tel_sonando = true
	Juego.sono_el_telefono = true
	_apagar_radio_de_golpe()   # (20-oct) la oficina queda en silencio durante la llamada; la radio se prende a mano
	SessionLog.log_event("TELEFONO_SUENA", "3:33")
	var tw := create_tween()
	for k in 6:
		tw.tween_callback(func():
			if not _tel_sonando:
				return
			Audio.play("telefono_timbre", -3.0, 0.0)
			var t2 := create_tween()
			for j in 6:
				t2.tween_property(_tel, "rotation", 0.05 if j % 2 == 0 else -0.05, 0.04)
			t2.tween_property(_tel, "rotation", 0.0, 0.04))
		tw.tween_interval(2.2)
	tw.tween_callback(func(): _tel_sonando = false)

## Lo que transmite cada emisora: { id: programa } (audio/music/).
func _programas_radio() -> Dictionary:
	var out := {}
	for em in Juego.emisoras():
		if em.has("programa"):
			out[em["id"]] = em["programa"]
	return out


## La emisora bajo la aguja y cuán limpia se oye: { emisora: Dictionary ({} = ninguna), senal: 0..1 }.
func _emisora_en(v: float) -> Dictionary:
	var mejor := {}
	var senal := 0.0
	for e in Juego.emisoras():
		var s := clampf(1.0 - absf(v - float(e["dial"])) / 0.045, 0.0, 1.0) * float(e.get("debil", 1.0))   # (E4) la que se oye lejos
		if s > senal:
			senal = s
			mejor = e
	return {"emisora": mejor, "senal": senal}


## Aplica la sintonía al sonido, al dibujo de la radio y a su panel (si está abierto).
func _aplicar_radio() -> void:
	var on: bool = _radio.activo
	var r := _emisora_en(_sintonia)
	var e: Dictionary = r["emisora"]
	var s: float = r["senal"]
	if on:
		var k := _calor_radio * _calor_radio   # el volumen lo pone el canal "Radio" (perilla = menú)
		# cruce de igual potencia: a medio camino de una emisora se oyen la música y la estática al
		# mismo volumen percibido (con un cruce lineal había un "hueco" de volumen al sintonizar)
		var senales := {}
		for em in Juego.emisoras():
			var cerca := clampf(1.0 - absf(_sintonia - float(em["dial"])) / 0.045, 0.0, 1.0)
			senales[em["id"]] = sin(cerca * PI / 2.0) * k * float(em.get("debil", 1.0))
		Audio.radio_mezcla(senales, cos(s * PI / 2.0) * 0.85 * k)
		Audio.radio_afinar(1.0 - s, k)   # el silbido y el filtro: más grave y más abierto cuanto más cerca
	else:
		Audio.radio_afinar(9.0, 0.0)
	_radio.sintonia = _sintonia
	_radio.queue_redraw()
	if _radio_panel != null and is_instance_valid(_radio_panel):
		_radio_panel.titulares = Juego.titulares if (on and s > 0.6 and e.has("dice")) else []
		_radio_panel.mostrar(_sintonia, on, s if on else 0.0, str(e.get("nombre", "")) if s > 0.35 else "", _sub_ultimo if s > 0.6 else "", _calor_radio, Audio.ajuste_musica)


## La perilla de la radio se mueve sola si cambias el volumen "Radio" en el menú (son el mismo valor).
func _al_cambiar_volumen(clave: String, _v: float) -> void:
	if clave == "musica":
		_aplicar_radio()


func abrir_radio() -> void:
	SessionLog.log_event("PANEL_ABIERTO", "radio")
	var r := _emisora_en(_sintonia)
	var p := PanelRadio.new(_sintonia, _radio.activo, r["senal"] if _radio.activo else 0.0)
	p.encender.connect(func(_si: bool): _alternar_radio())
	p.volumen.connect(func(v: float): Audio.set_ajuste("musica", v))   # la perilla ES el volumen "Radio" del menú
	p.sintonizar.connect(func(v: float):
		var antes: Dictionary = _emisora_en(_sintonia)["emisora"]
		_sintonia = v
		var ahora: Dictionary = _emisora_en(_sintonia)
		if ahora["emisora"] != antes:
			_nota_radio = -1   # al encontrar el noticiero, se lee al tiro lo que está diciendo
		_aplicar_radio())
	p.soltar.connect(_iman_radio)
	_abrir_panel(tr("Radio"), p, Vector2(470, 322), "clic")
	_radio_panel = p
	_aplicar_radio()


## Al soltar la perilla muy cerca de una emisora, la aguja "cae" sola en el punto justo (como el dial
## que asienta en su ranura): el silbido se apaga, la música se abre y la aguja del medidor llega al tope
func _iman_radio() -> void:
	var r := _emisora_en(_sintonia)
	var e: Dictionary = r["emisora"]
	if e.is_empty() or r["senal"] < 0.72 or r["senal"] > 0.995:
		return
	var tw := create_tween()
	tw.tween_method(func(v: float):
		_sintonia = v
		_aplicar_radio(), _sintonia, float(e["dial"]), 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		Audio.play("clic", -18.0, 0.05))


## Lo que dice el noticiero, subtitulado. (playtest 15-oct: «coordinar las noticias con el audio de la radio»): el
## audio tiene sus notas separadas por cortinas (`datos/radio_noticiero.json`); el titular cambia JUSTO cuando empieza
## la nota siguiente. La primera nota de cada vuelta es la noticia principal de la noche (`principal` en radio.json),
## si no salió hace poco; las demás salen de un mazo barajado (no se repiten hasta haber salido todas).
func _subtitulos(_delta: float) -> void:
	if _radio == null or not _radio.activo:
		return
	var r := _emisora_en(_sintonia)
	var e: Dictionary = r["emisora"]
	if r["senal"] < 0.6 or not e.has("dice"):
		_nota_radio = -1
		return
	var pos := Audio.radio_en(str(e["id"]))
	var notas: Array = Datos.noticiero.get("notas", [])
	if pos < 0.0 or notas.is_empty():
		return
	var k := -1
	for i in notas.size():
		if pos >= float(notas[i][0]) and pos < float(notas[i][1]):
			k = i
	if k == _nota_radio:
		return
	_nota_radio = k
	if k < 0:
		return   # suena la cortina
	_sub_ultimo = _titular(e["dice"], k)
	if _sub_ultimo == "":
		return
	# (M-6: «la noticia se pierde si te pones a jugar»): el aviso dura lo que se tarda en leerla, y queda anotada: en
	# el panel de la radio se releen los titulares de la noche
	if Juego.titulares.is_empty() or Juego.titulares.back() != _sub_ultimo:
		Juego.titulares.append(_sub_ultimo)
		if Juego.titulares.size() > 12:
			Juego.titulares.pop_front()
	_aviso(_sub_ultimo, clampf(2.0 + _sub_ultimo.length() / 12.0, 6.0, 12.0))
	_aplicar_radio()


func _titular(dice: Dictionary, nota: int) -> String:
	var principal := str(dice.get("principal", {}).get(str(Juego.noche), ""))
	if nota == 0 and principal != "" and not (principal in Juego.titulares.slice(-3)):
		return principal
	if _mazo_noticias.is_empty():
		var todas: Array = dice.get("todas", []).duplicate()
		todas.append_array(dice.get(str(Juego.noche), []))
		todas.shuffle()
		_mazo_noticias = todas
	return str(_mazo_noticias.pop_back()) if not _mazo_noticias.is_empty() else ""
