extends Control
## LA MESA DE LECTURA, capa 1 de 6: el estado y el dibujo (el sobre, la hoja y sus textos, las marcas, la pista).
## Las capas se apilan por herencia: base → sellar → mirar → utiles → cierre → abrir → mesa_lectura.gd (arriba: armar y el ratón).
## MESA DE LECTURA: el sobre sobre el secante verde, la carta que sale de él y las herramientas.
##
## ABRIR es algo que haces con las manos: agarras el abrecartas, se encaja en la esquina del borde de
## arriba y lo deslizas hasta el otro extremo (va por un riel: solo hacia adelante, con la resistencia
## del papel). La boca se abre y la carta asoma; la agarras y la deslizas hacia arriba.
## CERRAR también, y con un sobre NUEVO (el viejo ya está cortado): de la caja de sobres nuevos llega
## uno con los mismos datos pasados a máquina, con la solapa abierta; metes la carta arrastrándola
## hacia abajo, bajas la solapa, el sobre se da vuelta y sale la barra de sellos (como en Papers,
## Please): el golpe es al APRETAR el sello que corresponde. (Esc, antes del golpe, te deja arrepentirte.)
##
## No decide nada: el estado vive en `Juego` (abrir_carta, marcar_frase) y todo el texto sale de la carta
## cargada de `datos/`. Las animaciones son solo apariencia. `abrir()` es el atajo que hace todo el
## gesto de golpe (doble clic, pruebas, F2).
##
## Se usa así:   var mesa := MesaLectura.new();  mesa.mostrar(carta_id);  mesa.vaciar()

signal aviso(texto: String)
## La lupa de joyero encontró un detalle fino: ya está en la lata de recuerdos (el escritorio la muestra).
signal recuerdo_encontrado
signal carta_abierta(id: String)   # se abrió el sobre (el escritorio puede reaccionar: la radio se apaga con la carta cifrada)
## (playtest 15-oct D-10) un clic en el sobrecito de la hoja: el escritorio abre su carta en grande
signal leer_extra(id: String)
## El jugador terminó de sellar con las manos: es el momento de timbrar de verdad.
signal cierre_listo(sello: String)

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const SobreVisual := preload("res://scenes/componentes/sobre_visual.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")
const SelloAnim := preload("res://scenes/componentes/sello_anim.gd")
const Lente := preload("res://scenes/componentes/lente.gd")
const Cursores := preload("res://scenes/componentes/cursores.gd")
const Utiles := preload("res://scenes/componentes/utiles_mesa.gd")
const BarraSellos := preload("res://scenes/componentes/barra_sellos.gd")

const C_PAPEL := Color("e8dcc0")
const C_TEXTO := Color("2a2a2a")
const C_DEBIL := Color("a89878")
const C_MARCA := "f2d95cc4"     # subrayado hecho (marcador amarillo)
const C_HOVER := "cdbf8c"     # oración bajo el cursor mientras se marca

## Lo que se ESCRIBE en el sobre y por eso se imprime en él. `estampilla:` y `nota:` describen cómo se ve
## (H06, auditoría): eso se dibuja (`SobreVisual.tipo_estampilla`) o lo encuentra la lupa.
const ROTULOS_SOBRE := {
	"membrete": "", "inscripcion": "",
}
## …y lo que describe su aspecto: va solo en la versión en texto del sobre (`texto_sobre`), que no tiene dibujo.
## (el matasellos ya se DIBUJA con su ciudad y su fecha; escrito encima sobraba)
const ASPECTO_SOBRE := {"estampilla": "Estampilla: ", "nota": "", "matasellos": "Matasellos: "}   # i18n

