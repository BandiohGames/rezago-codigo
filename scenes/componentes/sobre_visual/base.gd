extends Control
## SOBRE_VISUAL, capa 1 de 4: el estado y lo que comparten todas las caras (los parámetros de la carta, el desgaste,
## el texto). Capas: base → marcas → franqueo → caras → sobre_visual.gd (arriba: el dibujo completo).
## SOBRE_VISUAL: el sobre dibujado por código (frente con estampilla y matasellos; dorso con solapa y
## lacre). Se anima con números: `flip` (voltearlo), `flap` (abrir la solapa), `asoma` (la carta que
## sale o entra por la boca), `lacre_t` (derramar la cera nueva) y `lacre_roto` (partir el lacre viejo).
## No decide nada: lo mueven `mesa_lectura.gd` y `sello_anim.gd`.
##
## Orden de dibujo, de atrás hacia delante: sombra → solapa levantada → carta que asoma → cuerpo del
## sobre → (solapa cerrada y lacre). Así la carta entra y sale POR la boca y nunca atraviesa el papel.
## `capa` deja dibujar solo una parte (1 = lo de atrás, 2 = el cuerpo) para meter algo entre medias.
##
## Los datos del sobre (color del papel, estampilla, franjas) salen de la carta con `parametros()`:
## una misma carta se ve siempre igual, y cartas distintas no se parecen.

const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")

const ESTAMPILLAS := [Color("c9824a"), Color("4f7fa8"), Color("6a9a5a"), Color("b8575a"), Color("8a6aa8"), Color("c7a640")]
const LACRE_VIEJO := Color("7d2a2a")

var dorso := false:
	set(v):
		dorso = v
		queue_redraw()
var flip := 0.0:                 # 0 y 1 = de frente; 0.5 = de canto
	set(v):
		flip = v
		queue_redraw()
var flap := 0.0:                 # 0 = solapa cerrada, 1 = abierta del todo
	set(v):
		flap = v
		queue_redraw()
var asoma := 0.0:                # 0..1: la carta asomando por la boca del sobre
	set(v):
		asoma = v
		queue_redraw()
var lacre_color := Color(0, 0, 0, 0)
var lacre_t := 0.0:
	set(v):
		lacre_t = v
		queue_redraw()
var lacre_emblema := ""
var lacre_sello := ""            # (21-oct) el emblema del lacre del remitente (art/objetos/lacres/<emblema>.png); "" = el sello general
var lacre_viejo := false:        # el lacre con que lo selló quien lo mandó
	set(v):
		lacre_viejo = v
		queue_redraw()
var lacre_roto := 0.0:           # 0 = entero, 1 = partido y caído
	set(v):
		lacre_roto = v
		queue_redraw()
var lacre_brillo := 0.0:         # un halo que invita a pulsar el lacre
	set(v):
		lacre_brillo = v
		queue_redraw()
var capa := 0:                   # 0 = todo, 1 = lo de atrás, 2 = el cuerpo
	set(v):
		capa = v
		queue_redraw()
var papel := Color("e9dcc0")
var papel_carta := Color("ece3c6")
var franjas := false
var franja_color := Color("b23a3a")
var estampilla := Color("c9824a")
## Qué lleva pegado en la esquina, según `estampilla:` del sobre en la carta ("" = una estampilla común).
## H06 (auditoría): antes se dibujaba siempre la misma estampilla dentada y el tipo solo se
## escribía como texto encima; ahora se ve lo que la carta dice (a lápiz, de goma, ninguna…).
var tipo_estampilla := "":
	set(v):
		tipo_estampilla = v
		_al_cambiar_estampilla()
