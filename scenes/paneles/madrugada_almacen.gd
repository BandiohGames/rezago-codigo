extends Control
## MADRUGADA + ALMACÉN, en una sola pantalla (antes eran dos ventanas seguidas, la tienda obligatoria
## y una lista con botones). Pedido de Esteban: aprovechar el espacio, que la tienda no sea obligatoria, que
## se vea sofisticado (nada de rectángulo blanco con marco) y un toque más «arcade»: cada gesto responde.
##
##   · A la izquierda, la BOLETA de la noche: una tira de papel con el corte dentado. Los renglones entran
##     de a uno (tecla; moneda en los aciertos; sello en el total) y al final cae el timbre TURNO CERRADO.
##     Un clic sobre el papel la termina de golpe.
##   · A la derecha, el ALMACÉN DONDE LA NENA: su letrero, su papelito (lo que dice), el mostrador de madera
##     con la mercadería encima y su etiqueta de cartón con el precio. Pasar el ratón la levanta y la Nena
##     cuenta qué es; un clic la compra: vuela a la bolsa, suenan las monedas y el monedero cuenta hacia abajo.
##   · Abajo, IRSE A LA PENSIÓN (la noche siguiente). Comprar es opcional; si falta lo de la casa y alcanza,
##     la Nena pregunta una vez.
## Misma interfaz que PanelModal (`cerrado`, `salir()`), así el escritorio la cierra con Esc y la reabre.

signal cerrado
signal siguiente_noche
signal ver_final
## Algo cambió la plata o lo comprado (comprar, pagar el fiado): el escritorio guarda la partida.
signal compro

const BASE := Vector2(640, 360)
const Estilo := preload("res://scenes/componentes/estilo.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")
const Madrugada := preload("res://scenes/paneles/madrugada.gd")
const Almacen := preload("res://scenes/paneles/almacen.gd")
const Hud := preload("res://scenes/componentes/hud.gd")

const C_TINTA := Color("1c3d6e")
const C_NENA := Color("5a2e14")
const PAPEL_BOLETA := Color("f2ead2")
const C_PLATA := Color("1f5a34")      # tu plata: verde billete (los precios van en negro a plumón)

var espera := 0.25          # el escritorio la alarga tras el "05:30"
var _saliendo := false
var _avisada := false
var _hay_siguiente := false
var _noche := 1

var _fondo: Control
var _boleta: Control
var _renglones: VBoxContainer
var _scroll: ScrollContainer
var _timbre: Label
var _tw_boleta: Tween
var _nena: RichTextLabel
var _monedero: Label
var _pesos_vistos := 0
var _mercaderia: Array = []
var _btn_seguir: PlacaSalida
var _fecha_siguiente := ""
var _papelito: Control
var _cuaderno: Button


func _init(resumen: Dictionary, noche: int, bolsillo: int, hay_siguiente: bool) -> void:
	_noche = noche
	_hay_siguiente = hay_siguiente
	_pesos_vistos = bolsillo
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_fondo = Fondo.new()
	_fondo.tienda = hay_siguiente
	_fondo.size = BASE
	add_child(_fondo)

	# --- la boleta (izquierda)
	_boleta = Boleta.new()
	_boleta.position = Vector2(16, 12)
	_boleta.size = Vector2(262, 334)
	if not hay_siguiente:   # (D10, playtest 14-oct) sin almacén: la boleta de siempre (no gigante) y, al lado, Tito
		_boleta.position.x = 44.0
	_boleta.rotation = -0.012
	_boleta.gui_input.connect(_clic_boleta)
	add_child(_boleta)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.position = Vector2(16, 40)   # arriba queda el membrete y el lugar del timbre
	_scroll.size = _boleta.size - Vector2(32, 54)
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	Estilo.barra_laton(_scroll)
	_boleta.add_child(_scroll)
	_renglones = VBoxContainer.new()
	_renglones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_renglones.add_theme_constant_override("separation", 1)
	var aire := MarginContainer.new()   # (Esteban: la barra no toque el texto): aire a la derecha para la barra
	aire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aire.add_theme_constant_override("margin_right", 12)
	aire.mouse_filter = Control.MOUSE_FILTER_PASS
	aire.add_child(_renglones)
	_scroll.add_child(aire)
	_llenar_boleta(resumen, bolsillo)

	if hay_siguiente:
		_armar_almacen(noche + 1)
	else:
		_despedida_tito()
		var v := BotonObjeto.new()
		v.text = tr("VER LA MAÑANA SIGUIENTE")
		v.position = Vector2(DESPEDIDA_X + Recados.Recado.ANCHO / 2.0 - 110.0, 318)
		v.size = Vector2(220, 22)
		v.pressed.connect(func(): ver_final.emit())
		add_child(v)

	# (19-oct, revisión de la tienda) sin la ✕ de «volver a la mesa»: con la noche cerrada no queda nada que hacer
	# ahí, y competía con IR A DORMIR. Una sola salida; Esc abre el menú (y al cerrarlo, se vuelve aquí)


# ------------------------------------------------------------------ la boleta: un resumen, no una carta
# (Esteban: "Para mañana" era demasiado texto, "latero", confuso, todo encima). Lo aprendido de otros
# juegos (Papers, Please / Balatro / Obra Dinn): un libro de cuentas corto; cada aporte con su origen a la
# vista (la carta y a quién iba), el estado en color y con palabra (no solo color), los extras como
# etiquetas chicas, la consecuencia en UNA línea bajo su carta (un clic la despliega entera) y el total
# que cuenta al final.

const ESTADOS := {
	"bien": ["BIEN", Color("2c5a2a")], "error": ["ERROR", Color("a01818")], "casi": ["CASA BIEN, TIMBRE NO", Color("a8601a")],   # i18n
	"retenida": ["NO ENTREGADA", Color("a01818")], "archivada": ["ARCHIVADA", Color("5a4e3a")],   # i18n
	"vuelve": ["VUELVE MAÑANA", Color("2f4f93")],   # i18n
}

