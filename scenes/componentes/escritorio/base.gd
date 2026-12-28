extends Control
## EL ESCRITORIO, capa 1 de 7: el estado (todo lo que el escritorio recuerda) y lo que usan todas las demás
## capas: avisos, refrescar la mesa, guardar, abrir y cerrar paneles. Las capas se apilan por herencia:
## base → atril → hilo → tito → correo → radio → noche → escritorio.gd (arriba: construir y la entrada).

const PanelModal := preload("res://scenes/componentes/panel_modal.gd")
const CartaLeida := preload("res://scenes/componentes/carta_leida.gd")
const PanelLibreta := preload("res://scenes/paneles/libreta.gd")
const PanelMapa := preload("res://scenes/paneles/mapa.gd")
const MesaLectura := preload("res://scenes/componentes/mesa_lectura.gd")
const PanelMadrugada := preload("res://scenes/paneles/madrugada.gd")
const PanelF2 := preload("res://scenes/paneles/f2.gd")
const PanelGuia := preload("res://scenes/paneles/guia.gd")
const Manana := preload("res://scenes/componentes/manana.gd")
const Creditos := preload("res://scenes/componentes/creditos.gd")
const PanelRecuerdos := preload("res://scenes/paneles/recuerdos.gd")
const Saco := preload("res://scenes/componentes/saco.gd")
const Recados := preload("res://scenes/componentes/recados.gd")
const Traslado := preload("res://scenes/componentes/traslado.gd")
const PanelTelefono := preload("res://scenes/paneles/telefono.gd")
const PanelAlmacen := preload("res://scenes/paneles/almacen.gd")
const PantallaMadrugada := preload("res://scenes/paneles/madrugada_almacen.gd")
const PanelMenu := preload("res://scenes/paneles/menu.gd")
const PanelConfirmar := preload("res://scenes/paneles/confirmar.gd")
const PanelRadio := preload("res://scenes/paneles/radio.gd")
const Atril := preload("res://scenes/componentes/atril.gd")
const Cursores := preload("res://scenes/componentes/cursores.gd")
const Cine := preload("res://scenes/componentes/cine.gd")

## El prólogo de una partida nueva (antes de la primera fecha).
const PROLOGO := [
	{"texto": "Villa Las Golondrinas. Invierno de 1996.", "estilo": "titulo"},   # i18n
	{"texto": "Don Eliseo Fuentes fue el cartero del barrio durante treinta años."},   # i18n
	{"texto": "Murió en mayo. Su puesto quedó vacío."},   # i18n
	{"texto": "Dejó una libreta con todo el barrio anotado con su letra, y una sección de la oficina que nadie quiere atender: el rezago.", "pausa": 0.5},   # i18n
	{"texto": "Las cartas que nadie pudo entregar."},   # i18n
	{"texto": "Unas las retuvo Eliseo; otras siguen llegando hoy con la dirección equivocada o algún otro problema de entrega."},   # i18n
	{"texto": "Esta noche empiezas tú.", "estilo": "firma", "pausa": 0.6},   # i18n
]
const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const AparatoCable := preload("res://scenes/componentes/aparato_cable.gd")
const Hud := preload("res://scenes/componentes/hud.gd")
const RelojPaletas := preload("res://scenes/componentes/reloj_paletas.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")
const CajonSalida := preload("res://scenes/componentes/cajon_salida.gd")
const SobreVisual := preload("res://scenes/componentes/sobre_visual.gd")
const SelloAnim := preload("res://scenes/componentes/sello_anim.gd")

const INICIO_NOCHE := 22.0 * 60.0 + 30.0   # 22:30, en minutos
const C_FONDO := Color("2b2018")
const C_BARRA := Color("15100c")
const C_MESA := Color("5a4632")
const C_PAPEL := Color("e8dcc0")
const C_TEXTO := Color("2a2a2a")
const C_DEBIL := Color("a89878")

var carta_en_mesa: String = ""