## El matasellos de la carta (`matasellos:` del sobre, p. ej. "CALAMA 3 JUL 96"): la ciudad va en el aro y la
## fecha al medio, como en un fechador de verdad. "" = el de Santiago, sin fecha legible.
var matasellos := ""
## Sobres comunes del saco: `ventana` = cuenta de empresa (membrete impreso, la dirección a máquina
## detrás de la ventana, franqueo pagado impreso); `kraft` = sobre de papel café con la etiqueta pegada y la
## franqueadora roja. (Las comunes también pueden ser cartas a mano: esas son un sobre normal.)
var ventana := false
var kraft := false
var empresa := ""               # el remitente impreso (cuenta o kraft)
## (Esteban: «tengo que distinguir una rara sin leerla, pero no por el sobre»): lo que hace rara a una carta
## es que el correo NO PUDO ENTREGARLA. Por eso llega con el timbre violeta de NO ENTREGADA y el motivo marcado a
## lápiz por el cartero de la ruta (desconocido, dirección insuficiente, no reclamada, sin franqueo). "" = una
## común. Violeta porque es la tinta de almohadilla de los carteros de la calle (la de siempre en Correos); el
## sello rojo de REZAGO es otro: el de la mesa del jugador, su decisión final. Tito lo dice la noche 1.
var motivo_rezago := ""
const MOTIVOS_REZAGO := ["Desconocido", "Dir. insuficiente", "No reclamada", "Sin franqueo"]   # i18n
var sombra := true
var fuente := "res://art/fonts/patrick_hand.ttf"
var tinta := Color("2a2a2a")
var titulo := ""
var principal := ""             # la dirección (o el remitente, por detrás)
## (18-oct) Lo escrito en el sobre se SUBRAYA con el marcador para anotarlo: los rectángulos de cada línea del
## `principal` (lo llena el dibujo, en coordenadas de este nodo) y cuáles están subrayadas (las pone la mesa).
var rects_lineas: Array = []
var subrayadas: Array = []
## Lo que tapa una mancha de agua en la dirección (la dirección lo marca con «▒»): se dibuja desvaído, con la mancha
## encima, justo ahí. A simple vista no se lee; con la lupa, se alcanza (carta de Teresa).
var bajo_mancha := ""
var _mancha_pos := Vector2(-1, -1)   # el centro de esa mancha (px del sobre); (-1, -1) si no hay
var _oculto: Dictionary = {}          # lo que tapa la mancha: dónde y cómo se escribió (lo lee la lupa, ver Oculto)
var _capa_oculto: Control = null


## Lo que tapa la mancha, escrito entero en una capa que solo dibuja el cristal de la lupa (lente.gd, CAPA_ESCRITO):
## en la pantalla queda la tinta corrida, apenas; bajo la lupa se lee.
## (virtual) el tipo de estampilla cambió: `franqueo.gd` carga su dibujo AHORA, fuera del `_draw` (cargarlo dentro del dibujo
## lo mostraba en blanco).
func _al_cambiar_estampilla() -> void:
	pass


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # las estampillas ilustradas se ven nítidas al achicarse
	_capa_oculto = Oculto.new()
	_capa_oculto.visibility_layer = 1 << 10
	add_child(_capa_oculto)


class Oculto extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(-4000, -4000, 8000, 8000))
		var sv := get_parent()
		_aro(sv)
		var o: Dictionary = sv._oculto
		if o.is_empty():
			return
		draw_set_transform_matrix(sv._m_actual())
		var col: Color = o["tinta"]
		for d in [Vector2(0.35, 0.3), Vector2(-0.3, 0.4)]:   # corrida por el agua, pero se lee
			draw_string(o["fuente"], o["pos"] + d, o["texto"], HORIZONTAL_ALIGNMENT_LEFT, -1, o["tam"], Color(col, 0.12))
		draw_string(o["fuente"], o["pos"], o["texto"], HORIZONTAL_ALIGNMENT_LEFT, -1, o["tam"], Color(col, 0.4))

	## (playtest 15-oct: «QUELLÓN se lee sin lupa, y con la lupa se ve dos veces»): la ciudad del matasellos, nítida y
	## en su aro, solo para el cristal; en la pantalla queda corrida (`_matasellos`)
	func _aro(sv: Node) -> void:
		var a: Dictionary = sv._oculto_aro
		if a.is_empty() or sv.dorso:
			return
		var f: Font = a["fuente"]
		var txt: String = a["texto"]
		var tam: int = a["tam"]
		var r: float = a["r"]
		var paso := minf((tam * 0.62) / r, PI * 0.95 / maxf(txt.length(), 1))
		for i in txt.length():
			var ang: float = -PI / 2.0 + (i - (txt.length() - 1) / 2.0) * paso
			var pos: Vector2 = a["pos"] + Vector2.from_angle(ang) * r
			draw_set_transform_matrix(sv._m_actual() * Transform2D(ang + PI / 2.0, pos))
			var ch := txt.substr(i, 1)
			draw_string(f, Vector2(-f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x / 2.0, tam * 0.35), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, a["tinta"])
		draw_set_transform_matrix(sv._m_actual())