## Dónde está cada zona de `== lupa` (el dato solo dice el nombre): lado del objeto y
## rectángulos en coordenadas 0..1 de ese objeto. Una zona desconocida = todo el frente.
const ZONAS_UI := {
	"sobre.solapa": {"lado": "dorso", "rects": [Rect2(0.0, 0.0, 1.0, 0.4), Rect2(0.25, 0.4, 0.5, 0.2)]},   # la solapa es una V: sus bordes bajan hasta la punta, y ahí también se mira
	"sobre.matasellos": {"lado": "frente", "rects": [Rect2(0.5, 0.0, 0.5, 0.4)]},
	"sobre.borde": {"lado": "frente", "rects": [Rect2(0.0, 0.8, 1.0, 0.2)]},
	"sobre.mancha": {"lado": "frente", "rects": [Rect2(0.0, 0.4, 1.0, 0.4)]},
	"sobre.dorso": {"lado": "dorso", "rects": [Rect2(0.0, 0.4, 1.0, 0.3)]},
	"sobre.dorso2": {"lado": "dorso", "rects": [Rect2(0.0, 0.7, 1.0, 0.3)]},
	"postal.firma": {"lado": "hoja", "rects": [Rect2(0.4, 0.8, 0.6, 0.2)]},
	"sobre.destinatario": {"lado": "frente", "rects": [Rect2(0.0, 0.1, 1.0, 0.3)]},
	"sobre.direccion": {"lado": "frente", "rects": [Rect2(0.0, 0.4, 1.0, 0.2)]},
	"sobre.sello_uv": {"lado": "frente", "rects": [Rect2(0.0, 0.8, 1.0, 0.2)]},
	"sobre.estampilla": {"lado": "frente", "rects": [Rect2(0.7, 0.0, 0.3, 0.25)]},
	"sobre.remite": {"lado": "dorso", "rects": [Rect2(0.2, 0.62, 0.6, 0.3)]},     # el remite escrito al dorso (19-oct: centrado, en la solapa de abajo)
	"hoja.foto": {"lado": "hoja", "rects": [Rect2(0.0, 0.72, 0.42, 0.28)]},      # la foto, al pie, prendida al borde izquierdo (MarcasHoja)
	"hoja.foto_dorso": {"lado": "hoja", "rects": [Rect2(0.0, 0.72, 0.42, 0.28)]},
	"hoja.sobrecito": {"lado": "hoja", "rects": [Rect2(0.5, 0.875, 0.46, 0.125)]},   # (D9) el sobre chico de Eliseo para la Rosa
	"hoja.papelito": {"lado": "hoja", "rects": [Rect2(0.5, 0.84, 0.46, 0.14)]},   # abajo a la derecha, al lado de la firma (no ocupa texto). Un papelito de tamaño real
	"hoja.esquina": {"lado": "hoja", "rects": [Rect2(0.7, 0.0, 0.3, 0.12)]},
	"hoja.taza": {"lado": "hoja", "rects": [Rect2(0.0, 0.62, 0.5, 0.3)]},
	"hoja.pliegues": {"lado": "hoja", "rects": [Rect2(0.0, 0.3, 1.0, 0.08), Rect2(0.0, 0.64, 1.0, 0.08)]},
	# las finas (`== fino`, solo con la lupa de joyero): lugares donde la lupa común no tiene nada
	"fino.hoja.margen": {"lado": "hoja", "rects": [Rect2(0.86, 0.42, 0.14, 0.16)]},
	"fino.hoja.pie": {"lado": "hoja", "rects": [Rect2(0.05, 0.9, 0.4, 0.1)]},
	"fino.hoja.papelito": {"lado": "hoja", "rects": [Rect2(0.5, 0.84, 0.46, 0.14)]},
	"fino.foto": {"lado": "hoja", "rects": [Rect2(0.0, 0.72, 0.42, 0.28)]},
	"fino.sobre.canto": {"lado": "frente", "rects": [Rect2(0.0, 0.62, 0.22, 0.2)]},
	"fino.sobre.pie": {"lado": "dorso", "rects": [Rect2(0.6, 0.76, 0.32, 0.18)]},   # abajo a la derecha del dorso
}

## Dónde se pone el sobre: grande en el centro (sin abrir) o chico en la esquina (ya abierto).
const SLOT_POS := Vector2(12, 12)
const SLOT_SIZE := Vector2(120, 86)
const STAGE_POS := Vector2(150, 70)
const STAGE_SIZE := Vector2(216, 150)
## Dónde cae el sello en el sobre (0..1): en la columna de la derecha, que el sobre de la oficina deja libre.
const PUNTO_SELLO := Vector2(0.78, 0.52)
var _pista_sello := ""   # al señalar un sello, el papelito dice para qué sirve
const CARTA_POS := Vector2(144, 12)
const CARTA_SIZE := Vector2(228, 252)

const ASOMA_BASE := 0.38          # cuánto asoma la carta nada más romper el lacre
const ASOMA_ALTO := SobreVisual.ASOMA_ALTO   # cuánto sobresale, como fracción del alto del sobre, con asoma = 1
const PUNTA := 0.56               # dónde está la punta de la solapa (y, como fracción del alto)
const PAPEL_NUEVO := Color("ebe4d0")   # los sobres nuevos de la oficina: todos iguales


const Secante := preload("res://scenes/componentes/mesa/secante.gd")


const Bordes := preload("res://scenes/componentes/mesa/bordes.gd")


const MarcasHoja := preload("res://scenes/componentes/mesa/marcas_hoja.gd")


const DoblecesHoja := preload("res://scenes/componentes/mesa/dobleces_hoja.gd")


const LuzHoja := preload("res://scenes/componentes/mesa/luz_hoja.gd")


const SombraHoja := preload("res://scenes/componentes/mesa/sombra_hoja.gd")


const BandejaUtiles := preload("res://scenes/componentes/mesa/bandeja_utiles.gd")


const NotaAdhesiva := preload("res://scenes/componentes/mesa/nota_adhesiva.gd")
const Cifrado := preload("res://scenes/componentes/mesa/cifrado.gd")


const FichaHallazgo := preload("res://scenes/componentes/mesa/ficha_hallazgo.gd")

const Anillo := preload("res://scenes/componentes/mesa/anillo.gd")


const Plegada := preload("res://scenes/componentes/mesa/plegada.gd")


var carta_id: String = ""
var _plegada: Control

