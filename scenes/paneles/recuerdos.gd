extends VBoxContainer
## LA LATA: la colección (Esteban: «en vez de una lista hacia abajo, un mosaico»; 18-oct: «los textos no necesitan
## scrollbar; las estampillas, solo las estampillas, y al clicar una se ve en grande con su texto al lado»). Dos pestañas:
##   · RECUERDOS: lo que el barrio dejó en la ventanilla por las cartas que le llegaron (datos/recuerdos.json);
##   · ESTAMPILLAS: el álbum. Cada carta resuelta perfecta (bien y con los dos hilos) despega su estampilla.
## PASO 1, el mosaico: un casillero por cosa, de las que hay en el juego, a todo el ancho; lo que falta, en blanco con su
## «?» (se sabe cuántas faltan, no cuáles). Al pasar el cursor la pieza se agranda y se inclina (efecto cromo) y su nombre
## aparece en la manta, abajo.
## PASO 2, el detalle: al hacer clic en una que se tiene, se abre sobre el mosaico: la pieza en grande a la izquierda
## (siguiendo al cursor) y, a la derecha, su nombre, de dónde viene y su historia entera, sin scroll. Flechas (o ← →)
## para pasar a la siguiente que se tenga; Esc, clic fuera o el botón para volver. Lo nuevo lleva su esquina roja.
## `ver_todo`: muestra todo como si se tuviera (F2, para revisar y pulir los dibujos).

const Estilo := preload("res://scenes/componentes/estilo.gd")
const SobreVisual := preload("res://scenes/componentes/sobre_visual.gd")
const PanelMenu := preload("res://scenes/paneles/menu.gd")
const YO := "res://scenes/paneles/recuerdos.gd"
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const Cromo := preload("res://scenes/componentes/cromo.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")
const C_TINTA := Color("33240f")
const C_GRIS := Color(0.27, 0.2, 0.1, 0.72)
const C_AZUL := Color("1c3d6e")
## El arte de cada recuerdo (Esteban, 18-oct), un PNG por id, con `preload` (una textura que se carga por primera vez DENTRO
## de un `_draw` sale en blanco). Cuánto se agranda cada uno respecto de «llenar el casillero» (la llave o la palma no
## necesitan el tamaño de una carta).
const ARTE := {
	"arena": preload("res://art/recuerdos/arena.png"),
	"bolero_rosa": preload("res://art/recuerdos/bolero_rosa.png"),
	"carnet_tito": preload("res://art/recuerdos/carnet_tito.png"),
	"cuenta": preload("res://art/recuerdos/cuenta.png"),
	"foto": preload("res://art/recuerdos/foto.png"),
	"gata": preload("res://art/recuerdos/gata.png"),
	"geranio": preload("res://art/recuerdos/geranio.png"),
	"huevos": preload("res://art/recuerdos/huevos.png"),
	"humedal": preload("res://art/recuerdos/humedal.png"),
	"lana": preload("res://art/recuerdos/lana.png"),
	"laurel": preload("res://art/recuerdos/laurel.png"),
	"llave": preload("res://art/recuerdos/llave.png"),
	"nota_elena": preload("res://art/recuerdos/nota_elena.png"),
	"nota_jaqui": preload("res://art/recuerdos/nota_jaqui.png"),
	"nota_washington": preload("res://art/recuerdos/nota_washington.png"),
	"once_anos": preload("res://art/recuerdos/once_anos.png"),
	"palma": preload("res://art/recuerdos/palma.png"),
	"pan": preload("res://art/recuerdos/pan.png"),
	"papelito_claudia": preload("res://art/recuerdos/papelito_claudia.png"),
	"pelo_gata": preload("res://art/recuerdos/pelo_gata.png"),
	"rayitas": preload("res://art/recuerdos/rayitas.png"),
	"tachado": preload("res://art/recuerdos/tachado.png"),
	"universidad": preload("res://art/recuerdos/universidad.png"),
	"w_papelito": preload("res://art/recuerdos/w_papelito.png")
}
## Los objetos de volumen (no son un papel plano): inclinarlos como una lámina se ve falso, así que en el detalle quedan quietos.
const SIN_INCLINAR := ["huevos", "pan", "lana", "llave", "palma", "laurel"]
const ESCALA := {"llave": 0.85, "pan": 0.85, "laurel": 0.92, "palma": 0.92, "lana": 0.95, "pelo_gata": 0.95}

## Las dos pestañas: cuántas columnas y de qué tamaño el casillero (las estampillas, grandes; los recuerdos, más chicos).
const MOSAICO := [{"columnas": 8, "casilla": Vector2(52, 52)}, {"columnas": 6, "casilla": Vector2(68, 68)}]

