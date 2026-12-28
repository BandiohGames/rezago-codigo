extends "res://scenes/componentes/mesa/mirar.gd"
## LA MESA DE LECTURA, capa 4: los útiles en la mano (lupa, marcador, UV, hilo, abrecartas) y los puntos del hilo.

## Té caliente: la lupa y la lámpara UV miran más rápido mientras dure.
func concentrado(si: bool) -> void:
	_te_activo = si
	_poner_rapidez()


var _te_activo := false


## (Esteban: «la lupa base, más lenta; con el té, mucho más rápida, que se note»): la común lee despacio; el té
## caliente la triplica; la de joyero es rápida siempre (y con el té, un poco más).
func _poner_rapidez() -> void:
	if _lente:
		_lente.te = _te_activo
		_lente.rapidez = minf((3.0 if _te_activo else 1.0) * (1.7 if Juego.activo("lupa_joyero") else 0.42), 2.6)


func _como_dejar(util: String, que: String) -> String:
	if _dicho_dejar.has(util):
		return ""
	_dicho_dejar[util] = true
	return " " + que


func _alternar_marcar() -> void:
	_marcando = _btn_marcar.button_pressed
	if _marcando:
		_lupa = false
		_uv = false
		_soltar_hilo()
		var dejar := _como_dejar("marcador", tr("Para dejarlo: un clic en la bandeja, clic derecho o Esc."))
		if dejar != "":
			aviso.emit(tr("Clic en una frase para subrayarla.") + dejar)
	_hover = -1
	_pintar()


func _alternar_lupa() -> void:
	_lupa = _btn_lupa.button_pressed
	_poner_rapidez()
	if _lupa:
		_marcando = false
		_uv = false
		_soltar_hilo()
		_hover = -1
		aviso.emit(tr("Pasa la lupa despacio y quédate quieto donde algo llame la atención.") + _como_dejar("lupa", tr("Para dejarla: un clic en la bandeja, clic derecho o Esc.")))
	_pintar()


func _alternar_uv() -> void:
	_uv = _btn_uv.button_pressed
	Audio.play("uv")
	if _uv:
		_marcando = false
		_lupa = false
		_hover = -1
		_soltar_hilo()
		var dejar := _como_dejar("uv", tr("Para dejarla: un clic en la bandeja, clic derecho o Esc."))
		if dejar != "":
			aviso.emit(tr("La luz negra muestra lo escrito con tinta invisible.") + dejar)
	_pintar()


## El hilo rojo: tomarlo apaga los otros útiles. Fundamentar es cruzar (ver `Juego.agregar_cruce`).
func _alternar_hilo() -> void:
	_hilo = _btn_hilo.button_pressed
	if _hilo:
		_marcando = false
		_lupa = false
		_uv = false
		_hover = -1
		var n := Juego.hechos.values().count(carta_id)
		aviso.emit((tr("Encontraste %d cosas en esta carta (lo rojo): no todas prueban algo. Arrastra el hilo desde las 2 que prueban adónde va hasta la casa del mapa o la página de la libreta. Clic derecho o Esc: dejarlo.") % n) if n > 2
			else tr("Hilo en la mano: arrastra desde algo que encontraste en la carta (lo rojo) hasta la casa del mapa o la página de la libreta que lo confirma. Clic derecho o Esc: dejarlo."))
	hilo_cambiado.emit(_hilo)
	_pintar()
	_repintar_texto()


func _soltar_hilo() -> void:
	if _hilo:
		_hilo = false
		hilo_cambiado.emit(false)


func hilo_en_mano() -> bool:
	return _hilo


## ¿Hay algún útil en la mano? (lupa, marcador, UV o hilo)
func algo_en_mano() -> bool:
	return _lupa or _marcando or _uv or _hilo


## Soltar el útil que se tenga (clic derecho o Esc): vuelve a su lugar en la mesa.
func soltar_utiles() -> void:
	if not algo_en_mano():
		return
	Audio.play("papel_tap", -4.0, 0.1)
	_lupa = false
	_marcando = false
	_uv = false
	_hover = -1
	_soltar_hilo()
	_pintar()
	_repintar_texto()


## Tomar un útil por su número (1 lupa · 2 marcador · 3 UV · 4 hilo), si está disponible.
func tomar_util(n: int) -> void:
	var b: Button = [_btn_lupa, _btn_marcar, _btn_uv, _btn_hilo][clampi(n - 1, 0, 3)]
	if not b.visible or b.disabled:
		return
	b.button_pressed = not b.button_pressed
	b.pressed.emit()