var _fase := ""               # "", "cerrado", "solapa", "abierta", "cierre", "ins_arrastre", "cerrar_solapa", "sellar", "volando"
var _ocupado := false         # una animación que no se puede interrumpir está en curso
var _volteado := false
## (playtest 15-oct) Con la carta abierta, el sobre se puede volver a TRAER al centro, en grande, para mirarlo bien:
## queda encima de la hoja, que se apaga bajo `_velo` (clic ahí, clic derecho o Esc: vuelve a su esquina).
var _sobre_grande := false
var _velo: ColorRect
var _indice_sobre := -1
var _tw_alzar: Tween
var _marcando := false
var _lupa := false
var _uv := false             # lámpara ultravioleta (noche 3 en adelante); excluye a la lupa y al marcador
var _hover := -1
var _ultimo_clic_sobre := -1.0
var _tween_sobre: Tween
var _tween_carta: Tween
var _arrastrando := false
var _arr_y0 := 0.0
var _arr_asoma0 := 0.0
var _arr_sonido := 0.0
var _sello_pend := ""
var _corte_sonido := 0.0      # px de corte que faltan para el próximo grano de rasgado
var _fibras: CPUParticles2D   # polvillo de papel en la punta del abrecartas
var _fibras_t := 0.0
var _barra: Control           # la barra de sellos (sale por la derecha a la hora de timbrar)
## Lo pone el escritorio: ¿se puede timbrar con este sello? (si no, avisa él y el sello se sacude)
var validar_sello: Callable

var _lbl_vacia: Label
var _sobre_nodo: Control      # el sobre: su dibujo y su botón, que se mueven juntos
var _visual: Control          # SobreVisual
var _btn_sobre: Button
var _agarre: Control          # donde se agarra la carta que asoma
var _utiles: Control          # la bandejita con el abrecartas
var _bandeja_utiles: Control  # la bandeja de madera donde vive cada útil
var _mano: Control            # el útil que se sostiene (encima de todo)
var _pista: Label
var _btn_abrir: Button
var _btn_lupa: Button
var _btn_hilo: Button
var _hilo := false   # El hilo rojo en la mano (fundamentar: cruzar un dato con lo que lo confirma)
signal hilo_cambiado(en_mano: bool)
var _btn_uv: Button
var _btn_marcar: Button
var _fondo_carta: ColorRect
var _sombra_carta: Control
var _texto: RichTextLabel
var _lente: Control          # la lupa / lámpara UV que sigue al ratón
var _capa_lupa: Control     # recibe los clics de la lupa sobre la hoja
var _visor: RichTextLabel    # lo que la lupa ha mostrado de esta carta
var _fondo_visor: Control
var _cifrado: Control         # la hoja de símbolos de la carta cifrada (`cifrado.gd`)
var _nota_mas: Label          # el «▾ más» de la nota cuando lo escrito no cabe
var _nota_abierta := false    # la nota agrandada (clic), para leerla completa
var _marcas_hoja: Control
var _btn_extra: Button      # (D-10) encima del sobrecito «Para la Rosa»: un clic abre su carta
var _dobleces: Control
var _marcas_bajo: Control
var _grano: TextureRect
var _vacios := 0             # clics de lupa seguidos sin encontrar nada (para la ayuda de oficio)
var _barrido := Vector2i(-1, 0)   # (frase, caracteres ya pintados) mientras pasa el marcador
var _tween_barrido: Tween
## Lo que dice la mesa cuando está vacía (el escritorio lo cambia según la noche).
var texto_vacia := "(mesa vacía)":   # i18n
	set(v):
		texto_vacia = v
		if _lbl_vacia:
			_lbl_vacia.text = tr(v)
			_papelito(_lbl_vacia, size.x / 2.0)
			_lbl_vacia.visible = _lbl_vacia.visible and carta_id == ""   # (con un sobre en la mesa, no: asomaba detrás)


# ------------------------------------------------------------------ la lupa de verdad
# Esteban: "¿para qué sirve la lupa? la uso siempre y no me sirve". El lente ya aumentaba la pantalla, pero lo
# escondido solo aparecía DESPUÉS, como aviso, y las zonas eran franjas enormes (se encontraba por estar
# quieto, no por mirar). Ahora cada hallazgo tiene su PUNTO (donde está su marca) y lo escondido se LEE dentro
# del cristal, nítido, sobre su marca; el aro avisa cuando hay algo sin leer y se lee al centrarlo.


## Un botón-objeto de la mesa (de latón, o un útil).
func _boton(texto: String, pos: Vector2, tam: Vector2, accion: Callable, tipo: String = "laton") -> Button:
	var b := BotonObjeto.new()
	b.tipo = tipo
	b.pressed.connect(accion)
	add_child(b)
	b.text = texto
	b.position = pos
	b.size = tam
	return b


# ------------------------------------------------------------------ interfaz


## ¿Hay una animación en curso, o el jugador está a medio abrir o a medio sellar?
func ocupada() -> bool:
	return _ocupado or _fase in ["cierre", "ins_arrastre", "cerrar_solapa", "sellar", "volando"]


func en_cierre() -> bool:
	return _fase in ["cierre", "ins_arrastre", "cerrar_solapa", "sellar"]


## Lo que va escrito (a máquina) en el frente del sobre nuevo: los mismos datos que traía el viejo.
func textos_nuevo() -> Dictionary:
	if carta_id == "":
		return {}
	var so: Dictionary = Juego.carta(carta_id).get("sobre", {})
	return {
		"principal": str(so.get("frente", "")).replace(" / ", "\n"),
		"secundario": tr("Remite: %s") % str(so.get("remitente", tr("(sin remitente)"))).replace("\n", ", "),
	}