var _panel: Control = null
var _lbl_noche: Label
var _lbl_pesos: Label
var _btn_rezago: Button
var _mesa: Control
var _lbl_destino: Label
var _ficha_destino: Control
var _tarjetas_tel: Control        # las llamadas que confirmaron, metidas detrás de la ficha (D2)
var _btn_quitar_alfiler: Button
var _btn_cerrar_turno: Button
var _resumen: Dictionary = {}   # resultado de la noche ya cerrada
var _capa_hilos: CapaHilos   # Los hilos rojos del fundamento (encima de la mesa y del atril)
var _hilo_a: Dictionary = {}        # el primer extremo elegido: { hecho, local (en la mesa) }
var _anclas: Dictionary = {}        # carta -> { hecho -> punto local en la mesa } (dónde se ató cada hilo)
var _btn_guia: Button
var _btn_recuerdos: BotonObjeto
var _btn_menu: BotonObjeto
var _saco: Control = null   # el saco de la noche, encima de la mesa, mientras se reparte
var _salida_box: Control          # los sobres sellados, de pie en el cajón (`_cajon.sobres`)
var _cajon: CajonSalida
var _pendiente_salida := ""      # la carta cuyo sobre todavía va volando hacia la bandeja
var _toast: Label
var _toast_tween: Tween
var _tira_aviso: Control   # el papel del aviso (una tira de máquina con dientes)
var _hud: Control                # la barra de arriba (calendario, sobrecitos, visor del dinero)
var _sello_anim: Control         # la animación de sellar que esté en curso
var _rayo_tween: Tween
var _radio: BotonObjeto
var _btn_sobres: BotonObjeto       # la caja de sobres nuevos (para pasar la carta a uno y sellarlo)
const TAZA_TOOLTIP := "Un sorbo de té (caliente, despeja: la lupa encuentra más rápido)"   # i18n
const TE_TIBIO := 0.45       # bajo esto el té ya no despeja (y no humea)
var _avisado_frio := false   # el aviso de "se enfrió", una vez por taza
var _calor := 1.0           # 1 = recién servido, 0.1 = frío (se enfría solo, en unos 6 minutos)
var _te_nivel := 1.0        # cuánto queda en la taza: cada sorbo es un quinto
var _concentrado_hasta := 0  # msec: hasta cuándo dura el efecto del último sorbo caliente
var _taza: BotonObjeto
var _reloj: RelojPaletas
var _sintonia := 0.6075          # dónde está la aguja de la radio (0..1 de la escala): en la 1180, el bolero
var _calor_radio := 1.0           # los tubos: al prender tardan en calentar (0..1)
var _radio_panel: Control = null
var _nota_radio := -1             # en qué nota del noticiero va el audio (-1: cortina o no se oye)
var _mazo_noticias: Array = []    # las noticias de esta noche, barajadas: salen todas antes de repetir
var _sub_ultimo := ""
var _min_reloj := 22.0 * 60.0 + 30.0   # la hora que marca el despertador (minutos, con decimales)
var _vapor_p: Control           # el vapor del té (se aviva al darle un sorbo; ver `Vapor`)
var _halo: ColorRect             # luz de la lámpara de escritorio
var _vineta: ColorRect           # esquinas oscuras
var _luz_tween: Tween
## (E1, playtest 14-oct) La noche del corte sin velas, la única luz es la lámpara a pilas de Tito, puesta sobre la carta:
## el centro de la luz sigue a la mesa (cuando el atril la corre, la luz se corre con ella).
var _lampara_en_carta := false
const CENTRO_CARTA := Vector2(258, 138)   # el centro del sobre en la mesa y de la hoja abierta (local de la mesa)


func _seguir_lampara() -> void:
	if _halo == null or _vineta == null:
		return
	var uv := Vector2(0.45, 0.47)
	if _lampara_en_carta and _mesa != null:
		uv = (_mesa.position + CENTRO_CARTA) / Vector2(640, 360)
	(_halo.material as ShaderMaterial).set_shader_parameter("lampara", uv)
	(_vineta.material as ShaderMaterial).set_shader_parameter("lampara", uv)
