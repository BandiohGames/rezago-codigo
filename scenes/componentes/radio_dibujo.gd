extends RefCounted
## EL DIBUJO DE LA RADIO, uno solo para el icono del escritorio y para el panel grande (antes
## eran dos radios distintas y el icono "no se parecía en nada" al panel). La radio de tubos del Eliseo,
## marca Golondrina.
## (Esteban: "perillas feas, círculos de distintos tamaños", "mejorar calidad, textura",
## "la aguja y el vidrio", "los textos, que no sean letras encima", "una antena", el ojo mágico FUERA de la
## radio): ahora es PINTADA (`herramientas/pintar_radio.py`): gabinete de nogal lustrado, tela detrás de
## los listones, la escala impresa detrás del vidrio, la placa "Golondrina", lo impreso en pan de oro. El
## juego pone encima lo que se mueve: la luz de la escala, la aguja (bajo el vidrio), las perillas (giran;
## su luz no), el piloto y la antena.
## Todo en una caja de diseño de 100×56 que se escala al rectángulo que le dan, sin deformarse.
##
##   RadioDibujo.frente(self, Rect2(...), {"sintonia": 0.6, "encendida": true, "senal": 1.0,
##       "calor": 1.0, "volumen": 0.7, "t": tiempo, "detalle": true, "antena": true})

const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")

const DISENO := Vector2(100, 56)
const ARRIBA_ANTENA := 12.0      # lo que la antena pide arriba (en unidades de diseño)
const PARLANTE := Rect2(6, 9, 34, 39)
const ESCALA := Rect2(45, 9, 49, 15)
const PERILLA_VOL := Vector2(52.5, 43.0)
const PERILLA_SINT := Vector2(86.5, 43.0)
const PILOTO := Vector2(88.5, 32.4)   # Junto a la placa (mismos números en pintar_radio.py)
const MEDIDOR := Rect2(62.5, 39.6, 14.0, 9.8)   # el medidor de señal, entre las perillas
const PIVOTE := Vector2(69.5, 48.9)
const ARCO_MEDIDOR := 50.0                     # grados a cada lado de la vertical
const LARGO_AGUJA := 5.9
const R_PERILLA := 5.8
const TAPA := 7.0   # La cara de ARRIBA del gabinete, encima del frente (se ve un poco desde arriba)
# El recorrido de la perilla de volumen (grados de pantalla; mismos números en pintar_radio.py):
# apagada apunta al "−" (142°); al pasar el tope (clic) llega al primer punto (160°) y al máximo, al último (380°)
const VOL_APAGADA := 142.0
const VOL_HASTA := 380.0
const TOPE := 0.08          # el tramo de la perilla de volumen antes del clic de encendido
const VUELTAS_SINT := 5.0   # (20-oct: la aguja avanza más lento que la perilla, como en una radio de verdad) cuántas vueltas da la perilla de sintonía de punta a punta del dial


## Dónde queda la caja de diseño (el FRENTE) dentro de `r`: [origen, escala]. Arriba siempre deja la cara
## de arriba del gabinete y, con `antena`, aire para ella.
static func encaje(r: Rect2, antena: bool = false) -> Array:
	var arriba := TAPA + (ARRIBA_ANTENA if antena else 0.0)
	var d := DISENO + Vector2(0, arriba)
	var s := minf(r.size.x / d.x, r.size.y / d.y)
	return [r.position + (r.size - d * s) / 2.0 + Vector2(0, arriba * s), s]


## Un punto de la caja de diseño, en coordenadas del lienzo.
static func punto(r: Rect2, p: Vector2, antena: bool = false) -> Vector2:
	var e := encaje(r, antena)
	return e[0] + p * e[1]


## La aguja: x en la caja de diseño para una sintonía 0..1 (la escala impresa va de 530 a 1600 kHz).
static func x_aguja(sint: float) -> float:
	return ESCALA.position.x + 3.0 + sint * (ESCALA.size.x - 6.0)