## El sobre se acomoda solo bajo el sello que señala el ratón (`sello` = "": vuelve al centro). Es la
## sensación de posicionar el papel bajo el sello, sin arrastrarlo; y la marca cae siempre dentro del sobre.
## (Esteban: «más fluido y natural, y un poco más rápido»): no es un tween sino un RESORTE amortiguado
## (crítico, sin rebote): si el ratón pasa de un sello a otro a medio camino, el sobre cambia de rumbo sin frenazo,
## llega en ~0,25 s, y mientras se desliza se inclina apenas, como un papel arrastrado sobre el fieltro.
const RESORTE := 19.0
var _acomodando := false
var _acomodo_obj := Vector2.ZERO
var _acomodo_vel := Vector2.ZERO


func _esta_abierta() -> bool:
	return carta_id != "" and Juego.estados[carta_id]["estado"] != "en_mesa"


## La primera vez (en la sesión) que se toma cada útil, la mesa dice cómo dejarlo (no era obvio).
static var _dicho_dejar: Dictionary = {}


## Con el hilo: las frases que traen algo ya encontrado (se tiñen de rojo suave para que se vea dónde atar).
func frases_para_hilo() -> Array:
	var out: Array = []
	var frases := Juego.frases_de(carta_id)
	var marcadas: Array = Juego.estados[carta_id]["marcadas"]
	for i in frases.size():
		# (18-oct) solo las frases DESTACADAS se pueden hilar: si no, el destacador no serviría de nada
		if i in marcadas and frases[i]["hechos"].any(func(h): return Juego.hechos.has(str(h))):
			out.append(i)
	return out


# -------------------------------------------------------- abrir con las manos


# ------------------------------------------------------- sellar con las manos


## El sello golpeó (lo llama la barra al APRETAR): si se puede timbrar con él, la marca queda en el
## sobre justo debajo, la mesa se sacude, la barra se guarda y el sobre queda listo para despachar.
## (Esteban: «si clickeo rápido antes de que el sobre llegue, se ve confuso»): si el sobre todavía no está
## bajo el sello, el golpe QUEDA ESPERANDO: el sobre termina de llegar (más rápido) y recién ahí baja el sello. Así
## el que juega rápido ve lo mismo que el que espera, solo que más ágil.
var _golpe_pend := ""


# -------------------------------------------------------------- animaciones


func _parar_animaciones() -> void:
	_golpe_pend = ""
	for t in [_tween_sobre, _tween_carta]:
		if t:
			t.kill()
	_ocupado = false
	_arrastrando = false
	_sello_pend = ""
	if _utiles:
		_utiles.cancelar()
	_agarre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual.modulate.a = 1.0
	_btn_sobre.modulate.a = 1.0
	_sobre_nodo.rotation = 0.0
	_sobre_nodo.scale = Vector2.ONE
	_plegada.visible = false
	_sobre_a_su_lugar()


## El sobre traído al centro vuelve de golpe a su lugar en el árbol (bajo la hoja) y el velo se va.
func _sobre_a_su_lugar() -> void:
	if not _sobre_grande:
		return
	_sobre_grande = false
	if _indice_sobre >= 0:
		move_child(_sobre_nodo, _indice_sobre)
	_velo.visible = false
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Pone el sobre entre el escenario (t=0: grande en el centro) y el rincón (t=1: chico, arriba a la izquierda).
func _layout(t: float) -> void:
	_sobre_nodo.position = STAGE_POS.lerp(SLOT_POS, t)
	_sobre_nodo.size = STAGE_SIZE.lerp(SLOT_SIZE, t)
	_sobre_nodo.pivot_offset = _sobre_nodo.size / 2.0
	_visual.position = Vector2.ZERO
	_visual.size = _sobre_nodo.size
	_btn_sobre.position = Vector2.ZERO
	_btn_sobre.size = _sobre_nodo.size
	_btn_abrir.position = Vector2(STAGE_POS.x + STAGE_SIZE.x / 2.0 - 78.0, STAGE_POS.y + STAGE_SIZE.y + 16.0)


## El sobre llega deslizándose desde la bandeja (por la izquierda), girando un poco, y se asienta en el
## centro con un leve rebote. Sólido todo el tiempo: es papel, no un fantasma.
## De dónde sale el próximo sobre: su pose en el montón de la ENTRADA ({centro, angulo, ancho}, global; la da el
## escritorio con `BotonObjeto.pose_carta`). Vacío = como antes, desde la izquierda.
var origen_entrada: Dictionary = {}
## Al terminar de llegar, se abre solo con la animación de siempre (la carta que se saca del cajón de salida para
## revisarla: ya estaba abierta, no hace falta repetir el abrecartas).
var abrir_al_llegar := false


func _brillar(a: float) -> void:
	if _visual:
		create_tween().tween_property(_visual, "brillo", a, 0.12)


var _giro := 1.0   # 0..1 mientras el sobre se da vuelta (1 = quieto): los alfileres del hilo lo siguen


# -------------------------------------------------------------------- lupa


