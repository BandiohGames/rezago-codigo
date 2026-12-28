extends Control
## El papel del aviso: una tira de máquina con dientes arriba y abajo (ver `Dibujo.papel`).

const Dibujo := preload("res://scenes/componentes/dibujo.gd")


var semilla := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	Dibujo.papel(self, Rect2(Vector2.ZERO, size), Color("efe4c6"), absi(semilla) % 97, "dentada", 0.2)