static func frente(ci: CanvasItem, r: Rect2, est: Dictionary) -> void:
	var antena: bool = est.get("antena", false)
	var e := encaje(r, antena)
	var o: Vector2 = e[0]
	var s: float = e[1]
	var sint: float = est.get("sintonia", 0.6)
	var on: bool = est.get("encendida", false)
	var calor: float = est.get("calor", 1.0) if on else 0.0
	var vol: float = est.get("volumen", 0.7)
	var t: float = est.get("t", 0.0)
	var detalle: bool = est.get("detalle", true)
	ci.draw_set_transform(o, 0.0, Vector2(s, s))

	# la antena, detrás del gabinete: sale de la esquina de atrás y se inclina hacia la izquierda
	if antena:
		var an := Estilo.objeto("radio_antena")
		if an:
			ci.draw_set_transform(o + Vector2(89, -TAPA + 2.0) * s, -1.22, Vector2(s, s) * 0.6)   # nace de la cara de arriba
			ci.draw_texture_rect(an, Rect2(-2.5, -57.5, 5, 60), false)
			ci.draw_set_transform(o, 0.0, Vector2(s, s))

	# el gabinete pintado: la sombra blanda donde se apoya en la mesa, la cara de arriba y el frente
	var luz_tex := Estilo.objeto("radio_luz")
	if luz_tex:
		ci.draw_texture_rect(luz_tex, Rect2(-7.0, DISENO.y - 6.0, DISENO.x + 16.0, 13.0), false, Color(0, 0, 0, 0.6))
	Dibujo.caja(ci, Rect2(Vector2(1.2, 1.8), DISENO), Color(0, 0, 0, 0.35), 5.0)
	var cuerpo := Estilo.objeto("radio_cuerpo")   # el volumen del gabinete detrás del frente (se ve desde arriba)
	if cuerpo:
		ci.draw_texture_rect(cuerpo, Rect2(0, -TAPA, DISENO.x, DISENO.y + TAPA), false)
	var tex := Estilo.objeto("radio_frente" if detalle else "radio_frente_chica")
	if tex:
		ci.draw_texture_rect(tex, Rect2(Vector2.ZERO, DISENO), false)

	# la escala: apagada, en penumbra; prendida, la ampolleta de atrás la entibia (con su parpadeo).
	# el halo es UNA mancha de caída suave (`radio_luz`, gaussiana), no tres rectángulos uno dentro de otro
	var esc := ESCALA
	var parpadeo := 0.92 + 0.08 * sin(t * 23.0) * sin(t * 3.1)
	if calor <= 0.0:
		Dibujo.caja(ci, esc, Color(0.05, 0.03, 0.0, 0.32), 1.0)
	else:
		if luz_tex:   # la luz que se escapa por el marco y entibia la madera de alrededor
			ci.draw_texture_rect(luz_tex, esc.grow_individual(9.0, 8.0, 9.0, 10.0), false, Color(1.0, 0.62, 0.28, 0.30 * calor * parpadeo))
		Dibujo.degradado_v(ci, esc, Color(1, 0.86, 0.5, 0.30 * calor * parpadeo), Color(1, 0.62, 0.22, 0.18 * calor * parpadeo))
	# la aguja: roja, fina, con su carrito arriba y su sombra en la tarjeta (bajo el vidrio)
	var ax := x_aguja(sint)
	ci.draw_line(Vector2(ax + 0.55, esc.position.y + 1.4), Vector2(ax + 0.55, esc.end.y - 0.4), Color(0, 0, 0, 0.28), 0.7)
	ci.draw_line(Vector2(ax, esc.position.y + 0.8), Vector2(ax, esc.end.y - 0.8), Color("a81c14"), 0.55)
	ci.draw_rect(Rect2(ax - 0.9, esc.position.y + 0.3, 1.8, 1.4), Color("2a1a10"))
	var vidrio := Estilo.objeto("radio_vidrio")
	if vidrio:
		ci.draw_texture_rect(vidrio, esc, false)

	# las perillas: la pieza gira; su luz y su sombra quedan quietas (la luz es de la ventana)
	var per := Estilo.objeto("radio_perilla")
	var luz := Estilo.objeto("radio_perilla_luz")
	for k in 2:
		var c := PERILLA_VOL if k == 0 else PERILLA_SINT
		var pv: float = est.get("pos_vol", -1.0)   # mientras se gira: la posición de la mano (también apagada, hasta el clic)
		if pv < 0.0:
			pv = (TOPE + vol * (1.0 - TOPE)) if on else 0.0
		var a := deg_to_rad(VOL_APAGADA + pv * (VOL_HASTA - VOL_APAGADA)) if k == 0 else (sint * TAU * VUELTAS_SINT)
		ci.draw_circle(c + Vector2(0.6, 1.0), R_PERILLA, Color(0, 0, 0, 0.35))
		if per:
			ci.draw_set_transform(o + c * s, a, Vector2(s, s))
			ci.draw_texture_rect(per, Rect2(-7.5, -7.5, 15, 15), false)
			ci.draw_set_transform(o + c * s, 0.0, Vector2(s, s))
			if luz:
				ci.draw_texture_rect(luz, Rect2(-7.5, -7.5, 15, 15), false)
			ci.draw_set_transform(o, 0.0, Vector2(s, s))

	# las pilas del almacén, si se compraron: dos pilas grandes apoyadas al pie del gabinete
	if est.get("pilas", false):
		for k in 2:
			var pr := Rect2(DISENO.x - 13.0 + k * 6.0, DISENO.y - 9.0, 5.0, 8.5)
			ci.draw_rect(Rect2(pr.position + Vector2(0.6, 0.8), pr.size), Color(0, 0, 0, 0.35))
			ci.draw_rect(pr, Color("1a1a1e"))
			ci.draw_rect(Rect2(pr.position, Vector2(pr.size.x, 3.0)), Color("c9302a"))
			ci.draw_line(pr.position + Vector2(0.8, 0.5), pr.position + Vector2(0.8, pr.size.y - 0.5), Color(1, 1, 1, 0.25), 0.5)
	# el medidor de señal: la aguja negra fina, con su sombra en la esfera, y el vidrio encima
	var med: float = est.get("medidor", (est.get("senal", 0.0) * calor) if on else 0.0)
	var ang := deg_to_rad(-ARCO_MEDIDOR + clampf(med, 0.0, 1.0) * ARCO_MEDIDOR * 2.0)
	var punta := PIVOTE + Vector2(sin(ang), -cos(ang)) * LARGO_AGUJA
	ci.draw_line(PIVOTE + Vector2(0.5, 0.6), punta + Vector2(0.5, 0.6), Color(0, 0, 0, 0.22), 0.6)
	ci.draw_line(PIVOTE, punta, Color("1e140c"), 0.45)
	if luz_tex and on:   # la misma ampolleta alumbra la esfera desde atrás
		ci.draw_texture_rect(luz_tex, MEDIDOR.grow(2.0), false, Color(1.0, 0.7, 0.35, 0.16 * calor * parpadeo))
	var vid_m := Estilo.objeto("radio_medidor_vidrio")
	if vid_m:
		ci.draw_texture_rect(vid_m, MEDIDOR, false)
	# el piloto: la gema pintada se enciende DESDE ADENTRO (la luz tiñe la gema y deja un halo blando)
	if on and luz_tex:
		ci.draw_texture_rect(luz_tex, Rect2(PILOTO - Vector2(5.5, 5.5), Vector2(11, 11)), false, Color(1.0, 0.3, 0.12, 0.42 * calor))
		ci.draw_texture_rect(luz_tex, Rect2(PILOTO - Vector2(1.8, 1.8), Vector2(3.6, 3.6)), false, Color(1.0, 0.55, 0.3, 0.85 * calor))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
