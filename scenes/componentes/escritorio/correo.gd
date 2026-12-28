extends "res://scenes/componentes/escritorio/tito.gd"
## EL ESCRITORIO, capa 5: los sobres: tomar de la ENTRADA, pedir nuevos, el alfiler, sellar y recuperar del cajón.

func _tomar_sobre() -> void:
	if Juego.saco_pendiente():
		if _saco != null and is_instance_valid(_saco) and _saco.clic_entrada():
			return   # con un sobre en la mano, el clic en la ENTRADA lo deja ahí (como el clic en una calle)
		_aviso(tr("Primero el saco, joven: reparta lo común y aparte las raras."))
		return
	if carta_en_mesa != "":
		_aviso(tr("Ya hay un sobre en la mesa."))
		return
	var id := Juego.siguiente_en_bandeja()
	if id == "":
		_aviso(tr("No quedan sobres en la bandeja."))
		return
	_cortar_sellado()
	_mesa.origen_entrada = _btn_rezago.pose_carta(id)   # El sobre sale de su lugar en el montón de la ENTRADA
	Juego.poner_en_mesa(id)
	carta_en_mesa = id
	_mesa.mostrar(id)
	Audio.play("papel")
	SessionLog.log_event("CARTA_EN_MESA", id)
	if Juego.es_devuelta(id):
		var d: Dictionary = Juego.notas_devueltas.get(id, {})
		_recados([str(Datos.tito.get("devuelta", "%s %s")) % [Datos.direccion(str(d.get("lugar", ""))), str(d.get("nota", ""))]])
	_refrescar()


func _al_cambiar_alfiler(_carta: String, lugar: String) -> void:
	if lugar != "":
		Audio.play("alfiler")
	_refrescar()


func _quitar_alfiler() -> void:
	if carta_en_mesa != "":
		Juego.quitar_alfiler(carta_en_mesa)
		SessionLog.log_event("ALFILER", "%s · quitado (✕)" % carta_en_mesa)


## Lo que se necesita antes de sellar: un sobre abierto y leído, y una casa en el mapa (salvo REZAGO).
func _validar_sello(sello: String) -> bool:
	if Juego.noche_cerrada_ya:
		return false
	if carta_en_mesa == "":
		_aviso(tr("No hay ningún sobre en la mesa."))
		return false
	var e: Dictionary = Juego.estados[carta_en_mesa]
	if e["estado"] == "en_mesa":
		_aviso(tr("Abre el sobre y lee la carta antes de timbrar."))
		return false
	if sello != "rezago" and e["alfiler"] == "":
		_aviso(tr("Falta la casa: clávala en el mapa y vuelve a timbrar."))
		_abrir_atril.call_deferred("mapa")   # el mapa, a la mano (los sellos siguen a la vista)
		return false
	return true


## La caja de sobres nuevos: empieza el gesto de cerrar con las manos (la carta pasa a un sobre nuevo,
## se mete, se baja la solapa y se golpea con un sello de la barra). Al golpe, `_al_cierre_listo` timbra.
func _pedir_sobre_nuevo() -> void:
	if Juego.noche_cerrada_ya:
		return
	if _mesa.ocupada():
		_aviso(tr("Termina primero con el sobre que tienes entre manos (Esc: arrepentirse)."))
		return
	if carta_en_mesa == "":
		_aviso(tr("No hay ninguna carta en la mesa."))
		_btn_sobres.sacudir()
		return
	if Juego.estados[carta_en_mesa]["estado"] == "en_mesa":
		_aviso(tr("Primero abre el sobre y lee la carta."))
		_btn_sobres.sacudir()
		return
	_cerrar_atril()   # para sellar se usan las bandejas, que el atril tapa
	_mesa.soltar_utiles()   # Al empezar a cerrar, el hilo (y su cursor) vuelve al carrete
	_mesa.iniciar_cierre()


func _al_cierre_listo(sello: String) -> void:
	_sello(sello)


