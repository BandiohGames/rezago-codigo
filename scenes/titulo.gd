extends Control
## PANTALLA DE TÍTULO: el escritorio vacío, una noche de lluvia, la lámpara prendida y un sobre sin
## abrir con el nombre del juego estampado. El nombre y el lema salen de `datos/juego.json`.
##
## Todo el aspecto sale de los mismos componentes que el escritorio (`estilo.gd`, `sobre_visual.gd`,
## `boton_objeto.gd`): no hay imágenes sueltas.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const SobreVisual := preload("res://scenes/componentes/sobre_visual.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")
const PanelModal := preload("res://scenes/componentes/panel_modal.gd")
const PanelMenu := preload("res://scenes/paneles/menu.gd")
const PanelConfirmar := preload("res://scenes/paneles/confirmar.gd")
const PanelPartidas := preload("res://scenes/paneles/partidas.gd")
const Cursores := preload("res://scenes/componentes/cursores.gd")
const IntroEstudio := preload("res://scenes/componentes/intro_estudio.gd")
const Creditos := preload("res://scenes/componentes/creditos.gd")


const ESCENA_JUEGO := "res://scenes/escritorio.tscn"
## El sobre raro de cada noche que se ve en el título (PROPUESTA_MENU.md §1): la estampilla a lápiz, el autoadhesivo
## del niño, la lana azul, «Para PINCEL» de la radio y el de Eliseo.
## El lema dentro del timbre (true) o debajo, a mano (false).
const LEMA_EN_SELLO := true   # Esteban: el lema dentro del timbre
const SOBRE_DE_LA_NOCHE := ["n1_comico1", "n2_suelta2", "n3_suelta3", "n4_romantico3", "n5_caja5"]

var _panel: Control = null
var _titulo: Control
var _lema: Label
var _botones: Array = []
var _fade: ColorRect
var _empezando := false
var _noche := 1
var _terminado := false
var _triste := false   # terminado con el final malo: la sala sigue de noche, más oscura, y llueve otra vez
var _nublado := false  # terminado con el agridulce: es de día, pero gris
var _luz_mul: ShaderMaterial
var _luz_add: ShaderMaterial
var _luz_tween: Tween
var _rayo_tween: Tween
var _sobre: Control
var _foto: Control
var _info: Dictionary = {}   # (la partida que se ve, para rearmar los textos al cambiar de idioma)
var _cred: LinkButton
## Para las capturas: la partida que el título cree que hay ({noche, terminado}), sin tocar el guardado.
var info_forzada: Dictionary = {}


func _ready() -> void:
	var th := Theme.new()
	th.default_font_size = 9
	Estilo.tema_base(th)
	Cursores.aplicar()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = th
	_construir()
	Ajustes.cambiado.connect(_al_cambiar_ajuste)
	if Audio._music_name != Audio.TEMA:   # si se viene de los créditos, el tema sigue (no se corta ni vuelve a empezar)
		Audio.stop_music()
	# El escritorio se va cargando en segundo plano (antes se cargaba al apretar CONTINUAR y la animación se
	# congelaba y pasaba por una pantalla gris)
	ResourceLoader.load_threaded_request(ESCENA_JUEGO)
	# el sonido de afuera, el mismo de la noche donde va la partida (M-B): lluvia y truenos; la noche 5 seca, con
	# algún auto; y después del final, la mañana (pájaros y la calle que despierta)
	if _terminado and not _triste:
		Audio.start_ambience("manana")
		Audio.set_eventos([{"snd": "ev_auto", "min": 25, "max": 60, "vol": -6.0, "primero": 14}])
	elif _noche >= 5 and not _triste:
		Audio.start_ambience("noche_seca")
		Audio.set_eventos([{"snd": "ev_auto", "min": 30, "max": 70, "vol": -2.0, "primero": 20}])
	else:
		Audio.start_ambience("lluvia")
		Audio.set_eventos([
			{"snd": "ev_trueno", "min": 50, "max": 100, "vol": -3.0, "primero": 20},
		])
		Audio.relampago.connect(_destello)
	# la intro del estudio (el mapache de bandioh sobre negro), una vez por sesión; después, la entrada del título
	Audio.tocar_tema(2.5)   # La música empieza con el primer cuadro de la intro, no en el menú
	if not IntroEstudio.vista and info_forzada.is_empty():
		var intro := IntroEstudio.new()
		intro.terminada.connect(_entrada)
		add_child(intro)
	else:
		_entrada()