var _lbl_bolsillo: Label
const COLUMNA_PLATA := 50.0   # la plata de cada renglón, siempre en la misma columna (alineada a la derecha)
var _bolsillo_desde := 0
var _bolsillo_final := 0


func _llenar_boleta(resumen: Dictionary, bolsillo: int) -> void:
	var titulo := _texto(tr("MADRUGADA DEL %s") % Datos.fecha_texto(_noche, true, true).to_upper(), Estilo.F_MAQUINA, 10, C_TINTA)
	_bloque(titulo, "tecla")
	_bloque(_seccion(tr("DETALLE DE CORRESPONDENCIA   (clic: leer la nota entera)")), "")   # (auditoría): que se sepa que se despliega
	var notas := {}
	for n in resumen.get("notas_manana", []):
		notas[str(n.get("carta", ""))] = str(n.get("texto", ""))
	var por_cartas := 0
	for x in resumen["lineas"]:
		por_cartas += int(x["pago"])
		_bloque(_fila_carta(x, notas.get(x["carta"], "")), _sonido_de(x))
	# (Esteban: más formal, como un documento de Correos de Chile; abonos en verde con +, cargos en rojo)
	_bloque(_seccion(tr("LIQUIDACIÓN DEL TURNO")), "")
	var gastos_total := 0
	_bloque(_fila_plata(tr("Remuneración base del turno"), int(resumen["sueldo_base"]), 9, true), "tecla")
	_bloque(_fila_plata(tr("Asignación por piezas despachadas (%d)") % resumen["lineas"].size(), por_cartas, 9, true), "tecla")
	var saco: Dictionary = resumen.get("saco", {})
	if int(saco.get("sobres", 0)) > 0:   # el saco de la noche: los sobres comunes puestos en su casillero
		_bloque(_fila_plata(tr("Clasificación del saco (%d/%d)") % [int(saco["aciertos"]), int(saco["sobres"])],
			int(saco["pago"]), 9, true), "tecla")
	for g in resumen.get("gastos", []):
		gastos_total += int(g["cuanto"])
		_bloque(_fila_plata(tr(str(g["que"])), -int(g["cuanto"]), 9, true), "tecla")
	var raya := ColorRect.new()
	raya.color = Color(0.11, 0.24, 0.43, 0.5)
	raya.custom_minimum_size = Vector2(0, 1)
	_bloque(raya, "")
	var total := _fila_plata(tr("SALDO LÍQUIDO"), bolsillo, 12)
	_lbl_bolsillo = total.get_child(1)
	_bolsillo_final = bolsillo
	_bolsillo_desde = bolsillo - int(resumen["pago"]) + gastos_total
	_bloque(total, "bolsillo")
	if bolsillo < 0:
		_bloque(_texto(tr("No alcanzó: Tito te fió la diferencia."), Estilo.F_MANO, 11, Color("a01818")), "")
	if _hay_siguiente:   # (Esteban: «que se vea lo que compro y pueda arrepentirme»)
		_compras = VBoxContainer.new()
		_compras.add_theme_constant_override("separation", 1)
		_bloque(_compras, "")
		_pintar_compras()


func _bloque(n: Control, sonido: String) -> void:
	n.set_meta("sonido", sonido)
	_renglones.add_child(n)


func _texto(t: String, fuente: String, tam: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", color)
	Estilo.poner_fuente(l, fuente, tam)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l


func _seccion(t: String) -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 7)
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_child(_texto(t, Estilo.F_MAQUINA, 7, Color(0.11, 0.24, 0.43, 0.55)))
	return m


func _estado_de(x: Dictionary) -> String:
	if x.get("vuelve", false):
		return "vuelve"
	if x.get("casi", false):
		return "casi"
	if x.get("retenida", false):
		return "retenida"
	if x.get("archivada", false):
		return "archivada"
	return "bien" if x["correcta"] else "error"


func _sonido_de(x: Dictionary) -> String:
	match _estado_de(x):
		"bien":
			return "moneda"
		"error", "retenida":
			return "goma_down"
	return "tecla"