## El nombre y la historia de cada estampilla del álbum (las comunes van por su motivo).
const ESTAMPILLAS := {
	"motivo_copihue": ["Copihue", "La flor nacional, colgando de su tallo. La usaba media villa."],   # i18n
	"motivo_condor": ["Cóndor", "Sobre la cordillera, con las alas abiertas."],   # i18n
	"motivo_moai": ["Moai", "Isla de Pascua. Nadie en la villa ha ido, pero todos la han pegado."],   # i18n
	"motivo_volcan": ["Volcán", "Un volcán nevado del sur, con su humito."],   # i18n
	"motivo_faro": ["Faro", "Un faro de la costa, alumbrando el mar."],   # i18n
	"motivo_velero": ["Velero", "Un velero a toda vela."],   # i18n
	"motivo_retrato": ["Retrato", "Un prócer en su óvalo, serio como corresponde."],   # i18n
	"dibujada_a_lapiz": ["Dibujada a lápiz", "De mentira, con su valor y todo. El correo no la timbró, pero la carta igual llegó."],   # i18n
	"de_1979": ["La de 1979", "El color comido por los años. Esperó diecisiete en un cajón."],   # i18n
	"autoadhesivo_de_un_avion": ["Autoadhesivo de un avión", "Un autoadhesivo dibujado a crayón: un avión, de un niño que quería que su carta volara."],   # i18n
	"dos_estampillas_de_cincuenta": ["Dos de cincuenta", "Dos estampillas de a cincuenta, con araucarias, casi una sobre la otra y pegadas con cinta de enmascarar. Todavía huelen a pintura."],   # i18n
	"pegada_un_poco_torcida": ["Pegada un poco torcida", "Quien la pegó dudó hasta el último momento."],   # i18n
	"pegada_con_un_hilito_de_lana_azul": ["Ofrenda de linaza", "Una bolsita de linaza, atada con hilo azul. Dicen que se ofrece a la Pincoya, una mujer de extraordinaria belleza que trae abundancia al mar."],   # i18n
	"sello_de_goma_radio": ["Timbre de Radio Aurora", "La radio junta las cartas del Correo del Corazón y las trae ella misma."],   # i18n
	"sello_OFICIO_N_218/96": ["Franquicia municipal", "Oficio N.° 218/96: el municipio no paga estampilla."],   # i18n
	"franqueo_pagado": ["Franqueo pagado", "El de la Empresa Eléctrica, que paga su propio correo."],   # i18n
}

static var _ultima := 0

var ver_todo := false
var _pestanas: Array = []
var _hoja: PanelContainer
var _grilla: GridContainer
var _detalle: Detalle
var _cuenta := ""
var _lbl_cuenta: Label
var _col: VBoxContainer
var _pie := ""              # lo que dice la manta de abajo: el nombre de lo que está bajo el cursor (o el contador)
var _actual := 0


func _init(todo: bool = false) -> void:
	ver_todo = todo or Ajustes.ver_todo
	add_theme_constant_override("separation", 0)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 2)
	fila.z_index = 1
	var sangria := Control.new()
	sangria.custom_minimum_size = Vector2(8, 0)
	fila.add_child(sangria)
	for i in 2:
		var p: Button = PanelMenu.Pestana.new()
		p.text = [tr("DEL BARRIO"), tr("ESTAMPILLAS")][i]
		p.custom_minimum_size = Vector2(100, 19)
		p.pressed.connect(_ir.bind(i))
		fila.add_child(p)
		_pestanas.append(p)
	_lbl_cuenta = Label.new()   # (no se muestra: el contador va escrito en la manta)
	_lbl_cuenta.visible = false
	fila.add_child(_lbl_cuenta)
	add_child(fila)
	_hoja = PanelContainer.new()
	_hoja.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hoja.custom_minimum_size = Vector2(500, 0)   # el mismo ancho en las dos pestañas
	var sb := StyleBoxEmpty.new()
	sb.set_content_margin_all(8)   # (el detalle usa casi toda la hoja)
	_hoja.add_theme_stylebox_override("panel", sb)
	_hoja.draw.connect(_dibujar_fondo)
	add_child(_hoja)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 0)
	_hoja.add_child(_col)
	_grilla = GridContainer.new()
	_grilla.add_theme_constant_override("h_separation", 6)
	_grilla.add_theme_constant_override("v_separation", 6)
	_grilla.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grilla.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var aire := Control.new()   # lugar para que la estampilla agrandada de la primera fila no se salga de la hoja
	aire.custom_minimum_size = Vector2(0, 18)
	_col.add_child(aire)
	_col.add_child(_grilla)
	var renglon := Control.new()   # donde va el nombre / el contador, escrito en la manta (ver `_dibujar_fondo`)
	renglon.custom_minimum_size = Vector2(0, 18)
	_col.add_child(renglon)
	_hoja.resized.connect(func(): _hoja.queue_redraw())
	_detalle = Detalle.new()   # encima de todo lo demás de la hoja
	_detalle.visible = false
	_detalle.cerrar.connect(_cerrar_detalle)
	_detalle.visto.connect(_apagar_nuevo)
	_hoja.add_child(_detalle)
	_ir(_ultima)


func _ir(i: int) -> void:
	_actual = i
	_ultima = i
	if _detalle:
		_detalle.visible = false
	for k in _pestanas.size():
		_pestanas[k].activa = k == i
		_pestanas[k].queue_redraw()
	# (19-oct) lo nuevo de cada pestaña, en su sello rojo (la que se está mirando ya no lo necesita)
	_pestanas[0].insignia = 0 if (ver_todo or i == 0) else Juego.recuerdos_sin_ver()
	_pestanas[1].insignia = 0 if (ver_todo or i == 1) else Juego.estampillas.values().filter(func(x): return not bool(x.get("visto", false))).size()
	for c in _grilla.get_children():
		c.queue_free()
	_pie = ""
	_grilla.columns = int(MOSAICO[i]["columnas"])
	var items := _recuerdos() if i == 0 else _estampillas()
	for it in items:
		var cas := Casillero.new()
		cas.item = it
		cas.album = i == 1
		cas.custom_minimum_size = MOSAICO[i]["casilla"]
		cas.mostrar.connect(func(x: Dictionary):
			_pie = str(x["nombre"]) if x["tiene"] else (tr("ya la tuviste en otra partida: %s") % x["nombre"] if x.get("antes", false) else tr("todavía falta"))
			_hoja.queue_redraw())
		cas.fijar.connect(_abrir_detalle)
		cas.salir.connect(func():
			_pie = ""
			_hoja.queue_redraw())
		_grilla.add_child(cas)
	var n_tiene := items.filter(func(x): return x["tiene"]).size()
	var n_antes := items.filter(func(x): return x.get("antes", false)).size()
	_cuenta = tr("%d de %d") % [n_tiene, items.size()] + (tr("  ·  %d más, vistas en otras partidas") % n_antes if n_antes > 0 else "")
	_lbl_cuenta.text = "%s:  %s" % ["recuerdos" if i == 0 else "estampillas", _cuenta]
	_hoja.queue_redraw()
	if is_inside_tree():
		Audio.play("papel", -10.0, 0.08)
	if i == 1 and not ver_todo:
		for id in Juego.estampillas:
			Juego.estampillas[id]["visto"] = true