## Reparte las zonas de lupa de la carta, y lo que está a la vista (`== vista`), entre el sobre y la hoja para
## dibujar sus marcas. Una zona que está en las dos es UNA marca: lo que se ve y lo que se lee de cerca, juntos
## (primero lo de la lupa: de ahí sale lo escrito).
func _poner_marcas() -> void:
	var en_sobre: Array = []
	var en_hoja: Array = []
	if carta_id != "":
		var por_zona := {}
		for zl in Juego.zonas(carta_id, "lupa") + Juego.carta(carta_id).get("vista", []):
			var z: String = zl["zona"]
			if "destinatario" in z or "direccion" in z:
				continue   # es la dirección ya escrita en el sobre: no lleva marca aparte
			if por_zona.has(z):
				por_zona[z]["texto"] += " " + str(zl["texto"])
				por_zona[z]["clave"] += " " + str(zl.get("texto_es", zl["texto"]))
				continue
			var u: Dictionary = ZONAS_UI.get(z, {"lado": "frente", "rects": [Rect2(0, 0, 1, 1)]})
			var mk := {"zona": z, "texto": str(zl["texto"]), "lado": u["lado"], "rect": u["rects"][0], "rects": u["rects"],
				"clave": str(zl.get("texto_es", zl["texto"]))}   # (el dibujo se decide con el original: ver Datos._con_original)
			por_zona[z] = mk
			if u["lado"] == "hoja":
				en_hoja.append(mk)
			else:
				en_sobre.append(mk)
	_visual.marcas = en_sobre
	_marcas_hoja.marcas = en_hoja
	_marcas_bajo.marcas = en_hoja


# ------------------------------------------------------------------- frases


# ------------------------------------------------------------------- pintado


func _pintar() -> void:
	if _lbl_vacia == null:
		return
	var hay := carta_id != ""
	var abierta := _esta_abierta() and _fase != "cerrado"   # (la que vuelve del cajón viaja cerrada: sin la hoja encima)
	var leyendo := abierta and _fase == "abierta"
	_lbl_vacia.visible = not hay
	_sobre_nodo.visible = hay
	_btn_lupa.visible = hay
	_bandeja_utiles.visible = hay
	_btn_marcar.visible = hay
	_btn_abrir.disabled = abierta
	_btn_marcar.disabled = not leyendo
	_btn_marcar.set_pressed_no_signal(_marcando)
	_btn_lupa.disabled = not hay or not ("lupa" in Juego.carta(carta_id)["herramientas"])
	_btn_lupa.set_pressed_no_signal(_lupa)
	_btn_uv.visible = hay and Juego.uv_disponible()
	_btn_uv.set_pressed_no_signal(_uv)
	_btn_hilo.visible = hay and Juego.tuning["fundamento_activo"]
	_btn_hilo.set_pressed_no_signal(_hilo)
	BandejaUtiles.acomodar([_btn_lupa, _btn_marcar, _btn_uv, _btn_hilo])
	for b in [_btn_lupa, _btn_marcar, _btn_uv, _btn_hilo]:   # sin la señal no se repintan solos; apagados si no sirven
		b.modulate.a = 0.4 if b.disabled else 1.0
		b.queue_redraw()
	if not en_cierre() and _fase != "volando" and not _ocupado:   # en plena animación manda la animación
		_fondo_carta.visible = abierta
		_sombra_carta.visible = abierta
	if not _ocupado and not en_cierre():
		_visual.dorso = _volteado
	if hay:
		var pl := Estilo.plantilla(Juego.carta(carta_id)["plantilla"])
		_fondo_carta.color = pl["papel"]
		var es_cifrado := str(Juego.carta(carta_id)["plantilla"]) == "cifrado"
		_texto.visible = not es_cifrado   # la carta cifrada no tiene texto: tiene símbolos
		if _cifrado:
			_cifrado.visible = es_cifrado
		Estilo.poner_fuente(_texto, Estilo.fuente_carta(Juego.carta(carta_id)), Ajustes.tam(Estilo.tam_carta(Juego.carta(carta_id))))   # opción: letra más grande
	_capa_lupa.visible = _lupa or _uv
	_btn_extra.visible = leyendo and not (_hilo or _marcando) and hay and Juego.carta(carta_id).get("vista", []).any(func(z): return z["zona"] == "hoja.sobrecito")
	_lente.modo = "uv" if _uv else "lupa"
	_lente.visible = hay and (_lupa or _uv) and not en_cierre()
	_btn_sobre.mouse_default_cursor_shape = Control.CURSOR_CROSS if (_lupa or _uv) else Control.CURSOR_POINTING_HAND
	Cursores.marcando(_marcando and leyendo)
	# La nota aparece cuando hay algo que decir (con la lupa o la UV en la mano, o ya con hallazgos)
	_fondo_visor.visible = hay and (_lupa or _uv or not Juego.hallazgos_de_carta(carta_id).is_empty())
	if hay:
		_visual.subrayadas = _lineas_subrayadas()
		_visual.queue_redraw()
		_btn_sobre.text = texto_sobre(Juego.carta(carta_id), _volteado)
		_actualizar_textos()
		_visor.text = _texto_visor()
		_ajustar_nota()
	_repintar_texto()


