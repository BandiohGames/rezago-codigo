extends VBoxContainer
## Panel RADIO: el frente de la radio en grande, y se usa como las de tubos de verdad:
##   · la perilla IZQUIERDA es encendido y volumen en una sola: se gira; al pasar el tope hace clic y
##     prende, y más allá sube el volumen (un clic sin girar la prende o la apaga);
##   · la perilla DERECHA es la sintonía: se gira (o rueda del ratón sobre la radio) y la aguja avanza
##     despacio por la escala, donde vienen impresas las emisoras; al girarla se oye su roce, y cerca de
##     una emisora la radio SILBA, cada vez más grave, hasta callarse justo encima (ver `Audio.radio_afinar`);
##   · al prender, los tubos tardan un par de segundos en calentar (la escala se entibia de a poco).
## (Esteban: la antenita con ondas y "¡EN EL PUNTO!" se veían raros): la sintonía se lee en el
## MEDIDOR DE SEÑAL de la propia radio, entre las perillas: la aguja sube al acercarse a una emisora,
## tiembla con la estática y llega al tope justo en el punto. Sin texto que lo explique. Abajo, en una
## tira de papel de tamaño FIJO, solo lo que se está escuchando.
## Las emisoras y lo que dicen están en `datos/radio.json`; el estado lo lleva el escritorio.

signal encender(si: bool)
signal sintonizar(v: float)
signal volumen(v: float)
signal soltar   # se dejó de girar la sintonía (el escritorio la deja caer justo en la emisora)

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const RadioDibujo := preload("res://scenes/componentes/radio_dibujo.gd")


class Frente extends Control:
	signal mover(v: float)
	signal perilla
	signal girar_volumen(v: float)
	signal soltar
	const TOPE := RadioDibujo.TOPE      # el tramo de la perilla izquierda antes del clic de encendido
	var volumen := 0.7:
		set(v):
			volumen = v
			queue_redraw()
	var calor := 1.0:                  # los tubos: 0 = fríos, 1 = calientes
		set(v):
			calor = v
			queue_redraw()
	var sintonia := 0.62:
		set(v):
			sintonia = v
			queue_redraw()
	var encendida := true:
		set(v):
			encendida = v
			queue_redraw()
	var senal := 1.0:
		set(v):
			senal = v
			queue_redraw()
	var _gira := ""                    # "vol" o "sint": la perilla que se está girando
	var _ang := 0.0
	var _movio := 0.0
	var _t := 0.0
	var _rueda := 0.0                  # tiempo desde el último giro con la rueda (para "soltar")
	var _aguja := 0.0                  # la aguja del medidor (0..1), con la inercia de una de verdad
	var _pos_vol := -1.0               # mientras se gira la perilla de volumen: su posición (0..1, con el tope)

	func _process(d: float) -> void:
		_t += d
		if _rueda > 0.0:
			_rueda -= d
			if _rueda <= 0.0:
				soltar.emit()
		var objetivo := senal * calor if encendida else 0.0
		if encendida and senal < 0.97:   # la estática la hace temblar; afinada, se queda quieta
			objetivo += (sin(_t * 27.0) * 0.6 + sin(_t * 61.0) * 0.4) * 0.035 * (1.0 - senal) * calor
		var antes := _aguja
		_aguja = lerpf(_aguja, clampf(objetivo, 0.0, 1.0), 1.0 - exp(-d * 7.0))
		if encendida or absf(_aguja - antes) > 0.0005:
			queue_redraw()

	func _r() -> Rect2:
		return Rect2(Vector2.ZERO, size)

	## El frente lo dibuja `RadioDibujo`, el mismo dibujo que el icono del escritorio (con detalle y antena).
	func _draw() -> void:
		RadioDibujo.frente(self, _r(), {"sintonia": sintonia, "encendida": encendida,
			"senal": senal, "calor": calor, "volumen": volumen, "t": _t, "detalle": true, "antena": true, "medidor": _aguja,
			"pos_vol": _pos_vol})

	func _perilla(cual: String) -> Vector2:
		return RadioDibujo.punto(_r(), RadioDibujo.PERILLA_VOL if cual == "vol" else RadioDibujo.PERILLA_SINT, true)

	func _radio_perilla() -> float:
		return RadioDibujo.R_PERILLA * RadioDibujo.encaje(_r(), true)[1] + 4.0

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			# la rueda, en cualquier parte de la radio, mueve la sintonía fino
			var d := 0.006 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -0.006
			mover.emit(clampf(sintonia + d, 0.0, 1.0))
			Audio.radio_roce(0.25)
			_rueda = 0.35
			accept_event()
			return
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				for cual in ["vol", "sint"]:
					if ev.position.distance_to(_perilla(cual)) < _radio_perilla():
						_gira = cual
						_ang = (ev.position - _perilla(cual)).angle()
						_movio = 0.0
						if cual == "vol":
							_pos_vol = (TOPE + volumen * (1.0 - TOPE)) if encendida else 0.0
						accept_event()
						return
			elif _gira != "":
				if _gira == "vol" and _movio < 0.08:
					perilla.emit()   # un clic sin girar: prende o apaga
				if _gira == "sint":
					soltar.emit()
				_gira = ""
				_pos_vol = -1.0
				queue_redraw()
				accept_event()
		elif ev is InputEventMouseMotion and _gira != "":
			var c := _perilla(_gira)
			var a: float = (ev.position - c).angle()
			if (ev.position - c).length() < 4.0:
				return
			var d := wrapf(a - _ang, -PI, PI)
			_ang = a
			_movio += absf(d)
			if _gira == "sint":
				mover.emit(clampf(sintonia + d / TAU / RadioDibujo.VUELTAS_SINT, 0.0, 1.0))
				Audio.radio_roce(d)   # el roce del eje y el cordel del dial
			else:
				# la perilla de volumen recorre 270°: el primer tramo es el tope del interruptor. (Esteban:
				# "súper difícil encender la radio"): la posición se ACUMULA mientras arrastras; antes, apagada, cada
				# movimiento volvía a partir de cero y había que girar 22° de un tirón para llegar al clic
				_pos_vol = clampf(_pos_vol + d / deg_to_rad(RadioDibujo.VOL_HASTA - RadioDibujo.VOL_APAGADA), 0.0, 1.0)
				var pos := _pos_vol
				queue_redraw()
				if encendida and pos < TOPE * 0.5:
					perilla.emit()     # pasó el tope hacia atrás: clic, se apaga
				elif not encendida and pos >= TOPE:
					perilla.emit()     # pasó el tope: clic, se prende
				if pos >= TOPE:
					girar_volumen.emit(clampf((pos - TOPE) / (1.0 - TOPE), 0.0, 1.0))
			accept_event()