## Clic en una pieza: si se tiene, se abre su detalle (si falta, no hay nada que ver).
func _abrir_detalle(item: Dictionary) -> void:
	if not item["tiene"]:
		return
	var tengo: Array = []
	for c in _grilla.get_children():
		if (c as Casillero).item["tiene"]:
			tengo.append((c as Casillero).item)
	_detalle.abrir(tengo, tengo.find(item), _actual == 1)
	Audio.play("papel_tap", -10.0, 0.1)


## (20-oct) La cinta de «nuevo» de una pieza se va en cuanto se ve (clic o flechas del detalle), sin esperar a cerrar la caja.
func _apagar_nuevo(item: Dictionary) -> void:
	if not item.get("nuevo", false):
		return
	item["nuevo"] = false
	for c in _grilla.get_children():
		if (c as Casillero).item == item:
			c.queue_redraw()


func _cerrar_detalle() -> void:
	_detalle.visible = false
	Audio.play("papel", -12.0, 0.08)


## «de el Pato» se lee «del Pato» (en otros idiomas, «de %s» se traduce y ya).
static func _de(quien: String) -> String:
	if quien.begins_with("el ") and TranslationServer.get_locale().begins_with("es"):
		return "del " + quien.substr(3)
	return TranslationServer.translate("de %s") % quien


## Todos los recuerdos del juego, en el orden de los datos: los que se tienen y los que faltan.
func _recuerdos() -> Array:
	var out: Array = []
	for r in Datos.coleccionables():
		var tiene: bool = ver_todo or Juego.recuerdos.has(r["id"])
		var nuevo: bool = tiene and not ver_todo and not bool(Juego.recuerdos[r["id"]].get("visto", false))
		var texto := "«%s»" % r["nota"]
		var detalle := {}   # (A-29) lo que se encuentra con el lente en esta pieza: las iniciales del overol, en la foto
		for d in Datos.ventanilla:
			if str(d.get("detalle_de", "")) == str(r["id"]) and (ver_todo or Juego.recuerdos.has(d["id"])):
				detalle = d
				texto += "\n" + str(d["nota"])
		var antes: bool = not tiene and (Logros.vistos["recuerdos"] as Array).has(str(r["id"]))   # (A-4) la tuviste en OTRA partida
		out.append({"tipo": "recuerdo", "tiene": tiene, "antes": antes, "dato": r, "nuevo": nuevo, "detalle": detalle,
			"nombre": str(r["nombre"]), "sub": _de(str(r["de"])), "texto": texto})
	return out


## Todas las estampillas del juego (una por cada tipo que llevan las cartas), las comunes primero.
func _estampillas() -> Array:
	var vistas := {}
	var out: Array = []
	var ids: Array = Datos.cartas.keys()
	ids.sort()
	for cid in ids:
		var c: Dictionary = Datos.cartas[cid]
		var e: String = SobreVisual.estampilla_de(c)
		if e == "" or vistas.has(e):
			continue
		vistas[e] = true
		var tiene: bool = ver_todo or Juego.estampillas.has(e)
		var info: Array = ESTAMPILLAS.get(e, [e.replace("_", " ").capitalize(), ""])
		var de := c
		if Juego.estampillas.has(e):
			de = Datos.cartas.get(str(Juego.estampillas[e]["carta"]), c)
		var nuevo: bool = tiene and not ver_todo and not bool(Juego.estampillas[e].get("visto", false))
		var para := str(de.get("sobre", {}).get("frente", "")).get_slice("/", 0).strip_edges()
		var antes: bool = not tiene and (Logros.vistos["estampillas"] as Array).has(e)   # (A-4) la tuviste en OTRA partida
		out.append({"tipo": "estampilla", "tiene": tiene, "antes": antes, "carta": de, "id": e, "nuevo": nuevo,
			"nombre": tr(info[0]), "sub": tr("de la carta para %s") % para.trim_prefix(tr("Para ")), "texto": tr(info[1])})
	out.sort_custom(func(a, b): return str(a["id"]).begins_with("motivo_") and not str(b["id"]).begins_with("motivo_"))
	return out


## El fondo de la pestaña (Esteban: «muy plano, un recuadro blanco»):
##   · RECUERDOS: el fondo de una lata de galletas danesa: azul esmaltado, con su filete dorado y un relieve tenue;
##   · ESTAMPILLAS: una página de álbum de filatelia: cartulina negro verdoso, con las tiras transparentes (las pinta
##     cada casillero) y el lomo de tela.
## La ficha va en una tarjeta crema con un clip, sobre ese fondo.
## El rectángulo de un control, en coordenadas de la hoja.
func _en_hoja(c: Control) -> Rect2:
	var inv := _hoja.get_global_transform().affine_inverse()
	return Rect2(inv * c.global_position, c.size)


