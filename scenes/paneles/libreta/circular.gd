extends Control
## (D6, playtest 14-oct) La circular de la municipalidad que Tito pegó con dos tiras de cinta en las páginas de
## Los Castaños, desde la noche 3: la calle ahora se llama Eliseo Fuentes. En un recado solo, se perdía. Va
## abajo a la derecha de la hoja (donde Eliseo casi nunca llegaba a escribir), un poco torcida y asomando por el
## canto, sobre «ver en el mapa».

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")

const TAM := Vector2(98, 47)
const GIRO := -0.05
const LINEAS := ["CIRCULAR N.º 63/96", "Calle Los Castaños pasa a", "llamarse Calle Eliseo Fuentes.", "Los números no cambian."]   # i18n


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = TAM
	pivot_offset = TAM / 2.0
	rotation = GIRO
	tooltip_text = ""


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, TAM)
	Dibujo.papel(self, r, Color("eef0ea"), 63, "lisa", 0.15)   # papel de oficio, más blanco que la libreta
	var maq := Estilo.fuente(Estilo.F_MAQUINA)
	if maq:
		for k in LINEAS.size():
			var tam := 6 if k == 0 else 5
			var col := Color("1e1e26") if k == 0 else Color("2b2b33")
			draw_string(maq, Vector2(5, 10 + k * 7.5), tr(LINEAS[k]), HORIZONTAL_ALIGNMENT_LEFT, TAM.x - 8.0, tam, col)
	var lap := Estilo.fuente(Estilo.F_MANO)
	if lap:   # Tito, con lápiz pasta, abajo: «pa' que no se pierda»
		draw_string(lap, Vector2(5, TAM.y - 3.5), tr("pa' que no se pierda. —T."), HORIZONTAL_ALIGNMENT_RIGHT, TAM.x - 10.0, 8, Color(0.12, 0.23, 0.55, 0.85))
	# las dos tiras de cinta de embalar, amarillentas y translúcidas, en las esquinas de arriba
	for c in [Vector2(6, 1), Vector2(TAM.x - 6, 1)]:
		draw_set_transform(c, -0.5 if c.x < TAM.x / 2.0 else 0.5, Vector2.ONE)
		draw_rect(Rect2(-9, -4, 18, 8), Color(0.95, 0.9, 0.7, 0.55))
		draw_line(Vector2(-9, -4), Vector2(9, -4), Color(1, 1, 1, 0.35), 0.6)
		draw_set_transform(Vector2.ZERO)