## Una carta: «1 · BIEN · Teresa Quiroz ........ $ 1.300», sus extras en chico y, abajo, lo que pasó
## después en una línea escrita a mano (un clic la despliega).
func _fila_carta(x: Dictionary, nota: String) -> Control:
	var c := Juego.carta(x["carta"])
	var para := str(c.get("sobre", {}).get("frente", "")).get_slice("/", 0).strip_edges()
	var est: Array = ESTADOS[_estado_de(x)]
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 0)
	caja.mouse_filter = Control.MOUSE_FILTER_PASS
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 5)
	fila.mouse_filter = Control.MOUSE_FILTER_PASS
	caja.add_child(fila)
	var num := _texto("%d" % int(x["numero"]), Estilo.F_MAQUINA, 9, Color(0.11, 0.24, 0.43, 0.6))
	num.autowrap_mode = TextServer.AUTOWRAP_OFF
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	fila.add_child(num)
	var chip := _texto(tr(est[0]), Estilo.F_MAQUINA, 7, est[1])
	chip.autowrap_mode = TextServer.AUTOWRAP_OFF
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(est[1], 0.08)
	sb.border_color = Color(est[1], 0.7)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	chip.add_theme_stylebox_override("normal", sb)
	chip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	fila.add_child(chip)
	# (Esteban: «el apodo de la Gladys sale cortado y no se puede leer de ninguna manera»): el nombre entero, en dos
	# líneas si hace falta, y la plata en su columna fija a la derecha
	var nombre := _texto(para, Estilo.F_MAQUINA, 9, C_TINTA)
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nombre.custom_minimum_size.x = 60.0
	nombre.add_theme_constant_override("line_spacing", -2)
	fila.add_child(nombre)
	var monto := _texto(Madrugada.pesos(int(x["pago"])), Estilo.F_MAQUINA, 9, C_TINTA if int(x["pago"]) >= 0 else Color("a01818"))
	monto.autowrap_mode = TextServer.AUTOWRAP_OFF
	monto.custom_minimum_size.x = COLUMNA_PLATA
	monto.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	monto.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	fila.add_child(monto)
	var extras: Array = []
	var con_propina: bool = x["correcta"] and not x.get("archivada", false) and not x.get("ayudada", false) and not x.get("devuelta", false) \
		and str(x.get("hilo", "")) in Juego.tuning.get("hilos_con_propina", [])
	if con_propina:
		extras.append(tr("+ propina %s") % Madrugada.pesos(int(Juego.tuning.get("propina", 0))))
	if x.get("fundamentada", false) and x["correcta"]:
		extras.append(tr("+ bien fundamentada %s") % Madrugada.pesos(int(Juego.tuning.get("bonus_fundamento", 0))))
	elif x.get("medio", false):   # una sola razón bien puesta: medio bono
		extras.append(tr("+ un hilo bien puesto %s") % Madrugada.pesos(int(Juego.tuning.get("bonus_fundamento", 0)) / 2))
	elif x.get("fundamentada", false):   # el seguro: te equivocaste, pero con razones; Correos no descuenta
		extras.append(tr("fundamentada: sin descuento"))
	if x.get("ayudada", false):
		extras.append(tr("con ayuda de Tito"))
	if str(x.get("estampilla", "")) != "":   # perfecta: su estampilla, al álbum
		extras.append(tr("✉ su estampilla, al álbum"))
	if x.get("devuelta", false):
		extras.append(tr("devuelta: segunda vuelta, paga la mitad"))
	if not extras.is_empty():
		var e := _texto("    " + "   ".join(extras), Estilo.F_MAQUINA, 7, Color(0.17, 0.35, 0.16, 0.85))
		caja.add_child(e)
	if nota != "" and not _titular(nota).ends_with("…"):   # (Esteban: «al abrirla solo agrega un punto»): cabe entera
		var corta := _texto("    " + nota, Estilo.F_MANO, 10, Color(0.26, 0.2, 0.12, 0.9))
		corta.add_theme_constant_override("line_spacing", -6)
		corta.custom_minimum_size = Vector2(_scroll.size.x - 30.0, 0) if _scroll else Vector2.ZERO
		caja.add_child(corta)
	elif nota != "":
		var l := _texto("", Estilo.F_MANO, 10, Color(0.26, 0.2, 0.12, 0.9))
		l.set_meta("completa", nota)
		l.set_meta("abierta", false)
		l.add_theme_constant_override("line_spacing", -6)   # la letra a mano trae mucho aire entre renglones
		_pintar_nota(l)
		caja.add_child(l)
		# toda la carta es el blanco del clic (no una línea de un pixel)
		caja.mouse_filter = Control.MOUSE_FILTER_STOP
		caja.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		caja.gui_input.connect(_abrir_nota.bind(l))
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 3)
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_child(caja)
	return m


## La primera frase de una consecuencia: hasta los dos puntos o el primer punto ("Teresa deja una docena
## de huevos"), sin comillas sueltas.
static func _titular(t: String) -> String:
	var corte := t.length()
	for sep in [":", ". ", "—"]:
		var i := t.find(sep)
		if i > 8 and i < corte:
			corte = i
	return t.substr(0, corte).strip_edges().trim_suffix(".") + ("…" if corte < t.length() else "")


func _abrir_nota(ev: InputEvent, l: Label) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		l.set_meta("abierta", not l.get_meta("abierta"))
		_pintar_nota(l)
		Audio.play("papel_tap", -6.0, 0.1)
		accept_event()


## Cerrada: «› Teresa deja una docena de huevos…» en una línea. Abierta: «⌄» y el texto entero, que se
## acomoda al ancho de la boleta.
func _pintar_nota(l: Label) -> void:
	var abierta: bool = l.get_meta("abierta")
	var t: String = l.get_meta("completa")
	l.text = ("⌄  " + t) if abierta else ("›  " + _titular(t))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if abierta else TextServer.AUTOWRAP_OFF
	l.clip_text = not abierta
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if abierta else TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size = Vector2(_scroll.size.x - 30.0, 0) if _scroll else Vector2.ZERO
	l.mouse_filter = Control.MOUSE_FILTER_PASS


## Un renglón de la liquidación. `con_signo`: abono en verde con «+», cargo en rojo con «−» (el saldo, sin signo).
func _fila_plata(que: String, cuanto: int, tam: int = 9, con_signo: bool = false) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	var a := _texto(que, Estilo.F_MAQUINA, tam, C_TINTA)   # (entero: en dos líneas si no cabe, nada de «…»)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.custom_minimum_size.x = 60.0
	a.add_theme_constant_override("line_spacing", -2)
	h.add_child(a)
	var monto := Madrugada.pesos(absi(cuanto))
	var color := C_TINTA if cuanto >= 0 else Color("8a2a1a")
	if con_signo:
		monto = ("+ " if cuanto >= 0 else "− ") + monto
		color = Color("2c6a2a") if cuanto >= 0 else Color("a01818")
	elif cuanto < 0:
		monto = "− " + monto
	var b := _texto(monto, Estilo.F_MAQUINA, tam, color)
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.custom_minimum_size.x = COLUMNA_PLATA
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.size_flags_vertical = Control.SIZE_SHRINK_END   # (con el texto en dos líneas, la plata va en la de abajo)
	h.add_child(b)
	return h


# ------------------------------------------------------------------ el almacén