## Un hilo atado al SOBRE: si la cara a la que se ató está a la vista, su punto; si el sobre se dio
## vuelta, el alfiler quedó del otro lado: el hilo sale por el BORDE del sobre más cercano (da la vuelta por
## detrás). { pos, visible }
func punto_en_sobre(lado: String, n: Vector2) -> Dictionary:
	var t := _btn_sobre.get_global_transform()
	var cara := "dorso" if _volteado else "frente"
	# (Esteban: «al dar la vuelta, que se note que el hilo sigue al otro lado»): el alfiler gira CON el sobre
	# (se junta hacia el centro mientras el sobre se pone de canto y se abre otra vez), en vez de saltar. El sobre
	# dibuja la cara nueva durante todo el giro, así que el alfiler de esa cara se ve todo el tiempo y el de la otra no.
	var s := absf(cos(PI * _giro))
	var f := s if lado == cara else -s       # positivo = de este lado, a la vista; negativo = detrás, en espejo
	var x := 0.5 + (n.x - 0.5) * f
	if lado == cara:
		return {"pos": t * (Vector2(x, n.y) * _btn_sobre.size), "visible": true}
	# El alfiler queda DETRÁS (al revés, porque el sobre se dio vuelta); el hilo pasa por debajo del
	# sobre (la capa de hilos no dibuja lo que queda dentro de `bajo`) y asoma por el borde
	var r := _btn_sobre.get_global_rect()
	var ancho := r.size.x * absf(s)
	return {"pos": t * (Vector2(x, n.y) * _btn_sobre.size), "visible": false,
		"bajo": Rect2(r.position.x + (r.size.x - ancho) / 2.0, r.position.y, ancho, r.size.y)}


## (Esteban: «al bajar con el scroll, el hilo debe moverse con el texto»): un punto de la HOJA se guarda en
## coordenadas del texto junto con el scroll de ese momento, y se recalcula con el scroll de ahora. Si la frase salió
## de la vista, el alfiler queda tapado y el hilo asoma por el borde del texto (como con el sobre dado vuelta).
func ancla_hoja(g: Vector2) -> Dictionary:
	return {"p": _texto.get_global_transform().affine_inverse() * g, "v": _texto.get_v_scroll_bar().value}


func punto_en_hoja(a: Dictionary) -> Dictionary:
	var local: Vector2 = (a["p"] as Vector2) - Vector2(0, _texto.get_v_scroll_bar().value - float(a["v"]))
	var pos := _texto.get_global_transform() * local
	if _sobre_grande:   # (Esteban: «el sobre acercado debería tapar el hilo»): la hoja queda bajo el velo y el sobre
		return {"pos": pos, "visible": false, "tapado": true}
	var r := _texto.get_global_rect()
	if local.y < 0.0:
		return {"pos": pos, "visible": false, "bajo": Rect2(r.position.x - 4.0, r.position.y - 600.0, r.size.x + 8.0, 600.0)}
	if local.y > _texto.size.y:
		# (playtest 15-oct: «el hilo queda encima de la barra de abajo»): la franja que lo tapa llega hasta abajo de la
		# pantalla (antes, 40 px: con más scroll, la punta quedaba fuera y el hilo cruzaba la barra)
		return {"pos": pos, "visible": false, "bajo": Rect2(r.position.x - 4.0, r.end.y, r.size.x + 8.0, 600.0)}
	return {"pos": pos, "visible": true}


## Los hilos del fundamento se ven solo con la carta abierta y a la vista (al meterla al sobre, no).
func hilos_visibles() -> bool:
	return carta_id != "" and _fondo_carta.visible and not en_cierre() and _fase == "abierta"


## Con el hilo: dónde están (global) las marcas ya leídas con la lupa / la UV / del sobre que traen un hecho.
func marcas_para_hilo() -> Array:
	var out: Array = []
	if carta_id == "" or ocupada():
		return out
	var c := Juego.carta(carta_id)
	for herr in ["lupa", "uv"]:
		for d in detalles_en_pantalla(herr, true):
			for z in _zonas_hilo(herr):
				if z["zona"] == d["zona"] and str(z.get("hecho", "")) != "" and Juego.hechos.has(str(z["hecho"])):
					out.append(d["pos"])
	return out


## Deja el hilo (lo pide el escritorio al terminar un cruce o al cambiar de carta).
func dejar_hilo() -> void:
	_soltar_hilo()
	_pintar()
	_repintar_texto()


## ¿Este útil sirve ahora? (si no, en la bandeja se sacude)
func util_toca(k: String) -> bool:
	if carta_id == "" or _ocupado or k != "abrecartas":
		return false
	return _fase == "cerrado" and not (_lupa or _uv)