var _fade: ColorRect             # negro entre noches
var _lbl_fecha: Label            # la fecha que aparece sobre el negro al empezar una noche
var _lbl_turno: Label
var _franjas: Array[ColorRect] = []   # las franjas negras de cine en el cambio de noche
var _cine_actual: Control = null
var _fade_tween: Tween
var _de_manana := false          # el final: la mesa de día (ver `_manana`)
var _tel: Button                 # el teléfono y el citófono (de mañana no se usan)
var _pinche: Button              # el clavo de la repisa con los recados de Tito de la noche
## Lo que Tito dejó escrito esta noche (para releer en el pinche). Vive en `Juego`: se guarda con la partida.
var _recados_noche: Array:
	get:
		return Juego.recados_noche
	set(v):
		Juego.recados_noche = v
var _lata_sacudida := false   # (E4) se acaba de sacudir la lata: el clic de soltar no la abre
var _lata_vaiven := 0         # cambios de dirección seguidos al arrastrar la lata
var _lata_ultimo := 0.0
var _lata_dir := 0.0
var _tel_sonando := false   # (E4) el teléfono está sonando solo (las 3:33 de la noche 4): tomarlo contesta
var _timbres_hechos := 0     # (E4) cuántas veces sonó esta noche (suena a las 3:33 y, si nadie contesta, a las 4:13)
var _chapitas_mesa: Array = []   # (E3) las chapitas de logro que dejó Tito en la mesa esta noche
var _chapitas_pend: Array = []   # (E3) las que salieron al cerrar la noche: van clavadas en la boleta de la Madrugada
var _btn_pan: Button             # (D4) el pan del platillo: un clic para comérselo o guardárselo a Tito
var _sueltos_pendientes: Array = []   # (D3) los recados que Tito todavía no deja en el pinche, uno por carta sellada
var _tes_hoy := 0                # tazas que Tito ya cambió esta noche (la que trae solo cuenta)
const TES_POR_NOCHE := 2   # (Esteban: pedirle té infinito era muy «patudo»): después, el termo está vacío
## Cómo se cambia entre libreta y mapa con el atril abierto (prototipos para que Esteban elija):
##   "aparta": lo abierto se cierra, el atril se corre y deja la columna a la vista, el objeto vuelve a su lugar y el
##             otro sale del suyo, y el atril vuelve mientras llega.
##   "desliza": lo abierto se cierra y se va deslizando hacia la columna (por la derecha); lo nuevo entra desde ahí.
var modo_cambio := "aparta"
var _traslados: Array = []
var _sin_viaje := false   # abrir el atril al instante (lo pide el hilo)      # los traslados en curso (la libreta o el mapa viajando entre la columna y el atril)
var _icono_en_viaje: Control = null   # el ícono de la columna cuyo objeto todavía viene volviendo (sigue vacío)
var _gen_recados := 0            # sube con cada noche: los recados de una noche anterior no se cuelan en el pinche
var _citofono: Button
var _manana_nodo: Control = null  # lo que quedó del final sobre la mesa (respuestas o la caja, y la planilla)
var _listo := false             # hasta terminar _ready no se guarda (el estado aún no es el de la partida)
## El atril (libreta, mapa, guía, archivador, fundamento): se abre a la derecha y el secante con la
## carta se corre a la izquierda, para consultar SIN tapar la carta.
const CORRER := -172.0   # la mesa va de x 160 a x -12: el sobre (en su esquina) queda justo en el borde izquierdo
var _atril: Control = null
var _corrido := 0.0
var _tween_correr: Tween
var _herramientas: Array = []   # los iconos de la columna derecha (con el atril abierto, sus pestañas los reemplazan)


## El reborde de la repisa de abajo: un listón de madera delante de la radio, el teléfono y el reloj.
class Reborde extends Control:
	func _draw() -> void:
		draw_rect(Rect2(0, -1, size.x, 1), Color(0, 0, 0, 0.35))
		Dibujo.degradado_v(self, Rect2(0, 0, size.x, size.y), Color("3a2616"), Color("1a110a"))
		draw_line(Vector2(0, 0.5), Vector2(size.x, 0.5), Color(1, 0.85, 0.6, 0.22), 1.0)