func _dibujar_fondo() -> void:
	var r := Rect2(Vector2.ZERO, _hoja.size)
	Dibujo.caja(_hoja, Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.35), 6.0)
	var izq := r
	if _actual == 0:
		Dibujo.caja(_hoja, r, Color("23395a"), 6.0)
		Dibujo.degradado_v(_hoja, r.grow(-2), Color(1, 1, 1, 0.06), Color(0, 0, 0, 0.18))
		var c := izq.get_center()   # el relieve del fondo de la lata: dentro del lado de los capacillos
		var rmax := minf(izq.size.x, izq.size.y) * 0.5 - 10.0
		for k in 3:
			_hoja.draw_arc(c, rmax * (0.45 + 0.27 * k), 0.0, TAU, 64, Color(1, 1, 1, 0.035), 5.0, true)
		_hoja.draw_rect(r.grow(-4), Color("c9a24a"), false, 1.2)   # el filete dorado
		_hoja.draw_rect(r.grow(-6.5), Color(0.79, 0.64, 0.29, 0.45), false, 0.6)
	else:
		_album(r)
	var fc := Estilo.fuente(Estilo.F_UI_NEGRITA)   # la manta de abajo: el nombre de lo que está bajo el cursor, o el contador
	if fc and _col and _cuenta != "":
		var rc := _en_hoja(_col)
		var txt := _pie if _pie != "" else "%s · %s" % [tr("del barrio") if _actual == 0 else tr("en el álbum"), _cuenta]
		_hoja.draw_string(fc, Vector2(rc.position.x, rc.end.y - 4.0), txt, HORIZONTAL_ALIGNMENT_CENTER, rc.size.x, 9, Color("e8c66a"))


## La página del álbum de filatelia: cartulina negra con su grano y, por cada fila del mosaico, una TIRA de celofán
## de lado a lado (con su borde de arriba brillante y su doblez abajo), en la que van metidas las estampillas.
func _album(r: Rect2) -> void:
	# (Esteban: «me gustaba más el fondo como el azul pero en negro»): la hoja del álbum en cartulina
	# negra, con el mismo filete dorado que la lata, y en cada lugar el recuadro impreso donde va la estampilla (lo
	# dibuja cada casillero); las que se tienen van sujetas con sus esquineros.
	Dibujo.caja(_hoja, r, Color("262826"), 6.0)
	var g := Estilo.grano_papel()
	if g:
		_hoja.draw_texture_rect(g, r.grow(-1), true, Color(1, 1, 1, 0.22))
	Dibujo.degradado_v(_hoja, r.grow(-2), Color(1, 1, 1, 0.05), Color(0, 0, 0, 0.18))
	_hoja.draw_rect(r.grow(-4), Color("c9a24a"), false, 1.2)
	_hoja.draw_rect(r.grow(-6.5), Color(0.79, 0.64, 0.29, 0.45), false, 0.6)


## El dibujo de una cosa de la colección, del tamaño que se le dé.
static func dibujo_de(item: Dictionary) -> Control:
	if item["tipo"] == "estampilla":
		var e := Estampilla.new()
		e.carta = item["carta"]
		return e
	var o := Objeto.new()
	o.id = str(item["dato"].get("id", ""))
	return o


## Un casillero del mosaico: hundido en la cartulina; con la cosa (o la estampilla) adentro, o vacío con su «?».
## Al pasar se marca y la ficha muestra lo que hay.
class Casillero extends Control:
	signal mostrar(item: Dictionary)
	signal fijar(item: Dictionary)
	signal salir
	static var _sh_gris: Shader

	## (19-oct) Lo de otra partida, en gris tibio (como una foto vieja): no compite con lo que sí tienes.
	static func _gris() -> Shader:
		if _sh_gris == null:
			_sh_gris = Shader.new()
			_sh_gris.code = "shader_type canvas_item;
