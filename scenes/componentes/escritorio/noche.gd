extends "res://scenes/componentes/escritorio/radio.gd"
## EL ESCRITORIO, capa 7: el ciclo de la noche: empezar, el saco, cerrar el turno, la Madrugada, el final y la
## mañana siguiente.

## Luz de la sala: lámpara cálida las noches 1-4; la noche 5 hay corte de luz y la lámpara es de
## pilas (halo más frío, esquinas más negras y un parpadeo leve).
func _luz() -> void:
	if _halo == null:
		return
	if _luz_tween:
		_luz_tween.kill()
	var corte: bool = Juego.noche >= 5
	var mul: ShaderMaterial = _halo.material
	var add: ShaderMaterial = _vineta.material
	_lampara_en_carta = false
	_seguir_lampara()
	if _de_manana:   # el final: la lámpara apagada y la luz del día (los números del título, M-B)
		# cálido: mañana clara · agridulce: nublada, más gris · malo: llueve, la sala queda en penumbra
		var nublado: float = {"calido": 0.0, "agridulce": 0.5, "malo": 1.0}.get(Juego.final, 0.0)
		mul.set_shader_parameter("calida", Color(0.96, 0.96, 0.97).lerp(Color(0.78, 0.8, 0.86), nublado))
		mul.set_shader_parameter("penumbra", Color(0.80, 0.83, 0.92).lerp(Color(0.46, 0.48, 0.56), nublado))
		mul.set_shader_parameter("alcance", lerpf(1.6, 1.1, nublado))
		mul.set_shader_parameter("parpadeo", 1.0)
		add.set_shader_parameter("brillo", 0.0)
		add.set_shader_parameter("calle", Color(0.80, 0.88, 1.0).lerp(Color(0.7, 0.75, 0.85), nublado))
		add.set_shader_parameter("ventana", lerpf(0.26, 0.12, nublado))
		add.set_shader_parameter("lluvia", 1.0 if Juego.final == "malo" else 0.0)
		return
	# noches 1-4: lámpara cálida, farol de sodio por la ventana, lluvia en el vidrio.
	# noche 5: corte de luz; la lámpara es de pilas (fría, más chica), el farol está apagado (queda
	# la luna) y no llueve.
	# con las velas de la Nena, la noche del corte la mesa queda tibia y pareja. (E1, playtest 14-oct: «sin velas
	# no pasa nada») sin velas es oscura de verdad: la sala casi negra y solo la lámpara a pilas de Tito, débil y
	# fría, sobre la carta (un círculo blando que se apaga hacia los bordes, sin aros)
	var velas: bool = corte and Juego.activo("velas")
	var a_oscuras := corte and not velas
	mul.set_shader_parameter("calida", (Color(1.0, 0.86, 0.66) if velas else Color(0.80, 0.86, 0.95)) if corte else Color(1.0, 0.95, 0.84))
	mul.set_shader_parameter("penumbra", (Color(0.46, 0.39, 0.33) if velas else Color(0.10, 0.11, 0.16)) if corte else Color(0.52, 0.50, 0.62))
	mul.set_shader_parameter("alcance", (1.15 if velas else 0.62) if corte else 1.0)
	_lampara_en_carta = a_oscuras
	_seguir_lampara()
	mul.set_shader_parameter("parpadeo", 1.0)
	add.set_shader_parameter("brillo", (0.07 if velas else 0.02) if corte else 0.08)
	add.set_shader_parameter("calida", (Color(1.0, 0.7, 0.4) if velas else Color(0.75, 0.85, 1.0)) if corte else Color(1.0, 0.72, 0.42))
	add.set_shader_parameter("calle", Color(0.55, 0.65, 0.9) if corte else Color(1.0, 0.66, 0.34))
	add.set_shader_parameter("ventana", 0.05 if corte else 0.10)   # un poco más: que se lean las gotas
	add.set_shader_parameter("lluvia", 0.0 if corte else 1.0)
	# la ventana cae sobre la columna de la derecha y apenas roza la mesa: no se lee con rayas encima
	add.set_shader_parameter("v_origen", Vector2(0.70, -0.06))
	add.set_shader_parameter("v_ancho", Vector2(0.40, 0.0))
	add.set_shader_parameter("v_alto", Vector2(-0.16, 0.98))
	if corte:   # la lámpara de pilas titila de vez en cuando
		# (21-oct, playtest «al destacar en la carta de Eliseo el texto tiembla»): las bajadas eran de hasta el 40 % y, con la carta
		# como lo único iluminado, se leían como un temblor del texto. Ahora es un titileo leve (un 10 %), más lento y más espaciado
		var p := func(v: float) -> void: mul.set_shader_parameter("parpadeo", v)
		_luz_tween = create_tween().set_loops()
		_luz_tween.tween_method(p, 1.0, 0.9, 0.12).set_trans(Tween.TRANS_SINE)
		_luz_tween.tween_method(p, 0.9, 1.0, 0.22).set_trans(Tween.TRANS_SINE)
		_luz_tween.tween_interval(5.0)
		_luz_tween.tween_method(p, 1.0, 0.93, 0.1).set_trans(Tween.TRANS_SINE)
		_luz_tween.tween_method(p, 0.93, 1.0, 0.25).set_trans(Tween.TRANS_SINE)
		_luz_tween.tween_interval(8.0)


