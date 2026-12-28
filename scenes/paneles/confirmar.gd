extends VBoxContainer
## Panel CONFIRMAR: una pregunta en papel y dos placas. Para lo que no tiene vuelta atrás
## (borrar la partida guardada).

signal si
signal no

const Estilo := preload("res://scenes/componentes/estilo.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")


func _init(texto: String, texto_si: String, texto_no: String) -> void:
	add_theme_constant_override("separation", 8)
	var papel := PanelContainer.new()
	papel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	papel.add_theme_stylebox_override("panel", Estilo.hoja(Color("e4dcc2"), 12))
	add_child(papel)
	var l := Label.new()
	l.text = texto
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# sin un ancho mínimo, una etiqueta con ajuste de línea se mide con ancho 0 (una letra por línea)
	# y la ventana crece a más de mil píxeles de alto: la pregunta y los botones quedaban fuera
	l.custom_minimum_size = Vector2(300, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", Color("3a2a12"))
	Estilo.poner_fuente(l, Estilo.F_MAQUINA, 9)
	papel.add_child(l)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	add_child(fila)
	# "No" primero y a la izquierda: es lo seguro, y donde cae el ratón por costumbre.
	for def in [[texto_no, no], [texto_si, si]]:
		var b := BotonObjeto.new()
		b.text = def[0]
		b.custom_minimum_size = Vector2(0, 22)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var s: Signal = def[1]
		b.pressed.connect(func(): s.emit())
		fila.add_child(b)