## Lo que se escribe sobre el sobre dibujado: la dirección (grande) y lo demás (chico).
func _actualizar_textos(dorso: bool = _volteado) -> void:
	if carta_id == "" or _visual == null:
		return
	var c := Juego.carta(carta_id)
	var s: Dictionary = c.get("sobre", {})
	_visual.fuente = Estilo.fuente_carta(c)
	_visual.tinta = Color(Estilo.tinta(c["letra"]))
	if _visual.nuevo:   # pasado a máquina por la oficina: los mismos datos, otra letra
		var tx := textos_nuevo()
		_visual.fuente = Estilo.F_MAQUINA
		_visual.tinta = Color("2b2b33")
		_visual.titulo = ""
		_visual.principal = tx["principal"]
		_visual.secundario = tx["secundario"]
		_visual.queue_redraw()
		return
	_visual.titulo = tr("DORSO") if dorso else tr("FRENTE")
	if dorso:
		var d := tr("Remite:") + "\n" + str(s.get("remitente", tr("(sin remitente)")))
		if s.has("dorso"):
			d += "\n" + str(s["dorso"])
		_visual.principal = d
		_visual.secundario = ""
	else:
		_visual.principal = str(s.get("frente", "")).replace(" / ", "\n")
		_visual.bajo_mancha = str(s.get("bajo_mancha", ""))
		var extra: Array = []
		for k in ROTULOS_SOBRE:
			if s.has(k):
				extra.append(tr(ROTULOS_SOBRE[k]) + str(s[k]).replace("_", " "))
		_visual.secundario = "\n".join(extra)
	_visual.queue_redraw()


const NOTA_CERRADA := Rect2(12, 104, 120, 58)
const NOTA_ABIERTA := Rect2(10, 50, 190, 140)   # tamaño fijo, siempre el mismo


## El «▾ más» aparece solo si la nota chica no alcanza a mostrar todo lo escrito.
func _ajustar_nota() -> void:
	if _nota_mas == null or _visor == null:
		return
	var tam: Vector2 = NOTA_CERRADA.size if not _nota_abierta else NOTA_ABIERTA.size
	_visor.size = tam - Vector2(8.0 + (16.0 if _nota_abierta else 0.0), 10)   # abierta: margen a la derecha para la barra de scroll
	_nota_mas.visible = not _nota_abierta and _visor.get_content_height() > _visor.size.y + 1.0
	if _nota_mas.visible:   # (20-oct) el texto termina sobre el «▾ más»: no pasa por debajo de él
		var f: Font = _visor.get_theme_font("normal_font")
		var linea: float = f.get_height(_visor.get_theme_font_size("normal_font_size")) + float(_visor.get_theme_constant("line_separation"))
		_visor.size.y = maxf(floorf((tam.y - 10.0 - 8.0) / linea), 1.0) * linea   # líneas enteras: ninguna cortada a la mitad
	_nota_mas.position = tam - Vector2(40, 14)


## Qué líneas de la dirección del sobre están subrayadas, según lo que ya se anotó de él.
func _lineas_subrayadas() -> Array:
	var out: Array = []
	if carta_id == "" or _visual == null:
		return out
	var hechas: Array = Juego.estados[carta_id]["lupa"]
	var n := str(Juego.carta(carta_id)["sobre"].get("frente", "")).split(" / ").size()
	if "sobre.destinatario" in hechas:
		out.append(0)
	if "sobre.direccion" in hechas:
		if n <= 1:
			out.append(0)
		else:
			for i in range(1, n):
				out.append(i)
	return out


func _texto_visor() -> String:
	var hallazgos: Array = Juego.hallazgos_de_carta(carta_id)
	if hallazgos.is_empty():
		if _lupa or _uv:
			return tr("Pasa el cristal por marcas y manchas: lo escondido se lee adentro. Si el aro se entibia, céntralo. Clic derecho: dar vuelta el sobre.")
		return tr("(la lupa aún no ha mostrado nada)")
	# ★ = sirve de prueba (es una de las pistas que resuelven la carta: clávala en el FUNDAMENTO)
	return "\n".join(hallazgos.map(func(h): return ("★ " if h.get("prueba", false) else ("↺ " if h.get("recuerdo", false) else "• ")) + ("[UV] " if h["uv"] else "") + h["texto"]))


## Dónde va la foto de una carta (si la trae): al pie, bajo la firma, a la izquierda, prendida con un clip al borde
## de la hoja (`mesa/clip_foto.gd`). Tiene su propio lugar al final del texto (`HUECO_FOTO`): no tapa ninguna línea
## ni la barra de la derecha.
const HUECO_FOTO := Vector2(84, 70)
static func pos_foto(hoja: Vector2) -> Vector2:
	return Vector2(42.0, hoja.y - 44.0)


const RESERVA_ADJUNTO := 10


## ¿La carta trae un boleto o un giro prendido arriba? (los demás papelitos van abajo a la derecha)
var _adjunto_cache := ["", false]   # [carta, resultado]: el clip lo pregunta en cada cuadro


func _tiene_adjunto_arriba() -> bool:
	if carta_id == "":
		return false
	if _adjunto_cache[0] == carta_id:
		return _adjunto_cache[1]
	_adjunto_cache = [carta_id, _calcular_adjunto_arriba()]
	return _adjunto_cache[1]