## Negro que se aclara: el estado ya cambió; esto solo lo tapa un instante. Al empezar una noche,
## sobre el negro aparece su fecha, como el título de un capítulo.
func _transicion() -> void:
	if _fade == null:
		return
	if _fade_tween:
		_fade_tween.kill()
	_fade.modulate.a = 1.0
	_lbl_fecha.text = Datos.fecha_texto(Juego.noche)
	_lbl_fecha.modulate.a = 0.0
	_lbl_turno.modulate.a = 0.0
	# las franjas de cine: ya están puestas sobre el negro y se retiran cuando se ve el escritorio
	_franjas[0].position.y = 0.0
	_franjas[1].position.y = 326.0
	_fade_tween = create_tween()
	# (bloque 6) la noche nueva suena: el fechador estampa la fecha y, al abrirse, se prende la lámpara
	_fade_tween.tween_callback(Audio.play.bind("goma_down", -8.0, 0.04))
	_fade_tween.tween_property(_lbl_fecha, "modulate:a", 1.0, 0.45)
	_fade_tween.parallel().tween_property(_lbl_turno, "modulate:a", 1.0, 0.6).set_delay(0.2)
	_fade_tween.tween_interval(1.0)
	_fade_tween.tween_callback(Audio.play.bind("uv", -10.0, 0.03))
	_fade_tween.tween_property(_fade, "modulate:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_interval(0.35)
	_fade_tween.tween_property(_franjas[0], "position:y", -34.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_fade_tween.parallel().tween_property(_franjas[1], "position:y", 360.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func cerrar_turno() -> void:
	if not Juego.todas_timbradas():
		_aviso(tr("Faltan sobres por timbrar."))
		return
	var recien_cerrada := not Juego.noche_cerrada_ya
	if recien_cerrada:
		_resumen = Juego.cerrar_noche()
		Logros.sumar_noche()   # (M-5) lo de esta noche, al expediente del cartero
		_reloj_retenido = 0.0
		var antes := _min_reloj
		_min_reloj = INICIO_NOCHE + 420.0   # al cerrar el turno el despertador marca las 05:30 pase lo que pase
		if antes < 24.0 * 60.0:   # (y si saltó la medianoche de golpe, el fechador cambia de día igual)
			_poner_fecha()
		if _reloj:
			_reloj.minutos = int(_min_reloj)
		if _reloj:   # las 05:30: el despertador suena un momento
			_reloj.sonando = 1.0
			create_tween().tween_property(_reloj, "sonando", 0.0, 1.4).set_delay(0.2)
		SessionLog.log_event("TURNO_CERRADO", "pago=%d" % _resumen.get("pago", 0))
		_log_resumen(_resumen)
	_cerrar_panel()
	_cerrar_atril()
	# La Madrugada y el almacén de la Nena son UNA pantalla (la boleta | el mostrador); comprar es opcional
	var p := PantallaMadrugada.new(_resumen, Juego.noche, Juego.pesos, Juego.hay_siguiente_noche())
	p.siguiente_noche.connect(siguiente_noche)
	p.ver_final.connect(ver_final)
	p.compro.connect(_guardar)
	if recien_cerrada:
		p.espera = -1.0   # la boleta llega cuando termina (o se salta) el «05:30»
	_cerrar_panel()
	Audio.play("campana" if recien_cerrada else "pagina")
	_panel = p
	p.cerrado.connect(func(): _panel = null)
	add_child(p)
	for id in _chapitas_pend:   # (E3) lo que salió al cerrar la noche, clavado en la boleta
		p.clavar_chapita(id)
	_chapitas_pend.clear()
	if recien_cerrada:
		var c := _cine([{"texto": tr("05:30.  Se acaba el turno."), "estilo": "titulo", "dura": 2.2}], "velo")
		c.terminado.connect(p.empezar)
		# (playtest 15-oct: «la tienda se ve un segundo antes del fundido»): la Madrugada aparece cuando el telón
		# (0,5 s) ya cubre todo
		p.visible = false
		get_tree().create_timer(0.55).timeout.connect(func(): if is_instance_valid(p): p.visible = true)
	_refrescar()


## Pasa a la noche siguiente (desde el almacén) y Tito la abre con su apertura.
func siguiente_noche() -> void:
	_cerrar_panel()
	_cerrar_atril()
	if not Juego.avanzar_noche():
		return
	carta_en_mesa = ""
	_resumen = {}
	_mazo_noticias = []   # las noticias de la noche nueva
	_mesa.vaciar()
	SessionLog.log_event("NOCHE_NUEVA", "noche %d · pesos=%d · compras=%s" % [Juego.noche, Juego.pesos, str(Juego.esta_noche)])
	if _radio and _radio.activo:   # con pilas nuevas, la radio alcanza otra emisora
		Audio.radio_encender(_programas_radio())
		_aplicar_radio.call_deferred()
	_ambiente()
	_luz()
	_transicion()
	_min_reloj = INICIO_NOCHE   # (la fecha de _refrescar se calcula con la hora: la de la noche nueva, no la madrugada de anoche)
	_refrescar()
	_apertura()
	_retratar_mapa()   # (la noche 5 trae el plano nuevo de Villa El Canal)


## Pone una escena de cine encima de todo (ver `cine.gd`). Esc la salta.
func _cine(lineas: Array, fondo: String) -> Control:
	if _cine_actual != null and is_instance_valid(_cine_actual):
		_cine_actual.queue_free()
	var c := Cine.new(lineas, fondo)
	add_child(c)
	_cine_actual = c
	return c


## Tito abre la noche con sus recados (`datos/noches.json`: `recados`; PROPUESTA_TITO.md): uno por papelito. Lo
## de la noche que hace falta para jugar, el pan si lo hay y lo que falta en la casa. Lo demás (lo que comentó el
## barrio de las cartas de anoche y los `recados_sueltos`) llega durante la noche, al pinche (D3). Que hay cosas
## nuevas en la lata lo dice la lata (brilla), no un recado.
func _apertura() -> void:
	_te_nuevo()
	_gen_recados += 1
	_recados_noche = []
	_sueltos_pendientes = []
	_tes_hoy = 0
	if _pinche:
		_pinche.cuantos = 0
		_pinche.nuevos = 0
	var lista: Array = Datos.recados(Juego.noche).duplicate()
	_sueltos_pendientes = _sueltos_de_la_noche()
	for ch in _chapitas_mesa:   # (E3) las chapitas de anoche ya están en el tablero
		if is_instance_valid(ch):
			ch.queue_free()
	_chapitas_mesa.clear()
	if Juego.pan_estado == "entero" and Juego.pan_hasta > Juego.noche:   # (D4) la primera de sus dos noches
		lista.append(str(Datos.tito.get("pan_apertura", "")))
	for p in Juego.necesidades():   # lo de la casa que no se compró: Tito lo nota; la sopaipilla, una sola vez
		if Juego.falta(p["id"]) and str(p.get("si_falta", "")) != "":
			if Juego.sopaipilla_noche == 0:
				Juego.sopaipilla_noche = Juego.noche
				lista.append(str(p["si_falta"]))
			else:
				lista.append(str(p.get("si_falta_otra", p["si_falta"])))
			SessionLog.log_event("FALTO", p["id"])
	# (19-oct, Esteban: «que uno de los regalos me devuelva algo») lo que te mandan de vuelta por un regalo de anoche:
	# su recado al abrir la noche y, detrás, el objeto (va a la lata, como el carnet)
	var objetos: Array = []
	for p in Juego.productos():
		var rec := str(p.get("recuerdo", ""))
		if rec != "" and int(Juego.compras.get(p["id"], -1)) == Juego.noche - 1 and not Juego.recuerdos.has(rec):
			lista.append(str(p.get("recado_tito", "")))
			objetos.append([lista.size() - 1, rec])
	if not lista.is_empty():
		_recados(lista, 0.6, 0 if Datos.con_carnet(Juego.noche) else -1, objetos)
	_abrir_saco()


## (D3) Lo que Tito va dejando en el pinche durante la noche: primero lo que el barrio comentó de las cartas de
## anoche, después los `recados_sueltos`.
func _sueltos_de_la_noche() -> Array:
	var out: Array = []
	for r in Datos.recuerdos(Juego.noche):
		if Juego.como_quedo(str(r["carta"])) == "":
			continue
		# lo que el barrio comenta depende de si la carta LLEGÓ: una archivada no le llegó a nadie
		var dicho := str(r.get("si_correcta", "")) if Juego.llego(str(r["carta"])) else str(r.get("si_no", ""))
		if dicho != "":
			out.append(dicho)
	out.append_array(Datos.recados_sueltos(Juego.noche))
	# (D-9) los regalos de la tienda: al día siguiente de comprarlos, Tito comenta (sin decir de quién)
	for p in Juego.productos():
		if p.has("recado_tito") and not p.has("recuerdo") and int(Juego.compras.get(p["id"], -1)) == Juego.noche - 1:
			out.append(str(p["recado_tito"]))
	# (playtest 15-oct D-7: «la llamada de las 3:33 no se entiende») Tito la comenta al día siguiente, sin explicar más
	if Juego.noche == 5 and Juego.sono_el_telefono:
		out.append(str(Datos.secretos.get("entrante", {}).get("recado_tito", "")))
	return out


## Al continuar una partida a media noche: quedan los que no alcanzaron a llegar (uno por carta ya sellada).
func _retomar_sueltos() -> void:
	if Juego.noche_cerrada_ya:
		return
	var selladas := Juego.cartas_de_la_noche().filter(func(c): return Juego.estados[c["id"]]["estado"] == "timbrada").size()
	_sueltos_pendientes = _sueltos_de_la_noche().slice(selladas)


func nueva_partida() -> void:
	_cerrar_panel()
	_cerrar_atril()
	if _saco != null and is_instance_valid(_saco):
		_saco.queue_free()
		_saco = null
	if _manana_nodo != null and is_instance_valid(_manana_nodo):
		_manana_nodo.queue_free()
	_manana_nodo = null
	_de_manana = false
	for b in [_radio, _tel, _citofono, _btn_rezago, _btn_sobres] + _herramientas:   # lo que la mañana apagó
		if b != null:
			b.disabled = false
	_llamadas_sin_carta = 0
	Guardado.borrar()
	Juego.reiniciar()
	Logros.sumar("partidas")   # (M-5)
	carta_en_mesa = ""
	_resumen = {}
	_mesa.vaciar()
	SessionLog.log_event("PARTIDA_NUEVA", "")
	_ambiente()
	_luz()
	_transicion()
	_min_reloj = INICIO_NOCHE   # (la fecha de _refrescar se calcula con la hora: la de la noche nueva, no la madrugada de anoche)
	_refrescar()
	_apertura()


## El sonido de fondo de la noche: lluvia con un reloj de pared; la noche 5 no llueve (GDD §8.3).
func _ambiente() -> void:
	var nombre := "noche_seca" if Juego.noche >= 5 else "lluvia"
	if Audio._ambience_name != nombre:
		Audio.start_ambience(nombre)
	# la radio está prendida desde el principio (el jugador puede apagarla y se queda apagada)
	if not Audio.music_activa() and not Audio.radio_apagada and _radio != null:
		Audio.radio_encender(_programas_radio())
		Audio.radio_entrar(4.0)
		_radio.activo = true
		_aplicar_radio.call_deferred()
	# de vez en cuando, algo en la calle: un trueno lejano, un auto sobre el pavimento mojado. (
	# fuera las campanadas al azar: una iglesia no toca a las 4:28 de la madrugada; da las doce y nada más)
	if Juego.noche >= 5:
		Audio.set_eventos([{"snd": "ev_auto", "min": 30, "max": 70, "vol": -2.0, "primero": 20}])
	else:
		Audio.set_eventos([
			{"snd": "ev_trueno", "min": 80, "max": 160, "vol": -3.0, "primero": 45},
			{"snd": "ev_auto", "min": 22, "max": 55, "vol": 0.0, "primero": 12},
		])


func _confirmar_empezar_de_nuevo() -> void:
	var p := PanelConfirmar.new(
		tr("Se borra la partida guardada (%s, %s en el bolsillo) y se empieza otra vez desde el %s.\n\nNo se puede deshacer.") % [
			Datos.fecha_texto(Juego.noche, false, true), Hud.formato_pesos(Juego.pesos), Datos.fecha_texto(1, false, true)],
		tr("SÍ, EMPEZAR DE NUEVO"), tr("NO, SEGUIR JUGANDO"))
	p.si.connect(nueva_partida)
	p.no.connect(_cerrar_panel)
	_abrir_panel(tr("¿Empezar de nuevo?"), p, Vector2(360, 150), "clic")


func _volver_al_titulo() -> void:
	_guardar()   # lo leído, subrayado y pedido desde el último sello no se pierde
	if Audio._music_name == Audio.TEMA:   # después de los créditos el tema sigue sonando en el título, sin reiniciarse
		Audio.radio_apagar()
	else:
		Audio.stop_music()
	Audio.detener_eventos()
	get_tree().change_scene_to_file("res://scenes/titulo.tscn")


## La mañana siguiente a la última noche: el final de la partida (PROPUESTA_FINAL.md). Primero el cine del
## amanecer, que cuenta el final frase a frase; después la mesa DE DÍA con lo que quedó (`Manana`); al firmar la
## planilla, los créditos y el título. Sin «Final cálido/agridulce» a la vista: eso queda en el log.
func ver_final() -> void:
	if Juego.final == "":
		return
	SessionLog.log_event("FINAL", "%s · entregó=%d · retuvo=%d" % [Juego.final, Juego.entrego, Juego.retuvo])
	Audio.radio_salir(3.5)   # la mañana: la radio se apaga despacio mientras entra el tema (sin corte en seco)
	if Audio.ajuste_musica > 0.001:   # (A-27) con la música en cero no se pone el tema: el final se arma sin ella
		# (20-oct) un respiro de silencio entre que la radio se apaga (3,5 s) y entra el tema
		get_tree().create_timer(5.5).timeout.connect(func():
			if is_inside_tree():
				Audio.tocar_tema(6.0))
	var lineas: Array = [{"texto": Datos.fecha_texto(Juego.noche, true), "estilo": "chico"}]
	for frase in Juego.texto_final().split(". ", false):
		lineas.append({"texto": frase.strip_edges().trim_suffix(".") + "."})
	var c := _cine(lineas, "amanecer")
	c.terminado.connect(_poner_manana)
	if Juego.final == "malo":   # no sale el sol: llueve otra vez
		c._cielo.lluvia = true
	elif Juego.final == "agridulce":   # amanece, pero nublado
		c._cielo.nublado = true
	# la mesa pasa a la mañana DEBAJO del cielo, cuando ya lo tapa (si no, al irse el cine se vería de noche un momento)
	get_tree().create_timer(0.8).timeout.connect(_manana)


## La mesa a la mañana: luz de día, la lámpara y la radio apagadas, la hora y la fecha del día siguiente, los
## pájaros y la calle. Encima, lo que quedó del final (respuestas o la caja de Eliseo) y la planilla de Tito.
func _manana() -> void:
	_de_manana = true
	_cerrar_panel()
	_cerrar_atril()
	_mesa.vaciar()
	carta_en_mesa = ""
	if _saco != null and is_instance_valid(_saco):
		_saco.queue_free()
		_saco = null
	if Juego.final == "calido":
		_te_nuevo()   # «Tito te trae un té»
	_min_reloj = 7.0 * 60.0 + 40.0
	if _reloj:
		_reloj.minutos = int(_min_reloj)
	_luz()
	if Juego.final == "malo":
		Audio.start_ambience("lluvia")
		Audio.set_eventos([{"snd": "ev_trueno", "min": 40, "max": 90, "vol": -4.0, "primero": 18}])
	else:
		Audio.start_ambience("manana")
		Audio.set_eventos([{"snd": "ev_auto", "min": 25, "max": 60, "vol": -6.0, "primero": 14}])
	_refrescar()


## Lo que quedó del final, sobre la mesa de día (al irse el cine). Al firmar la planilla: negro, créditos y título.
func _poner_manana() -> void:
	if not _de_manana:
		_manana()
	var m := Manana.new(Juego.final)
	add_child(m)
	move_child(m, _halo.get_index())   # debajo de la luz: le cae la mañana como al resto de la mesa
	_manana_nodo = m
	m.terminada.connect(func():
		_lbl_fecha.modulate.a = 0.0   # el negro, sin la fecha de la última noche encima
		_lbl_turno.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_fade, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func():
			var cr := Creditos.new()
			cr.z_index = 70   # sobre el negro y las franjas
			cr.cerrados.connect(_volver_al_titulo)
			add_child(cr)))


## El saco de la noche, encima de la mesa (si todavía no se reparte).
func _abrir_saco() -> void:
	if not Juego.saco_pendiente() or (_saco != null and is_instance_valid(_saco)):
		return
	Juego.saco_apartadas = []
	_saco = Saco.new(Saco.barajar(Juego.sobres_del_saco()), Juego.noche)   # el orden, al azar cada vez
	_saco.espera = func() -> bool: return _panel != null   # llega a la mesa cuando se cierra lo que dice Tito
	_saco.position = _mesa.position
	_saco.size = _mesa.size
	_saco.sigue = _mesa
	_saco.bandeja_global = _btn_rezago.get_global_rect()
	_saco.aviso.connect(_aviso)
	_saco.pose_entrada = func(id: String) -> Dictionary: return _btn_rezago.pose_carta(id)
	_saco.apartada.connect(func(id: String):   # la bandeja le hace lugar, pero oculta hasta que aterrice
		_btn_rezago.oculta = id
		_refrescar())
	_saco.aterrizo.connect(func(_id: String):
		_btn_rezago.oculta = ""
		_refrescar())
	_saco.terminado.connect(func(sobres: int, aciertos: int):
		Juego.terminar_saco(sobres, aciertos)
		SessionLog.log_event("SACO", "noche %d · %d sobres · %d al primer intento" % [Juego.noche, sobres, aciertos])
		_saco.queue_free()
		_saco = null
		_refrescar())
	add_child(_saco)
	move_child(_saco, _mesa.get_index() + 1)   # encima de la mesa, debajo de los paneles
	_refrescar()


## Herramientas de prueba (solo en builds de depuración): ver solución, traer/resolver cartas,
## balance en vivo, opciones del log. F2 otra vez lo cierra.
func abrir_f2() -> void:
	if not Ajustes.pruebas():
		return
	if _panel != null and _panel.has_meta("f2"):
		_cerrar_panel()
		return
	var p := PanelF2.new()
	p.tomar.connect(f2_tomar)
	p.ir_a_carta.connect(f2_ir_a_carta)
	p.llamada_333.connect(f2_llamada_333)
	p.resolver.connect(f2_resolver)
	p.reiniciar.connect(nueva_partida)
	p.cambiado.connect(_refrescar)
	p.coleccion.connect(func(): _abrir_panel("Recuerdos · todo (F2)", PanelRecuerdos.new(true), Vector2(520, 316), "pagina"))
	SessionLog.log_event("PANEL_ABIERTO", "f2")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(p)
	_abrir_panel(tr("F2 · herramientas de prueba"), scroll, Vector2(610, 330))
	_panel.set_meta("f2", true)


func f2_tomar(id: String) -> void:
	if carta_en_mesa != "":
		_aviso(tr("Ya hay un sobre en la mesa."))
		return
	Juego.poner_en_mesa(id)
	carta_en_mesa = id
	_mesa.mostrar(id)
	SessionLog.log_event("F2_TRAER", id)
	_cerrar_panel()
	_refrescar()


## (18-oct) Va directo a una carta de CUALQUIER noche, con la noche y la mesa listas, para revisarla sin jugar hasta ahí.
## Pasa a archivos de prueba (partida y logros), así la partida de verdad no se toca; vuelve a lo normal al reiniciar
## el juego. Las cartas que dependen de otras (`si:`) se arman igual aunque no se cumpla la condición.
func f2_ir_a_carta(id: String) -> void:
	if not Datos.cartas.has(id):
		return
	Guardado.ruta = Guardado.RUTA_PRUEBAS
	Logros.ruta = Logros.RUTA_PRUEBAS
	_cerrar_panel()
	_cerrar_atril()
	if _saco != null and is_instance_valid(_saco):
		_saco.queue_free()
		_saco = null
	if carta_en_mesa != "":
		carta_en_mesa = ""
		_mesa.vaciar()
	var n := int(Datos.cartas[id]["noche"])
	if Juego.noche != n or Juego.noche_cerrada_ya:
		Juego.iniciar_noche(n)
		_ambiente()
		_luz()
	if Juego.saco_pendiente():   # sin esto el escritorio cree que falta repartir el saco y esconde el destino y los hilos
		Juego.terminar_saco(0, 0)
	Juego.estados[id] = Juego.estado_nuevo()
	Juego.poner_en_mesa(id)
	carta_en_mesa = id
	_mesa.mostrar(id)
	SessionLog.log_event("F2_IR_A_CARTA", "%s (noche %d)" % [id, n])
	_refrescar()
	get_tree().create_timer(0.4).timeout.connect(func():
		if carta_en_mesa == id:
			_mesa.abrir())


## (18-oct) Prueba la llamada misteriosa: noche 4, el reloj en las 3:33 y el teléfono sonando (descuélgalo para oírla).
## Usa los archivos de prueba, como `f2_ir_a_carta`.
func f2_llamada_333() -> void:
	Guardado.ruta = Guardado.RUTA_PRUEBAS
	Logros.ruta = Logros.RUTA_PRUEBAS
	_cerrar_panel()
	_cerrar_atril()
	if _saco != null and is_instance_valid(_saco):
		_saco.queue_free()
		_saco = null
	if carta_en_mesa != "":
		carta_en_mesa = ""
		_mesa.vaciar()
	if Juego.noche != 4 or Juego.noche_cerrada_ya:
		Juego.iniciar_noche(4)
		_ambiente()
		_luz()
	if Juego.saco_pendiente():
		Juego.terminar_saco(0, 0)
	Juego.misterio.erase("3")
	_timbres_hechos = 0
	_hora_retenida = 27.0 * 60.0 + 33.0
	_min_reloj = _hora_retenida
	_reloj_retenido = 16.0
	_refrescar()
	_sonar_telefono()
	SessionLog.log_event("F2_LLAMADA_333", "")


func f2_resolver(id: String) -> void:
	if carta_en_mesa == id:
		carta_en_mesa = ""
		_mesa.vaciar()
	Juego.resolver_con_solucion(id)
	SessionLog.log_event("F2_RESOLVER", id)
	_refrescar()
	_cerrar_panel()
	abrir_f2()   # se repinta con el estado nuevo


## Una línea por carta con todo lo que el jugador hizo: es lo que se lee tras un playtest.
func _log_resumen(resumen: Dictionary) -> void:
	var total_seg := 0.0
	for l in resumen["lineas"]:
		var r: Dictionary = Juego.resumen_de_carta(l["carta"])
		total_seg += r["segundos"]
		SessionLog.log_event("CARTA_RESUMEN", "%d %s · %s %s · correcta=%s · %.0fs · lupa=[%s] · uv=[%s] · guia=[%s] · frases=%d (%d relevantes) · hechos=[%s] · fundamento=[%s]%s" % [
			l["numero"], l["carta"], str(r["sello"]).to_upper(), r["lugar"] if r["lugar"] != "" else "—",
			"sí" if l["correcta"] else "NO", r["segundos"], ", ".join(r["lupa"]), ", ".join(r["uv"]), ", ".join(r["guia"]),
			r["frases_marcadas"], r["frases_relevantes"], ", ".join(r["hechos"]),
			", ".join(r["fundamento"]), tr(" (bien fundamentada)") if l["fundamentada"] else ""])
	SessionLog.log_event("NOCHE_RESUMEN", "pago=%d · %.0fs en cartas · aciertos=%d/%d" % [
		resumen["pago"], total_seg, resumen["lineas"].filter(func(x): return x["correcta"]).size(), resumen["lineas"].size()])