func _construir() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color("2b2018")
	fondo.size = Vector2(640, 360)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	var madera := TextureRect.new()
	madera.texture = Estilo.madera(Vector2i(320, 180))
	madera.stretch_mode = TextureRect.STRETCH_SCALE
	madera.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	madera.size = Vector2(640, 360)
	madera.modulate = Color(0.78, 0.72, 0.66)
	madera.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(madera)

	# (Esteban: «el sobre no me agrada, los raros son más interesantes; que haga referencia a la noche en
	# que esté; el lazo lo hace ver como paquete»; PROPUESTA_MENU.md M-A): sobre la madera, el sobre raro de la
	# noche donde va la partida, solo por el frente (lo que se ve al tomarlo de la bandeja). Al terminar el juego: el de Eliseo,
	# abierto con el abrecartas, con la foto de la plaza asomando debajo.
	var info: Dictionary = info_forzada if not info_forzada.is_empty() else Guardado.info()
	_info = info
	var terminado: bool = not info.is_empty() and info["terminado"]
	var noche: int = 1 if info.is_empty() else clampi(int(info["noche"]), 1, SOBRE_DE_LA_NOCHE.size())
	var c: Dictionary = Datos.cartas.get(SOBRE_DE_LA_NOCHE[noche - 1], {})
	_noche = noche
	_terminado = terminado
	_triste = terminado and str(info.get("final", "")) == "malo"
	_nublado = terminado and str(info.get("final", "")) == "agridulce"
	if terminado:
		var foto := Esquina.new()
		foto.position = Vector2(300, 236)
		foto.size = Vector2(110, 90)
		foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(foto)
		_foto = foto
	var sobre: Control = SobreVisual.new()
	sobre.size = Vector2(300, 200)
	sobre.aplicar(c)
	sobre.position = Vector2(52, 112)
	sobre.pivot_offset = sobre.size / 2.0
	sobre.rotation = -0.06
	sobre.fuente = Estilo.fuente_carta(c) if not c.is_empty() else Estilo.F_ELISEO
	sobre.tinta = Color(Estilo.tinta(str(c.get("letra", ""))))
	sobre.titulo = ""
	_textos_sobre(sobre, c)
	if terminado:   # ya leída: abierta con el abrecartas por arriba, como queda en la mesa
		sobre.corte_x = 1.0
		sobre.tira_fuera = true
	sobre.mouse_filter = Control.MOUSE_FILTER_IGNORE   # (Esteban: sin levantarse ni sonar al pasar)
	add_child(sobre)
	_sobre = sobre

	# el nombre del juego, estampado con tinta roja encima del sobre
	# (Esteban: «más cariño al título; ¿como un sello, con el marco rojo?»): el nombre es un TIMBRE DE GOMA de
	# la oficina, con su marco doble y la tinta gastada (un ruido le come la tinta, más en los bordes). Con
	# LEMA_EN_SELLO, el lema va dentro del timbre, en una segunda línea; si no, debajo, a mano.
	var sello := Sello.new()
	sello.texto = str(Datos.juego.get("titulo", "REZAGO")).to_upper()
	sello.lema = str(Datos.juego.get("lema", "")) if LEMA_EN_SELLO else ""
	sello.size = Vector2(316, 90) if LEMA_EN_SELLO else Vector2(330, 74)
	sello.position = Vector2(72, 6) if LEMA_EN_SELLO else Vector2(65, 10)   # (con el lema, más arriba: no toca el sobre)
	sello.pivot_offset = sello.size / 2.0
	sello.rotation = -0.045
	sello.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sello)
	_titulo = sello
	_lema = Label.new()
	_lema.text = str(Datos.juego.get("lema", ""))
	_lema.add_theme_color_override("font_color", Color("e8dcc0"))
	Estilo.poner_fuente(_lema, Estilo.F_ELISEO, 16)
	_lema.size = Vector2(400, 22)
	_lema.position = Vector2(30, 84)   # pegado bajo el sello, a mano, con su mismo giro
	_lema.visible = not LEMA_EN_SELLO
	_lema.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lema.pivot_offset = _lema.size / 2.0
	_lema.rotation = -0.04
	_lema.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lema)

	# los botones: placas de madera barnizada con letras doradas, su ícono y una línea debajo (las del almacén,
	# más trabajadas): al pasar el ratón se levantan, el oro se enciende y un brillo cruza la placa
	var defs := _defs(info)
	var y := 136.0 if defs.size() <= 3 else (118.0 if defs.size() == 4 else 100.0)
	for def in defs:
		var b := Placa.new()
		b.text = def[0]
		b.abajo = def[1]
		b.icono = def[2]
		b.position = Vector2(446, y)
		b.size = Vector2(176, 36)
		b.pressed.connect(Callable(self, def[3]))
		add_child(b)
		_botones.append(b)
		y += 46.0

	# la versión
	var v := Label.new()
	v.text = "v%s" % str(ProjectSettings.get_setting("application/config/version", ""))
	v.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7, 0.4))
	Estilo.poner_fuente(v, Estilo.F_MAQUINA, 7)
	v.position = Vector2(8, 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var cred := LinkButton.new()   # §7: los créditos (fuentes, sonidos, texturas), en datos/juego.json
	cred.text = tr("créditos")
	cred.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	cred.position = Vector2(34, 3)
	cred.focus_mode = Control.FOCUS_NONE
	cred.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7, 0.45))
	cred.add_theme_color_override("font_hover_color", Color("ffe08a"))
	Estilo.poner_fuente(cred, Estilo.F_MAQUINA, 7)
	cred.pressed.connect(_abrir_creditos)
	add_child(cred)
	_cred = cred

	# luz de lámpara, esquinas oscuras, polvo y el negro del principio
	_polvo()
	var luz := Estilo.capa_luz(Vector2(640, 360), Estilo.SHADER_LUZ_MUL)
	add_child(luz)
	var resplandor := Estilo.capa_luz(Vector2(640, 360), Estilo.SHADER_LUZ_ADD)
	add_child(resplandor)
	_luz_mul = luz.material
	_luz_add = resplandor.material
	_luz()
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.size = Vector2(640, 360)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)