func _calcular_adjunto_arriba() -> bool:
	for z in Juego.zonas(carta_id, "lupa"):
		var orig: String = str(z.get("texto_es", z["texto"])).to_lower()   # (por el original: el texto puede venir traducido)
		if z["zona"] == "hoja.papelito" and ("boleto" in orig or "giro" in orig):
			return true
	return false


## (20-oct, Esteban: «las boletas enganchadas con el clip por un lado, que no se vean flotando») el boleto y el giro van al
## pie, a la izquierda, mordidos por el clip del borde de la hoja (como la foto). Devuelve dónde (en la hoja) muerde el
## clip, o (-1, -1) si la carta no trae ninguno. Las mismas cuentas que `MarcasHoja._boleto` y `_giro`.
func pos_clip_adjunto(hoja: Vector2) -> Vector2:
	if carta_id == "":
		return Vector2(-1, -1)
	for z in Juego.zonas(carta_id, "lupa"):
		var orig: String = str(z.get("texto_es", z["texto"])).to_lower()
		if z["zona"] != "hoja.papelito":
			continue
		var ancho := 0.46 * hoja.x
		if "boleto" in orig:
			var w := ancho * 0.62
			return Vector2(hoja.x * 0.96 - w * 0.86, hoja.y - ancho * 0.31 - 9.0)   # (26-oct) el boleto: el clip lo muerde por arriba, a la izquierda (así el boleto va bajo la barra)
		if "giro" in orig:
			var w := ancho * 0.94
			return Vector2(0.0, hoja.y - ancho * 0.376 - 16.0 + 6.0 + w * 0.2)
	return Vector2(-1, -1)


func _tiene_foto() -> bool:
	return carta_id != "" and Juego.zonas_de_lupa(carta_id).has("hoja.foto")


const ClipFoto := preload("res://scenes/componentes/mesa/clip_foto.gd")
var _clip_atras: Control
var _clip_frente: Control


## La hoja tiene el largo de la carta entera; el scroll la desplaza completa dentro de su ventana.
func _sincronizar_hoja() -> void:
	if _texto == null or _marcas_hoja == null:
		return
	var v := _texto.get_v_scroll_bar().value
	var alto := maxf(CARTA_SIZE.y, _texto.get_content_height() + 12.0)
	for n in [_marcas_hoja, _capa_lupa, _dobleces, _marcas_bajo]:
		n.position.y = -v
		n.size = Vector2(CARTA_SIZE.x, alto)
	var tile := float(_grano.texture.get_height()) if _grano.texture else 64.0
	_grano.position.y = -fmod(v, tile)
	_grano.size = Vector2(CARTA_SIZE.x, CARTA_SIZE.y + tile)
	_marcas_hoja.queue_redraw()
	_dobleces.queue_redraw()
	_marcas_bajo.queue_redraw()
	# el sobrecito se dibuja en `MarcasHoja._sobrecito` (la misma cuenta): el botón queda justo encima
	var r: Rect2 = ZONAS_UI["hoja.sobrecito"]["rects"][0]
	var px := Rect2(r.position * _marcas_hoja.size, r.size * _marcas_hoja.size)
	var w := minf(px.size.x * 0.85, 80.0)
	var c := px.position + Vector2(px.size.x * 0.52, px.size.y * 0.5)
	_btn_extra.position = c - Vector2(w, w * 0.58) / 2.0 - Vector2(2, 4)
	_btn_extra.size = Vector2(w + 4, w * 0.58 + 8)


func _repintar_texto() -> void:
	if _texto == null or not _esta_abierta():
		return
	var barra := _texto.get_v_scroll_bar()
	var v := barra.value
	var frases := Juego.frases_de(carta_id)
	# (playtest 15-oct) con foto, la despedida va abajo a la derecha, al lado de la foto (abajo a la izquierda): la
	# carta queda compacta y la foto, dentro de ella
	var cierre := _inicio_despedida(frases) if _tiene_foto() else -1
	# (20-oct, Esteban: «nadie deja un espacio arriba para el boleto; se prende abajo a la derecha») el boleto o el giro
	# que la carta menciona van prendidos al pie, a la derecha de la firma: el espacio se deja AL FINAL del texto
	var reserva := ("\n[font_size=%d] [/font_size]" % RESERVA_ADJUNTO) if _tiene_adjunto_arriba() else ""
	_texto.text = "[font_size=4] [/font_size]\n" + bbcode_carta(frases, Juego.estados[carta_id]["marcadas"], _hover,
		Estilo.tinta(Juego.carta(carta_id)["letra"]), _barrido, frases_para_hilo() if _hilo else [], cierre) + reserva
	barra.value = v
	barra.set_deferred("value", v)
	_sincronizar_hoja.call_deferred()
	_resincronizar_hover.call_deferred()


