extends "res://scenes/componentes/escritorio/atril.gd"
## EL ESCRITORIO, capa 3: el hilo rojo del fundamento (tomarlo, atarlo, soltarlo) y sus anclas.

func _al_hilo(en_mano: bool) -> void:
	Cursores.hilo(en_mano)
	if not en_mano and not _hilo_a.is_empty():
		_capa_hilos.recoger(_mesa.get_global_transform() * (_hilo_a["local"] as Vector2))
	_hilo_a = {}
	_arrastre_desde = Vector2.INF
	if en_mano and atril_abierto() == "":
		# lo que confirma está en el atril: que esté a la vista. Al instante, sin el viaje: con el hilo en la mano
		# el mapa tiene que estar listo para recibir el extremo (durante el viaje no estaba en su lugar)
		_sin_viaje = true
		_abrir_atril("mapa")
		_sin_viaje = false
	_capa_hilos.queue_redraw()


## El hilo que se estaba tendiendo se suelta: el carrete lo recoge hacia la carta.
func _cancelar_hilo() -> void:
	if _hilo_a.is_empty():
		return
	_capa_hilos.recoger(_mesa.get_global_transform() * (_hilo_a["local"] as Vector2))
	_hilo_a = {}
	_arrastre_desde = Vector2.INF
	Audio.play("papel_tap", -10.0, 0.1)


## (auditoría 17-oct, A-2) Un clic en el nudo rojo de la ficha del destino desata ese hilo. true si quitó uno.
func _quitar_hilo_en(g: Vector2) -> bool:
	if carta_en_mesa == "" or _ficha_destino == null or not _ficha_destino.is_visible_in_tree():
		return false
	var f: Array = Juego.estados[carta_en_mesa]["fundamento"]
	for k in f.size():
		if g.distance_to(ojal_hilo(k)) > 7.0:
			continue
		var hecho := str(f[k]).get_slice("|", 0)
		var ancla: Vector2 = ancla_hilo(hecho)
		_capa_hilos.quitar(k, ancla, ojal_hilo(k), f.size())
		Juego.quitar_cruce(carta_en_mesa, k)
		SessionLog.log_event("HILO_QUITADO", "%s · %s" % [carta_en_mesa, hecho])
		Audio.play("papel_tap", -9.0, 0.1)
		_refrescar()
		_aviso(tr("Hilo desatado."))
		return true
	return false


func _atar_hilo(b: String) -> void:
	var id := carta_en_mesa
	# (playtest 15-oct: «no entiendo por qué no cuadra»): en una carta para alguien que llegó después de Eliseo, la
	# libreta y el mapa no lo prueban; si no, decía solo «no cuadra» y no se entendía por qué
	var _hilo_atado: String = str(_hilo_a["hecho"])
	var sin_tel: bool = Juego.carta(id).get("solo_telefono", false) and not (b.begins_with("tel:") or str(_hilo_a["hecho"]).begins_with("tel:"))
	Juego.agregar_cruce(id, str(_hilo_a["hecho"]), b)
	if not _anclas.has(id):
		_anclas[id] = {}
	_anclas[id][_hilo_a["hecho"]] = _hilo_a.get("sobre", _hilo_a.get("hoja", _hilo_a["local"]))
	SessionLog.log_event("HILO", "%s · %s → %s" % [id, _hilo_a["hecho"], b])
	_hilo_a = {}
	_arrastre_desde = Vector2.INF
	Audio.play("alfiler")
	Audio.play("papel_tap", -9.0, 0.1)   # (bloque 6) el papel bajo la punta
	_capa_hilos.atar(Juego.estados[id]["fundamento"].size() - 1)
	_refrescar()
	if Juego.no_prueba(id, str(_hilo_atado)) and not b.begins_with("tel:"):
		_aviso(tr("Ese dato no se puede probar con la libreta ni el mapa: la ficha de la casa no dice quién es. Busca otra cosa de la carta que sí aparezca allí."), 3.0)
		return
	if sin_tel and Juego.revision_fundamento(id) != "calzan":
		_aviso(tr("Esa persona llegó después de Eliseo: ni su libreta ni el mapa la conocen. Solo una LLAMADA lo confirma (el número está en la guía del teléfono)."), 3.0)
		return
	match Juego.revision_fundamento(id):
		"calzan":
			Audio.play("sello", -10.0)
			_aviso(_aviso_conforme(id))
			_mesa.dejar_hilo()
		"no_calza":
			if Juego.carta(id).get("solo_telefono", false) and (Juego.llamadas.get(id, []) as Array).is_empty():
				_aviso(tr("Esa persona llegó después de Eliseo: ni su libreta ni el mapa la conocen. Solo una LLAMADA lo confirma (el número está en la guía del teléfono)."), 3.0)
				return
			_aviso(tr("Algo no cuadra: uno de los dos hilos no prueba esto. Haz clic en el nudo rojo de la ficha del destino para desatar un hilo (o vuelve a tomar el hilo desde el mismo dato y átalo a otra cosa)."), 3.0)
		_:
			_aviso(tr("Un hilo atado. Falta otro."))


