extends Node
## JUEGO, capa 1 de 5: el estado de la partida y las consultas simples (qué carta es, si llegó, si se leyó).
## Capas: base → pistas → fundamento → barrio → noche → juego.gd (el autoload).

## REGLA DE ARQUITECTURA: este script NO sabe de nodos ni de pantallas. Los
## paneles lo llaman y se repintan con sus señales. Eso permite probarlo sin
## abrir ninguna escena y reutilizarlo en el modo infinito.

signal noche_iniciada(noche: int)
signal hecho_descubierto(hecho_id: String, carta_id: String)
signal alfiler_cambiado(carta_id: String, lugar_id: String)
signal carta_timbrada(carta_id: String)
signal noche_cerrada(resumen: Dictionary)

## Todo número de balance vive acá (después irá a un panel F2).
var tuning := {
	"sueldo_base": 2000,
	"pago_carta": 800,
	"descuento_error": 300,
	"propina": 500,
	"bonus_fundamento": 300,   # Lo mismo que cuesta un error (antes 200)
	"fundamento_activo": true,
	"hilos_con_propina": ["romantico", "suelta"],
	"ficha": 300,            # lo que cuesta cada llamada contestada (va a la planilla; se descuenta en la Madrugada)
	"plata_inicial": 1000,   # el adelanto con que se empieza (para que el teléfono sirva desde la noche 1)
	# lo que cuesta vivir: se descuenta en la Madrugada de cada noche (si no alcanza, Tito fía). La once y
	# la parafina ya no van aquí: se compran donde la Nena (`necesidad` en almacen.json), o se pasa frío.
	"gastos": [["Arriendo de habitación (pensión)", 2500], ["Locomoción colectiva (regreso)", 400]],   # i18n
	# el saco (bloque 4): los sobres comunes que se clasifican al empezar cada noche, relajado y sin
	# reloj; paga por cada uno puesto en su casillero al primer intento
	"saco_activo": true,
	"saco_por_noche": [8, 10, 12, 12, 14],
	"pago_saco": 50,
}

## Se asigna a `Datos` al arrancar; los tests le ponen una instancia propia.
var datos: Node = null