var _mancha_r := 0.0
var _oculto_aro: Dictionary = {}   # la ciudad del matasellos, si la lee la lupa: { pos, r, texto, tam, tinta, fuente }
var secundario := ""            # membrete, estampilla, matasellos…
## Cuánto sobresale la carta con asoma = 1, como fracción del alto del sobre (la mesa usa el mismo
## número para el arrastre y para que la carta doblada calce justo con la que asoma).
const ASOMA_ALTO := 0.42
## Dónde se juntan las costuras de las solapas de los lados (la V del dorso), como fracción del alto.
const CRUCE := 0.42
## El corte del abrecartas a lo largo del borde de arriba: hasta dónde llegó la hoja (0..1). La tira
## que queda por encima de la ranura se levanta un poco (`tira_alza`) y, al terminar, se desprende.
var corte_x := 0.0:
	set(v):
		corte_x = v
		queue_redraw()
var tira_alza := 0.0:
	set(v):
		tira_alza = v
		queue_redraw()
var tira_fuera := false:
	set(v):
		tira_fuera = v
		queue_redraw()
## Un sobre NUEVO de la oficina (para reenviar la carta): frente limpio con el membrete de Correos y
## los datos pasados en limpio; por detrás un bolsillo de borde recto con la muesca del pulgar.
var nuevo := false:
	set(v):
		nuevo = v
		queue_redraw()
## Los sellos de goma que golpearon el frente: [{ sello, pos: Vector2 0..1, rot }].
var marcas_tinta: Array = []:
	set(v):
		marcas_tinta = v
		queue_redraw()
## ¿La carta está dentro? Con la solapa abierta se ve por la boca (si no, se ve el interior vacío).
var con_carta := true:
	set(v):
		con_carta = v
		queue_redraw()
## Lo que la lupa puede leer en este sobre, dibujado como algo que se VE pero no se entiende a simple
## vista (una huella, una mancha, unos trazos a lápiz). [{ zona, lado: "frente"|"dorso", rect: Rect2 0..1 }]
var marcas: Array = []:
	set(v):
		marcas = v
		queue_redraw()
var brillo := 0.0:               # 0..1, luz de "hover"
	set(v):
		brillo = v
		queue_redraw()


## Aspecto de una carta (solo depende de ella): { papel, papel_carta, franjas, franja_color, estampilla }.
static func parametros(c: Dictionary) -> Dictionary:
	var h: int = absi(str(c.get("id", "")).hash())
	var plantilla: String = str(c.get("plantilla", ""))
	var base := Color("e9dcc0")
	if plantilla in ["oficio", "documento_oficial", "aviso_empresa"]:
		base = Color("e7e4d8")
	elif plantilla == "carta_amarillenta":
		base = Color("d8c288")
	elif plantilla == "carta_nino":
		base = Color("f0e6cf")
	var franja_cols := [Color("b23a3a"), Color("2f5a9a")]
	return {
		"papel": base,
		"papel_carta": Estilo.plantilla(plantilla)["papel"],
		"franjas": (h % 5 == 0) and plantilla not in ["oficio", "documento_oficial", "carta_amarillenta"],
		"franja_color": franja_cols[(h / 7) % 2],
		"estampilla": ESTAMPILLAS[h % ESTAMPILLAS.size()],
		"tipo_estampilla": str(c.get("sobre", {}).get("estampilla", "")).get_slice(" ", 0),
		"matasellos": str(c.get("sobre", {}).get("matasellos", "")),
		"motivo": motivo_de(c),
		# el emblema del lacre: lo fija `sello:` en el sobre de la carta, solo si el sobre dice quién escribe (nunca delata más que eso)
		"sello": str(c.get("sobre_es", c.get("sobre", {})).get("sello", "")),
	}