## Lo que confirma bajo el punto: una casa del mapa ("casa:<lugar>"), una página de la libreta ("lib_<lugar>") o
## el papelito de una llamada que confirmó, detrás de la ficha del destino ("tel:<lugar>:<consulta>").
func _confirmacion_en(g: Vector2) -> String:
	var t: String = _tarjetas_tel.confirmacion_en(g) if _tarjetas_tel else ""
	if t != "":
		return t
	if _atril == null or not is_instance_valid(_atril):
		return ""
	var c: Control = _atril.contenido_actual()
	if c == null:
		return ""
	if c.has_method("casa_en"):
		var l: String = c.casa_en(g)
		return "casa:" + l if l != "" else ""
	if c.has_method("lugar_en"):
		var l2: String = c.lugar_en(g)
		return "lib_" + l2 if l2 != "" else ""
	return ""


## Dónde se ató (global) el extremo de un hilo en la carta, o Vector2.INF si no se sabe (partida cargada).
## `visible`: false si se ató al sobre y el sobre se dio vuelta (el alfiler quedó del otro lado).
func ancla_hilo(hecho: String) -> Vector2:
	return ancla_hilo_info(hecho)["pos"]


func ancla_hilo_info(hecho: String) -> Dictionary:
	var a: Dictionary = _anclas.get(carta_en_mesa, {})
	if not a.has(hecho):
		return {"pos": Vector2.INF, "visible": true}
	if a[hecho] is Dictionary:
		if a[hecho].has("p"):
			return _mesa.punto_en_hoja(a[hecho])
		return _mesa.punto_en_sobre(str(a[hecho]["lado"]), a[hecho]["n"])
	return {"pos": _mesa.get_global_transform() * (a[hecho] as Vector2), "visible": true}


## El extremo del hilo que se está tendiendo, en la carta: { pos, visible }.
func ancla_pendiente() -> Dictionary:
	if _hilo_a.has("sobre"):
		return _mesa.punto_en_sobre(str(_hilo_a["sobre"]["lado"]), _hilo_a["sobre"]["n"])
	if _hilo_a.has("hoja"):
		return _mesa.punto_en_hoja(_hilo_a["hoja"])
	return {"pos": _mesa.get_global_transform() * (_hilo_a["local"] as Vector2), "visible": true}


## Los dos ojales de la ficha del destino, en global.
func ojal_hilo(k: int) -> Vector2:
	return _lbl_destino.get_global_transform() * _ficha_destino.ojal(k)


## Lo que dice el timbre COINCIDE: el extra solo si de verdad se va a cobrar (H07, auditoría).
func _aviso_conforme(id: String) -> String:
	var extra := PanelMadrugada.pesos(int(Juego.tuning["bonus_fundamento"]))
	if Juego.ayudada(id):
		return tr("Los dos calzan: COINCIDE. Pero Tito ya le dijo cuál era: esta no cobra el extra. Si te equivocas, Correos igual no descuenta.")
	var se_archiva: bool = Juego.carta(id)["tambien"].any(func(o): return o["sello"] == "rezago")
	return tr("Los dos calzan: COINCIDE. + %s%s, y si te equivocas, Correos no descuenta.") % [extra,
		tr(" si no la archivas") if se_archiva else ""]
