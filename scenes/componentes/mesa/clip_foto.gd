extends Control
## El clip que prende la foto a la carta (playtest 15-oct: «que esté enganchado del costado de la carta; en el medio no
## tiene sentido, y además tapa la barra»). Muerde el borde IZQUIERDO de la hoja, acostado, con su vuelta asomando
## fuera del papel. Va fuera de la hoja (la hoja recorta lo que se sale de ella) en dos capas, como el de Recuerdos
## (`herramientas/pintar_clip.py`): `atras` bajo la hoja (de él solo se ve lo que asoma afuera) y `frente` encima de la
## hoja y la foto. Sigue al scroll y no se sale de la ventana de la hoja.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const ESC := 0.8           # el clip, a escala de la foto y la hoja
const ASOMA := 14.0        # lo que se ve de la mesa a la izquierda de la hoja (la vuelta del clip)

var mesa: Control
var atras := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(_d: float) -> void:
	queue_redraw()


## Ajusta el recorte a la ventana de la hoja, más lo que asoma a la izquierda.
func acomodar(hoja: Rect2) -> void:
	position = hoja.position - Vector2(ASOMA, 0)
	size = hoja.size + Vector2(2.0 * ASOMA, 0)   # (26-oct) también asoma por la derecha: el boleto se prende por ese borde


func _draw() -> void:
	if mesa == null or mesa.carta_id == "" or not mesa._fondo_carta.visible or mesa._fase != "abierta" or not (mesa._tiene_foto() or mesa._tiene_adjunto_arriba()):
		return
	var tex := Estilo.objeto("clip_atras" if atras else "clip_frente")
	if tex == null:
		return
	var marcas: Control = mesa._marcas_hoja
	var centro_foto: Vector2 = mesa._fondo_carta.position + marcas.position + mesa.pos_foto(marcas.size)
	var muerde_y := centro_foto.y - 16.0   # a la altura del tercio de arriba de la foto
	if not mesa._tiene_foto():   # el boleto o el giro: a su altura
		muerde_y = mesa._fondo_carta.position.y + marcas.position.y + mesa.pos_clip_adjunto(marcas.size).y
	# donde muerde: el borde de la hoja
	if not mesa._tiene_foto() and mesa.pos_clip_adjunto(marcas.size).x > 0.0:
		return   # (26-oct) el boleto lleva su propio clip, dibujado sobre la hoja (`MarcasHoja._boleto`)
	var mordida := Vector2(mesa._fondo_carta.position.x, muerde_y) - position
	var tam := Vector2(14, 38) * ESC
	var r := Rect2(Vector2(-7.0, -9.0) * ESC, tam)   # el borde (y = 9 del clip) en el origen
	draw_set_transform(mordida, -PI / 2.0 + 0.05, Vector2.ONE)   # acostado (la vuelta hacia afuera)
	if not atras:
		draw_texture_rect(tex, Rect2(r.position + Vector2(-1.0, 0.8), tam), false, Color(0, 0, 0, 0.3))   # su sombra
	draw_texture_rect(tex, r, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