## La franja de abajo: madera oscura con un filo de latón.
class BarraInferior extends Control:
	func _draw() -> void:
		Dibujo.degradado_v(self, Rect2(0, 0, size.x, size.y), Color("2a1b10"), Color("1a110a"))
		draw_rect(Rect2(0, 0, size.x, 2), Dibujo.LATON_OSCURO)
		draw_rect(Rect2(0, 0, size.x, 1), Dibujo.LATON)
		draw_line(Vector2(0, 2.5), Vector2(size.x, 2.5), Color(0, 0, 0, 0.5), 1.0)


# --------------------------------------------------------------- construcción


## Un botón-objeto del escritorio (ver `boton_objeto.gd`).
func _obj(tipo: String, texto: String, pos: Vector2, tam: Vector2, accion: Callable) -> BotonObjeto:
	var b := BotonObjeto.new()
	b.tipo = tipo
	b.pressed.connect(accion)
	add_child(b)
	b.text = texto
	b.position = pos
	b.size = tam
	return b


## El papelito de la plata mide lo justo para el número (más un margen) y queda pegado al botón Menú;
## la billetera, a su izquierda.
func _ajustar_plata() -> void:
	var f := _lbl_pesos.get_theme_font("font")
	var ancho := (f.get_string_size(_lbl_pesos.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _lbl_pesos.get_theme_font_size("font_size")).x if f else 50.0) + 14.0
	var fin := 591.0
	_hud.plata = Rect2(fin - ancho, 3.5, ancho, 15)
	_lbl_pesos.position = Vector2(fin - ancho, 3)
	_lbl_pesos.size = Vector2(ancho, 16)


func _curva(a: float, b: float) -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, a))
	c.add_point(Vector2(1, b))
	return c