func _armar_almacen(noche_siguiente: int) -> void:
	# (Esteban: el fondo "simple y plano", todo "flotando"): la tienda es una pintura (la pared con la
	# estantería, el mostrador claro y barnizado, el frente del mueble; ver `Fondo`). El letrero va colgado de
	# la cornisa del mueble; el papelito, clavado en el fondo de la estantería; lo demás, APOYADO en el mostrador.
	var letrero := Letrero.new()
	letrero.position = Vector2(364, 1)
	letrero.size = Vector2(228, 46)
	letrero.scale = Vector2.ONE * 0.84   # (revisión de la tienda: que lo importante sean las compras) un poco más chico
	letrero.position += letrero.size * 0.08
	add_child(letrero)

	# el papelito de la Nena: lo que dice (saludo, qué es cada cosa, cuando compras, cuando no alcanza)
	# clavado al canto de la repisa de arriba (y = 66 en la pintura), colgando delante de la mercadería; con la
	# luz de la tienda (no el blanco del escritorio). Debajo, las notas viejas.
	var luz_tienda := Color(0.94, 0.89, 0.8)
	var pila := Pila.new()
	pila.modulate = luz_tienda
	add_child(pila)
	var nota := Papelito.new()
	_papelito = nota
	nota.pila = pila
	nota.position = Vector2(306, 59)
	nota.size = Vector2(240, 90)
	nota.rotation = 0.012
	nota.self_modulate = luz_tienda
	add_child(nota)
	# lo que dice la Nena, y cuando se pasa por un producto, su ficha: NOMBRE (negrita), precio y para cuándo, y
	# qué hace (una tarjeta clara: lo híbrido de research_notes/tienda_que_se_vea_bien.md)
	_nena = RichTextLabel.new()
	_nena.bbcode_enabled = true
	_nena.scroll_active = false
	_nena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nena.position = Vector2(17, 12)
	_nena.size = nota.size - Vector2(28, 17)
	_nena.add_theme_color_override("default_color", C_NENA)
	_nena.add_theme_constant_override("line_separation", -4)
	Estilo.poner_fuente(_nena, Estilo.F_MANO, 11)
	nota.add_child(_nena)
	_decir(_saludo())
	var ch := Chinche.new()   # encima de las hojas: la mueve el papelito
	nota.chinche = ch
	add_child(ch)

	# sobre el mostrador: atrás la mercadería con su letrerito de precio delante; adelante (lo más cerca) lo
	# del cliente: la billetera y el cuaderno del fiado. Lo comprado se queda donde estaba, en blanco y negro y
	# con el timbre COMPRADO (fuera el canasto, que no convencía).
	var prods: Array = Juego.productos_en_venta(noche_siguiente)
	var ancho := 328.0 / maxf(prods.size(), 1)   # (revisión de la tienda: los cartones casi se tocaban) todo el mostrador
	for i in prods.size():
		var p: Dictionary = prods[i]
		var m := Mercaderia.new()
		m.producto = p
		m.position = Vector2(300 + i * ancho, 186)
		m.size = Vector2(ancho, 66)
		m.pressed.connect(_comprar.bind(m))
		m.mouse_entered.connect(_mostrar.bind(p))
		m.mouse_entered.connect(_iluminar.bind(m))
		m.mouse_exited.connect(func():
			_decir(_saludo())
			_iluminar(null))
		add_child(m)
		_mercaderia.append(m)

	# el monedero (lo que queda) y el cuaderno del fiado
	var monedero := Billetera.new()
	monedero.position = Vector2(300, 252)
	monedero.size = Vector2(150, 50)
	add_child(monedero)
	_monedero = Label.new()
	_monedero.position = Vector2(56, 12)
	_monedero.size = Vector2(76, 18)
	_monedero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_monedero.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# TU plata se distingue de los precios (que van a plumón): verde billete, letra de
	# máquina gruesa; cambia en vivo al comprar (la boleta no: es lo que dejó la noche)
	_monedero.add_theme_color_override("font_color", C_PLATA)
	_monedero.add_theme_color_override("font_outline_color", Color(C_PLATA, 0.55))
	_monedero.add_theme_constant_override("outline_size", 1)
	Estilo.poner_fuente(_monedero, Estilo.F_MAQUINA, 14)
	_monedero.pivot_offset = _monedero.size / 2.0
	monedero.add_child(_monedero)
	_pintar_pesos(Juego.pesos)
	if Juego.fiado > 0:
		_cuaderno = Cuaderno.new()
		_cuaderno.monto = Juego.fiado
		_cuaderno.text = tr("PAGAR FIADO")
		_cuaderno.position = Vector2(500, 256)   # (abajo del cartón de precios, que creció)
		_cuaderno.size = Vector2(100, 48)
		_cuaderno.rotation = -0.05
		_cuaderno.pressed.connect(_pagar_fiado)
		_cuaderno.mouse_entered.connect(func(): if not _cuaderno.pagado: _decir("Lo del adelanto lo tengo anotado, mijo. Si quiere me lo paga ahora; si no, se lo cobro a la vuelta.", true))
		add_child(_cuaderno)

	_fecha_siguiente = Datos.fecha_texto(noche_siguiente, false, true)
	# irse: una placa de madera atornillada al frente del mostrador, con letras doradas (era un
	# rectángulo amarillo con "A LA PENSIÓN · vuelve el viernes 5 de julio", largo y sin mucho sentido)
	_btn_seguir = PlacaSalida.new()
	_btn_seguir.text = tr("IR A DORMIR")
	_btn_seguir.abajo = tr("vuelves el %s") % Datos.fecha_breve(noche_siguiente).to_lower()
	_btn_seguir.position = Vector2(394, 314)
	_btn_seguir.size = Vector2(170, 38)
	_btn_seguir.pressed.connect(_salir)
	add_child(_btn_seguir)
	_repintar()


## (19-oct, revisión de la tienda) Lo que se está mirando brilla con el halo del resto del juego (sigue su silueta):
## así se relaciona el producto con su ficha.
var _halo: Control
var _halo_tw: Tween