## Por qué el correo no pudo entregarla (solo las cartas de la historia; las comunes del saco no tienen).
## `rezago:` en el sobre de la carta lo fija; si no, sale de lo que se VE en el sobre.
static func motivo_de(c: Dictionary) -> String:
	if not c.has("noche"):
		return ""
	var sob: Dictionary = c.get("sobre_es", c.get("sobre", {}))   # (el original: ver Datos._con_original)
	if sob.has("rezago"):
		return str(sob["rezago"])
	var te := str(sob.get("estampilla", ""))
	if te.begins_with("sin_estampilla") or te.begins_with("dibujada"):
		return "Sin franqueo"   # (sin traducir: es la clave de MOTIVOS_REZAGO; se traduce al dibujarlo)
	var frente := str(sob.get("frente", ""))
	var ms := str(sob.get("matasellos", ""))
	for viejo in ["1979", "1985", "1989", " 79", " 85", " 89"]:
		if ms.ends_with(viejo):
			return "No reclamada"
	if "«" in frente or frente.begins_with("Para ") or frente.begins_with("Al ") or frente.begins_with("A la "):
		return "Desconocido"
	var con_numero := false
	for ch in frente:
		if ch.is_valid_int():
			con_numero = true
	return "Desconocido" if con_numero else "Dir. insuficiente"


func aplicar(c: Dictionary) -> void:
	_semilla = absi(hash(str(c.get("id", ""))))
	# un leve torcido, el suyo (nadie deja un sobre perfectamente derecho): ±1°
	pivot_offset = size / 2.0
	rotation = (float(_semilla % 1000) / 1000.0 - 0.5) * 0.035
	var p := parametros(c)
	papel = p["papel"]
	papel_carta = p["papel_carta"]
	franjas = p["franjas"]
	franja_color = p["franja_color"]
	estampilla = p["estampilla"]
	tipo_estampilla = p["tipo_estampilla"]
	matasellos = p["matasellos"]
	motivo_rezago = p["motivo"]
	lacre_sello = p["sello"]
	ventana = false
	kraft = false
	empresa = ""
	queue_redraw()


var _semilla := 0   # cada sobre se gasta distinto (sale del id de la carta)
var _m := Transform2D.IDENTITY   # la transformación del cuerpo en este cuadro (para volver después de girar letras)


func _m_actual() -> Transform2D:
	return _m


## (19-oct) Para el halo del tutor, en coordenadas globales y al cuadro: la solapa (el triángulo que se abre y se
## cierra, la misma cuenta que `_solapa_levantada` y las caras) y lo que se ve de la carta por encima del borde.
func solapa_global() -> PackedVector2Array:
	var w := size.x
	var h := size.y
	var tri := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w * 0.5, 0)])
	if flap >= 0.5:
		tri[2].y = -h * 0.40 * (flap - 0.5) * 2.0
	else:
		tri[2].y = lerpf(h * (0.56 if dorso else 0.48), 0.0, flap * 2.0)
	return (get_global_transform() * _m) * tri


func carta_fuera_global() -> PackedVector2Array:
	var w := size.x
	var alto := asoma * size.y * ASOMA_ALTO
	if alto < 1.0:
		return PackedVector2Array()
	var y0 := -alto + 2.0 * w / 120.0
	return (get_global_transform() * _m) * PackedVector2Array([Vector2(w * 0.1, y0), Vector2(w * 0.9, y0), Vector2(w * 0.9, 0), Vector2(w * 0.1, 0)])


## El roce de haber andado en sacos y bolsillos (Esteban: "que no se vean tan planos, perfectos y
## rectos; nada exagerado"): los bordes un poco amarillentos. Cada sobre, el suyo.
## Dónde empieza el sobre por arriba: 0, o la línea del corte si el abrecartas ya le quitó la tira.
func _arriba(k: float) -> float:
	return 1.7 * k if tira_fuera and corte_x > 0.0 else 0.0