func _rect(padre: Node, pos: Vector2, tam: Vector2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = tam
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(r)
	return r


## (19-oct, idiomas) Una etiqueta de una sola línea (la ficha del destino): si su texto no cabe, la letra se achica (en
## alemán o ruso, «Destino: sin alfiler…» es bastante más largo y se partía en dos, fuera de su tira).
func _en_una_linea(l: Label, minimo: int = 6) -> void:
	if not l.has_meta("tam"):
		l.set_meta("tam", l.get_theme_font_size("font_size"))
	var f := l.get_theme_font("font")
	var t := Dibujo.tam_que_cabe(f, l.text, l.size.x - 2.0, int(l.get_meta("tam")), minimo)
	l.add_theme_font_size_override("font_size", t)


func _etiqueta(padre: Node, texto: String, pos: Vector2, tam: Vector2,
		color: Color = Color.WHITE, alin: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = alin
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(l)
	# OJO: texto, posición y tamaño DESPUÉS de entrar al árbol. Si se fija `size`
	# antes, Godot lo recorta al mínimo del tema por defecto (más grande que el
	# nuestro) y nunca lo vuelve a achicar.
	l.text = texto
	l.position = pos
	l.size = tam
	return l


# ------------------------------------------------------------------- estado


## El fechador y el rótulo de la noche. Pasadas las 00:00 ya es el día siguiente (la madrugada): el jueves 4 se vuelve
## viernes 5 en el fechador, como en un reloj de verdad.
func _poner_fecha() -> void:
	var madrugada := _de_manana or _min_reloj >= 24.0 * 60.0
	var f := Datos.fecha(Juego.noche, madrugada)
	if f.is_empty():
		_lbl_noche.text = Datos.fecha_texto(Juego.noche)
		return
	_lbl_noche.text = "%s · %s" % [f["dia"], tr("mañana") if _de_manana else (tr("madrugada") if madrugada else tr("turno de noche"))]
	_hud.dia = int(f["num"])
	_hud.mes_corto = str(f.get("mes_breve", str(f["mes"]).left(3))).to_upper()
	_hud.anio = int(f["anio"])


func _refrescar() -> void:
	var lacres: Array = []
	for c in Juego.cartas_de_la_noche():
		var e: Dictionary = Juego.estados[c["id"]]
		if e["estado"] == "timbrada":
			lacres.append(Dibujo.color_lacre(e["sello"]))
		else:
			lacres.append(Color(0, 0, 0, 0))
	_poner_fecha()
	_lbl_pesos.text = Hud.formato_pesos(Juego.pesos)
	_ajustar_plata()
	_hud.lacres = lacres
	var en_mesa := -1
	if carta_en_mesa != "":
		en_mesa = Juego.cartas_de_la_noche().map(func(c): return c["id"]).find(carta_en_mesa)
	_hud.actual = en_mesa
	_btn_guia.visible = false   # la guía está en el teléfono
	_btn_recuerdos.visible = not Juego.recuerdos.is_empty()
	var nuevas := Juego.recuerdos_sin_ver() + Juego.estampillas.values().filter(func(x): return not bool(x.get("visto", false))).size()
	_btn_recuerdos.invitar = nuevas > 0
	_btn_recuerdos.insignia = nuevas   # (19-oct) cuántas: el sello rojo con el número

	var en_saco := Juego.saco_pendiente()   # las que siguen adentro del saco todavía no están en la bandeja
	var n := Juego.en_bandeja() if not en_saco else Juego.saco_apartadas.size()
	_btn_rezago.text = tr_n("BANDEJA DE REZAGO\n%d sobre", "BANDEJA DE REZAGO\n%d sobres", n) % n   # (plural de verdad: cada idioma tiene los suyos)
	_btn_rezago.cuenta = n - (1 if _btn_rezago.oculta != "" else 0)   # (la que viene volando cuenta al aterrizar)
	var pila: Array = []   # de la última a la próxima: la próxima queda arriba del montón
	for c in Juego.cartas_de_la_noche():
		if Juego.estados[c["id"]]["estado"] == "en_bandeja" and (not en_saco or c["id"] in Juego.saco_apartadas):
			var pc := SobreVisual.parametros(c)
			pc["id"] = c["id"]
			pila.push_front(pc)
	_btn_rezago.pila = pila
	_btn_rezago.queue_redraw()

	var lugar := Juego.alfiler_de(carta_en_mesa) if carta_en_mesa != "" else ""
	if lugar != "":
		_lbl_destino.text = tr("Destino: %s") % Datos.direccion(lugar)
	elif carta_en_mesa != "":
		_lbl_destino.text = tr("Destino: sin alfiler (se clava en el MAPA)")
	else:
		_lbl_destino.text = tr("Destino: —")
	_en_una_linea(_lbl_destino)
	_ficha_destino.queue_redraw()
	if _de_manana:
		_mesa.texto_vacia = ""
	elif Juego.noche_cerrada_ya:
		_mesa.texto_vacia = tr("(mesa vacía)")
	elif en_saco:
		_mesa.texto_vacia = ""
	elif Juego.en_bandeja() > 0:
		_mesa.texto_vacia = "" if Ajustes.ayudas_mesa else tr("(mesa vacía)")   # (19-oct) lo señala el tutor
	elif Juego.todas_timbradas():
		_mesa.texto_vacia = tr("Todo sellado.") if Ajustes.ayudas_mesa else tr("(mesa vacía)")   # (el tutor señala la campanilla)
	else:
		_mesa.texto_vacia = tr("(mesa vacía)")
	_btn_quitar_alfiler.visible = lugar != ""
	if _ficha_destino:   # La ✕ va en la ficha, después de los ojales (antes en un lugar fijo, bajo el timbre)
		_ficha_destino.con_equis = lugar != ""
		_btn_quitar_alfiler.position = _lbl_destino.position + _ficha_destino.ojal(1) + Vector2(9, -7)
	_btn_quitar_alfiler.tooltip_text = tr("Quitar el alfiler: la casa elegida en el mapa deja de ser el destino")
	_lbl_destino.visible = not en_saco and not _de_manana   # (ni la mañana del final: ya no hay nada que repartir)
	if _ficha_destino:
		_ficha_destino.visible = not en_saco
	if _tarjetas_tel:
		_tarjetas_tel.visible = not en_saco and not _de_manana
		_tarjetas_tel.poner(Juego.llamadas.get(carta_en_mesa, []) if carta_en_mesa != "" else [])
		_tarjetas_tel.x0 = _ficha_destino.ojal(1).x + (25.0 if lugar != "" else 8.0)   # después de la ✕
		_ficha_destino.extra_x = _tarjetas_tel.ancho_total()
		_tarjetas_tel.queue_redraw()
	if carta_en_mesa == "" and _mesa.hilo_en_mano():   # se selló o se fue: el hilo vuelve a su carrete
		_mesa.dejar_hilo()
	if _ficha_destino:
		_ficha_destino.hilos = Juego.estados[carta_en_mesa]["fundamento"].size() if carta_en_mesa != "" else 0
		_ficha_destino.revision = Juego.revision_fundamento(carta_en_mesa) if carta_en_mesa != "" else ""
		_ficha_destino.queue_redraw()
		_lbl_destino.tooltip_text = tr("Dos hilos rojos que lo prueben: + %s y, si te equivocas, Correos no descuenta.\n(Sin extra si Tito le dijo cuál era o si la archiva.)") % \
			PanelMadrugada.pesos(int(Juego.tuning["bonus_fundamento"]))

	var en_cajon: Array = []
	var n_carta := 0
	for c in Juego.cartas_de_la_noche():
		n_carta += 1
		var e: Dictionary = Juego.estados[c["id"]]
		if e["estado"] == "timbrada":
			en_cajon.append(_datos_cajon(c, e, n_carta))
	_cajon.poner(en_cajon)

	_btn_cerrar_turno.disabled = not Juego.todas_timbradas()
	_btn_cerrar_turno.text = tr("VER LA MADRUGADA") if Juego.noche_cerrada_ya else tr("CERRAR TURNO")
	# lo que toca ahora respira: la bandeja si la mesa está vacía, la campanilla si ya está todo sellado
	_btn_rezago.invitar = carta_en_mesa == "" and n > 0 and not Juego.noche_cerrada_ya and (_saco == null or not is_instance_valid(_saco))   # (19-oct) no mientras se reparte el saco
	_btn_sobres.disabled = Juego.noche_cerrada_ya
	# la caja invita cuando la carta está leída y su casa clavada (o ya se decidió algo)
	_btn_sobres.invitar = carta_en_mesa != "" and not Juego.noche_cerrada_ya \
		and Juego.estados[carta_en_mesa]["estado"] != "en_mesa" and Juego.estados[carta_en_mesa]["alfiler"] != ""
	_btn_cerrar_turno.invitar = Juego.todas_timbradas() and not Juego.noche_cerrada_ya
	# la mañana del final: se usa lo que es tuyo y no trabajo — el menú, la lata de recuerdos y el té —; la libreta y
	# el mapa ya no (Esteban: no tienen sentido ahí y tapaban las respuestas), ni la radio, el teléfono, Tito, las
	# bandejas o la Madrugada.
	_btn_cerrar_turno.visible = not _de_manana
	for b in [_radio, _tel, _citofono, _btn_rezago, _btn_sobres] + _herramientas:
		if b != null and _de_manana:
			b.disabled = true
	_guardar()
	Logros.revisar(false, _de_manana)   # (E3) lo que ya se cumple: la chapita llega sola


## Todo cambio de estado pasa por `_refrescar`, así que guardar aquí cubre sellos, alfileres,
## llamadas, cierres y noches nuevas. El archivo es chico: escribirlo cada vez no se nota.
func _guardar() -> void:
	if _listo:
		Guardado.guardar(Juego, _resumen if Juego.noche_cerrada_ya else {})


# ------------------------------------------------------------------ acciones


## Lo que muestra un sobre del cajón de salida cuando lo sacas: a quién va (la casa que elegiste con el
## alfiler, o de vuelta a quien la mandó), quién la manda y el timbre con el número de la carta.
func _datos_cajon(c: Dictionary, e: Dictionary, n: int) -> Dictionary:
	var so: Dictionary = c.get("sobre", {})
	var frente := str(so.get("frente", ""))
	var nombre := frente.split("/")[0].strip_edges()
	var remite := str(so.get("remitente", "")).replace("\n", ", ").strip_edges()
	var sin_remite := remite == "" or remite.begins_with("(") or remite.begins_with("（")   # "(ninguno)", "(sin remitente)"
	var sello := str(e["sello"])
	var principal := frente.replace(" / ", "\n")
	var secundario := tr("Sin remitente") if sin_remite else tr("Remite: %s") % remite
	if sello == "entregar" and e["lugar"] != "":
		principal = "%s\n%s" % [nombre, Datos.direccion(e["lugar"])]
	elif sello == "devolver":
		principal = tr("Sin remitente:\nvuelve a la oficina") if sin_remite else tr("Devuelta a:\n%s") % remite
		secundario = tr("Era para: %s") % nombre
	return {"id": c["id"], "sello": sello, "numero": n, "principal": principal, "secundario": secundario,
		"marca": BotonObjeto._pos_marca(sello), "rot": MesaLectura.rot_marca(c["id"]),
		"oculto": c["id"] == _pendiente_salida,
		"texto": "%d · %s · %s" % [n, sello.to_upper(), principal.replace("\n", " · ")]}


# ------------------------------------------------------------------ el hilo rojo (fundamento)
# Fundamentar es CRUZAR (Papers, Please): con el hilo en la mano, un clic en algo ya encontrado en la carta y
# otro en lo que lo confirma (una casa del mapa o una página de la libreta, en el atril). Se tiende un hilo
# rojo que queda atado a uno de los 2 ojales de la ficha del destino. Con los dos, la ficha se revisa por lote.


## (Esteban: "mantener el clic, y al soltarlo en el otro extremo se hace la unión"): se ARRASTRA
## desde el dato de la carta y se SUELTA sobre lo que lo confirma. Si se suelta en otro lado, el hilo se recoge
## solo hacia la carta. Un clic sin arrastrar deja el hilo tendido para un segundo clic (el modo de antes).
var _arrastre_desde := Vector2.INF


# ------------------------------------------------------------------- el atril


## Un viaje de la libreta o el mapa entre su lugar en la columna y el atril (ver `traslado.gd`).
## «Aparta»: cuando terminó de cerrarse lo de antes, el atril se corre a la derecha (la columna queda a la vista: lo
## cerrado vuelve a su lugar y lo nuevo sale del suyo) y vuelve, con un rebote, mientras llega lo nuevo.
var _apartando := false


## El citófono de la portería (PROPUESTA_TITO.md T-B): suena, se oye a Tito por el aparato y a los pocos segundos
## baja su manga con un recado. Con una carta en la mesa, cada llamada sube un peldaño de la pista (el recado dice
## si hay más y si el siguiente cuesta); sin carta, la noche 1 repite la explicación y las demás contesta él.
## Si el té está frío, de paso se lo cambia.
var _llamadas_sin_carta := 0


func _abrir_panel(titulo: String, contenido: Control, tam: Vector2, sonido: String = "pagina", origen: Rect2 = Rect2()) -> void:
	_cerrar_panel()
	Audio.play(sonido)
	_panel = PanelModal.new(titulo, contenido, tam)
	_panel.origen = origen
	# (playtest 15-oct: «con el teléfono abierto no debería ver el alfiler ni la lupa»): un panel es otra interfaz,
	# con los cursores de siempre; al cerrarlo, si el hilo sigue en la mano, vuelve el alfiler
	if _mesa and _mesa.hilo_en_mano():
		Cursores.hilo(false)
	_panel.cerrado.connect(func():
		_panel = null
		if _mesa and _mesa.hilo_en_mano():
			Cursores.hilo(true))
	add_child(_panel)


## (auditoría 17-oct, A-23) Una carta leída en grande, sin marco de ventana: `carta_leida.gd`. Cuenta como el panel abierto
## (Esc o clic fuera de la hoja la cierran; el escritorio no recibe clics mientras está).
func _abrir_carta_leida(texto: String, letra: String, plantilla: String, id: String) -> void:
	_cerrar_panel()
	Audio.play("papel", -4.0, 0.1)
	var cl := CartaLeida.new()
	cl.texto = texto
	cl.letra = letra
	cl.plantilla = plantilla
	cl.semilla = absi(hash(id))
	if _mesa and _mesa.hilo_en_mano():
		Cursores.hilo(false)
	_panel = cl
	cl.cerrado.connect(func():
		_panel = null
		if _mesa and _mesa.hilo_en_mano():
			Cursores.hilo(true))
	add_child(cl)


func _cerrar_panel() -> void:
	if _panel != null and is_instance_valid(_panel):
		_panel.salir()   # se va con su animación y se libera solo
	_panel = null


const ALTO_MAX_AVISO := 27.0   # lo que mide el hueco de la barra para el aviso (de 326 a 353)


func _aviso(texto: String, segundos: float = 1.6) -> void:
	var nuevo := _toast.modulate.a < 0.5
	_toast.text = texto
	# (auditoría 17-oct, A-3) la tira se ajusta a lo que dice; la medida la da el propio Label (cuántas líneas ocupa con su
	# ancho y su ajuste de palabras), no una cuenta aparte.
	# (25-oct, auditoría: «Los dos calzan…» tapaba la interfaz) la tira vive SIEMPRE en el hueco de la barra, entre los recados
	# de Tito y CERRAR TURNO (x 212–464, y 326–353), también con el libro abierto (va por encima de él): lo que no cabe a
	# 8 puntos se escribe más chico, en dos líneas a lo sumo, en vez de crecer hacia la mesa o correrse de lugar
	var alto := 26.0
	for tam in [8, 7, 6, 5]:
		Estilo.poner_fuente(_toast, Estilo.F_MAQUINA, tam)
		_toast.size = Vector2(_toast.size.x, 26.0)
		var lineas := maxi(_toast.get_line_count(), 1)
		alto = maxf(26.0, lineas * (_toast.get_line_height() + 1.0) + 8.0)
		if alto <= ALTO_MAX_AVISO:
			break
	_toast.size = Vector2(_toast.size.x, alto)
	_toast.position.x = 212.0
	_toast.position.y = 353.0 - alto
	_tira_aviso.size = _toast.size
	_tira_aviso.position = _toast.position
	_toast.modulate.a = 1.0
	_tira_aviso.modulate.a = 1.0
	_tira_aviso.semilla = texto.hash()
	_tira_aviso.queue_redraw()
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	if nuevo:   # asoma desde abajo: sube un poco de más y se asienta
		var y0 := _toast.position.y
		for n in [_toast, _tira_aviso]:
			n.position.y = y0 + 8.0
		_toast_tween.set_parallel(true)
		for n in [_toast, _tira_aviso]:
			_toast_tween.tween_property(n, "position:y", y0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_toast_tween.set_parallel(false)
		Audio.play("papel_tap", -10.0, 0.15)
	_toast_tween.tween_interval(maxf(segundos, texto.length() * 0.035))
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)
	_toast_tween.parallel().tween_property(_tira_aviso, "modulate:a", 0.0, 0.5)


const TiraAviso := preload("res://scenes/componentes/escritorio/tira_aviso.gd")


const CapaHilos := preload("res://scenes/componentes/escritorio/capa_hilos.gd")


const FichaDestino := preload("res://scenes/componentes/escritorio/ficha_destino.gd")
const TarjetaLlamada := preload("res://scenes/componentes/escritorio/tarjeta_llamada.gd")
const Chapita := preload("res://scenes/componentes/chapita.gd")


const Vapor := preload("res://scenes/componentes/escritorio/vapor.gd")