var noche: int = 1
var pesos: int = 1000
var fichas_usadas: int = 0   # llamadas hechas en toda la partida
## (Esteban eligió la PLANILLA DE LLAMADAS en vez de la alcancía de fichas): las llamadas que
## alguien contestó esta noche, anotadas a lápiz junto al teléfono: [{ numero, lugar }]. Correos las
## descuenta en la boleta de la Madrugada.
var planilla: Array = []
## El número que no está en la guía (79 79 79: el año de la guía). Contesta una sola vez en toda la partida.
const FONO_1979 := "797979"
var llamo_1979 := false
var sono_el_telefono := false   # (D-7) la noche 4 el teléfono sonó solo a las 3:33 (lo conteste o no): Tito lo comenta al día siguiente
## (E3, logros) Las páginas de la libreta donde ya se leyó con la UV lo que Eliseo borró: { lugar: true }.
var uv_libreta: Dictionary = {}
## (E4) Los números rayados en el teléfono que ya contestaron (una vez por partida): { id: true }.
var secretos_llamados: Dictionary = {}
## (playtest 14-oct, «lo de la casa no sirve»): la noche en que Tito te salvó con una sopaipilla (una sola vez en la
## partida; esa noche no se nota que faltó la once). 0 = todavía no.
var sopaipilla_noche: int = 0
## (playtest 15-oct) Los recados que Tito dejó esta noche en el pinche: se guardan con la partida (al continuar, siguen ahí).
var recados_noche: Array = []
## (playtest 15-oct M-6) Lo que dijo el noticiero esta noche: la radio lo deja releer (y se guarda con la partida).
var titulares: Array = []
## Lo que se descubrió de los misterios de fondo: "3" = se contestó la llamada de las 3:33; "ruben" = se supo por teléfono
## de don Rubén Salazar (lo que hace llegar la carta cifrada la última noche; docs/propuestas/PROPUESTA_ZODIACO.md).
var misterio: Dictionary = {}
## Lo que se confirmó por teléfono, por carta: { carta_id: [{ lugar, consulta }] }. Un «sí, aquí vive»
## queda como prueba que se puede clavar en el fundamento (id "tel:<lugar>:<consulta>").
var llamadas: Dictionary = {}
## Lo comprado en el almacén: lo que es para siempre ({ id: true }), lo que se compró para la noche
## que viene y lo que se está usando esta noche (arrays de ids).
var compras: Dictionary = {}
var para_manana: Array = []
var esta_noche: Array = []
## El adelanto: la Nena lo anota en su cuaderno (fiado) y se le paga en la Madrugada de la noche 2.
var fiado: int = 0
## La carta en que Tito ya se comió el pan amasado esta noche (su tercera pista no costó la propina).
var pan_para: String = ""
## (D4, playtest 14-oct) El pan amasado: UNO grande que dura dos noches. "" (no hay), "entero" (en el platillo, sin
## decidir), "para_tito" (guardado en su servilleta), "comido" (con el té: despeja más esta noche) o "convidado"
## (Tito se lo comió y ayudó). `pan_hasta`: la última noche en que todavía está.
var pan_estado: String = ""
var pan_hasta: int = 0
var entrego: int = 0   # contador oculto (se muestra solo en los finales)
var retuvo: int = 0
## carta_id -> { estado, sello, lugar, fundamento:[...], segundos, marcadas:[índices de oración], lupa:[zonas vistas], alfiler:lugar_id }
var estados: Dictionary = {}
## hecho_id -> carta_id donde se descubrió
var hechos: Dictionary = {}
## Huecos de la libreta ya llenos (id del hueco -> true); se ven con la letra del jugador.
var huecos: Dictionary = {}
## carta_id -> { sello, correcta, como } de las cartas de noches ya cerradas (para las cartas condicionales).
## `correcta` = la respuesta valía (archivar un dilema también vale); `como` = lo que le pasó a la carta:
## "entregada" · "casi" (casa bien, timbre mal: igual la abrieron) · "archivada" · "retenida" · "fallada".
var historial: Dictionary = {}
## Páginas de la libreta que el jugador ya abrió (id -> true), en toda la partida.
var paginas_vistas: Dictionary = {}
## "" mientras dure la partida; al cerrar la última noche, "calido", "agridulce" o "malo".
var final: String = ""
var _inicio_carta_msec: Dictionary = {}
## true cuando ya se cerró la noche (el resultado no se puede cambiar ni volver a cobrar).
var noche_cerrada_ya: bool = false
## La carta devuelta (bloque 4, hoja de ruta §3.1): dejada en una casa equivocada, vuelve la noche siguiente
## con el timbre DESCONOCIDO y la nota de quien la recibió. Segunda oportunidad: paga la mitad; otro error y
## queda en rezago (`fallo2`). Máximo DEVUELTAS_POR_NOCHE por noche (las demás esperan). En la última noche
## el error es definitivo (no hay mañana). Decisiones de Esteban,.
const DEVUELTAS_POR_NOCHE := 2
var devueltas: Array = []          # las que esperan volver: [carta_id]
var devueltas_hoy: Array = []      # las que volvieron esta noche: [carta_id]
var notas_devueltas: Dictionary = {}   # carta_id -> { lugar, nota }: de dónde volvió y con qué nota
## Lo que el barrio dejó en la ventanilla y está en la lata de galletas (bloque 4): id -> { noche, visto }.
## Llega la noche siguiente a entregar bien su carta (datos/recuerdos.json).
var recuerdos: Dictionary = {}
## El ÁLBUM DE ESTAMPILLAS. Al resolver una carta perfecta (bien y con los dos hilos que lo prueban)
## se despega su estampilla y va al álbum: { id de estampilla (`SobreVisual.estampilla_de`) -> {noche, carta, visto} }.
## Basta una carta perfecta con esa estampilla.
var estampillas: Dictionary = {}
## El saco de cada noche (bloque 4): noche (texto) -> { sobres, aciertos } cuando ya se repartió.
## Mientras no, las cartas de la noche están adentro, mezcladas con los sobres comunes.
var saco: Dictionary = {}
## Las cartas que ya se apartaron del saco a la bandeja (mientras se reparte; no se guarda: si se sale a
## medio saco, se empieza de nuevo).
var saco_apartadas: Array = []


# ---------------------------------------------------------------- la noche