void fragment() {
	float g = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
	COLOR.rgb = mix(vec3(g), vec3(g * 1.05, g, g * 0.9), 0.6);
}
"
		return _sh_gris
	var item: Dictionary = {}
	var album := false
	var fijado := false
	var _encima := false
	var _dibujo: Control
	var _inc := Vector2.ZERO    # (18-oct) la estampilla bajo el cursor se agranda y se inclina hacia él, como un cromo de Steam
	var _p := 0.0               # 0..1: cuánto va de «levantada» (sube a velocidad constante y se suaviza al dibujar)
	const CRECE := 1.5          # cuánto más grande se ve la estampilla bajo el cursor (el casillero ya es grande)
	const DURACION := 0.28

	## Solo las estampillas ilustradas se inclinan (los recuerdos siguen quietos).
	func _inclinable() -> bool:
		return item.get("tiene", false) and _dibujo is Estampilla and (_dibujo as Estampilla).tiene_png()

	func _process(delta: float) -> void:
		delta = minf(delta, 0.05)   # un tirón de cuadros no debe dar un salto
		var arriba := _encima and _inclinable()
		_p = move_toward(_p, 1.0 if arriba else 0.0, delta / DURACION)
		var e := smoothstep(0.0, 1.0, _p)
		var obj := Vector2.ZERO
		if arriba:
			obj = Cromo.hacia(get_local_mouse_position(), size / 2.0, minf(size.x, size.y) / 2.0) * e   # la inclinación entra con el crecimiento
		_inc = Cromo.seguir(_inc, obj, delta, 10.0)
		if _dibujo != null:
			var d := _dibujo as Estampilla
			d.inclinacion = _inc
			d.ampliar = Cromo.crecer(_p, CRECE)
			d.queue_redraw()
		if not arriba and _p <= 0.0 and _inc.length() < 0.005:
			_inc = Vector2.ZERO
			z_index = 0
			set_process(false)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_process(false)
		mouse_entered.connect(func():
			_encima = true
			if _inclinable():
				z_index = 1   # encima de sus vecinas mientras se agranda
				set_process(true)
			queue_redraw()
			mostrar.emit(item)
			Audio.play("hover", -6.0, 0.1))
		mouse_exited.connect(func():
			_encima = false
			if _inclinable():
				set_process(true)
			queue_redraw()
			salir.emit())
		gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				fijar.emit(item))
		if item.get("tiene", false) or item.get("antes", false):
			_dibujo = load(YO).dibujo_de(item)
			_dibujo.position = Vector2(4, 4)
			_dibujo.size = size - Vector2(8, 8)
			_dibujo.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if not item.get("tiene", false):
				# (A-4, 19-oct) ya la tuviste en otra partida: se ve, pero en gris y desvaída, como una foto vieja
				var m := ShaderMaterial.new()
				m.shader = _gris()
				_dibujo.material = m
				_dibujo.modulate = Color(1, 1, 1, 0.5)
			add_child(_dibujo)
		resized.connect(func():
			if _dibujo:
				_dibujo.size = size - Vector2(8, 8))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var c := size / 2.0
		if album:   # el recuadro impreso del álbum, donde va la estampilla
			var hueco := r.grow(-3.0)
			draw_rect(hueco, Color(1, 1, 1, 0.03))
			draw_rect(hueco, Color(0.9, 0.85, 0.7, 0.35), false, 0.8)
		else:   # un capacillo de papel plisado, como los de las galletas de la lata
			var borde := PackedVector2Array()
			for k in 40:
				var a := TAU * k / 40.0
				var rr := (minf(size.x, size.y) * 0.47) * (1.0 + 0.04 * (1.0 if k % 2 == 0 else -1.0))
				borde.append(c + Vector2(cos(a), sin(a)) * rr)
			var sombra := PackedVector2Array()
			for q in borde:
				sombra.append(q + Vector2(1.2, 1.8))
			draw_colored_polygon(sombra, Color(0, 0, 0, 0.3))
			draw_colored_polygon(borde, Color("fbf2da") if _encima else Color("efe4c8"))
			for k in 20:   # los pliegues
				var a := TAU * k / 20.0
				draw_line(c + Vector2(cos(a), sin(a)) * size.x * 0.3, c + Vector2(cos(a), sin(a)) * size.x * 0.46, Color(0.5, 0.4, 0.25, 0.18), 0.8)
			draw_circle(c, size.x * 0.3, Color("f4ead2"))
		if _encima or fijado:
			var col_m := Color("b3201a") if fijado else Color("e8c66a")
			if album:
				draw_rect(r.grow(-0.5), col_m, false, 1.2)
			else:
				draw_arc(c, minf(size.x, size.y) * 0.49, 0.0, TAU, 40, col_m, 1.4, true)
		if not item.get("tiene", false) and item.get("antes", false) and not album:
			pass   # (A-4) en la lata basta el gris: la carpetita ya enmarca
		elif not item.get("tiene", false) and item.get("antes", false):   # (A-4) en el álbum, el contorno punteado: «estuvo aquí, en otra partida»
			var col_a := Color(0.9, 0.85, 0.7, 0.5) if album else Color(0.35, 0.26, 0.14, 0.5)
			var e := r.grow(-2.5)
			for lado in [[e.position, Vector2(e.end.x, e.position.y)], [Vector2(e.end.x, e.position.y), e.end], [e.end, Vector2(e.position.x, e.end.y)], [Vector2(e.position.x, e.end.y), e.position]]:
				var a: Vector2 = lado[0]
				var b: Vector2 = lado[1]
				var largo := a.distance_to(b)
				var k := 2.0
				while k < largo - 2.0:   # rayitas sueltas (no se pisan, ni en las esquinas)
					draw_line(a.lerp(b, k / largo), a.lerp(b, minf(k + 3.0, largo - 2.0) / largo), col_a, 1.0)
					k += 6.0
		elif not item.get("tiene", false):   # el «?», centrado de verdad (por el tamaño del signo, no de la línea)
			var col_q := Color(0.9, 0.85, 0.7, 0.3) if album else Color(0.35, 0.26, 0.14, 0.35)
			Dibujo.texto_centrado(self, Estilo.fuente(Estilo.F_UI_NEGRITA), "?", r, 16, col_q)
		elif album:   # los esquineros que sujetan la estampilla
			var e := r.grow(-5.0)
			var n := 5.0
			for q in [[e.position, Vector2(1, 0), Vector2(0, 1)], [Vector2(e.end.x, e.position.y), Vector2(-1, 0), Vector2(0, 1)],
					[e.end, Vector2(-1, 0), Vector2(0, -1)], [Vector2(e.position.x, e.end.y), Vector2(1, 0), Vector2(0, -1)]]:
				var v: Vector2 = q[0]
				draw_colored_polygon(PackedVector2Array([v, v + (q[1] as Vector2) * n, v + (q[2] as Vector2) * n]), Color(0.05, 0.05, 0.05, 0.9))
		if item.get("nuevo", false):   # (19-oct) la cinta roja de «nuevo», cruzada en la esquina (antes, un puntito)
			var w := size.x
			var d1 := 10.0
			var d2 := 19.0
			draw_colored_polygon(PackedVector2Array([Vector2(w - d2 + 0.8, 1.6), Vector2(w - d2 + d2 - d1 + 0.8, 1.6), Vector2(w + 0.8, d1 + 1.6), Vector2(w + 0.8, d2 + 1.6)]), Color(0, 0, 0, 0.25))
			draw_colored_polygon(PackedVector2Array([Vector2(w - d2, 0), Vector2(w - d1, 0), Vector2(w, d1), Vector2(w, d2)]), Color("b3201a"))
			var f: Font = Estilo.fuente(Estilo.F_UI_NEGRITA)
			if f:
				var cc := Vector2(w - (d1 + d2) / 4.0, (d1 + d2) / 4.0)
				draw_set_transform(cc, PI / 4.0, Vector2.ONE)
				draw_string(f, Vector2(-14, 2.2), tr("NUEVO"), HORIZONTAL_ALIGNMENT_CENTER, 28, 6, Color(1, 0.96, 0.9))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Una estampilla sola, en grande: el mismo dibujo que va pegado en el sobre (`SobreVisual.dibujar_pegado`).