func _desgaste(w: float, h: float, k: float) -> void:
	if nuevo:
		return   # los sobres nuevos de la oficina están impecables
	var rng := RandomNumberGenerator.new()
	rng.seed = _semilla
	var tono := Color(0.45, 0.32, 0.12, 0.10 + rng.randf() * 0.06)
	var transparente := Color(tono.r, tono.g, tono.b, 0.0)
	var b := 7.0 * k
	var top := _arriba(k)
	Dibujo.degradado_h(self, Rect2(0, top, b, h - top), tono, transparente)
	Dibujo.degradado_h(self, Rect2(w - b, top, b, h - top), transparente, tono)
	Dibujo.degradado_v(self, Rect2(0, top, w, b), tono, transparente)
	Dibujo.degradado_v(self, Rect2(0, h - b, w, b), transparente, tono)
	# (auditoría 26-oct) sin la esquina gastada: salía en el mismo lugar por delante y por detrás, y se leía como un doblez raro
	# (26-oct, Esteban: «una línea en medio del sobre, demasiado simplificada») sin el doblez del bolsillo: era una raya recta de lado a lado


# ------------------------------------------------------------ lo de atrás


## La solapa ya levantada: un triángulo por encima del borde superior (se ve su cara interior).
func _solapa_levantada(w: float, h: float, cx: float) -> void:
	var f := (flap - 0.5) * 2.0
	var alto_f := h * 0.40 * f
	var arista := papel.darkened(0.42)
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(cx, -alto_f)]), papel.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.12, -0.5), Vector2(w * 0.88, -0.5), Vector2(cx, -alto_f * 0.78)]), papel.darkened(0.08))
	draw_polyline(PackedVector2Array([Vector2(1.0, 0.5), Vector2(cx, -alto_f), Vector2(w - 1.0, 0.5)]), arista, 1.0)
	if nuevo:   # la franja de goma en el borde de la solapa (brilla un poco)
		var g := 0.9
		draw_polyline(PackedVector2Array([Vector2(w * 0.06, -alto_f * 0.06), Vector2(cx, -alto_f * g), Vector2(w * 0.94, -alto_f * 0.06)]),
			Color(0.85, 0.75, 0.45, 0.55), 2.0, true)


## La carta que sale o entra por la boca. Se dibuja entre el interior y las solapas (ver `_draw`): se
## ve en el triángulo de la boca y por encima del borde; lo de más abajo lo tapan las solapas.
func _carta_asomada(w: float, h: float, k: float) -> void:
	var alto := asoma * h * ASOMA_ALTO
	# (20-oct, Esteban: «el corte se ve como una imagen puesta encima, no da la ilusión de que se abrió el sobre») la
	# carta que asoma es papel de verdad: borde de arriba apenas irregular, más oscuro hacia la boca (donde entra al
	# sobre y le da la sombra de la solapa), renglones que se transparentan y un doblez; sin contorno duro
	var x0 := w * 0.1
	var ancho := w * 0.8
	var y0 := -alto + 2.0 * k
	var y1 := h * 0.5
	var borde := PackedVector2Array()
	var pasos := maxi(int(ancho / (2.0 * k)), 4)
	for q in pasos + 1:
		var u := float(q) / pasos
		borde.append(Vector2(x0 + ancho * u, y0 + sin(u * 23.0) * 0.18 * k + sin(u * 7.0 + 1.0) * 0.12 * k))
	var cuerpo := borde.duplicate()
	cuerpo.append(Vector2(x0 + ancho, y1))
	cuerpo.append(Vector2(x0, y1))
	var sombra := PackedVector2Array()
	for q in cuerpo:
		sombra.append(q + Vector2(1.2, 1.4) * k * 0.5)
	draw_colored_polygon(sombra, Color(0, 0, 0, 0.2))
	var arriba_c := papel_carta.lightened(0.02)
	var abajo_c := papel_carta.darkened(0.30)   # hacia la boca: ya está dentro del sobre
	var cols := PackedColorArray()
	for q in cuerpo:
		cols.append(arriba_c.lerp(abajo_c, clampf((q.y - y0) / maxf(y1 - y0, 1.0), 0.0, 1.0) * 1.35))
	draw_polygon(cuerpo, cols)
	# lo escrito se transparenta, muy tenue
	for n in 3:
		var yy := y0 + (alto * (0.22 + 0.26 * n))
		draw_line(Vector2(x0 + ancho * 0.1, yy), Vector2(x0 + ancho * (0.82 - 0.12 * n), yy), Color(0.2, 0.2, 0.3, 0.07), 0.7 * k)
	draw_line(Vector2(x0 + 0.5, y0 + 1.0), Vector2(x0 + 0.5, y1), Color(1, 1, 1, 0.22), 1.0)             # el canto izquierdo, con luz
	draw_line(Vector2(x0 + ancho - 0.5, y0 + 1.0), Vector2(x0 + ancho - 0.5, y1), Color(0, 0, 0, 0.12), 1.0)   # el derecho, en sombra
	draw_polyline(borde, papel_carta.darkened(0.14), 0.7, true)                                       # el filo de arriba
	var luz := PackedVector2Array()
	for q in borde:
		luz.append(q + Vector2(0, 0.9 * k))
	draw_polyline(luz, Color(1, 1, 1, 0.32), 0.6, true)                                               # y su reflejo
	draw_line(Vector2(x0 + 1.0, y0 + alto * 0.62), Vector2(x0 + ancho - 1.0, y0 + alto * 0.62), Color(0, 0, 0, 0.07), 0.8)   # el doblez