## Las cartas de la noche `n` que le tocan a esta partida: las condicionales (`si:` / `si_no:`
## "carta_id sello") dependen de cómo se resolvió una carta de una noche anterior.
func _cartas_que_tocan(n: int) -> Array:
	return datos.cartas_de_noche(n).filter(func(c): return _cumple_condicion(c))


func _cumple_condicion(c: Dictionary) -> bool:
	for clave in str(c.get("si_misterio", "")).split(" ", false):   # la carta cifrada: solo si se descubrió TODO lo que pide
		if clave.begins_with("uv:"):   # «uv:aro_5»: se alumbró con la luz negra esa página de la libreta
			if not uv_libreta.has(clave.trim_prefix("uv:")):
				return false
		elif not misterio.has(clave):
			return false
	for cond in c.get("si", []):
		if not _hizo(cond):
			return false
	for cond in c.get("si_no", []):
		if _hizo(cond):
			return false
	return true


## ¿Se resolvió bien esa carta con ese sello? cond = { carta, sello }
## Con "entregar" basta con que la persona la haya recibido y leído: el casi acierto (casa bien, timbre
## DEVUELTA) también la abrió, así que la historia sigue (decisión P-E, auditoría).
func _hizo(cond: Dictionary) -> bool:
	var h: Dictionary = historial.get(cond["carta"], {})
	if h.is_empty():
		return false
	if h["correcta"] and h["sello"] == cond["sello"]:
		return true
	return cond["sello"] == "entregar" and como_quedo(cond["carta"]) == "casi" \
		and str(carta(cond["carta"])["solucion"]["sello"]) == "entregar"


## Lo que le pasó a una carta de una noche ya cerrada ("" si todavía no). Ver `historial`.
## Las partidas guardadas antes del no traen `como`: se deduce de lo que sí traen.
func como_quedo(carta_id: String) -> String:
	var h: Dictionary = historial.get(carta_id, {})
	if h.is_empty():
		return ""
	if h.has("como"):
		return str(h["como"])
	if h["correcta"]:
		return "archivada" if h["sello"] == "rezago" else "entregada"
	return "fallada"


## Una condición de los párrafos condicionales y del epílogo: `llego:<carta>`, `archivada:<carta>`, `casi:<carta>`,
## `retuvo` (guardaste alguna) o `entrego`; con `!` delante, al revés. Varias separadas por espacio: todas.
func cumple(cond: String) -> bool:
	for una in cond.split(" ", false):
		var neg := una.begins_with("!")
		var p := una.trim_prefix("!").split(":")
		var si := true
		match p[0]:
			"misterio":   # (18-oct) algo que se descubrió de un misterio de fondo (ver `misterio`)
				si = misterio.has(p[1])
			"llego":
				si = llego(p[1])
			"archivada", "casi":   # casi = casa bien, timbre mal (igual la abrieron)
				si = como_quedo(p[1]) == p[0]
			"retuvo":
				si = retuvo > 0
			"entrego":
				si = entrego > 0
			"compro":   # (playtest 15-oct D-9) un regalo de la tienda de la Nena (la bufanda, la colecta, los geranios)
				si = compras.has(p[1])
			_:
				push_warning("Juego.cumple: condición desconocida «%s»" % una)
		if si == neg:
			return false
	return true


## ¿Le llegó a quien era, y la abrió? Es lo que el barrio puede comentar al día siguiente.
## Archivar un dilema es una respuesta válida, pero la carta no llegó a nadie (H02, auditoría).
func llego(carta_id: String) -> bool:
	return como_quedo(carta_id) in ["entregada", "casi"]


## ¿Hay cartas escritas para la noche siguiente?
func hay_siguiente_noche() -> bool:
	return not datos.cartas_de_noche(noche + 1).is_empty()


## Las cartas de esta noche: las suyas y, al final, las devueltas de noches anteriores.
func cartas_de_la_noche() -> Array:
	return _cartas_que_tocan(noche) + devueltas_hoy.map(func(id): return carta(id))


func es_devuelta(carta_id: String) -> bool:
	return carta_id in devueltas_hoy


func carta(id: String) -> Dictionary:
	return datos.cartas.get(id, {})


## La lámpara UV aparece una noche (Tito la encuentra en la caja del Eliseo) y desde ahí queda en la mesa para TODAS las
## cartas. Antes salía solo en las que escondían algo: confundía («¿por qué hoy no hay UV?») y delataba la carta.
func uv_disponible() -> bool:
	var desde := 99
	for c in datos.cartas.values():
		if "uv" in c.get("herramientas", []):
			desde = mini(desde, int(c.get("noche", 99)))
	return noche >= desde


