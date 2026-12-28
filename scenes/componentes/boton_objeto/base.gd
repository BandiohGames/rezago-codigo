extends Button
## BOTON_OBJETO, capa 1 de 5: el estado y los trazos que comparten todos los objetos (textos, rótulos, cintas,
## sombras, el latón). Capas: base → utiles → iconos → bandejas → casas → boton_objeto.gd (arriba: vida y dibujo).

const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const Traslado := preload("res://scenes/componentes/traslado.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")
const RadioDibujo := preload("res://scenes/componentes/radio_dibujo.gd")

const CREMA := Color("efe3c6")

var tipo := "laton"
var cuenta := 0          # para "bandeja": cuántos sobres quedan
var pila: Array = []     # para "bandeja": las cartas que quedan, de la última a la próxima (su aspecto real)
var oculta := ""         # para "bandeja": la carta que viene volando del saco (aparece al aterrizar)
var tinte := Color("888888")   # para "casa": el color del sector
var icono := ""          # para "casa": panaderia, botilleria, almacen, kiosco, toldo (local), iglesia, escuela, sede, correo, se_vende
var simbolo := ""        # para "casa": el símbolo del sector (circulo, triangulo, cuadrado, rombo, estrella)
var activo := false      # para "radio": encendida
## "radio": dónde está la aguja del dial (0..1); el escritorio la barre al prender.
var sintonia := 0.62:
	set(v):
		sintonia = v
		queue_redraw()
## "taza": cuánto té queda (0..1) y qué tan caliente está (0..1).
var nivel := 1.0:
	set(v):
		nivel = v
		queue_redraw()
var calor := 1.0:
	set(v):
		calor = v
		queue_redraw()
## (playtest 14-oct) sin la once no hay té: Tito trae agua caliente (pálida, no despeja).
var agua := false:
	set(v):
		agua = v
		queue_redraw()
var pan := false         # para "taza": el pan amasado en el platillo (del almacén)
var pan_tito := false    # (D4) el pan, guardado para Tito: sobre una servilleta de papel
var foto_mapa: Texture2D = null   # para "mapa": el mapa real en miniatura (el escritorio lo retrata); con él se dibuja como en el traslado
var _fase_te := 0.0      # para "taza": cuánto giró el té revolviendo (acumulado)
var _vel_te := 0.0       # para "taza": qué tan rápido gira ahora (con inercia: frena despacio al soltar)
var _cuchara := 0.0      # para "taza": dónde va la cucharita (0 = en el platillo, 1 = adentro, revolviendo)
var _bucle_te: AudioStreamPlayer = null   # el sonido de revolver (suena según la velocidad)
## "bandeja" y "campana": un brillo cálido que respira para decir "ahora toca esto" (19-oct: el HALO, `halo.gd`, con
## la forma del objeto; antes era un recuadro que palpitaba).
var invitar := false:
	set(v):
		if invitar != v:
			invitar = v
			_poner_halo()
			queue_redraw()
## (19-oct) Cuántas cosas nuevas hay adentro (la lata): un sello rojo con el número, en la esquina.
var insignia := 0:
	set(v):
		if insignia != v:
			insignia = v
			queue_redraw()
var _halo: Control = null


func _poner_halo() -> void:
	if invitar and _halo == null:
		_halo = preload("res://scenes/componentes/halo.gd").new()
		_halo.margen = 8.0
		_halo.objeto = self   # con la silueta exacta del objeto
		_halo.show_behind_parent = true
		add_child(_halo)
		_halo.rodear(Rect2(Vector2.ZERO, size))
		resized.connect(func(): _halo.rodear(Rect2(Vector2.ZERO, size)))
	if _halo:
		_halo.visible = invitar and not disabled
## Cosas que viajan con el botón (la carita de Tito sobre su placa): se alzan y se hunden con él.
var _acompanantes: Array = []

## «Jugo» (la sensación de que el objeto es de verdad). Lo que hace que un botón dé gusto:
##  · responde al instante y de varias maneras a la vez (vista, oído) y todo coincide;
##  · se mueve con resortes, no en línea recta: se pasa un poco y vuelve (rebote);
##  · se aplasta al pulsar y se estira al soltar (squash & stretch);
##  · suena DOS veces: al bajar (con cuerpo) y al soltar (más liviano), con el tono variando;
##  · suelta unas chispas o polvo donde se pulsó.
## `sonido` es el de soltar, `sonido_bajar` el de bajar: "auto" los elige según el objeto, "" ninguno.
var sonido := "auto"
var sonido_bajar := "auto"
const SONIDO_POR_TIPO := {"laton": "laton", "equis": "clic", "casa": "clic", "radio": "clic", "taza": "", "util_lupa": "", "util_marcador": "", "util_uv": "", "util_hilo": ""}
const SONIDO_BAJAR := {"laton": "laton_down", "libreta": "cuero_tap", "mapa": "papel_tap", "guia": "papel_tap",
	"bandeja": "papel_tap", "sobres": "papel_tap", "campana": "laton_down", "equis": "madera_down", "casa": "madera_down",
	"radio": "madera_down", "taza": "",   # El sorbo ya trae el toque en el platillo
	"util_lupa": "metal_tap", "util_marcador": "tapa_marcador", "util_uv": "metal_tap", "util_hilo": "carrete", "lata": "metal_tap"}
