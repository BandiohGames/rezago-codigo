extends VBoxContainer
## Panel F2 (M6): herramientas de PRUEBA para quien desarrolla o dirige un playtest.
## No es parte del juego: el escritorio solo lo abre en builds de depuración.
##   · Cartas: ver la solución, traer una a la mesa, resolverla con la respuesta correcta.
##   · Balance: los números de PROTOTIPO.md §8, editables en vivo (`Juego.tuning`).
##   · Sonidos: un ▶ por cada efecto, para escucharlos todos sin jugar.
##   · Sesión: log detallado, abrir la carpeta de logs, sesión nueva, reiniciar la noche.

signal tomar(carta_id: String)
signal ir_a_carta(carta_id: String)
signal llamada_333   # va a la noche 4 y hace sonar el teléfono de las 3:33
signal resolver(carta_id: String)
signal reiniciar
signal cambiado
signal coleccion   # ver la lata entera: todos los recuerdos y estampillas (para revisar los dibujos)

const BALANCE := [
	["sueldo_base", "Sueldo base"], ["pago_carta", "Pago por carta"],
	["descuento_error", "Descuento por error"], ["propina", "Propina"],
	["bonus_fundamento", "Bonus fundamento"],
]


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_titulo("IR DIRECTO A UNA CARTA (cualquier noche; usa archivos de prueba, tu partida no se toca)")
	var ir := HBoxContainer.new()
	ir.add_theme_constant_override("separation", 6)
	add_child(ir)
	var lista := OptionButton.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ids: Array = Datos.cartas.keys()
	ids.sort_custom(func(a, b):
		var ca: Dictionary = Datos.cartas[a]
		var cb: Dictionary = Datos.cartas[b]
		if int(ca["noche"]) != int(cb["noche"]):
			return int(ca["noche"]) < int(cb["noche"])
		return int(ca["orden"]) < int(cb["orden"]))
	for id in ids:
		lista.add_item("N%d · %s · %s" % [int(Datos.cartas[id]["noche"]), id, str(Datos.cartas[id]["hilo"])])
		lista.set_item_metadata(lista.item_count - 1, id)
	ir.add_child(lista)
	ir.add_child(_boton("IR", func(): ir_a_carta.emit(str(lista.get_item_metadata(lista.selected)))))
	var llamada := HBoxContainer.new()
	llamada.add_theme_constant_override("separation", 6)
	add_child(llamada)
	llamada.add_child(_boton("☎ Llamada de las 3:33 (noche 4)", func(): llamada_333.emit()))
	_titulo("CARTAS DE LA NOCHE (solución visible)")
	var n := 0
	for c in Juego.cartas_de_la_noche():
		n += 1
		add_child(_fila_carta(n, c))

	_titulo("BALANCE (en vivo, pesos de 1996)")
	var rejilla := GridContainer.new()
	rejilla.columns = 4
	rejilla.add_theme_constant_override("h_separation", 8)
	add_child(rejilla)
	for par in BALANCE:
		var l := Label.new()
		l.text = par[1]
		rejilla.add_child(l)
		var s := SpinBox.new()
		s.min_value = 0
		s.max_value = 20000
		s.step = 50
		s.value = Juego.tuning[par[0]]
		s.value_changed.connect(_cambiar_balance.bind(par[0]))
		rejilla.add_child(s)
	var fund := CheckBox.new()
	fund.text = "Fundamento activo"
	fund.button_pressed = Juego.tuning["fundamento_activo"]
	fund.toggled.connect(func(v: bool):
		Juego.tuning["fundamento_activo"] = v
		SessionLog.log_event("TUNING", "fundamento_activo = %s" % v)
		cambiado.emit())
	rejilla.add_child(fund)

	_titulo("SONIDOS (▶ para escuchar; anota 1-5 y una palabra por cada uno)")
	var tablero := HFlowContainer.new()
	tablero.add_theme_constant_override("h_separation", 4)
	add_child(tablero)
	for snd in Audio.sfx_names():
		tablero.add_child(_boton("▶ " + snd, Audio.preview.bind(snd)))

	_titulo("SESIÓN")
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	add_child(fila)
	var det := CheckBox.new()
	det.text = "Log detallado"
	det.button_pressed = SessionLog.detailed
	det.toggled.connect(func(v: bool): SessionLog.detailed = v)
	fila.add_child(det)
	fila.add_child(_boton("Abrir carpeta de logs", func(): OS.shell_open(SessionLog.logs_folder_absolute())))
	fila.add_child(_boton("Sesión de log nueva", func(): SessionLog.start_new_session()))
	fila.add_child(_boton("Reiniciar noche 1", func(): reiniciar.emit()))
	fila.add_child(_boton("Ver toda la colección", func(): coleccion.emit()))


## Texto de la solución de una carta: "DEVOLVER · Pasaje Los Aromos 7".
static func texto_solucion(c: Dictionary) -> String:
	var s: Dictionary = c["solucion"]
	var t: String = str(s["sello"]).to_upper()
	if s["lugar"] != "":
		t += " · " + Datos.direccion(s["lugar"])
	for o in c["tambien"]:
		t += "   (o %s)" % str(o["sello"]).to_upper()
	return t


func _fila_carta(n: int, c: Dictionary) -> Control:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = "%d · %s · %s\n%s" % [n, c["hilo"], Juego.estados[c["id"]]["estado"], texto_solucion(c)]
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(l)
	var hecha: bool = Juego.estados[c["id"]]["estado"] == "timbrada" or Juego.noche_cerrada_ya
	var b1 := _boton("Traer a la mesa", func(): tomar.emit(c["id"]))
	b1.disabled = Juego.estados[c["id"]]["estado"] != "en_bandeja" or Juego.noche_cerrada_ya
	fila.add_child(b1)
	var b2 := _boton("Resolver bien", func(): resolver.emit(c["id"]))
	b2.disabled = hecha
	fila.add_child(b2)
	return fila


func _cambiar_balance(valor: float, clave: String) -> void:
	Juego.tuning[clave] = int(valor)
	SessionLog.log_event("TUNING", "%s = %d" % [clave, int(valor)])
	cambiado.emit()


func _titulo(texto: String) -> void:
	var l := Label.new()
	l.text = texto
	l.add_theme_color_override("font_color", Color("a89878"))
	add_child(l)


func _boton(texto: String, accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.pressed.connect(accion)
	return b
