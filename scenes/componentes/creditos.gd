extends Control
## LOS CRÉDITOS (Esteban: «más vistosos y profesionales, pero sin poner cada rol con mi nombre»): suben solos
## sobre el negro, como al final de una película, con la lluvia de fondo. El nombre va UNA vez («un juego de»); después
## el estudio, lo que es de otros (letras, sonidos, texturas) y el motor con su licencia, que Godot pide mostrar.
## Todo sale de `datos/juego.json` → "creditos". Clic, Esc o Enter: cerrar; la rueda adelanta o retrocede.
##
## Sirve igual para el final del juego: se arma con `Creditos.new()` y se escucha `cerrados`.

signal cerrados

const Estilo := preload("res://scenes/componentes/estilo.gd")
const VELOCIDAD := 13.0            # unidades por segundo (A-27: más pausado, para que funcione también sin música)
const C_TEXTO := Color("e8dcc0")
const C_SUAVE := Color(0.91, 0.86, 0.75, 0.55)

var _rollo: VBoxContainer
var _y := 0.0
var _fin := false
var _ancla: Control = null         # el «Gracias…»: cuando llega al centro, el rollo se detiene
var _quieto := false
var _espera := 2.4                 # un respiro en negro, solo con el ambiente, antes de que empiecen a subir
var _sello: Control = null         # el timbre del título: se detiene un momento al llegar al centro


func _ready() -> void:
	# Tamaño explícito. Con solo el ancla quedaba en 0×0: no recibía clics (no se podía salir) y los botones
	# del menú, que no se ven, seguían respondiendo debajo.
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fondo := ColorRect.new()
	fondo.color = Color.BLACK
	fondo.size = Vector2(640, 360)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	_rollo = VBoxContainer.new()
	_rollo.custom_minimum_size = Vector2(520, 0)
	_rollo.add_theme_constant_override("separation", 6)
	_rollo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rollo)
	for bloque in Datos.juego.get("creditos", []):
		if bloque is Dictionary:
			_bloque(bloque)
	_y = 360.0
	_colocar()
	var aviso := Label.new()   # cómo se sale, abajo y tenue
	aviso.text = tr("clic para volver")
	aviso.add_theme_color_override("font_color", Color(1, 1, 1, 0.25))
	Estilo.poner_fuente(aviso, Estilo.F_MAQUINA, 6)
	aviso.position = Vector2(560, 348)
	aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(aviso)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.6)


func _bloque(b: Dictionary) -> void:
	match str(b.get("tipo", "")):
		"titulo":
			# el mismo timbre de goma del título (marco rojo doble, tinta gastada, el lema adentro)
			var sello: Control = load("res://scenes/titulo.gd").Sello.new()
			sello.texto = str(Datos.juego.get("titulo", "REZAGO")).to_upper()
			sello.lema = str(Datos.juego.get("lema", ""))
			sello.custom_minimum_size = Vector2(316, 90)
			sello.size = Vector2(316, 90)
			sello.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			sello.pivot_offset = Vector2(158, 45)
			sello.rotation = -0.03
			sello.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_sello = sello
			_rollo.add_child(sello)
			_aire(46)
		"rol":
			_rollo.add_child(_texto(str(b.get("rol", "")), Estilo.F_ELISEO, 12, C_SUAVE))
			_rollo.add_child(_texto(str(b.get("nombre", "")), Estilo.F_MAQUINA, 20, C_TEXTO))
			_aire(30)
		"estudio":
			var logo := TextureRect.new()
			logo.texture = load("res://art/estudio/logo_vertical.png")
			logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # (sin mipmaps: dientes de sierra)
			logo.custom_minimum_size = Vector2(0, 96)
			logo.modulate = Color(1, 1, 1, 0.9)
			_rollo.add_child(logo)
			_aire(46)
		"seccion":
			_rollo.add_child(_texto(str(b.get("titulo", "")).to_upper(), Estilo.F_MAQUINA, 8, Color("c9a24a"), 3))
			_aire(2)
			for l in b.get("lineas", []):
				_rollo.add_child(_texto(str(l), Estilo.F_MAQUINA, 8, C_TEXTO))
			_aire(28)
		"motor":   # la licencia del motor (MIT): Godot pide que vaya con el juego
			_rollo.add_child(_texto(tr("HECHO CON"), Estilo.F_MAQUINA, 8, Color("c9a24a"), 3))
			_aire(2)
			_rollo.add_child(_texto(tr("Godot Engine"), Estilo.F_MAQUINA, 11, C_TEXTO))
			var lic := _texto(Engine.get_license_text(), Estilo.F_MAQUINA, 5, Color(0.91, 0.86, 0.75, 0.4))
			lic.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lic.custom_minimum_size = Vector2(420, 0)
			_rollo.add_child(lic)
			_aire(70)
		"cierre":
			_aire(120)   # (20-oct) para que, al detenerse el «Gracias…», el resto de los créditos ya haya salido de la pantalla
			_ancla = _texto(str(b.get("texto", "")), Estilo.F_ELISEO, 15, C_TEXTO)
			_rollo.add_child(_ancla)
			_aire(30)
			var mapache := TextureRect.new()
			mapache.texture = load("res://art/estudio/mapache.png")
			mapache.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			mapache.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			mapache.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			mapache.custom_minimum_size = Vector2(0, 26)
			mapache.modulate = Color(1, 1, 1, 0.5)
			_rollo.add_child(mapache)
			_aire(40)


func _texto(t: String, fuente: String, tam: int, color: Color, espacio: int = 0) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", color)
	Estilo.poner_fuente(l, fuente, tam)
	if espacio > 0:   # las mayúsculas de los títulos, con aire entre letras
		var f := l.get_theme_font("font")
		if f:
			var fv := FontVariation.new()
			fv.base_font = f
			fv.spacing_glyph = espacio
			l.add_theme_font_override("font", fv)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _aire(alto: float) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, alto)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rollo.add_child(c)


func _colocar() -> void:
	# sin redondear: redondeado a unidades enteras saltaba de a 3 píxeles en pantalla (temblaba)
	_rollo.position = Vector2((640.0 - _rollo.size.x) / 2.0, _y)


func _process(delta: float) -> void:
	if _fin or _quieto:
		return
	if _espera > 0.0:
		_espera -= delta
		return
	_y -= VELOCIDAD * delta
	_colocar()
	# el «Gracias…» y el mapache se quedan al centro un momento, y se cierra solo
	if _ancla != null and _rollo.position.y + _ancla.position.y <= 150.0:
		_quieto = true
		get_tree().create_timer(5.5).timeout.connect(_cerrar)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if not _quieto:
				_y -= 24.0
		elif ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			_y = minf(_y + 24.0, 360.0)
		else:
			_cerrar()
		accept_event()


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel") or ev.is_action_pressed("ui_accept"):
		_cerrar()
		get_viewport().set_input_as_handled()


func _cerrar() -> void:
	if _fin:
		return
	_fin = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		cerrados.emit()
		queue_free())
