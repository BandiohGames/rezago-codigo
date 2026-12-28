extends Control
## La chinche, encima de todo, en el hoyito del papelito (la mueve `Papelito`).
## `alza` 0..1: cuánto está afuera: sube recta por su eje y se acerca (crece), la sombra se separa, y a medida
## que sale se ve más de lado (`chinche_alzada`): el cuerpo y el reborde de abajo, de donde nace la AGUJA de
## acero, que baja recta, en el mismo eje, hasta el hoyito. `aplasta` 0..1: el golpecito al entrar.

const Estilo := preload("res://scenes/componentes/estilo.gd")


var alza := 0.0
var aplasta := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	dibujar(self, Vector2.ZERO, alza, aplasta)

static func dibujar(ci: CanvasItem, punta: Vector2, alza: float, aplasta: float, escala: float = 1.0) -> void:
	var frente := Estilo.objeto("chinche")            # 16×18, la punta en (8, 13)
	var lado := Estilo.objeto("chinche_alzada")       # 16×22, el nacimiento de la aguja en (8, 18)
	if frente == null:
		return
	var largo := 8.0 * alza * escala                  # cuánta aguja se ve
	var base := punta + Vector2(0, -largo)             # donde la aguja entra en la chinche
	var k := (1.0 + 0.14 * alza) * escala
	var aplastar := Vector2(1.0 + 0.12 * aplasta, 1.0 - 0.10 * aplasta)
	var de_lado := clampf((alza - 0.15) / 0.45, 0.0, 1.0) if lado else 0.0
	de_lado = de_lado * de_lado * (3.0 - 2.0 * de_lado)
	var lejos := Vector2(1.2, 1.6) * escala + Vector2(3.0, 4.0) * alza * escala
	# la sombra en el papel, con la forma de la chinche (dos pasadas corridas: borde blando)
	var t1 := Vector2(16.0, 18.0) * k * aplastar
	var a1 := Vector2(8.0, 13.0) / Vector2(16.0, 18.0)
	var a_sombra := 0.30 - 0.12 * alza
	for d in [Vector2(-0.4, 0.0), Vector2(0.4, 0.3)]:
		ci.draw_texture_rect(frente, Rect2(punta + lejos + d - t1 * a1, t1), false, Color(0, 0, 0, a_sombra * 0.55))
	if largo > 0.3:
		ci.draw_line(punta, punta + lejos, Color(0, 0, 0, 0.18), 0.9 * escala)                      # la sombra de la aguja
		ci.draw_line(punta, base, Color("7d8288"), 1.1 * escala)                                      # el acero
		ci.draw_line(punta + Vector2(-0.35, 0), base + Vector2(-0.35, 0), Color(1, 1, 1, 0.7), 0.4 * escala)   # su brillo
	if de_lado < 0.98:   # la de frente siempre opaca (si no, al cruzarse las dos se veía transparente)
		ci.draw_texture_rect(frente, Rect2(base - t1 * a1, t1), false)
	if de_lado > 0.0:
		var t2 := Vector2(16.0, 22.0) * k * aplastar
		var a2 := Vector2(8.0, 18.0) / Vector2(16.0, 22.0)
		ci.draw_texture_rect(lado, Rect2(base - t2 * a2, t2), false, Color(1, 1, 1, de_lado))