# ------------------------------------------------------------- el cuerpo


## EL MATASELLOS DE ORIGEN (Esteban: «como los sellos de cada ciudad de Papers, Please»): cada
## oficina tiene SU fechador y se reconoce de un vistazo, sin leer: la forma (aro doble, octógono minero, aro de
## puntos de las oficinas de pueblo, la máquina rectangular de Santiago), un emblema al centro (el ancla de
## Valparaíso, el pez de Quellón, el pico y la pala de Calama…), la tinta (negra de oficina, violeta de pueblo) y la
## ciudad escrita alrededor, con CHILE abajo y la fecha. Las ondas que anulan la estampilla, a la derecha.
const OFICINAS := {
	"SANTIAGO": {"forma": "maquina", "emblema": "estrella"},
	"VALPARAÍSO": {"forma": "aro", "emblema": "ancla"},
	"CONCEPCIÓN": {"forma": "aro", "emblema": "puente"},
	"CALAMA": {"forma": "octogono", "emblema": "pico"},
	"CHUQUICAMATA": {"forma": "octogono", "emblema": "castillete"},
	"QUELLÓN": {"forma": "puntos", "emblema": "pez", "tinta": "violeta"},
	"TEMUCO": {"forma": "aro", "emblema": "araucaria"},
	"OSORNO": {"forma": "aro", "emblema": "volcan"},
	"LA SERENA": {"forma": "aro", "emblema": "faro"},
	"ANTOFAGASTA": {"forma": "octogono", "emblema": "portada"},
	"PUERTO MONTT": {"forma": "puntos", "emblema": "barco", "tinta": "violeta"},
	"RANCAGUA": {"forma": "aro", "emblema": "corneta"},
	"TALCA": {"forma": "aro", "emblema": "racimo"},
	"CHILLÁN": {"forma": "puntos", "emblema": "corneta", "tinta": "violeta"},
	"LOS ÁNGELES": {"forma": "aro", "emblema": "araucaria"},
	"CURICÓ": {"forma": "aro", "emblema": "racimo"},
}


## Los motivos de las estampillas comunes (las ilustradas están en `art/estampillas/`; ver `franqueo.gd`). Cada carta sin
## estampilla propia toma uno según su id: no cambiar el orden ni agregar, o cambian las estampillas de todas las cartas.
const MOTIVOS := ["copihue", "condor", "moai", "volcan", "faro", "velero", "retrato"]