## Pone un sello ("entregar", "devolver" o "rezago") al sobre de la mesa. Los dos primeros
## piden alfiler. El sobre pasa a la bandeja de salida; sigue siendo cambiable hasta cerrar el turno.
## Si el jugador ya cerró el sobre con las manos, solo queda su vuelo a la bandeja; si no (pruebas,
## F2), la animación hace todo el gesto de golpe.
func _sello(sello: String) -> void:
	if not _validar_sello(sello):
		return
	var e: Dictionary = Juego.estados[carta_en_mesa]
	var id := carta_en_mesa
	var snap: Dictionary = _mesa.instantanea()
	Juego.timbrar(id, sello, e["alfiler"], e["fundamento"].duplicate())
	SessionLog.log_event("TIMBRE", "%s · %s · %s · %.0fs en la carta · fundamento=%s" % [
		id, sello, e["lugar"] if e["lugar"] != "" else "—", e["segundos"], ", ".join(e["fundamento"])])
	carta_en_mesa = ""
	_cerrar_atril()
	_mesa.vaciar()
	_pendiente_salida = id
	_refrescar()
	_sellar_visual(sello, snap, id)
	_aviso(tr("Timbrado: %s.") % sello.to_upper())


## La animación de sellar y despachar (solo apariencia). El sobre vuela a su hueco y ahí queda.
func _sellar_visual(sello: String, snap: Dictionary, id: String) -> void:
	_cortar_sellado()
	if snap.is_empty():
		_mostrar_salida(id)
		return
	var escenario := Rect2(_mesa.position + MesaLectura.STAGE_POS, MesaLectura.STAGE_SIZE)
	var destino := _cajon.llegada(id)
	var modo := "vuelo" if snap.get("sellado", false) else "completo"
	# el sobre que vuela ya lleva lo mismo que mostrará en el cajón (la casa elegida), para que al entrar
	# no cambie de texto
	var n_carta := Juego.cartas_de_la_noche().map(func(c): return c["id"]).find(id) + 1
	var dc := _datos_cajon(Juego.carta(id), Juego.estados[id], n_carta)
	snap["textos"] = {"principal": dc["principal"], "secundario": dc["secundario"]}
	_sello_anim = SelloAnim.new(Juego.carta(snap["carta"]), sello, snap["rect_sobre"], snap["abierta"],
		snap["rect_carta"], escenario, destino, modo, _cajon.ancho_llegada() / MesaLectura.STAGE_SIZE.x,
		snap.get("textos", {}), snap.get("marcas_tinta", []))
	_sello_anim.terminado.connect(_mostrar_salida.bind(id))
	add_child(_sello_anim)
	# por debajo de la luz y las esquinas oscuras
	move_child(_sello_anim, _halo.get_index())


## El sobre ya llegó: el portacartas lo muestra de pie (con un pequeño golpecito al caer).
func _mostrar_salida(id: String) -> void:
	_sello_anim = null
	if _pendiente_salida == id:
		_pendiente_salida = ""
	_cajon.entrada(id)   # el del cajón toma la posta en la misma pose y se para en su lugar


func _cortar_sellado() -> void:
	if _sello_anim != null and is_instance_valid(_sello_anim):
		_sello_anim.terminar()
	_sello_anim = null


## Clic en un sobre de la bandeja de salida: vuelve a la mesa para cambiar de opinión.
func _recuperar(id: String) -> void:
	if Juego.noche_cerrada_ya or _mesa.ocupada():
		return
	if carta_en_mesa != "":
		_aviso(tr("Termina primero con el sobre que tienes en la mesa."))
		return
	_cortar_sellado()
	# (Esteban: «aparece de golpe») el sobre se levanta de su ranura del cajón de salida, viaja a la mesa y se
	# abre solo, con la misma animación de abrir (sin repetir el abrecartas)
	var desde := {"centro": _cajon.llegada(id), "angulo": 0.0, "ancho": _cajon.ancho_llegada() * _cajon.get_global_transform().get_scale().x}
	Juego.retirar_timbre(id)
	carta_en_mesa = id
	if not Ajustes.reducir_movimiento:
		_mesa.origen_entrada = desde
		_mesa.abrir_al_llegar = true   # se muestra cerrado mientras viaja y se abre solo al llegar
	_mesa.mostrar(id)
	SessionLog.log_event("TIMBRE_RETIRADO", id)
	_refrescar()