var _dice_aviso := false   # lo que dice la tira es un aviso genérico (apagada, estática, la música): se puede pisar
var _frente: Frente
var _emisora: Label
var _dice: Label


func _init(sintonia: float, encendida: bool, senal: float) -> void:
	add_theme_constant_override("separation", 6)
	_frente = Frente.new()
	_frente.custom_minimum_size = Vector2(0, 226)
	_frente.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_frente.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_frente.sintonia = sintonia
	_frente.encendida = encendida
	_frente.senal = senal
	_frente.mover.connect(func(v): sintonizar.emit(v))
	_frente.perilla.connect(func(): encender.emit(not _frente.encendida))
	_frente.girar_volumen.connect(func(v): volumen.emit(v))
	_frente.soltar.connect(func(): soltar.emit())
	add_child(_frente)
	# abajo, de alto FIJO: la tira con lo que se escucha
	var abajo := HBoxContainer.new()
	abajo.custom_minimum_size = Vector2(0, 58)
	add_child(abajo)
	var papel := PanelContainer.new()
	papel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	papel.custom_minimum_size = Vector2(0, 58)
	papel.clip_contents = true
	Dibujo.vestir_papel(papel, Color("e9e0c4"), 6, "arrancada", 4.0)
	abajo.add_child(papel)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 0)
	papel.add_child(caja)
	var fila := HBoxContainer.new()   # la emisora y, en el noticiero, los titulares de la noche: ◂ 2 de 4 ▸
	fila.add_theme_constant_override("separation", 4)
	caja.add_child(fila)
	_emisora = Label.new()
	_emisora.add_theme_color_override("font_color", Color("4a3518"))
	Estilo.poner_fuente(_emisora, Estilo.F_MAQUINA, 8)
	_emisora.clip_text = true
	_emisora.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(_emisora)
	for paso in [-1, 1]:
		var b := LinkButton.new()
		b.text = "«" if paso < 0 else "»"
		b.underline = LinkButton.UNDERLINE_MODE_NEVER
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_color_override("font_color", Color("4a3518"))
		b.add_theme_color_override("font_hover_color", Color("a01818"))
		Estilo.poner_fuente(b, Estilo.F_MAQUINA, 8)
		b.tooltip_text = tr("Titular anterior") if paso < 0 else tr("Titular siguiente")
		b.pressed.connect(func(): _pasar_titular(paso))
		b.visible = false
		fila.add_child(b)
		_flechas.append(b)
	_dice = Label.new()
	_dice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dice.max_lines_visible = 2
	_dice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_dice.custom_minimum_size = Vector2(300, 30)
	_dice.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dice.add_theme_color_override("font_color", Color("2e2416"))
	_dice.add_theme_constant_override("line_spacing", -3)
	Estilo.poner_fuente(_dice, Estilo.F_ELISEO, 13)
	caja.add_child(_dice)