func _iluminar(m: Control) -> void:
	if _halo == null:
		_halo = Halo.new()
		_halo.margen = 9.0
		_halo.visible = false
		add_child(_halo)
	if _halo_tw:
		_halo_tw.kill()
	if m == null:
		_halo_tw = create_tween()
		_halo_tw.tween_property(_halo, "fuerza", 0.0, 0.15)
		_halo_tw.tween_callback(func(): _halo.visible = false)
		return
	move_child(_halo, -1)
	_halo.formas = m.silueta_global
	var r: Rect2 = (m.silueta_global()[0] as Dictionary).get("en", Rect2(Vector2.ZERO, m.size))
	_halo.rodear(Rect2(m.position + r.position - Vector2(0, 8), r.size + Vector2(0, 8)))
	_halo.visible = true
	_halo.fuerza = 0.0
	_halo_tw = create_tween()
	_halo_tw.tween_property(_halo, "fuerza", 1.0, 0.2)


func _saludo() -> String:
	return str(Datos.almacen.get("nena", ""))


## Lo que dice la Nena. Con `clavar`, el papelito se vuelve a prender: la chinche sale, el papel se mueve,
## cambia el texto y la chinche entra de nuevo con un golpecito (se aplasta y rebota).
func _decir(t: String, clavar: bool = false, bbcode: bool = false) -> void:
	if not bbcode:
		t = t.replace("[", "[lb]")
	if _nena == null or _nena.text == t:
		return
	if clavar and _papelito:
		(_papelito as Papelito).reclavar(func(): _poner_texto(t))
	else:
		_poner_texto(t)


## (Esteban: el texto del pan se salía del papel) El papel del cuaderno crece hacia abajo lo que pida lo que dice
## la Nena (cuelga delante de la repisa; no llega a tapar la mercadería).
const NOTA_ALTO := Vector2(90.0, 124.0)   # mínimo y máximo

func _poner_texto(t: String) -> void:
	_nena.text = t
	if _papelito == null:
		return
	_nena.size = Vector2(_papelito.size.x - 28.0, 400.0)   # (para medir sin que corte)
	var alto := clampf(_nena.get_content_height() + 22.0, NOTA_ALTO.x, NOTA_ALTO.y)
	_papelito.size.y = alto
	_nena.size = _papelito.size - Vector2(28, 17)
	_papelito.queue_redraw()


## (19-oct, revisión de la tienda) La ficha de un producto, en el papelito: el NOMBRE; cuánto vale y para cuándo; QUÉ HACE
## en una línea corta (`efecto_texto`, a mano y en verde: en letra de máquina, partida en dos renglones, se montaba con
## la separación de la letra a mano); lo que dice la Nena (`desc`); y al pie, qué hace un clic ahora: comprar, devolver
## o cuánto falta (antes no se sabía si el clic compraba o solo mostraba). El espacio a mano del final le da al
## renglón de máquina el alto de uno a mano (si no, la separación negativa lo montaba sobre el de arriba).
func _mostrar(p: Dictionary) -> void:
	var cuando := tr("para la casa") if p.get("necesidad", false) else (tr("un regalo") if p.get("regalo", false) else (tr("para siempre") if p["tipo"] == "siempre" else tr("para el próximo turno")))
	var precio := int(p["precio"])
	var falta := precio - Juego.pesos
	var accion := "[color=#2c5a2a]%s[/color]" % (tr("Clic: comprar · %s") % Hud.formato_pesos(precio))
	if Juego.comprado(p["id"]):
		accion = "[color=#2f4f93]%s[/color]" % tr("Ya lo lleva · clic: devolverlo")
	elif falta > 0:
		accion = "[color=#a01818]%s[/color]" % (tr("No le alcanza: le faltan %s") % Hud.formato_pesos(falta))
	var nombre := str(p["nombre"]).replace("[", "[lb]").to_upper()
	var precio_col := "#a01818" if falta > 0 and not Juego.comprado(p["id"]) else "#1a1008"
	var f := Estilo.F_MAQUINA
	_decir("[font=%s][font_size=10][color=#1a1008]%s[/color][/font_size][/font]\n" % [f, nombre]
		+ "[font=%s][font_size=8][color=%s]%s[/color] · %s[/font_size][/font]\n" % [f, precio_col, Hud.formato_pesos(precio), cuando]
		+ "[color=#2c4a1a][font_size=10]%s[/font_size][/color]\n" % str(p.get("efecto_texto", "")).replace("[", "[lb]")
		+ str(p["desc"]).replace("[", "[lb]") + "\n"
		+ "[font=%s][font_size=8]%s[/font_size][/font][font_size=11] [/font_size]" % [f, accion], true, true)


func _comprar(m: Mercaderia) -> void:
	var id := str(m.producto["id"])
	var antes := Juego.pesos
	if Juego.comprado(id):   # (Esteban: «no hay vuelta atrás una vez clickeado»): otro clic lo devuelve
		_devolver(id)
		return
	if not Juego.comprar(id):
		Audio.play("negar", -4.0, 0.0)
		m.sacudir()
		_decir(tr("No le alcanza, mijo. Otro día."))
		return
	SessionLog.log_event("COMPRA", "%s · quedan %d" % [id, Juego.pesos])
	Audio.play("moneda", -3.0, 0.08)
	_decir([tr("Ahí va, mijo."), tr("Buena elección."), tr("Se lo dejo apartado."), tr("Que le aproveche.")][randi() % 4], true)
	# se queda en el mostrador: da un saltito, se apaga a blanco y negro y le cae el timbre COMPRADO
	m.comprar_anim()
	_contar(antes, Juego.pesos)
	_repintar()
	_pintar_compras()
	_mostrar_compra(id)
	compro.emit()


var _compras: VBoxContainer = null
var _filas_compra: Dictionary = {}   # id -> su renglón al pie de la boleta