class Estampilla extends SobreVisual:
	var carta: Dictionary = {}

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		entera = true
		aplicar(carta)
		rotation = 0.0

	func _draw() -> void:
		var k := minf(size.x / 22.0, size.y / 26.0)
		var r := Rect2(size / 2.0 - Vector2(17, 21) * k / 2.0, Vector2(17, 21) * k)
		if tiene_png():   # (18-oct) la estampilla ilustrada va sola, sobre la cartulina del álbum: sin recorte de sobre
			var k2 := k * 1.08 / ESCALA_SOBRE   # (en el sobre se dibuja más grande que el hueco: aquí, a la medida del casillero)
			dibujar_pegado(Rect2(size / 2.0 - Vector2(17, 21) * k2 / 2.0, Vector2(17, 21) * k2), k2)
			return
		if tipo_estampilla == "dos_estampillas_de_cincuenta":
			r.position.x += 3.0 * k
		# Como en los álbumes de verdad, va con su RECORTE DEL SOBRE (el papel del sobre, cortado con
		# tijera alrededor): así los timbres de goma, que son solo tinta, se ven sobre cualquier fondo
		var rec := r.grow(2.2 * k)
		if tipo_estampilla == "dos_estampillas_de_cincuenta":
			rec = Rect2(rec.position - Vector2(10.0 * k, 0), rec.size + Vector2(10.0 * k, 0))
		elif tipo_estampilla == "pegada_con_un_hilito_de_lana_azul":   # el recorte deja entero el moñito de abajo
			rec = Rect2(rec.position, rec.size + Vector2(0, 5.0 * k))
		draw_rect(Rect2(rec.position + Vector2(0.6, 0.9) * k, rec.size), Color(0, 0, 0, 0.3))
		draw_rect(rec, papel)
		dibujar_pegado(r, k)


## (A-29) Lo hallado con el lente de relojero en la foto: el bolsillo del overol, con las iniciales bordadas.
class Lente extends Control:
	func _draw() -> void:
		var c := size / 2.0
		draw_circle(c + Vector2(1.5, 2.5), 31.0, Color(0, 0, 0, 0.4))
		draw_circle(c, 31.0, Color("b8924a"))      # el aro de latón del lente
		draw_circle(c, 27.5, Color("55657a"))      # la tela del overol
		for q in 7:
			draw_line(c + Vector2(-26 + q * 9.0, -22), c + Vector2(-26 + q * 9.0 + 6, 24), Color(1, 1, 1, 0.06), 2.0)
		Dibujo.texto_centrado(self, Estilo.fuente(Estilo.F_MANO), "A. L.", Rect2(c - Vector2(24, 12), Vector2(48, 24)), 16, Color("c0332a"))
		draw_arc(c, 27.5, 0.0, TAU, 32, Color(0, 0, 0, 0.3), 1.0, true)