## (auditoría 17-oct, A-1) Al repintar el texto (subrayar, quitar el subrayado) el RichTextLabel olvida sobre qué
## frase está el ratón y no vuelve a avisar hasta que se mueva: con el hilo en la mano la frase subrayada «no se
## dejaba» tomar. Un movimiento de ratón sintético, en el mismo sitio, le hace volver a avisar.
func _resincronizar_hover() -> void:
	if _texto == null or not _texto.is_inside_tree() or not _texto.is_visible_in_tree() or _hover >= 0:
		return
	if not (_hilo or _marcando) or not _texto.get_global_rect().has_point(get_global_mouse_position()):
		return
	var ev := InputEventMouseMotion.new()
	ev.position = get_viewport().get_mouse_position()
	ev.global_position = ev.position
	Input.parse_input_event(ev)


## Lo que se lee en el sobre sin ninguna herramienta. `nota_tito` NO va: es de Tito.
static func texto_sobre(c: Dictionary, dorso: bool) -> String:
	var s: Dictionary = c.get("sobre", {})
	var lineas: Array = []
	if dorso:
		lineas.append(TranslationServer.translate("— DORSO —"))
		lineas.append(TranslationServer.translate("Remitente: %s") % s.get("remitente", "(ninguno)"))
		if s.has("dorso"):
			lineas.append(s["dorso"])
	else:
		lineas.append(TranslationServer.translate("— FRENTE —"))
		lineas.append(s.get("frente", ""))
		var rotulos := ROTULOS_SOBRE.merged(ASPECTO_SOBRE)
		for k in rotulos:
			if s.has(k):
				lineas.append(TranslationServer.translate(rotulos[k]) + str(s[k]).replace("_", " "))
	return "\n".join(lineas)


## BBCode de la carta: cada oración es un enlace `[url=i]`; las subrayadas llevan marcador.
## `cierre` (≥ 0): desde esa frase (la despedida y la firma), el texto va a la derecha y abajo, en la franja de la foto
## (`HUECO_FOTO`): antes, una línea en blanco que la baja hasta el pie de la foto.
static func bbcode_carta(frases: Array, marcadas: Array, hover: int = -1, tinta: String = "2a2a2a", barrido: Vector2i = Vector2i(-1, 0), con_hilo: Array = [], cierre: int = -1) -> String:
	var out := ""
	for i in frases.size():
		var f: Dictionary = frases[i]
		if i == cierre:
			out += "\n[font_size=%d] [/font_size]\n[right]" % ESPACIO_FIRMA
			f = f.duplicate()
			f["antes"] = ""
		var t: String = str(f["texto"]).replace("[", "[lb]")
		var cuerpo := "[color=#%s]%s[/color]" % [tinta, t]
		if i == barrido.x:   # el marcador va pasando: pintada solo la parte ya recorrida
			var crudo: String = str(f["texto"])
			var n := clampi(barrido.y, 0, crudo.length())
			cuerpo = "[bgcolor=#%s][color=#%s]%s[/color][/bgcolor][color=#%s]%s[/color]" % [
				C_MARCA, tinta, crudo.left(n).replace("[", "[lb]"), tinta, crudo.substr(n).replace("[", "[lb]")]
		elif i in marcadas:
			cuerpo = "[bgcolor=#%s]%s[/bgcolor]" % [C_MARCA, cuerpo]
		elif i == hover:
			cuerpo = "[bgcolor=#%s]%s[/bgcolor]" % [C_HOVER, cuerpo]
		if i in con_hilo and i != hover:   # con el hilo en la mano: lo que se puede cruzar, en rojo suave
			cuerpo = "[bgcolor=#f2cfc8]%s[/bgcolor]" % cuerpo
		var antes: String = f["antes"]
		if antes == " " and i in marcadas and (i - 1) in marcadas:   # dos marcadas seguidas: que se vea el corte entre ellas
			antes = "\u2002"   # (un espacio ancho)
		out += "%s[url=%d]%s[/url]" % [antes, i, cuerpo]
		if cierre >= 0 and i >= cierre:
			out += "\u00a0\u00a0\u00a0"   # un margen: que la firma no toque la barra
	if cierre >= 0:
		out += "[/right]"
	return out


## Lo que baja la despedida hasta el pie de la foto (tamaño de letra de una línea en blanco).
const ESPACIO_FIRMA := 30


## Dónde empieza la despedida: el último párrafo de la carta («Con cariño, / Iris Leiva»).
static func _inicio_despedida(frases: Array) -> int:
	for i in range(frases.size() - 1, -1, -1):
		if "\n\n" in str(frases[i]["antes"]):
			return i
	return -1


# ------------------------------------------------------------------- helpers


## Una ayuda de la mesa escrita en un papelito crema, del ancho de lo que dice y centrado en `centro_x`
## (bloque 5, antes era letra clara y transparente sobre el secante verde, y costaba leerla).
func _papelito(l: Label, centro_x: float) -> void:
	l.visible = l.text != "" and l.text != "(mesa vacía)"
	if not l.visible:
		return
	var f := l.get_theme_font("font")
	var tam := l.get_theme_font_size("font_size")
	var ancho := (f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x if f else 200.0) + 16.0
	l.size.x = ancho
	l.position.x = centro_x - ancho / 2.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", Color(0.24, 0.17, 0.09))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.94, 0.89, 0.75, 0.94)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(1, 2)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	l.add_theme_stylebox_override("normal", sb)


func _etiqueta(texto: String, pos: Vector2, tam: Vector2, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.text = texto
	l.position = pos
	l.size = tam
	return l