## (Esteban: «la compra pasa muy desapercibida»): la boleta baja hasta el renglón nuevo y se le nota la tinta.
func _mostrar_compra(id: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _scroll == null or not _filas_compra.has(id) or not is_instance_valid(_filas_compra[id]):
		return
	var bar := _scroll.get_v_scroll_bar()
	var hasta := int(maxf(bar.max_value - bar.page, 0.0))
	create_tween().tween_property(_scroll, "scroll_vertical", hasta, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var fila: Control = _filas_compra[id]
	fila.modulate = Color(1.0, 0.55, 0.45)
	var tw := fila.create_tween()
	tw.tween_interval(0.35)
	tw.tween_callback(Audio.play.bind("tecla", -8.0, 0.12))
	tw.tween_property(fila, "modulate", Color.WHITE, 0.9).set_trans(Tween.TRANS_SINE)


## Devolver algo que se compró esta madrugada: la Nena lo recibe y devuelve la plata.
func _devolver(id: String) -> void:
	var antes := Juego.pesos
	if not Juego.devolver_compra(id):
		return
	SessionLog.log_event("DEVOLUCION", "%s · quedan %d" % [id, Juego.pesos])
	Audio.play("moneda", -6.0, 0.08)
	_decir([tr("Ya, mijo, se lo guardo pa' otro día."), tr("No hay problema. Aquí tiene su plata."), tr("Cambió de idea, ¿ah? Tome.")][randi() % 3], true)
	_contar(antes, Juego.pesos)
	_repintar()
	_pintar_compras()
	compro.emit()


## Las compras de esta madrugada, al pie de la boleta, cada una con su ✕ para devolverla.
func _pintar_compras() -> void:
	if _compras == null:
		return
	for c in _compras.get_children():
		c.queue_free()
	_filas_compra.clear()
	var ids: Array = Juego.compras_de_hoy()
	if ids.is_empty():
		return
	_compras.add_child(_seccion(tr("COMPRAS EN EL ALMACÉN   (✕: devolver)")))
	for id in ids:
		var p := Juego.producto(id)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		var a := _texto(str(p.get("nombre", id)), Estilo.F_MAQUINA, 8, C_TINTA)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.custom_minimum_size.x = 60.0
		a.add_theme_constant_override("line_spacing", -2)
		h.add_child(a)
		var b := _texto("− " + Madrugada.pesos(int(p.get("precio", 0))), Estilo.F_MAQUINA, 8, Color("a01818"))
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.custom_minimum_size.x = COLUMNA_PLATA
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(b)
		var x := Button.new()   # (antes un ✕ de 6 px: costaba atinarle) un blanco generoso, y al pasar se dice qué hace
		x.text = "✕"
		x.flat = true
		x.custom_minimum_size = Vector2(16, 13)
		x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		x.focus_mode = Control.FOCUS_NONE
		x.add_theme_color_override("font_color", Color("a01818"))
		x.add_theme_color_override("font_hover_color", Color("e04040"))
		x.add_theme_color_override("font_pressed_color", Color("e04040"))
		Estilo.poner_fuente(x, Estilo.F_MAQUINA, 9)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.63, 0.09, 0.09, 0.12)
		sb.set_corner_radius_all(2)
		x.add_theme_stylebox_override("hover", sb)
		x.add_theme_stylebox_override("pressed", sb)
		x.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		x.mouse_entered.connect(func():
			a.add_theme_color_override("font_color", Color("a01818"))
			_decir(tr("¿Me lo devuelve, mijo? Un clic en la ✕ y le paso la plata de vuelta (%s).") % Hud.formato_pesos(int(p.get("precio", 0))), true))
		x.mouse_exited.connect(func():
			a.add_theme_color_override("font_color", C_TINTA)
			_decir(_saludo()))
		x.pressed.connect(_devolver.bind(id))
		h.add_child(x)
		_compras.add_child(h)
		_filas_compra[id] = h
	# (revisión de la tienda) lo que queda después de comprar: lo mismo que la billetera, para que cuadre a la vista
	var queda := _fila_plata(tr("TE QUEDA"), Juego.pesos, 10)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 3)
	m.add_theme_constant_override("margin_right", 20)   # (bajo la columna de la plata de las compras, no de la ✕)
	m.add_child(queda)
	_compras.add_child(m)