## Lo que la lupa y la lámpara UV ya mostraron de esa carta: [{zona, texto, uv}] (para repintar el visor).
## Lo que dice el sobre (destinatario y dirección) se lee a SIMPLE VISTA: no es de la lupa (
## Esteban, con la carta de Rosa: "me dice lo que ya sabía"). Esas zonas se anotan solas al poner el sobre
## en la mesa (`leer_sobre`), no se ofrecen en el cristal y no van en la nota de la lupa.
const ZONAS_A_LA_VISTA := ["sobre.direccion", "sobre.destinatario"]


# ------------------------------------------------------------------- alfiler


## La carta que el jugador tiene delante (sobre en la mesa o ya abierto), o "".
func carta_activa() -> String:
	for id in estados:
		if estados[id]["estado"] in ["en_mesa", "abierta"]:
			return id
	return ""


# ------------------------------------------------------------------ pistas


## La nota con que volvió una carta devuelta es un hecho más: se anota en la libreta al tomar el sobre.
const HECHO_DEVUELTA := "f_devuelta_"


## El texto de un hecho encontrado, para la libreta y la lista del hilo.
func texto_hecho(h: String) -> String:
	if h.begins_with(HECHO_DEVUELTA):
		var d: Dictionary = notas_devueltas.get(h.trim_prefix(HECHO_DEVUELTA), {})
		return tr("Volvió de %s: %s") % [datos.direccion(str(d.get("lugar", ""))), str(d.get("nota", ""))]
	return str(carta(str(hechos.get(h, ""))).get("hechos", {}).get(h, h))


# ----------------------------------------------------------------- respuesta


# ------------------------------------------------------------------ fundamento con hilo
# Fundamentar es CRUZAR, como la inspección de Papers, Please: con el hilo rojo se une un hecho que
# encontraste en la carta con lo que lo confirma (una página de la libreta, una casa del mapa). Cada cruce
# se guarda como "hecho|confirma" en `fundamento` (máx. 2). Un cruce vale si el hecho es una pista de la
# carta y lo que lo confirma apunta a su casa (o es una de sus pistas, si la solución no tiene casa).

const LINEAS_FUNDAMENTO := [
	"Tito: «Usted sí que lee, joven. El Eliseo hacía lo mismo: un hilo por cada cosa.»",   # i18n
	"Tito: «Bien amarrada esa, joven. Así da gusto.»",   # i18n
	"Tito: «Con razones y todo. Correos debería pagarle más, ¿ah?»",   # i18n
	"Tito: «Esa la dejó cosida, joven. Ni el jefe le pone un pero.»",   # i18n
]


# ---------------------------------------------------------------- teléfono

const _SIN_ACENTO := {"á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u", "ñ": "n"}
const _PALABRAS_VACIAS := ["el", "la", "los", "las", "de", "del", "don", "dona", "doña", "sr", "sra", "srta", "senor", "senora"]


static func _sin_acentos(s: String) -> String:
	var out := s.to_lower()
	for k in _SIN_ACENTO:
		out = out.replace(k, _SIN_ACENTO[k])
	return out


const _EQUIVOCADO := [
	"—¿Aló? No, joven, aquí es la Fuente de Soda Los Pinos. Equivocado.",   # i18n
	"—¿Aló? ¿Aló? (Se oye una tele con un partido.) …Número equivocado.",   # i18n
	"Un pitido largo y una grabación: «El número que usted marcó no existe».",   # i18n
	"Suena ocupado. Tuuu, tuuu, tuuu.",   # i18n
]


const _OTRA_VEZ := [
	"—¿Aló? …Ah, ¿usted de nuevo? El del correo, ¿cierto? Dígame.",   # i18n
	"—¿Aló? (Un bostezo.) ¿Otra vez el cartero? Ya, ya, ¿qué se le olvidó?",   # i18n
	"—¿Sí? …Ah, es usted. Le reconocí la voz. ¿Qué más necesita?",   # i18n
]
const _OTRA_VEZ_2 := [
	"—¿Otra vez usted? (Un suspiro largo.) Mire que mañana trabajo, oiga. Diga rápido.",   # i18n
	"—¡Ya van tres veces! (Se oye a alguien que reclama al fondo.) Pregunte, pero es la última.",   # i18n
	"—Joven, por favor… (Golpea algo, como una taza.) Que sea la última, ¿ya?",   # i18n
]
const _CANSADOS := [
	"Suena y suena. Esta vez no contestan: ya saben que es usted.",   # i18n
	"Levantan y cuelgan al tiro. Clic.",   # i18n
	"Suena dos veces y alguien desenchufa el teléfono.",   # i18n
]