## El DETALLE (paso 2): sobre el mosaico, oscurecido, la pieza en grande a la izquierda —se inclina hacia el cursor— y a la
## derecha una tarjeta de papel con su clip: el nombre, de dónde viene y su historia ENTERA (la letra se ajusta al largo,
## sin scroll). Abajo de la pieza, las flechas y «3 de 15».
class Detalle extends Control:
	signal cerrar
	signal visto(item: Dictionary)
	var _items: Array = []
	var _idx := 0
	var _vista: Control
	var _tarjeta := Rect2()
	var _zona := Rect2()
	var _caja: VBoxContainer
	var _nombre: Label
	var _sub: Label
	var _texto: Label
	var _cont: Label
	var _prev: Button
	var _sig: Button
	var _x: Button
	var _inc := Vector2.ZERO
	var _lente: Lente

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		z_index = 10   # por encima de la estampilla agrandada del mosaico (que sigue encogiéndose al soltar el cursor)
		_caja = VBoxContainer.new()
		_caja.add_theme_constant_override("separation", 3)
		_caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_caja)
		_nombre = _etiqueta(Estilo.F_UI_NEGRITA, 13, C_TINTA)
		_sub = _etiqueta(Estilo.F_UI, 8, C_GRIS)
		_texto = _etiqueta(Estilo.F_MANO, 14, C_AZUL)
		_caja.alignment = BoxContainer.ALIGNMENT_CENTER   # el contenido, al medio de la tarjeta
		_cont = Label.new()
		_cont.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_cont.add_theme_color_override("font_color", Color("e8c66a"))
		Estilo.poner_fuente(_cont, Estilo.F_UI_NEGRITA, 9)
		_cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_cont)
		_prev = _boton("‹", func(): _mover(-1))
		_sig = _boton("›", func(): _mover(1))
		_x = _boton("✕", func(): cerrar.emit())
		_lente = Lente.new()
		_lente.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lente.size = Vector2(64, 64)
		add_child(_lente)
		resized.connect(_acomodar)
		set_process(false)

	func _etiqueta(f: String, t: int, c: Color) -> Label:
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", c)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Estilo.poner_fuente(l, f, t)
		_caja.add_child(l)
		return l

	func _boton(t: String, accion: Callable) -> Button:
		var b := BotonObjeto.new()
		b.text = t
		b.custom_minimum_size = Vector2(26, 20)
		b.pressed.connect(accion)
		add_child(b)
		return b

	func abrir(items: Array, idx: int, album: bool) -> void:
		_items = items
		_idx = maxi(idx, 0)
		visible = true
		_mostrar()
		_acomodar.call_deferred()   # (recién visible, el tamaño todavía puede ser el viejo: se acomoda otra vez al próximo cuadro)
		set_process(true)

	func _mover(d: int) -> void:
		if _items.size() < 2:
			return
		_idx = (_idx + d + _items.size()) % _items.size()
		_mostrar()
		_acomodar.call_deferred()   # (auditoría 26-oct: «al pasar al siguiente con la flecha el texto baja») como al abrir: se acomoda otra vez al próximo cuadro
		Audio.play("papel_tap", -12.0, 0.1)

	func _mostrar() -> void:
		if _vista:
			_vista.queue_free()
		var it: Dictionary = _items[_idx]
		visto.emit(it)
		_vista = load(YO).dibujo_de(it)
		_vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_vista)
		move_child(_vista, 0)
		_nombre.text = str(it["nombre"])
		_sub.text = str(it["sub"])
		_texto.text = str(it["texto"])
		Estilo.poner_fuente(_texto, Estilo.F_MANO, 17)
		_caja.reset_size()   # el alto mínimo del recuerdo anterior no se hereda
		_cont.text = tr("%d de %d") % [_idx + 1, _items.size()]
		_prev.visible = _items.size() > 1
		_sig.visible = _items.size() > 1
		move_child(_lente, get_child_count() - 1)   # encima de la pieza
		_lente.visible = not (it.get("detalle", {}) as Dictionary).is_empty()
		_acomodar()
		queue_redraw()

	func _acomodar() -> void:
		var m := 12.0
		var w := size.x
		var h := size.y
		_zona = Rect2(m, m + 16.0, w * 0.36, h - 2.0 * m - 40.0)   # (20-oct) más ancha la tarjeta: la letra cabe más grande
		_tarjeta = Rect2(_zona.end.x + 14.0, m + 16.0, w - _zona.end.x - 14.0 - m, h - 2.0 * m - 16.0)
		if _vista:
			_vista.position = _zona.position
			_vista.size = _zona.size
		_caja.position = _tarjeta.position + Vector2(12, 26)   # (el clip baja hasta ahí: no tapa el título)
		_caja.size = Vector2(_tarjeta.size.x - 24.0, _tarjeta.size.y - 38.0)
		_ajustar_letra()
		_reajustar()
		queue_redraw()
		_cont.position = Vector2(_zona.position.x, _zona.end.y + 7.0)
		_cont.size = Vector2(_zona.size.x, 14)
		_prev.position = Vector2(_zona.position.x + 4.0, _zona.end.y + 4.0)
		_sig.position = Vector2(_zona.end.x - 30.0, _zona.end.y + 4.0)
		_lente.position = Vector2(_zona.end.x - 70.0, _zona.end.y - 62.0)
		_x.position = Vector2(w - m - 26.0, 2.0)
		_x.z_index = 2

	var _gen := 0

	## (20-oct) Segunda vuelta, con lo que de verdad mide la caja una vez acomodada (las fuentes de algunos idiomas son más
	## altas de lo que calcula la cuenta de arriba): si no cabe, baja la letra de a un punto hasta que quepa.
	func _reajustar() -> void:
		_gen += 1
		var mi := _gen
		for k in 16:
			await get_tree().process_frame
			if mi != _gen or not is_inside_tree() or _items.is_empty():
				return
			if _caja.get_combined_minimum_size().y <= _tarjeta.size.y - 38.0 - 2.0:
				return
			# (25-oct, auditoría: «en inglés los títulos y descripciones bajan y salen del papel») primero la letra del texto hasta
			# 8, luego el título, y como último recurso el texto un poco más abajo todavía
			var t := _texto.get_theme_font_size("font_size")
			var n := _nombre.get_theme_font_size("font_size")
			if t > 8:
				Estilo.poner_fuente(_texto, Estilo.F_MANO, t - 1)
			elif n > 10:
				Estilo.poner_fuente(_nombre, Estilo.F_UI_NEGRITA, n - 1)
			elif t > 6:
				Estilo.poner_fuente(_texto, Estilo.F_MANO, t - 1)
			else:
				return

	## La letra más grande en que el texto ENTERO cabe en la tarjeta (sin scroll): se prueba de mayor a menor.
	func _ajustar_letra() -> void:
		if _items.is_empty() or _tarjeta.size.x < 40.0:
			return
		var f: Font = Estilo.fuente(Estilo.F_MANO)
		var fn: Font = Estilo.fuente(Estilo.F_UI_NEGRITA)
		var fs: Font = Estilo.fuente(Estilo.F_UI)
		if f == null or fn == null or fs == null:
			return
		# (20-oct, Esteban: «el texto se sale del papel por abajo, en todos los idiomas») TODO se mide con las fuentes y el
		# ancho reales (también el nombre y el «de …», que pueden partirse en dos líneas), no con lo que la etiqueta
		# tenga calculado en ese momento
		Estilo.poner_fuente(_nombre, Estilo.F_UI_NEGRITA, 13)   # (el título vuelve a su tamaño: `_reajustar` lo baja si hace falta)
		var ancho := _tarjeta.size.x - 24.0 - 4.0   # (de la tarjeta, no de `_caja`: la caja crece con lo que tiene dentro)
		var alto_nombre := fn.get_multiline_string_size(_nombre.text, HORIZONTAL_ALIGNMENT_CENTER, ancho, 13).y
		var alto_sub := fs.get_multiline_string_size(_sub.text, HORIZONTAL_ALIGNMENT_CENTER, ancho, 8).y
		var disponible := _tarjeta.size.y - 38.0 - alto_nombre - alto_sub - 2.0 * 3.0 - 6.0   # (3 px entre filas y un respiro abajo)
		var elegido := 8
		for t in [17, 15, 14, 13, 12, 11, 10, 9, 8]:
			Estilo.poner_fuente(_texto, Estilo.F_MANO, t)
			var lineas := maxi(int(round(f.get_multiline_string_size(_texto.text, HORIZONTAL_ALIGNMENT_CENTER, ancho, t).y / f.get_height(t))), 1)
			if lineas * _texto.get_line_height() + 3.0 <= disponible:
				elegido = t
				break
		Estilo.poner_fuente(_texto, Estilo.F_MANO, elegido)

	func _process(delta: float) -> void:
		if not visible or _vista == null:
			return
		var m := get_local_mouse_position()
		var obj := Vector2.ZERO
		if _zona.has_point(m):   # (25-oct) solo sobre la pieza: con el margen de antes se movía al pasar por las flechas de abajo
			obj = Cromo.hacia(m, _zona.get_center(), minf(_zona.size.x, _zona.size.y) * 0.5)
		_inc = Cromo.seguir(_inc, obj, minf(delta, 0.05), 10.0)
		if _vista is Estampilla:
			(_vista as Estampilla).inclinacion = _inc
		elif _vista is Objeto:
			(_vista as Objeto).inclinacion = _inc
		_vista.queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.05, 0.04, 0.86))   # el mosaico, oscurecido atrás
		var t := _tarjeta
		var clip_p := Vector2(t.position.x + t.size.x * 0.5 - 7.0, t.position.y - 9.0)
		var atras := Estilo.objeto("clip_atras")
		if atras:
			draw_texture_rect(atras, Rect2(clip_p, Vector2(14, 38)), false)
		Dibujo.caja(self, Rect2(t.position + Vector2(2, 3), t.size), Color(0, 0, 0, 0.35), 2.0)
		Dibujo.caja(self, t, Color("f1e8cf"), 2.0)
		var g2 := Estilo.grano_papel()
		if g2:
			draw_texture_rect(g2, t.grow(-1), true, Color(1, 1, 1, 0.5))
		var frente := Estilo.objeto("clip_frente")
		if frente:
			draw_texture_rect(frente, Rect2(clip_p + Vector2(0.8, 1.3), Vector2(14, 38)), false, Color(0, 0, 0, 0.3))
			draw_texture_rect(frente, Rect2(clip_p, Vector2(14, 38)), false)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_LEFT and not _tarjeta.has_point(ev.position) and not _zona.has_point(ev.position):
				cerrar.emit()   # clic en lo oscuro: de vuelta al mosaico
			accept_event()

	## Esc, clic derecho y las flechas, mientras el detalle está abierto: no le llegan al resto del escritorio.
	func _input(ev: InputEvent) -> void:
		if not visible:
			return
		if ev.is_action_pressed("ui_cancel") or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT):
			cerrar.emit()
			get_viewport().set_input_as_handled()
		elif ev.is_action_pressed("ui_left"):
			_mover(-1)
			get_viewport().set_input_as_handled()
		elif ev.is_action_pressed("ui_right"):
			_mover(1)
			get_viewport().set_input_as_handled()


## El dibujo de cada recuerdo: su arte pintado (`art/recuerdos/<id>.png`, ver `ARTE`).
class Objeto extends Control:
	var id := ""
	var inclinacion := Vector2.ZERO   # solo en el detalle: hacia dónde mira el cursor

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # el arte es grande y se achica mucho

	func _draw() -> void:
		var arte: Texture2D = ARTE.get(id)
		if arte != null:   # (18-oct) el arte nuevo: entero, sin estirar, centrado, con su inclinación en el detalle
			var s := minf(size.x / arte.get_width(), size.y / arte.get_height()) * 0.94 * float(ESCALA.get(id, 1.0))
			var ta := Vector2(arte.get_width(), arte.get_height()) * s
			Cromo.textura(self, arte, Rect2((size - ta) / 2.0, ta), Vector2.ZERO if id in SIN_INCLINAR else inclinacion, Vector2(1.2, 1.8),
				clampf(ta.x * 0.016, 1.6, 4.0) if id == "carnet_tito" else 0.0)   # (26-oct) el carnet tiene su canto: un cartón, no un papel
			return