## Los rectángulos de cada línea de la dirección (para saber dónde hace clic el marcador) y, detrás del texto, la
## banda amarilla de las que ya están subrayadas.
func _bandas_del_principal(f: Font, y0: float, ancho: float, tam_p: int, k: float) -> void:
	rects_lineas = []
	if dorso or nuevo:
		return
	var y := y0
	var li := 0
	for linea in principal.split("\n"):
		# (20-oct, Esteban: «que el subrayado siga el texto, que no haya destacado donde no hay texto») si la línea se parte en
		# dos, cada pedazo lleva su propia banda, del largo de SU texto; antes la banda era del ancho del bloque entero
		var tp := TextParagraph.new()
		tp.add_string(linea, f, tam_p)
		tp.width = ancho
		var alto := f.get_multiline_string_size(linea, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam_p).y
		var caja := Rect2()
		var yl := y - f.get_ascent(tam_p)
		var n := maxi(tp.get_line_count(), 1)
		var alto_l := alto / float(n)
		for s in n:
			var largo_l := tp.get_line_size(s).x if tp.get_line_count() > 0 else minf(f.get_string_size(linea, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_p).x, ancho)
			var rs := Rect2(9.0 * k, yl + alto_l * s, largo_l + 2.0 * k, alto_l)
			caja = rs if s == 0 else caja.merge(rs)
			if li in subrayadas:
				draw_rect(rs.grow(0.5 * k), Color(0.98, 0.88, 0.25, 0.55))
		rects_lineas.append(caja)
		y += alto
		li += 1


## El rectángulo de la ventanita (donde se ve la dirección a máquina).
func rect_ventana(w: float, h: float, k: float) -> Rect2:
	return Rect2(9.0 * k, h * 0.44, w * 0.58, h * 0.34)


## El frente de una cuenta (ventanita) o de un sobre kraft: el remitente IMPRESO arriba a la izquierda, como en los
## sobres de verdad (el nombre en mayúsculas con su filete, la dirección chica debajo; nada de logos redondos),
## el recuadro de FRANQUEO PAGADO (cuenta) o la marca roja de la franqueadora (kraft) arriba a la derecha, y la
## dirección detrás de la ventana o en una etiqueta pegada. Sin estampilla ni matasellos.
const LOGOS := [Color("8a2f2a"), Color("2a4a7a"), Color("2f5f45"), Color("6a4a1e"), Color("4a3a6a"), Color("1f5560")]