## El frente del sobre de la noche: a quién va, el membrete y lo escrito encima (del idioma activo).
func _textos_sobre(sobre: Control, c: Dictionary) -> void:
	var s: Dictionary = c.get("sobre", {})
	sobre.principal = str(s.get("frente", "")).replace(" / ", "
")
	var extra: Array = []
	for k in ["membrete", "inscripcion"]:
		if s.has(k):
			extra.append(str(s[k]).replace("_", " "))
	sobre.secundario = "
".join(extra)


## Las placas del título: [texto, lo de abajo, ícono, qué hace].
func _defs(info: Dictionary) -> Array:
	var defs: Array = []
	if not info.is_empty():
		if info["terminado"]:
			defs.append([tr("VER LA MAÑANA"), tr("cómo terminó todo"), "sobre", "_continuar"])
		else:
			defs.append([tr("CONTINUAR"), tr("partida %d · %s") % [Guardado.ranura, Datos.fecha_breve(info["noche"]).to_lower()], "sobre", "_continuar"])
	if Guardado.ranuras_usadas().is_empty():   # (A-4) sin ninguna partida: empieza directo; con partidas, el selector de ranuras
		defs.append([tr("NUEVA PARTIDA"), Datos.fecha_texto(1), "llave", "_nueva"])   # (la fecha, del idioma)
	else:
		defs.append([tr("PARTIDAS"), tr("%d ranuras · ver otro final") % Guardado.RANURAS, "llave", "_abrir_partidas"])
	defs.append_array([
		[tr("PROGRESO"), tr("logros · extras · tu expediente"), "carpeta", "_abrir_progreso"],   # (playtest 15-oct M-5)
		[tr("OPCIONES"), tr("sonido · letra · pantalla"), "engranaje", "_abrir_volumen"],
		[tr("SALIR"), tr("hasta mañana"), "luna", "_salir"]])
	return defs


## (19-oct, Esteban: «el idioma debe cambiarse en tiempo real sin que se cierre el menú») Lo que dice el título, en el
## idioma nuevo, sin rearmar la pantalla: el sobre, el sello, las placas, los créditos y el panel abierto.
func _al_cambiar_ajuste(clave: String) -> void:
	if clave != "idioma":
		return
	if _sobre != null:
		_textos_sobre(_sobre, Datos.cartas.get(SOBRE_DE_LA_NOCHE[_noche - 1], {}))
		_sobre.queue_redraw()
	_titulo.set("texto", str(Datos.juego.get("titulo", "REZAGO")).to_upper())
	_titulo.set("lema", str(Datos.juego.get("lema", "")) if LEMA_EN_SELLO else "")
	_titulo.queue_redraw()
	_lema.text = str(Datos.juego.get("lema", ""))
	var defs := _defs(_info)
	for i in mini(defs.size(), _botones.size()):
		_botones[i].text = defs[i][0]
		_botones[i].abajo = defs[i][1]
		_botones[i].queue_redraw()
	_cred.text = tr("créditos")
	if _panel != null and is_instance_valid(_panel):   # (el idioma solo se cambia desde OPCIONES)
		_panel.titular(tr("OPCIONES").capitalize())


## La luz de la sala según la noche de la partida (PROPUESTA_MENU.md M-B), con los mismos números del escritorio:
## noches 1-4, la lámpara cálida y el farol por la ventana con la lluvia en el vidrio; noche 5, el corte de luz
## (lámpara de pilas fría que titila, la luna, sin lluvia); y después del final, LA MAÑANA: la lámpara apagada y la
## luz gris-celeste del día entrando por la ventana. Es la única vez que la mesa se ve de día.
func _luz() -> void:
	var mul := _luz_mul
	var add := _luz_add
	mul.set_shader_parameter("lampara", Vector2(0.3, 0.5))
	add.set_shader_parameter("lampara", Vector2(0.3, 0.5))
	if _triste:   # Después del final malo no amanece; vuelve la lluvia y la sala queda más oscura
		mul.set_shader_parameter("penumbra", Color(0.34, 0.34, 0.44))
		mul.set_shader_parameter("alcance", 0.7)
		add.set_shader_parameter("brillo", 0.05)
		add.set_shader_parameter("ventana", 0.08)
		add.set_shader_parameter("lluvia", 1.0)
	elif _terminado:   # (el agridulce, nublado: la misma mañana, más gris)
		mul.set_shader_parameter("calida", Color(0.96, 0.96, 0.97).lerp(Color(0.8, 0.82, 0.88), 0.6 if _nublado else 0.0))
		mul.set_shader_parameter("penumbra", Color(0.80, 0.83, 0.92).lerp(Color(0.5, 0.52, 0.6), 0.6 if _nublado else 0.0))
		mul.set_shader_parameter("alcance", 1.3 if _nublado else 1.6)
		add.set_shader_parameter("brillo", 0.0)
		add.set_shader_parameter("calle", Color(0.80, 0.88, 1.0))
		add.set_shader_parameter("ventana", 0.26)
		add.set_shader_parameter("lluvia", 0.0)
	elif _noche >= 5:
		mul.set_shader_parameter("calida", Color(0.86, 0.92, 1.0))
		mul.set_shader_parameter("penumbra", Color(0.30, 0.32, 0.44))
		mul.set_shader_parameter("alcance", 0.72)
		add.set_shader_parameter("brillo", 0.04)
		add.set_shader_parameter("calida", Color(0.75, 0.85, 1.0))
		add.set_shader_parameter("calle", Color(0.55, 0.65, 0.9))
		add.set_shader_parameter("ventana", 0.05)
		add.set_shader_parameter("lluvia", 0.0)
		var p := func(v: float) -> void: mul.set_shader_parameter("parpadeo", v)
		_luz_tween = create_tween().set_loops()   # la lámpara de pilas titila de vez en cuando
		_luz_tween.tween_method(p, 1.0, 0.7, 0.07)
		_luz_tween.tween_method(p, 0.7, 1.0, 0.09)
		_luz_tween.tween_interval(2.5)
		_luz_tween.tween_method(p, 1.0, 0.6, 0.05)
		_luz_tween.tween_method(p, 0.6, 1.0, 0.12)
		_luz_tween.tween_interval(4.0)
	else:
		mul.set_shader_parameter("alcance", 0.85)
		mul.set_shader_parameter("penumbra", Color(0.40, 0.38, 0.50))
		add.set_shader_parameter("ventana", 0.09)


## El relámpago, como en el escritorio: la ventana se enciende de blanco frío y la sala parpadea dos veces; el trueno
## llega después (`Audio`). Con «reducir movimiento», solo se oye.
func _destello(fuerza: float) -> void:
	if Ajustes.reducir_movimiento or _luz_mul == null:
		return
	if _rayo_tween:
		_rayo_tween.kill()
	var poner := func(v: float) -> void:
		_luz_add.set_shader_parameter("destello", v)
		_luz_mul.set_shader_parameter("destello", v * 0.5)
	_rayo_tween = create_tween()
	var antes := 0.0
	for paso in [[1.0, 0.035], [0.12, 0.09], [0.75, 0.05], [0.0, 0.7]]:
		var v: float = paso[0] * fuerza
		_rayo_tween.tween_method(poner, antes, v, paso[1]).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		antes = v


## La esquina de la foto que asoma bajo el sobre: papel fotográfico con su borde blanco y la imagen en sepia.
class Esquina extends Control:
	func _draw() -> void:
		var foto := Estilo.objeto("foto_plaza")
		draw_set_transform(Vector2(55, 45), 0.42, Vector2.ONE)
		var r := Rect2(-39, -30, 78, 60)
		draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.35))
		if foto:
			draw_texture_rect(foto, r, false, Color(1.0, 0.95, 0.85))
		else:
			draw_rect(r, Color("e8dcc0"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## EL TIMBRE DEL TÍTULO: marco doble de goma (el de afuera grueso, el de adentro fino), el nombre en máquina de
## escribir y, si hay lema, una raya y el lema en versalitas. La tinta no es pareja: un shader con ruido le quita
## tinta a manchas (más en los bordes del timbre, donde la goma apoya peor), como un sello de verdad.
class Sello extends Control:
	const TINTA := Color("a32b2b")
	const SHADER := """
shader_type canvas_item;
uniform sampler2D ruido : repeat_enable, filter_linear;
uniform vec2 tam = vec2(330.0, 74.0);
varying vec2 pos;
void vertex() { pos = VERTEX; }
void fragment() {
	vec2 uv = pos / tam;
	float grueso = texture(ruido, uv * vec2(2.2, 0.8)).r;
	float fino = texture(ruido, uv * vec2(11.0, 3.0) + 0.37).r;
	float borde = smoothstep(0.0, 0.18, min(min(uv.x, 1.0 - uv.x) * 2.5, min(uv.y, 1.0 - uv.y)));
	float tinta = grueso * 0.55 + fino * 0.45 + borde * 0.18;
	float a = smoothstep(0.30, 0.46, tinta);
	COLOR.a *= mix(0.25, 0.95, a) * step(0.27, tinta + 0.05);
}
"""
	var texto := ""
	var lema := ""

	func _ready() -> void:
		var r := NoiseTexture2D.new()
		r.width = 256
		r.height = 256
		r.seamless = true
		var n := FastNoiseLite.new()
		n.seed = 7
		n.frequency = 0.035
		n.fractal_octaves = 3
		r.noise = n
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = SHADER
		m.set_shader_parameter("ruido", r)
		m.set_shader_parameter("tam", size)
		material = m

	func _draw() -> void:
		var r := Rect2(Vector2(3, 3), size - Vector2(6, 6))
		var caja := StyleBoxFlat.new()
		caja.draw_center = false
		caja.border_color = TINTA
		caja.set_border_width_all(4)
		caja.set_corner_radius_all(6)
		caja.anti_aliasing = true
		draw_style_box(caja, r)
		var fina: StyleBoxFlat = caja.duplicate()
		fina.set_border_width_all(1)
		fina.set_corner_radius_all(3)
		draw_style_box(fina, r.grow(-6.5))
		var f: Font = Estilo.fuente(Estilo.F_MAQUINA)
		if f == null:
			return
		var tam_t := 46
		var y := size.y / 2.0 + f.get_ascent(tam_t) / 2.0 - 4.0
		if lema != "":
			y = roundf(size.y * 0.56)
		draw_string(f, Vector2(0, y), texto, HORIZONTAL_ALIGNMENT_CENTER, size.x, tam_t, TINTA)
		draw_string(f, Vector2(0.6, y), texto, HORIZONTAL_ALIGNMENT_CENTER, size.x, tam_t, TINTA)   # más cuerpo
		if lema != "":
			draw_line(Vector2(size.x * 0.22, size.y * 0.665), Vector2(size.x * 0.78, size.y * 0.665), TINTA, 1.0)
			draw_string(f, Vector2(0, size.y * 0.815), lema.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, TINTA)


## Un botón del título: la placa de madera barnizada con filete dorado, tornillos de bronce, su ícono dorado a la
## izquierda, el nombre en letras doradas y debajo, a mano, una línea. Al pasar: se levanta, el oro se enciende y
## un brillo cruza la placa de un lado a otro; al apretar se hunde con un golpe de madera.
class Placa extends Button:
	var abajo := ""
	var icono := ""
	var _luz := 0.0
	var _brillo := -1.0              # -1 = quieto; 0..1 = el brillo cruzando

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL   # §7: con el teclado (flechas y Enter) se encienden igual que con el ratón
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_entered.connect(func():
			Audio.play("hover", 0.0, 0.12)
			_brillo = 0.0)
		for e in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(e, StyleBoxEmpty.new())
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
			add_theme_color_override(c, Color(0, 0, 0, 0))
		mouse_entered.connect(func():
			Audio.play("hover", 0.0, 0.12)
			_brillo = 0.0)
		button_down.connect(func():
			Audio.play("madera_down", -4.0, 0.08)
			queue_redraw())
		button_up.connect(queue_redraw)

	func _process(delta: float) -> void:
		var antes := _luz
		_luz = lerpf(_luz, 1.0 if is_hovered() or has_focus() else 0.0, 1.0 - exp(-delta * 12.0))
		if _brillo >= 0.0:
			_brillo += delta * 1.6
			if _brillo > 1.0:
				_brillo = -1.0
			queue_redraw()
		elif absf(antes - _luz) > 0.002:
			queue_redraw()

	func _draw() -> void:
		var hundida := is_pressed()
		var r := Rect2(Vector2(0, 1.0 if hundida else -1.5 * _luz), size)
		var off := Vector2(1.0, 1.5) if hundida else Vector2(2.5, 3.0) + Vector2(1.0, 1.5) * _luz
		draw_rect(Rect2(r.position + off, r.size), Color(0, 0, 0, 0.45))
		if _luz > 0.01:   # el halo dorado de la lámpara sobre la placa
			draw_rect(r.grow(2.0), Color(1, 0.85, 0.45, 0.10 * _luz))
		var m := Estilo.madera()
		if m:
			draw_texture_rect(m, r, true, Color(0.42, 0.26, 0.15).lightened(0.08 * _luz))
		else:
			draw_rect(r, Color("3a2414"))
		for i in 6:   # el barniz
			draw_rect(Rect2(r.position + Vector2(0, i * 2.0), Vector2(r.size.x, 2.0)), Color(1, 0.9, 0.7, 0.05 - i * 0.008))
		draw_line(r.position + Vector2(0, 0.5), Vector2(r.end.x, r.position.y + 0.5), Color(1, 0.9, 0.7, 0.35), 1.0)
		draw_line(r.position + Vector2(0.5, 0), Vector2(r.position.x + 0.5, r.end.y), Color(1, 0.9, 0.7, 0.22), 1.0)
		draw_line(Vector2(r.position.x, r.end.y - 0.5), r.end - Vector2(0, 0.5), Color(0, 0, 0, 0.55), 1.0)
		draw_line(Vector2(r.end.x - 0.5, r.position.y), r.end - Vector2(0.5, 0), Color(0, 0, 0, 0.45), 1.0)
		var oro := Color("c9a24a").lerp(Color("ffe08a"), _luz)
		draw_rect(r.grow(-3.5), Color(oro, 0.55 + 0.3 * _luz), false, 0.8)
		draw_rect(r.grow(-5.0), Color(oro, 0.18 + 0.15 * _luz), false, 0.5)
		for c in [Vector2(6, 6), Vector2(r.size.x - 6, 6), Vector2(6, r.size.y - 6), Vector2(r.size.x - 6, r.size.y - 6)]:
			var p: Vector2 = r.position + c
			draw_circle(p + Vector2(0.4, 0.6), 1.9, Color(0, 0, 0, 0.45))
			draw_circle(p, 1.7, Color("9a8250"))
			draw_circle(p + Vector2(-0.5, -0.5), 0.8, Color("e8d8a8"))
			draw_line(p + Vector2(-1.3, 0.9), p + Vector2(1.3, -0.9), Color("4a3a1a"), 0.6)
		_icono(r.position + Vector2(22, r.size.y / 2.0), oro)
		var f := Estilo.fuente(Estilo.F_MAQUINA)
		var fm := Estilo.fuente(Estilo.F_MANO)
		var x0 := r.position.x + 36.0
		var ancho := r.size.x - 44.0
		var y_t := r.position.y + (16.0 if abajo != "" else r.size.y / 2.0 + 4.0)
		draw_string(f, Vector2(x0 + 0.7, y_t + 0.9), text, HORIZONTAL_ALIGNMENT_CENTER, ancho, 11, Color(0, 0, 0, 0.6))
		draw_string(f, Vector2(x0, y_t), text, HORIZONTAL_ALIGNMENT_CENTER, ancho, 11, oro)
		draw_string(f, Vector2(x0 + 0.35, y_t), text, HORIZONTAL_ALIGNMENT_CENTER, ancho, 11, oro)
		if abajo != "" and fm:
			draw_string(fm, Vector2(x0, y_t + 12.0), abajo, HORIZONTAL_ALIGNMENT_CENTER, ancho, 9, Color(0.95, 0.88, 0.7, 0.55 + 0.3 * _luz))
		if _brillo >= 0.0:   # el brillo que cruza: una franja diagonal de luz, recortada a la placa
			var x := lerpf(r.position.x - 30.0, r.end.x + 10.0, _brillo)
			var franja := PackedVector2Array([Vector2(x, r.position.y), Vector2(x + 14.0, r.position.y), Vector2(x + 4.0, r.end.y), Vector2(x - 10.0, r.end.y)])
			var recorte := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
			for q in Geometry2D.intersect_polygons(franja, recorte):
				draw_colored_polygon(q, Color(1, 0.95, 0.75, 0.16 * sin(_brillo * PI)))

	## El ícono dorado de cada placa, con su sombra.
	func _icono(c: Vector2, oro: Color) -> void:
		var sombra := Color(0, 0, 0, 0.4)
		for capa in 2:
			var d := Vector2(0.6, 0.9) if capa == 0 else Vector2.ZERO
			var col := sombra if capa == 0 else oro
			match icono:
				"sobre":
					var s := Rect2(c + d - Vector2(8, 5.5), Vector2(16, 11))
					draw_rect(s, col, false, 1.0)
					draw_polyline(PackedVector2Array([s.position, s.get_center() + Vector2(0, 1), Vector2(s.end.x, s.position.y)]), col, 1.0)
				"llave":
					draw_arc(c + d + Vector2(-4, 0), 3.4, 0.0, TAU, 14, col, 1.2)
					draw_line(c + d + Vector2(-0.6, 0), c + d + Vector2(8, 0), col, 1.2)
					draw_line(c + d + Vector2(5, 0), c + d + Vector2(5, 3), col, 1.0)
					draw_line(c + d + Vector2(7.5, 0), c + d + Vector2(7.5, 2.4), col, 1.0)
				"engranaje":   # (Esteban: la perilla se leía como un reloj): el engranaje, que se entiende sin leer
					var rueda := PackedVector2Array()
					for k in 48:   # 8 dientes de flancos rectos: afuera 7, adentro 5.2
						var a := k * TAU / 48.0
						var fase := fmod(k, 6.0)
						var r := 7.0 if fase >= 1.0 and fase < 4.0 else 5.2
						rueda.append(c + d + Vector2.from_angle(a + 0.07) * r)
					draw_colored_polygon(rueda, col)
					if capa == 1:   # el eje: un agujero del color de la madera de la placa
						draw_circle(c + d, 2.3, Color(0.27, 0.17, 0.1))
				"carpeta":   # la carpeta de personal, con su pestaña
					var cuerpo := Rect2(c + d - Vector2(8, 4.5), Vector2(16, 11))
					draw_rect(cuerpo, col, false, 1.0)
					draw_polyline(PackedVector2Array([cuerpo.position, cuerpo.position + Vector2(1.5, -2.5), cuerpo.position + Vector2(6.5, -2.5), cuerpo.position + Vector2(8, 0)]), col, 1.0)
					draw_line(cuerpo.position + Vector2(3, 4), cuerpo.position + Vector2(13, 4), col, 0.8)
					draw_line(cuerpo.position + Vector2(3, 7), cuerpo.position + Vector2(10, 7), col, 0.8)
				_:   # la luna con su estrellita
					var disco := PackedVector2Array()
					var mordida := PackedVector2Array()
					for i in 32:
						var a := TAU * i / 32.0
						disco.append(c + d + Vector2(cos(a), sin(a)) * 6.0)
						mordida.append(c + d + Vector2(3.2, -2.0) + Vector2(cos(a), sin(a)) * 5.2)
					for medialuna in Geometry2D.clip_polygons(disco, mordida):
						draw_colored_polygon(medialuna, col)
					draw_line(c + d + Vector2(6, -6), c + d + Vector2(9, -6), col, 0.8)
					draw_line(c + d + Vector2(7.5, -7.5), c + d + Vector2(7.5, -4.5), col, 0.8)


func _polvo() -> void:
	if Ajustes.reducir_movimiento:   # opción: sin polvo flotando en la luz
		return
	var p := CPUParticles2D.new()
	p.position = Vector2(320, 180)
	p.texture = Estilo.bola_suave()
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(300, 160)
	p.amount = 34
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.direction = Vector2(0.3, -1.0)
	p.spread = 60.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 4.0
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.24
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	g.colors = PackedColorArray([Color(1, 0.92, 0.7, 0.0), Color(1, 0.92, 0.7, 0.35), Color(1, 0.92, 0.7, 0.35), Color(1, 0.92, 0.7, 0.0)])
	p.color_ramp = g
	add_child(p)


## Se aclara el negro, el nombre cae con un golpe de sello y los botones aparecen.
func _entrada() -> void:
	_titulo.scale = Vector2(1.7, 1.7)
	_titulo.modulate.a = 0.0
	_lema.modulate.a = 0.0
	for b in _botones:
		b.modulate.a = 0.0
		b.position.x += 30.0
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 0.0, 1.2)
	tw.tween_interval(0.3)
	tw.tween_callback(func(): Audio.play("sello"))
	tw.tween_property(_titulo, "modulate:a", 0.92, 0.05)
	tw.parallel().tween_property(_titulo, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_lema, "modulate:a", 1.0, 0.8)
	for i in _botones.size():
		var b: Control = _botones[i]
		tw.parallel().tween_property(b, "modulate:a", 1.0, 0.4).set_delay(0.15 * i)
		tw.parallel().tween_property(b, "position:x", b.position.x - 30.0, 0.4).set_delay(0.15 * i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _continuar() -> void:
	_empezar(true)


## NUEVA PARTIDA (cuando todavía no hay ninguna): empieza en la ranura 1.
func _nueva() -> void:
	Guardado.usar_ranura(1)
	_empezar(false)


## (A-4) PARTIDAS: las tres ranuras. Una con partida: CONTINUAR o BORRAR (pregunta antes); una vacía: NUEVA.
func _abrir_partidas() -> void:
	_cerrar_panel()
	var p := PanelPartidas.new()
	p.continuar.connect(func(n: int):
		_cerrar_panel()
		Guardado.usar_ranura(n)
		_empezar(true))
	p.nueva.connect(func(n: int):
		_cerrar_panel()
		Guardado.usar_ranura(n)
		_empezar(false))
	p.borrar.connect(_confirmar_borrar)
	_panel = PanelModal.new(tr("Partidas"), p, Vector2(420, 210))
	_panel.cerrado.connect(func(): _panel = null)
	add_child(_panel)


func _confirmar_borrar(n: int) -> void:
	_cerrar_panel()
	var info := Guardado.info_de(n)
	var c := PanelConfirmar.new(tr("¿Borrar la partida %d (%s)?\n\nNo se puede deshacer. Tus logros y lo que ya viste no se pierden.") % [n, PanelPartidas._resumen(info).get_slice("  —", 0)],
		tr("SÍ, BORRARLA"), tr("NO"))
	c.si.connect(func():
		Guardado.borrar_ranura(n)
		if Guardado.ranura == n:
			Guardado.usar_ranura(Guardado.ranura_reciente())
		_cerrar_panel()
		get_tree().reload_current_scene())   # el título se arma de nuevo (CONTINUAR, el sobre…) con lo que quedó
	c.no.connect(_abrir_partidas)
	_panel = PanelModal.new(tr("¿Borrar partida?"), c, Vector2(360, 160))
	_panel.cerrado.connect(func(): _panel = null)
	add_child(_panel)


func _empezar(continuar: bool) -> void:
	if _empezando:
		return
	_empezando = true
	Guardado.continuar = continuar
	Guardado.prologo = not continuar
	if not continuar:
		Guardado.borrar()   # (la ranura en uso: las demás no se tocan)
	Audio.play("campana", -6.0)
	Audio.stop_music(3.0)   # el tema se va apagando al sentarse (sigue bajando ya en la mesa): ahí suena la radio
	# §7: el menú te sienta en la mesa: las placas se apagan, el sobre se desliza hacia la bandeja de la izquierda
	# (como se toma uno del montón) y la lámpara se acerca; recién entonces, el negro
	var tw := create_tween().set_parallel(true)
	for b in _botones:
		tw.tween_property(b, "modulate:a", 0.0, 0.3)
	for n in [_sobre, _foto]:
		if n != null:
			tw.tween_property(n, "position", n.position + Vector2(-90, 230), 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.1)
			tw.tween_property(n, "rotation", n.rotation - 0.35, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.1)
	tw.tween_method(func(v: float): _luz_mul.set_shader_parameter("alcance", v), float(_luz_mul.get_shader_parameter("alcance")), 1.25, 0.8)
	tw.chain().tween_property(_fade, "modulate:a", 1.0, 0.5)
	tw.tween_callback(func():
		var escena := ResourceLoader.load_threaded_get(ESCENA_JUEGO) as PackedScene
		if escena:
			get_tree().change_scene_to_packed(escena)
		else:
			get_tree().change_scene_to_file(ESCENA_JUEGO))


## Los créditos: suben sobre negro como al final de una película (`componentes/creditos.gd`).
func _abrir_creditos() -> void:
	_cerrar_panel()
	add_child(Creditos.new())


## (playtest 15-oct M-5) La carpeta de personal: el % del juego, los finales, el expediente, los logros y los extras.
func _abrir_progreso() -> void:
	_cerrar_panel()
	var p: Control = load("res://scenes/paneles/progreso.gd").new()
	_panel = PanelModal.new(tr("Progreso"), p, Vector2(520, 272))
	_panel.cerrado.connect(func(): _panel = null)
	add_child(_panel)


func _abrir_volumen() -> void:
	_cerrar_panel()
	var p := PanelMenu.new(false)
	_panel = PanelModal.new(tr("OPCIONES").capitalize(), p, Vector2(540, 310))
	_panel.cerrado.connect(func(): _panel = null)
	add_child(_panel)


func _cerrar_panel() -> void:
	if _panel != null and is_instance_valid(_panel):
		_panel.salir()
	_panel = null


## Si el título se cierra con el escritorio cargándose en segundo plano, se espera a que termine (cortarlo a medias
## deja un error de carga).
func _exit_tree() -> void:
	if ResourceLoader.load_threaded_get_status(ESCENA_JUEGO) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get(ESCENA_JUEGO)


func _salir() -> void:
	get_tree().quit()


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel") and _panel != null:
		_cerrar_panel()
		get_viewport().set_input_as_handled()
	elif _panel == null and not _empezando and (ev.is_action_pressed("ui_down") or ev.is_action_pressed("ui_up")) \
			and get_viewport().gui_get_focus_owner() == null and not _botones.is_empty():
		_botones[0].grab_focus()   # la primera flecha enciende la primera placa
		get_viewport().set_input_as_handled()


## Si se vuelve a usar el ratón, ninguna placa queda encendida por el teclado.
func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var f := get_viewport().gui_get_focus_owner()
		if f != null and f in _botones:
			f.release_focus()