## Lo que suena en cada emisora cuando nadie habla (por su frecuencia).
const MUSICA := {
	"590 AM": "♪ Un vals peruano de los de antes, con su guitarra y su cajón.",   # i18n
	"940 AM": "♪ Una tonada: dos guitarras y una voz de mujer que canta del campo.",   # i18n
	"1180 AM": "♪ Un bolero, despacito, de esos que se bailan apretado.",   # i18n
	"1340 AM": "♪ Una cueca: guitarra, pandero y palmas. Alguien grita «¡aro, aro!».",   # i18n
	"1480 AM": "♪ Cumbia: timbales, acordeón y una güira que no para.",   # i18n
}


## (playtest 15-oct M-6: «la noticia se pierde si te pones a jugar»): con el noticiero sintonizado, la tira deja
## releer los titulares de esta noche (◂ ▸); al llegar uno nuevo, se muestra ese.
var titulares: Array = []:
	set(v):
		if v.size() != titulares.size():
			_idx = v.size() - 1
		titulares = v.duplicate()
var _idx := -1
var _flechas: Array = []


func _pasar_titular(paso: int) -> void:
	if titulares.is_empty():
		return
	_idx = clampi(_idx + paso, 0, titulares.size() - 1)
	Audio.play("papel_tap", -12.0, 0.1)
	_poner_titular("")


func _poner_titular(emisora: String) -> void:
	var hay := not titulares.is_empty()
	for b in _flechas:
		b.visible = hay and titulares.size() > 1
	if not hay:
		return
	_idx = clampi(_idx, 0, titulares.size() - 1)
	var nombre := emisora if emisora != "" else _emisora.text.get_slice(" ·", 0)
	_emisora.text = tr("%s · TITULAR %d DE %d") % [nombre.to_upper(), _idx + 1, titulares.size()]
	_dice.text = str(titulares[_idx])


## El escritorio lo llama cada vez que cambia algo.
func mostrar(sintonia: float, encendida: bool, senal: float, emisora: String, dice: String, calor: float = 1.0, vol: float = 0.7) -> void:
	_frente.sintonia = sintonia
	_frente.encendida = encendida
	_frente.senal = senal
	_frente.calor = calor
	_frente.volumen = vol
	for b in _flechas:
		b.visible = false
	if not encendida:
		_dice_aviso = true
		_emisora.text = tr("APAGADA")
		_dice.text = tr("(Gira la perilla de la izquierda hasta el clic. Después gira la de SINTONÍA, o usa la rueda del ratón.)")
	elif calor < 0.95:
		_dice_aviso = true
		_emisora.text = tr("CALENTANDO LOS TUBOS…")
		_dice.text = tr("Mmmmm… (un zumbido que sube)")
	elif emisora == "":
		_dice_aviso = true
		_emisora.text = tr("ENTRE EMISORAS")
		_dice.text = tr("Chchchhh… (estática; acércate a un rombito rojo de la escala)")
	elif not titulares.is_empty():
		_poner_titular(emisora)
		return
	else:
		_emisora.text = emisora.to_upper()
		if dice != "":
			_dice.text = dice
			_dice_aviso = false
		elif _dice_aviso or _dice.text == "…":   # (antes miraba con qué empezaba el texto: en otro idioma no calzaba)
			# (auditoría: «la tira queda muy vacía cuando solo indica frecuencia»): lo que suena
			_dice.text = tr(str(MUSICA.get(emisora, "♪ (música, bajito)")))   # i18n
			_dice_aviso = true