func _dibujo_texto(w: float, h: float, k: float) -> void:
	var f: Font = Estilo.fuente(fuente)
	if f == null or flip > 0.28 and flip < 0.72 or (nuevo and dorso):
		return
	if (ventana or kraft) and not dorso:   # a máquina, detrás de la ventana (o en la etiqueta)
		var vr := rect_ventana(w, h, k)
		var tv := int(maxf(6.4 * k, 5.0))
		while tv > 4 and f.get_multiline_string_size(principal, HORIZONTAL_ALIGNMENT_LEFT, vr.size.x - 6.0 * k, tv).y > vr.size.y - 4.0 * k:
			tv -= 1
		rects_lineas = [vr]   # la ventanita entera cuenta como una sola línea subrayable
		if 0 in subrayadas:
			draw_rect(vr.grow(-1.5 * k), Color(0.98, 0.88, 0.25, 0.5))
		draw_multiline_string(f, vr.position + Vector2(3.5 * k, 3.0 * k + tv), principal, HORIZONTAL_ALIGNMENT_LEFT, vr.size.x - 6.0 * k, tv, -1, tinta)
		return
	var y0 := h * (0.71 if dorso else 0.40)
	var ancho := w - 20.0 * k
	var x0 := 10.0 * k
	var alinea := HORIZONTAL_ALIGNMENT_LEFT
	if dorso:   # (19-oct, Esteban: «el remitente queda en los pliegues») centrado en la solapa de abajo, lejos de las costuras
		ancho = w * 0.52
		x0 = (w - ancho) * 0.5
		alinea = HORIZONTAL_ALIGNMENT_CENTER
	if nuevo:   # deja libre la columna de la derecha, donde caen los sellos
		ancho = w * 0.62 - 10.0 * k
	if dorso and flap >= 0.5:
		y0 = h * 0.74
	var tam_s := int(maxf(5.5 * k, 5.0))
	# La línea chica (membrete, inscripción) cae a la altura del timbre de NO ENTREGADA: se corta antes de él
	var ancho_s := ancho if motivo_rezago == "" else w * 0.58 - 10.0 * k
	var libre := h - y0 - 7.0 * k
	var tam_p := int(maxf(8.0 * k * (1.0 if not dorso else 0.85), 6.0))
	while tam_p > 5:   # si no cabe, la letra se achica hasta que quepa
		var alto := f.get_multiline_string_size(principal, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam_p).y if principal != "" else 0.0
		if secundario != "" and not dorso:
			alto += f.get_multiline_string_size(secundario, HORIZONTAL_ALIGNMENT_LEFT, ancho_s, tam_s).y + 3.0 * k
		if alto <= libre:
			break
		tam_p -= 1
	var alto_p := 0.0
	_mancha_pos = Vector2(-1, -1)
	var habia := not _oculto.is_empty()
	_oculto = {}
	if principal != "" and "▒" in principal and not dorso:
		# (Esteban: «lo que tapa la dirección son cuadrados negros, no la mancha»): se escribe hasta donde llega el
		# agua; lo de abajo, desvaído y corrido, y la mancha encima (la dibuja la capa de marcas en `_mancha_pos`)
		var lineas := principal.split("
")
		var paso := f.get_height(tam_p)
		for li in lineas.size():
			var y := y0 + li * paso
			var linea: String = lineas[li]
			var i := linea.find("▒")
			if i < 0:
				draw_string(f, Vector2(10.0 * k, y), linea, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam_p, tinta)
				continue
			var antes := linea.substr(0, i)
			draw_string(f, Vector2(10.0 * k, y), antes, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam_p, tinta)
			var x := 10.0 * k + f.get_string_size(antes, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_p).x
			var oculto := bajo_mancha if bajo_mancha != "" else linea.substr(i)
			var largo := f.get_string_size(oculto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_p).x
			for d in [Vector2(0.5, 0.4), Vector2(-0.4, 0.6), Vector2.ZERO]:   # la tinta corrida por el agua
				draw_string(f, Vector2(x, y) + d * k, oculto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_p, Color(tinta, 0.03))
			_mancha_pos = Vector2(x + largo * 0.5, y - tam_p * 0.35)
			_oculto = {"pos": Vector2(x, y), "texto": oculto, "fuente": f, "tam": tam_p, "tinta": tinta}
			_mancha_r = largo * 0.5 + 3.0 * k
		alto_p = paso * lineas.size()
	if _capa_oculto and (habia or not _oculto.is_empty()):
		_capa_oculto.queue_redraw()
	if principal != "" and not ("▒" in principal and not dorso):
		_bandas_del_principal(f, y0, ancho, tam_p, k)
		draw_multiline_string(f, Vector2(x0, y0), principal, alinea, ancho, tam_p, -1, tinta)
		alto_p = f.get_multiline_string_size(principal, alinea, ancho, tam_p).y
	if secundario != "" and not dorso:
		draw_multiline_string(f, Vector2(10.0 * k, y0 + alto_p + 3.0 * k), secundario, HORIZONTAL_ALIGNMENT_LEFT, ancho_s, tam_s, -1, Color(tinta.r, tinta.g, tinta.b, 0.55))
	if titulo != "":   # (19-oct) en el dorso, centrado arriba: dentro de la solapa, lejos de sus bordes (antes lo cortaba la línea)
		if dorso:
			draw_string(f, Vector2(0.0, 8.0 * k), titulo, HORIZONTAL_ALIGNMENT_CENTER, w, int(maxf(4.5 * k, 4.0)), Color(0, 0, 0, 0.22))
		else:
			draw_string(f, Vector2(4.0 * k, 8.0 * k), titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, int(maxf(4.5 * k, 4.0)), Color(0, 0, 0, 0.22))


## Dónde quedó la mancha de agua sobre la dirección (0..1 del sobre), para la lupa; (-1, -1) si no hay.
func punto_mancha() -> Vector2:
	if _mancha_pos.x < 0.0 or size.x <= 0.0:
		return Vector2(-1, -1)
	return _mancha_pos / size
