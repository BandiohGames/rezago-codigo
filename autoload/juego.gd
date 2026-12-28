extends "res://autoload/juego/noche.gd"
## JUEGO (autoload): el estado de la partida y sus reglas, sin nada de interfaz. Este archivo guarda, carga y empieza
## de nuevo; las reglas están repartidas en `autoload/juego/` (base → pistas → fundamento → barrio → noche).

func _ready() -> void:
	datos = get_node_or_null("/root/Datos")


## Todo el estado de la partida, para `Guardado`. Solo datos (nada de nodos ni de tiempos de reloj).
func exportar() -> Dictionary:
	return {
		"noche": noche, "pesos": pesos, "fichas_usadas": fichas_usadas,
		"entrego": entrego, "retuvo": retuvo, "estados": estados.duplicate(true),
		"hechos": hechos.duplicate(), "huecos": huecos.duplicate(), "historial": historial.duplicate(true),
		"final": final, "noche_cerrada_ya": noche_cerrada_ya, "paginas_vistas": paginas_vistas.duplicate(),
		"llamadas": llamadas.duplicate(true),
		"compras": compras.duplicate(), "para_manana": para_manana.duplicate(), "esta_noche": esta_noche.duplicate(),
		"fiado": fiado,
		"pan_para": pan_para,
		"pan_estado": pan_estado, "pan_hasta": pan_hasta,
		"planilla": planilla.duplicate(true),
		"llamo_1979": llamo_1979,
		"sono_el_telefono": sono_el_telefono,
		"uv_libreta": uv_libreta.duplicate(),
		"secretos_llamados": secretos_llamados.duplicate(), "misterio": misterio.duplicate(), "sopaipilla_noche": sopaipilla_noche,
		"recados_noche": recados_noche.duplicate(), "titulares": titulares.duplicate(),
		"devueltas": devueltas.duplicate(), "devueltas_hoy": devueltas_hoy.duplicate(),
		"notas_devueltas": notas_devueltas.duplicate(true),
		"recuerdos": recuerdos.duplicate(true),
		"estampillas": estampillas.duplicate(true),
		"saco": saco.duplicate(true),
	}


## Lo contrario de `exportar()`. La carta que estaba en la mesa sigue ahí (su reloj vuelve a correr).
func importar(d: Dictionary) -> void:
	noche = int(d["noche"])
	pesos = int(d["pesos"])
	fichas_usadas = int(d.get("fichas_usadas", 0))
	planilla = d.get("planilla", []).duplicate(true)
	llamo_1979 = bool(d.get("llamo_1979", false))
	sono_el_telefono = bool(d.get("sono_el_telefono", false))
	uv_libreta = d.get("uv_libreta", {}).duplicate()
	secretos_llamados = d.get("secretos_llamados", {}).duplicate()
	misterio = d.get("misterio", {}).duplicate()
	sopaipilla_noche = int(d.get("sopaipilla_noche", 0))
	recados_noche = d.get("recados_noche", []).duplicate()
	titulares = d.get("titulares", []).duplicate()
	devueltas = d.get("devueltas", []).duplicate()
	devueltas_hoy = d.get("devueltas_hoy", []).duplicate()
	notas_devueltas = d.get("notas_devueltas", {}).duplicate(true)
	recuerdos = d.get("recuerdos", {}).duplicate(true)
	estampillas = d.get("estampillas", {}).duplicate(true)
	saco = d.get("saco", {}).duplicate(true)
	saco_apartadas = []
	entrego = int(d["entrego"])
	retuvo = int(d["retuvo"])
	estados = d["estados"].duplicate(true)
	# (una partida guardada antes de que se agregara una carta a esta noche, como la de Javier): la que falta llega
	# a la bandeja, como si la noche recién empezara para ella
	var de_hoy := {}
	for c in cartas_de_la_noche():
		de_hoy[c["id"]] = true
		if not estados.has(c["id"]):
			estados[c["id"]] = estado_nuevo()
	# (y al revés: la carta de Javier pasó de la noche 3 a la 2, playtest 15-oct D-3): la que ya no es de esta noche se va
	for id in estados.keys():
		if not de_hoy.has(id):
			estados.erase(id)
	hechos = d["hechos"].duplicate()
	huecos = d["huecos"].duplicate()
	historial = d["historial"].duplicate(true)
	final = str(d.get("final", ""))
	noche_cerrada_ya = bool(d["noche_cerrada_ya"])
	paginas_vistas = d.get("paginas_vistas", {}).duplicate()
	llamadas = d.get("llamadas", {}).duplicate(true)
	compras = d.get("compras", {}).duplicate()
	para_manana = d.get("para_manana", []).duplicate()
	esta_noche = d.get("esta_noche", []).duplicate()
	fiado = int(d.get("fiado", 0))
	pan_para = str(d.get("pan_para", ""))
	pan_estado = str(d.get("pan_estado", ""))
	pan_hasta = int(d.get("pan_hasta", 0))
	_inicio_carta_msec = {}
	var activa := carta_activa()
	if activa != "":
		_inicio_carta_msec[activa] = Time.get_ticks_msec()


## Vuelve a empezar desde cero en la noche 1 (para probar de nuevo).
func reiniciar() -> void:
	pan_para = ""
	pan_estado = ""
	pan_hasta = 0
	pesos = int(tuning["plata_inicial"])
	fiado = int(tuning["plata_inicial"])
	compras = {}
	para_manana = []
	esta_noche = []
	fichas_usadas = 0
	entrego = 0
	retuvo = 0
	hechos = {}
	huecos = {}
	historial = {}
	paginas_vistas = {}
	llamadas = {}
	llamo_1979 = false
	sono_el_telefono = false
	uv_libreta = {}
	secretos_llamados = {}
	misterio = {}
	sopaipilla_noche = 0
	recados_noche = []
	devueltas = []
	devueltas_hoy = []
	notas_devueltas = {}
	recuerdos = {}
	estampillas = {}
	saco = {}
	saco_apartadas = []
	final = ""
	noche_cerrada_ya = false
	_inicio_carta_msec = {}
	iniciar_noche(1)