## El monedero cuenta hacia abajo, con un tic por paso (como la caja registradora).
func _contar(desde: int, hasta: int) -> void:
	if _monedero and desde != hasta:
		var gasto := Label.new()   # lo gastado sale del papelito, sube y se apaga
		gasto.text = ("−" if hasta < desde else "+") + Hud.formato_pesos(absi(desde - hasta))
		gasto.add_theme_color_override("font_color", Color("a01818") if hasta < desde else C_PLATA)
		Estilo.poner_fuente(gasto, Estilo.F_MAQUINA, 11)
		gasto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gasto.position = _monedero.global_position - global_position + Vector2(_monedero.size.x - 6, -4)
		add_child(gasto)
		var tg := create_tween().set_parallel(true)
		tg.tween_property(gasto, "position:y", gasto.position.y - 18.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tg.tween_property(gasto, "modulate:a", 0.0, 0.35).set_delay(0.35)
		tg.chain().tween_callback(gasto.queue_free)
		_monedero.scale = Vector2(1.18, 1.18)   # el monto late
		create_tween().tween_property(_monedero, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tw := create_tween()
	tw.tween_method(func(v: float):
		var n := int(round(v))
		if n / 100 != _pesos_vistos / 100:
			Audio.play("clic", -14.0, 0.2)
		_pintar_pesos(n), float(desde), float(hasta), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _pintar_pesos(n: int) -> void:
	_pesos_vistos = n
	if _monedero:
		_monedero.text = Hud.formato_pesos(n)
		_monedero.add_theme_color_override("font_color", Color("a01818") if n < 0 else C_PLATA)


func _repintar() -> void:
	for m in _mercaderia:
		var p: Dictionary = m.producto
		m.vendido = Juego.comprado(p["id"])
		m.caro = not m.vendido and Juego.pesos < int(p["precio"])
		m.text = tr("COMPRADO") if m.vendido else (tr("FALTA PLATA") if m.caro else tr("COMPRAR"))
		m.tooltip_text = ""   # (revisión de la tienda: el aviso negro rompía la estética; la ficha ya lo dice)
		m._sincronizar()
		m.queue_redraw()


## Pagarle a la Nena lo del cuaderno, ahora (si alcanza).
func _pagar_fiado() -> void:
	if _cuaderno == null or _cuaderno.pagado:
		return
	var antes := Juego.pesos
	if not Juego.pagar_fiado():
		Audio.play("negar", -4.0, 0.0)
		_cuaderno.sacudir()
		_decir(tr("No se preocupe, mijo: se lo cobro a la vuelta."), true)
		return
	SessionLog.log_event("FIADO_PAGADO", "quedan %d" % Juego.pesos)
	Audio.play("moneda", -3.0, 0.05)
	Audio.play("papel_tap", -4.0, 0.1)
	_cuaderno.pagado = true
	_cuaderno.queue_redraw()
	compro.emit()
	_decir(tr("Cuentas claras, conservan la amistad. Gracias, mijo."), true)
	_contar(antes, Juego.pesos)
	_repintar()


## Irse: si falta algo de la casa (y alcanza para comprarlo), la Nena pregunta una vez.
func _salir() -> void:
	var falta := Juego.necesidades().any(func(p): return not Juego.comprado(p["id"]) and Juego.pesos >= int(p["precio"]))
	if falta and not _avisada:
		_avisada = true
		_decir(str(Datos.almacen.get("nena_falta", "")))
		_btn_seguir.text = tr("IRSE IGUAL")
		_btn_seguir.queue_redraw()
		_btn_seguir.sacudir()
		Audio.play("negar", -6.0, 0.0)
		return
	siguiente_noche.emit()


# ------------------------------------------------------------------ la boleta, renglón a renglón

func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # (Esteban: «el papel con la textura bugeada») el grano de los papeles, en mosaico
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	if Ajustes.texto_de_golpe:
		_bajar_manga()
		_timbrar(false)
		return
	for r in _renglones.get_children():
		r.modulate.a = 0.0
	_boleta_y = _boleta.position.y
	_boleta.position.y = BASE.y + 20.0   # (todavía no llega: espera a que termine el «05:30»)
	if espera >= 0.0:
		get_tree().create_timer(espera).timeout.connect(empezar)


var _boleta_y := 0.0
var _empezada := false


## (Esteban: «que la boleta tenga una animación al llegar y luego la info bajando, escribiéndose, más rápido»):
## la boleta sube desde abajo, se asienta con un saltito, y recién ahí se escriben los renglones.
func empezar() -> void:
	if _empezada or not is_inside_tree():
		return
	_empezada = true
	_bajar_manga()
	Audio.play("papel", -4.0, 0.1)
	_tw_boleta = create_tween()
	_tw_boleta.tween_property(_boleta, "position:y", _boleta_y, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw_boleta.tween_callback(Audio.play.bind("papel_tap", -6.0, 0.1))
	for r in _renglones.get_children():
		var son: String = r.get_meta("sonido", "")
		_tw_boleta.tween_callback(_renglon.bind(r, son))
		_tw_boleta.tween_interval(0.03 if son == "" else (0.45 if son == "bolsillo" else 0.11))
	_tw_boleta.tween_callback(_timbrar.bind(true))


func _renglon(r: Control, son: String) -> void:
	r.modulate.a = 1.0 if son == "" else 0.0
	if son == "":
		return
	r.position.x = -6.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(r, "modulate:a", 1.0, 0.1)
	tw.tween_property(r, "position:x", 0.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	match son:
		"moneda":
			Audio.play("moneda", -8.0, 0.15)
		"goma_down":
			Audio.play("goma_down", -6.0, 0.05)
		"bolsillo":
			Audio.play("sello", -5.0, 0.05)
			_contar_bolsillo()
		_:
			Audio.play("tecla", -10.0, 0.12)
	_scroll.ensure_control_visible(r)


## El bolsillo cuenta desde lo que había al empezar la noche hasta lo que queda (tic de caja).
func _contar_bolsillo() -> void:
	if _lbl_bolsillo == null:
		return
	var ultimo := [_bolsillo_desde]
	var tw := create_tween()
	tw.tween_method(func(v: float):
		var n := int(round(v))
		if absi(n - ultimo[0]) >= 300:
			ultimo[0] = n
			Audio.play("clic", -14.0, 0.2)
		_lbl_bolsillo.text = Madrugada.pesos(n), float(_bolsillo_desde), float(_bolsillo_final), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _clic_boleta(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and _tw_boleta and _tw_boleta.is_running():
		_tw_boleta.kill()
		_boleta.position.y = _boleta_y
		for r in _renglones.get_children():
			r.modulate.a = 1.0
			r.position.x = 0.0
		if _lbl_bolsillo:
			_lbl_bolsillo.text = Madrugada.pesos(_bolsillo_final)
		_timbrar(true)


## El timbre rojo de la oficina sobre la boleta, torcido: el turno se cerró y esto ya no cambia.
func _timbrar(con_golpe: bool) -> void:
	if _timbre != null or not is_inside_tree():
		return
	_timbre = Label.new()
	_timbre.text = tr("TURNO CERRADO\n%s") % Datos.fecha_breve(_noche).to_upper()
	_timbre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timbre.add_theme_color_override("font_color", Color(0.7, 0.12, 0.1, 0.62))
	Estilo.poner_fuente(_timbre, Estilo.F_MAQUINA, 9)
	_timbre.add_theme_constant_override("line_spacing", 1)
	_timbre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(0.7, 0.12, 0.1, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(3)
	_timbre.add_theme_stylebox_override("normal", sb)
	_timbre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boleta.add_child(_timbre)
	_timbre.size = Vector2(100, 28)
	_timbre.position = Vector2(_boleta.size.x - 118.0, 9.0)   # con su giro, queda entero sobre el papel
	_timbre.pivot_offset = _timbre.size / 2.0
	_timbre.rotation = -0.07
	if _scroll.scroll_vertical > 0:   # vuelve al principio, a leerla entera
		create_tween().tween_property(_scroll, "scroll_vertical", 0, 0.6).set_delay(0.5).set_trans(Tween.TRANS_SINE)
	if con_golpe:
		Audio.play("sello", -4.0, 0.05)
		_timbre.scale = Vector2(1.4, 1.4)
		_timbre.modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_timbre, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(_timbre, "modulate:a", 1.0, 0.08)
		var b := _boleta.position
		tw.chain().tween_property(_boleta, "position", b + Vector2(0, 2), 0.04)
		tw.chain().tween_property(_boleta, "position", b, 0.08)


# ------------------------------------------------------------------ cerrar (como PanelModal)

func cerrar() -> void:
	if _saliendo:
		return
	cerrado.emit()
	salir()


func salir() -> void:
	if _saliendo:
		return
	_saliendo = true
	propagate_call("set_mouse_filter", [Control.MOUSE_FILTER_IGNORE])
	if not is_inside_tree():
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.18)
	tw.tween_callback(queue_free)


# ================================================================== las piezas dibujadas

const Fondo := preload("res://scenes/paneles/madrugada/fondo.gd")
const ChapitaLogro := preload("res://scenes/componentes/chapita.gd")
var _chapitas := 0


## (E3) Un logro de esta noche: la chapita, clavada en el borde de arriba de la boleta (entra con un saltito cuando
## la boleta ya se llenó).
func clavar_chapita(id: String) -> void:
	var ch := ChapitaLogro.new()
	ch.logro = Logros.logro(id)
	ch.size = Vector2(30, 30)
	ch.pivot_offset = ch.size / 2.0
	ch.position = Vector2(_boleta.size.x * 0.36 + _chapitas * 26.0, -16.0)   # al centro del borde: no tapa el timbre
	ch.tooltip_text = "%s: %s" % [ch.logro.get("nombre", ""), ch.logro.get("como", "")]
	_chapitas += 1
	_boleta.add_child(ch)
	ch.mouse_filter = Control.MOUSE_FILTER_PASS
	ch.scale = Vector2.ZERO
	var tw := create_tween()
	tw.tween_interval(espera + 1.5 + _chapitas * 0.35)
	tw.tween_callback(Audio.play.bind("metal_tap", -4.0, 0.08))
	tw.tween_property(ch, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ch, "brillo", 1.0, 0.01)
	tw.tween_property(ch, "brillo", 0.0, 1.0)
const Recados := preload("res://scenes/componentes/recados.gd")
const DESPEDIDA_X := 352.0
const DESPEDIDA_Y := 96.0
var _manga: Control = null
var _despedida: Control = null


## (D10) La última noche no hay almacén: a la derecha de la boleta, la manga de Tito baja y deja su último recado,
## en su talonario y con su letra (la misma de los recados de la mesa).
func _despedida_tito() -> void:
	_despedida = Recados.Recado.new()
	_despedida.texto = str(Datos.tito.get("despedida", ""))
	_despedida.semilla = 51
	_despedida.preparar()
	_despedida.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_despedida.mouse_default_cursor_shape = Control.CURSOR_ARROW
	# (playtest 15-oct: «se vio la nota antes de que Tito la dejara»): nace arriba, fuera de la pantalla, con la manga
	_despedida.position = Vector2(DESPEDIDA_X, DESPEDIDA_Y - 420.0)
	_despedida.pivot_offset = _despedida.size / 2.0
	_despedida.rotation = 0.035
	add_child(_despedida)
	_manga = Recados.Manga.new()
	add_child(_manga)
	_manga.poner_dedos(_dedos_despedida() + Vector2(0, -420))


func _dedos_despedida() -> Vector2:
	return Vector2(DESPEDIDA_X + Recados.Recado.ANCHO * 0.5, DESPEDIDA_Y + 8.0)


## La manga baja con el recado, lo deja y se va (el recado queda; la manga, no).
func _bajar_manga() -> void:
	if _manga == null:
		return
	var d := _dedos_despedida()
	var dy := DESPEDIDA_Y
	_despedida.position.y = dy - 420.0
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_method(func(y: float):
		_manga.poner_dedos(Vector2(d.x, y))
		_despedida.position.y = dy + (y - d.y), d.y - 420.0, d.y, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(Audio.play.bind("papel_tap", -6.0, 0.1))
	tw.tween_interval(0.45)
	tw.tween_method(func(y: float): _manga.poner_dedos(Vector2(d.x, y)), d.y, d.y - 440.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(_manga.queue_free)


const Boleta := preload("res://scenes/paneles/madrugada/boleta.gd")


const Letrero := preload("res://scenes/paneles/madrugada/letrero.gd")


const Papelito := preload("res://scenes/paneles/madrugada/papelito.gd")
const Halo := preload("res://scenes/componentes/halo.gd")


const Pila := preload("res://scenes/paneles/madrugada/pila.gd")


const Chinche := preload("res://scenes/paneles/madrugada/chinche.gd")


const Mercaderia := preload("res://scenes/paneles/madrugada/mercaderia.gd")


const TimbreComprado := preload("res://scenes/paneles/madrugada/timbre_comprado.gd")


const Billetera := preload("res://scenes/paneles/madrugada/billetera.gd")


const Cuaderno := preload("res://scenes/paneles/madrugada/cuaderno.gd")


const PlacaSalida := preload("res://scenes/paneles/madrugada/placa_salida.gd")