## Color de las chispas al pulsar (transparente = ninguna): latón brilla; papel y cuero sueltan polvo.
const CHISPAS := {"laton": Color("ffe9a0"), "campana": Color("ffe9a0"), "equis": Color("ffe9a0"),
	"libreta": Color("e8d3a8"), "mapa": Color("efe3c6"), "guia": Color("f0d98a"),
	"bandeja": Color("efe3c6"), "sobres": Color("efe3c6"), "taza": Color("ffffff"), "radio": Color("ffe9a0")}

var _alza := 0.0       # 0 = en reposo, 1 = levantado por el cursor (resorte: se pasa un poco)
var _alza_v := 0.0
var _hund := 0.0       # 0 = suelto, 1 = hundido (resorte: al soltar rebota hacia arriba)
var _hund_v := 0.0
var _chispas: CPUParticles2D




func _desplazamiento() -> Vector2:
	if disabled or tipo == "ninguno" or tipo == "radio":   # Lo de la repisa no levita
		return Vector2.ZERO
	return Vector2(0, -2.5 * _alza + 1.2 * _hund)


# ------------------------------------------------------------------- pintado


func _fuente() -> Font:
	return Estilo.fuente(Estilo.F_MAQUINA)


func _texto(t: String, pos: Vector2, tam: int, color: Color, ancho: float = -1.0, alin: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := _fuente()
	if f == null:
		return
	draw_string(f, pos, t, alin, ancho, Dibujo.tam_que_cabe(f, t, ancho - 2.0, tam), color)   # (si no cabe, más chico)


func _texto_grabado(t: String, pos: Vector2, tam: int, color: Color, ancho: float = -1.0, alin: int = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	_texto(t, pos + Vector2(0, 0.7), tam, Color(1, 0.95, 0.7, 0.55), ancho, alin)
	_texto(t, pos, tam, color, ancho, alin)


## ÍCONOS VIVOS (punto 4 del plan): al pasar el mouse, cada cosa hace lo suyo, con el mismo resorte que la
## levanta (`_alza`, con su rebote): la lata levanta la tapa, el té se revuelve, el mapa se estira como acordeón y la
## libreta se entreabre (sin mostrar lo de adentro). 0 = quieto, ~1 = del todo.
func _vivo() -> float:
	if abierta_forzada > 0.0:   # (18-oct) algo la abre desde afuera (el carnet de Tito entrando a la lata)
		return maxf(abierta_forzada, 0.0 if disabled else clampf(_alza, 0.0, 1.2))
	if disabled:
		return 0.0
	return clampf(_alza, 0.0, 1.2)


## Lo que abre la tapa (de 0 a 1) sin que el mouse esté encima: se anima con un Tween.
var abierta_forzada := 0.0:
	set(v):
		abierta_forzada = v
		queue_redraw()


## Los íconos de la columna derecha pintados en relieve (herramientas/pintar_iconos.py, bloque 5): el dibujo
## abajo al centro, sobre su cinta con el nombre. Si el PNG no está, se dibuja como antes (false).
func _icono_pintado(nombre: String, d: Vector2) -> bool:
	var t := Estilo.objeto(nombre)
	if t == null:
		return false
	var tam := Vector2(t.get_width(), t.get_height()) / 2.0
	var esc := minf(1.3, minf((size.x - 2.0) / tam.x, (size.y - 9.0) / tam.y))   # que llene su lugar (el PNG está a 2×)
	tam *= esc
	draw_texture_rect(t, Rect2(Vector2((size.x - tam.x) / 2.0, size.y - 9.0 - tam.y) + d, tam), false,
		Color(0.6, 0.6, 0.6) if disabled else Color.WHITE)
	_rotulo(text.get_slice("\n", 0))
	return true


func _rotulo(t: String) -> void:
	_cinta(t, Vector2(size.x / 2.0, size.y - 6.0), 8)


## (lo aprendido en la tienda: nada de letras flotando sobre la mesa): el nombre de cada cosa, escrito
## a mano en un pedacito de CINTA DE ENMASCARAR pegado debajo, como se rotula en una oficina. La cinta: papel
## crema translúcido, puntas cortadas a mano, un pelito girada (fija por el texto) y su sombra apenas.
func _cinta(t: String, centro: Vector2, tam: int, activa: bool = false) -> void:
	var f := Estilo.fuente(Estilo.F_MANO)
	if f == null:
		return
	var ancho := f.get_string_size(Dibujo.mayusculas_iniciales(t), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + 8.0
	var alto := float(tam) + 1.0
	var giro := (float(absi(hash(t)) % 9) - 4.0) * 0.012
	draw_set_transform(centro, giro, Vector2.ONE)
	var a := -ancho / 2.0
	var b := ancho / 2.0
	var h := alto / 2.0
	var forma := PackedVector2Array([Vector2(a, -h), Vector2(a + 1.2, -h * 0.3), Vector2(a - 0.4, h * 0.2), Vector2(a + 0.8, h),
		Vector2(b, h), Vector2(b - 1.0, h * 0.4), Vector2(b + 0.5, -h * 0.1), Vector2(b - 0.6, -h)])
	var sombra := PackedVector2Array()
	for q in forma:
		sombra.append(q + Vector2(0.5, 0.8))
	draw_colored_polygon(sombra, Color(0, 0, 0, 0.18))
	draw_colored_polygon(forma, Color(0.93, 0.88, 0.74, 0.92) if not activa else Color(1.0, 0.92, 0.66, 0.95))
	draw_line(Vector2(a + 1, -h + 0.5), Vector2(b - 1, -h + 0.5), Color(1, 1, 1, 0.35), 0.5)
	draw_string(f, Vector2(a, h - 2.2), Dibujo.mayusculas_iniciales(t), HORIZONTAL_ALIGNMENT_CENTER, ancho, tam, Color(0.22, 0.2, 0.24, 0.9))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Un polígono con un color por vértice (para dar volumen sin texturas).
func _poli(pts: Array, cols: Array) -> void:
	draw_polygon(PackedVector2Array(pts), PackedColorArray(cols))


## Sombra de contacto: una mancha suave pegada a la base del objeto (sin bordes duros ni desfase
## grande), hecha con capas que se agrandan y aclaran. `forma`: el polígono de la base.
func _sombra(forma: PackedVector2Array, centro: Vector2, fuerza: float = 0.32) -> void:
	for i in 5:
		var k := 1.0 + i * 0.045
		var pts := PackedVector2Array()
		for q in forma:
			pts.append(centro + (q - centro) * k + Vector2(0.8, 1.6))
		draw_colored_polygon(pts, Color(0, 0, 0, fuerza / 5.0 * (1.2 - i * 0.12)))


## El reloj de la oficina, de pared (art/objetos/reloj_pared.png; Esteban pidió un reloj
## NORMAL, no un despertador, y arriba al medio, donde se mira la hora de un vistazo). Encima, lo que se
## mueve: minuteros, números, las agujas de la hora de la noche y el segundero; cuando dan las 05:30 tiembla.
const RELOJ_C := Vector2(13.0, 13.0)
const RELOJ_R_BASE := Vector2(9.4, 9.4)


# ------------------------------------------------- los útiles de la mesa (antes eran botones)
# La lupa, el marcador y la lámpara UV son OBJETOS apoyados en el secante, no botones con su nombre.
# Al tomar uno (botón pulsado = en la mano), en la mesa queda solo su silueta: lo tienes tú.
# La luz viene de arriba a la izquierda (la ventana): brillos arriba-izquierda, sombra abajo-derecha.


func _laton(d: Vector2) -> void:
	draw_set_transform(d, 0.0, Vector2.ONE)
	Dibujo.laton(self, Rect2(1, 1, size.x - 2.0, size.y - 2.0), 3.0, 1.0 + 0.25 * _alza)
	_texto_grabado(text, Vector2(0, size.y / 2.0 + 3.0), 8, Color("3a2808"), size.x)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


const CARTA_BANDEJA := Vector2(56, 35)

## Los sobres de verdad de las cartas de la bandeja, renderizados una vez (id -> SubViewport). Se dibujan con el
## mismo `SobreVisual` que la mesa, a 4× el tamaño de la bandeja, y se achican con mipmaps (se ven nítidos).
var _sobres_vp: Dictionary = {}


## Dónde cae la marca de cada sello en el sobre (0..1): bajo su sello en la barra de la mesa
## (los mismos números que `MesaLectura.pos_marca`, sin depender de la mesa).
## Dónde quedó el timbre en el sobre (0..1): el mismo punto que en la mesa (antes se recalculaba con la barra
## vieja y en el cajón de salida el timbre aparecía en otro lugar).
static func _pos_marca(_s: String) -> Vector2:
	return load("res://scenes/componentes/mesa_lectura.gd").PUNTO_SELLO


## La taza pintada (art/objetos/taza.png, `taza` en pintar_objetos.py; la de código era
## "geométrica, con sombras raras, y el té desbordaba"). El té se dibuja ADENTRO con la misma geometría
## de la pintura (cámara a 24°, la pared de adentro): su superficie es un óvalo a la altura que queda,
## tapado por el borde de adelante a medida que baja. Nunca pasa del borde.
const TAZA_BASE := Vector2(29.0, 31.0)
const TAZA_ELEV := 24.0
const TAZA_ADENTRO := [Vector2(1.4, 0.0), Vector2(1.45, 6.0), Vector2(3.0, 9.2), Vector2(8.0, 12.4), Vector2(12.0, 13.9), Vector2(13.3, 14.2)]   # (alto, radio)