# ------------------------------------------------------------------ almacén


## Lo que vende la Nena: [{ id, nombre, precio, tipo: "noche"|"siempre", desc }].
func productos() -> Array:
	return datos.almacen.get("productos", []) if datos and "almacen" in datos else []


func producto(id: String) -> Dictionary:
	for p in productos():
		if p["id"] == id:
			return p
	return {}


## ¿Ya está comprado? (lo de siempre: para siempre; lo de una noche: si ya va para mañana)
func comprado(id: String) -> bool:
	return compras.has(id) or id in para_manana


## Lo de la casa (la once, la parafina): lo que conviene comprar antes de volver a la pieza.
func necesidades() -> Array:
	return productos().filter(func(p): return p.get("necesidad", false))


## Faltó la once y se nota (no hay té: Tito trae agua caliente, que no despeja): no esta noche si Tito la salvó.
func sin_once() -> bool:
	return falta("once") and sopaipilla_noche != noche

## ¿Faltó esta noche? (algo de la casa que no se compró ayer). La noche 1 no cuenta: no hubo almacén.
func falta(id: String) -> bool:
	return noche >= 2 and not activo(id) and not producto(id).is_empty()


# ------------------------------------------------------------- las pistas de Tito
# Una escalera de tres peldaños por carta (lo que aprendimos de Golden Idol: primero consejo general,
# nunca la respuesta de una): 1 «cómo mirar» (`tito`), 2 «dónde mirar» (`relajado`), 3 «casi la
# respuesta, dicha con duda» (`tito3`). El tercero tiene un costo blando: esa carta ya no cobra propina
# ni bono de fundamento. Nada se pierde de verdad.


## ¿Tito casi le dijo la respuesta? (tercer peldaño: sin propina ni bono)
func ayudada(carta_id: String) -> bool:
	return estados.has(carta_id) and int(estados[carta_id].get("pistas", 0)) >= 3 and pan_para != carta_id


## ¿Está en uso ahora? (lo de siempre ya comprado, o lo de una noche comprado para esta)
func activo(id: String) -> bool:
	return compras.has(id) or id in esta_noche


# ------------------------------------------------------------------- cierre


## El final de la partida (se mira al cerrar la última noche). La carta final es la última de la última noche.
##   · Cálido: la entregaste y entregaste al menos tanto como retuviste.
## · Malo (Esteban pidió un tercer final, difícil de conseguir): la última NO llegó y, de todas las cartas
##     resueltas en la partida, llegó a quien era a lo más una de cada cinco (`MALO_MAX_LLEGARON`). Se llega
##     haciéndolo todo mal o guardándolo casi todo, como Eliseo.
##   · Agridulce: todo lo demás.
## (El final secreto —todos los hilos y los recuerdos de la lupa 3— no está implementado.)
const MALO_MAX_LLEGARON := 0.2


## ¿Ya se LEYÓ esa carta? (abierta esta noche, o resuelta una noche anterior). Es memoria, no posesión: aunque la
## carta se haya entregado o devuelto, quien la leyó recuerda su letra (reemplaza al archivador).
func leida(id: String) -> bool:
	if historial.has(id):
		return true
	return estados.has(id) and estados[id]["estado"] in ["abierta", "timbrada"]


## ¿Esta zona de lupa reconoce algo de otra carta ya leída?
func recuerda(z: Dictionary) -> bool:
	return str(z.get("recuerda", "")) != "" and leida(str(z["recuerda"]))


## Lo que se lee en una zona: lo que se ve y, si se reconoce otra carta ya leída, lo que se recuerda.
func texto_zona(z: Dictionary) -> String:
	if recuerda(z) and str(z.get("texto_recuerdo", "")) != "":
		return "%s %s" % [z["texto"], z["texto_recuerdo"]]
	return str(z["texto"])
