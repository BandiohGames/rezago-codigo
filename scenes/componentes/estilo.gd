extends RefCounted
## ESTILO: todo el aspecto que no es lógica — fuentes, madera, papel, viñeta, tinta de los sellos.
## Nada de esto toca `Juego`; los paneles piden aquí lo que necesitan. Todo se genera por código
## (salvo las tres fuentes de `art/fonts/`), así que no hay imágenes que mantener.

const F_MANO := "res://art/fonts/patrick_hand.ttf"      # cartas escritas a mano (OFL)
const F_ELISEO := "res://art/fonts/caveat.ttf"          # la libreta de Eliseo (OFL)
const F_MAQUINA := "res://art/fonts/special_elite.ttf"  # oficios, avisos, guía, madrugada (Apache 2.0)
const F_LETRERO := "res://art/fonts/yesteryear.ttf"   # letreros pintados a mano (OFL)
const F_IMPRENTA := "res://art/fonts/just_another_hand.ttf"   # la imprenta apretada de Washington (Apache 2.0)
const F_PROFESORA := "res://art/fonts/schoolbell.ttf"   # la letra de profesora de Tiza: redonda y prolija (Apache 2.0)
## La letra de las OPCIONES (máquina de escribir limpia: Special Elite, gastada, se veía borrosa en chico) (OFL)
const F_UI := "res://art/fonts/courier_prime.ttf"
const F_UI_NEGRITA := "res://art/fonts/courier_prime_bold.ttf"

## `plantilla` de la carta -> { fuente, tamaño, papel }
const PLANTILLAS := {
	"oficio": {"fuente": F_MAQUINA, "tam": 9, "papel": Color("ece8dc")},
	"documento_oficial": {"fuente": F_MAQUINA, "tam": 9, "papel": Color("ece8dc")},
	"carta_maquina": {"fuente": F_MAQUINA, "tam": 9, "papel": Color("efe9d8")},
	"aviso_empresa": {"fuente": F_MAQUINA, "tam": 9, "papel": Color("e4eaec")},
	"carta_amarillenta": {"fuente": F_MANO, "tam": 11, "papel": Color("e4d49e")},
	"carta_nino": {"fuente": F_MANO, "tam": 12, "papel": Color("f4ecd0")},
	"carta_con_foto": {"fuente": F_MANO, "tam": 11, "papel": Color("ebe2c6")},
	"postal": {"fuente": F_MANO, "tam": 12, "papel": Color("efe6c8")},
	"carta_manuscrita": {"fuente": F_MANO, "tam": 11, "papel": Color("ece3c6")},
	"cifrado": {"fuente": F_MAQUINA, "tam": 9, "papel": Color("e6e4da")},   # la carta de 340 símbolos (`mesa/cifrado.gd`)
}
const PLANTILLA_BASE := {"fuente": F_MANO, "tam": 11, "papel": Color("e8dcc0")}

const INK_SELLO := {
	"entregar": Color("2f6b3a"),
	"devolver": Color("2a4a8a"),
	"rezago": Color("8a2a2a"),
}

static var _fuentes: Dictionary = {}
static var _texturas: Dictionary = {}


static func fuente(ruta: String) -> Font:
	# opción "letra legible": lo manuscrito (cartas a mano, libreta) se lee en una letra sin adornos
	if ruta == F_MANO or ruta == F_ELISEO or ruta == F_IMPRENTA:
		var ml := Engine.get_main_loop() as SceneTree
		var aj: Node = ml.root.get_node_or_null("Ajustes") if ml else null
		if aj and aj.letra_legible:
			return ThemeDB.fallback_font
	if not _fuentes.has(ruta):
		_fuentes[ruta] = load(ruta) if ResourceLoader.exists(ruta) else null
	return _fuentes[ruta]


static func plantilla(nombre: String) -> Dictionary:
	return PLANTILLAS.get(nombre, PLANTILLA_BASE)


## La letra de una mano (`letra:` de la carta): las que se reconocen entre cartas tienen la suya (bloque 5,
## Antes todas las manuscritas usaban la misma, y en el archivador no se podía VER que dos cartas
## eran de la misma mano). Washington escribe en imprenta apretada; Eliseo, con la letra de la libreta.
static func fuente_de_letra(letra: String, por_defecto: String = F_MANO) -> String:
	if "eliseo" in letra:
		return F_ELISEO
	if "imprenta" in letra:
		return F_IMPRENTA
	if "profesora" in letra:   # (playtest 15-oct, D-2: la personalidad de la carta de Tiza)
		return F_PROFESORA
	return por_defecto


## La letra y el tamaño con que se lee una carta: los de su plantilla, salvo que su mano tenga letra propia.
static func fuente_carta(c: Dictionary) -> String:
	return fuente_de_letra(str(c.get("letra", "")), str(plantilla(str(c.get("plantilla", "")))["fuente"]))


static func tam_carta(c: Dictionary) -> int:
	var t := int(plantilla(str(c.get("plantilla", "")))["tam"])
	return t + 3 if fuente_carta(c) == F_IMPRENTA else t   # la imprenta apretada es angosta: un poco más grande


## Tinta de la carta según su `letra` ("redonda_azul_prolija" -> azul). Las impresas van en negro.
static func tinta(letra: String) -> String:
	if "azul" in letra:
		return "1c3a6e"
	if "verde" in letra:
		return "2a5a3a"
	if "maquina" in letra or "oficio" in letra:
		return "22221f"
	return "2a2a2a"


## Pone una fuente (y su tamaño) a un RichTextLabel o Label.
static func poner_fuente(n: Control, ruta: String, tam: int) -> void:
	var f := fuente(ruta)
	if f == null:
		return
	if n is RichTextLabel:
		for k in ["normal_font", "bold_font", "italics_font", "bold_italics_font", "mono_font"]:
			n.add_theme_font_override(k, f)
		n.add_theme_font_size_override("normal_font_size", tam)
		n.add_theme_font_size_override("bold_font_size", tam)
		n.add_theme_font_size_override("italics_font_size", tam)
	else:
		n.add_theme_font_override("font", f)
		n.add_theme_font_size_override("font_size", tam)


# ------------------------------------------------------------------ texturas

## Las texturas fotográficas (art/texturas, CC0 de ambientCG). antes la madera y el grano se
## generaban con ruido a 320×180 y se estiraban 4 veces; se veían borrosos y "de código".
static func textura(nombre: String) -> Texture2D:
	var clave := "foto_" + nombre
	if not _texturas.has(clave):
		var ruta := "res://art/texturas/%s.jpg" % nombre
		_texturas[clave] = load(ruta) if ResourceLoader.exists(ruta) else null
	return _texturas[clave]


## La foto de un material sin su color: solo la luz y el grano, centrados en blanco (para teñirla con
## `modulate` del color que se quiera sin que el color original la ensucie).
static func textura_gris(nombre: String) -> Texture2D:
	var clave := "gris_" + nombre
	if _texturas.has(clave):
		return _texturas[clave]
	var foto := textura(nombre)
	if foto == null:
		return null
	var img := foto.get_image()
	img.convert(Image.FORMAT_RGB8)
	var media := 0.0
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			media += img.get_pixel(x, y).get_luminance()
	media /= (img.get_height() / 4) * (img.get_width() / 4)
	for y in img.get_height():
		for x in img.get_width():
			var v := clampf(0.86 + (img.get_pixel(x, y).get_luminance() - media) * 1.8, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v))
	_texturas[clave] = ImageTexture.create_from_image(img)
	return _texturas[clave]


## El uso de un cuero: manchas grandes y suaves, más claras donde se apoyan las manos (al centro y abajo,
## donde se escribe) y más oscuras en los rincones. Alfa sobre blanco/negro; se estira sobre el secante.
static func uso_cuero() -> Texture2D:
	if _texturas.has("uso_cuero"):
		return _texturas["uso_cuero"]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.035
	n.fractal_octaves = 3
	n.seed = 1979
	var w := 192
	var h := 148
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var v := n.get_noise_2d(x, y)                                   # -1..1, lento
			var cx := (float(x) / w - 0.5) * 2.0
			var cy := (float(y) / h - 0.62) * 2.0
			var roce := clampf(1.0 - sqrt(cx * cx * 0.8 + cy * cy * 1.4), 0.0, 1.0)   # donde van las manos
			var claro := clampf(roce * 0.55 + v * 0.35, -1.0, 1.0)
			if claro >= 0.0:
				img.set_pixel(x, y, Color(1.0, 0.97, 0.88, claro * 0.16))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, -claro * 0.22))
	_texturas["uso_cuero"] = ImageTexture.create_from_image(img)
	return _texturas["uso_cuero"]


## Un objeto pintado (art/objetos, lo genera herramientas/pintar_objetos.py), o null si no está.
static func objeto(nombre: String) -> Texture2D:
	var clave := "obj_" + nombre
	if not _texturas.has(clave):
		var ruta := "res://art/objetos/%s.png" % nombre
		_texturas[clave] = load(ruta) if ResourceLoader.exists(ruta) else null
	return _texturas[clave]


## Madera de escritorio (la foto; `tam` queda por compatibilidad).
static func madera(_tam: Vector2i = Vector2i.ZERO) -> Texture2D:
	return textura("madera")


## El grano de todos los papeles: sale de la foto de papel, como una capa oscura y transparente (lo
## claro del papel no tapa nada; las fibras y la textura quedan). Se repite en mosaico.
static func grano_papel() -> Texture2D:
	if _texturas.has("grano"):
		return _texturas["grano"]
	var foto := textura("papel")
	if foto == null:
		var vacia := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		_texturas["grano"] = ImageTexture.create_from_image(vacia)
		return _texturas["grano"]
	var img := foto.get_image()
	img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGBA8)
	var media := 0.0
	for y in range(0, 256, 4):
		for x in range(0, 256, 4):
			media += img.get_pixel(x, y).get_luminance()
	media /= 64.0 * 64.0
	for y in 256:
		for x in 256:
			var l := img.get_pixel(x, y).get_luminance()
			img.set_pixel(x, y, Color(0.32, 0.25, 0.14, clampf((media - l) * 2.6 + 0.04, 0.0, 0.22)))
	var t := ImageTexture.create_from_image(img)
	_texturas["grano"] = t
	return t


# ----------------------------------------------------------------- estilos

## Hoja de papel con sombra suave (cartas, madrugada, final, libreta).
static func hoja(color: Color, margen: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = color.darkened(0.25)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(margen)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(1, 2)
	return sb


## Botones del escritorio: esquinas un poco redondas y un borde claro arriba (da relieve).
static func boton(base: Color, borde: Color = Color("6a5a48")) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = base
	sb.border_color = borde
	sb.set_border_width_all(1)
	sb.border_width_top = 2
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(0, 1)
	return sb



## LUZ DE LA SALA (1 de 2), se MULTIPLICA con todo: la lámpara de escritorio deja un charco cálido
## sobre la mesa y lo que no alcanza queda en una penumbra fría (no negra: la oficina tiene luz de calle).
const SHADER_LUZ_MUL := """
shader_type canvas_item;
render_mode blend_mul;
uniform vec2 lampara = vec2(0.45, 0.47);
uniform float alcance = 1.0;
uniform vec4 calida : source_color = vec4(1.0, 0.95, 0.84, 1.0);
uniform vec4 penumbra : source_color = vec4(0.52, 0.50, 0.62, 1.0);
uniform float parpadeo = 1.0;
uniform float destello = 0.0;
void fragment() {
	float r = length((UV - lampara) * vec2(1.55, 1.0));
	float luz = (1.0 - smoothstep(0.12, alcance, r)) * parpadeo;
	vec3 c = mix(penumbra.rgb, calida.rgb, luz);
	c = mix(c, vec3(1.0), clamp(destello, 0.0, 1.0) * 0.8);
	COLOR = vec4(c, 1.0);
}
"""

## LUZ DE LA SALA (2 de 2), se SUMA: el resplandor de la lámpara, la luz del farol de la calle que
## entra por la ventana (fuera de pantalla, a la derecha) con el marco y la sombra de las gotas que
## bajan por el vidrio, y el relámpago, que ilumina sobre todo ese rectángulo de ventana.
const SHADER_LUZ_ADD := """
shader_type canvas_item;
render_mode blend_add;
uniform vec2 lampara = vec2(0.45, 0.47);
uniform vec4 calida : source_color = vec4(1.0, 0.72, 0.42, 1.0);
uniform float brillo = 0.08;
uniform vec4 calle : source_color = vec4(1.0, 0.66, 0.34, 1.0);
uniform float ventana = 0.07;
uniform float lluvia = 1.0;
uniform float destello = 0.0;
uniform vec2 v_origen = vec2(0.60, -0.06);
uniform vec2 v_ancho = vec2(0.44, 0.0);
uniform vec2 v_alto = vec2(-0.26, 0.96);

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
vec3 hash3(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// LA LLUVIA EN EL VIDRIO, proyectada por el farol sobre la mesa (6-oct, tercera versión; método del
// shader «Heartfelt» de BigWings). Lo que se ve en una mesa junto a una ventana mojada de noche:
//  · gotitas QUIETAS, chicas (2-5 px), cada una una lupita: borde un poco oscuro y un puntito de luz;
//    aparecen, se achican al secarse y desaparecen.
//  · de vez en cuando una gota se pone pesada y BAJA A TIRONES, culebreando, y deja el CAMINO típico:
//    una línea fina mojada que se va secando desde arriba, con perlitas sueltas, y limpia las gotitas
//    quietas que había en su paso.
// Todo tenue: es la sombra de un vidrio, no un efecto. Trabaja en unidades "cuadradas" (p.x = ancho
// de la ventana = 1, p.y crece en la misma escala) para que las gotas sean redondas.
// Devuelve x = sombra (0..1), y = luz concentrada (0..1).
vec2 gota(vec2 d, float r) {
	float k = length(d) / r;
	float anillo = smoothstep(1.0, 0.7, k) * smoothstep(0.2, 0.75, k);
	float centro = smoothstep(0.6, 0.0, k);
	return vec2(anillo, centro);
}

// 6-oct, segunda (Esteban: "no paran de caer más y más gotas, por la lluvia"): cada celda recibe gotas
// NUEVAS todo el rato (cada 5-10 s), cada vez en otro punto; llegan de golpe (con un brillito del
// impacto) y se achican al secarse. Antes era siempre la misma gota en el mismo lugar, cada ~40 s.
vec2 quietas(vec2 p, float celda, float t, float semilla) {
	vec2 id = floor(p / celda);
	vec3 n = hash3(id + semilla);
	float ciclo_t = t * (0.10 + 0.10 * n.x) + n.y;
	float ciclo = floor(ciclo_t);
	float vida = fract(ciclo_t);
	vec3 m = hash3(id + semilla + ciclo * 7.31);
	if (m.z < 0.30) { return vec2(0.0); }
	vec2 c = (id + 0.2 + m.xy * 0.6) * celda;
	float r = celda * (0.09 + 0.15 * m.z * m.z);
	float hay = smoothstep(0.0, 0.012, vida) * smoothstep(1.0, 0.6, vida);
	vec2 g = gota(p - c, r * (0.55 + 0.45 * hay)) * hay;
	g.y += gota(p - c, r * 1.3).y * (1.0 - smoothstep(0.0, 0.04, vida)) * 0.8;   // el impacto
	return g;
}

float camino(float y, float x0, float s) {
	return x0 + 0.0035 * sin(y * 23.0 + s) + 0.0018 * sin(y * 61.0 + s * 2.0);
}

// x, y como gota(); z = por dónde pasó (limpia las quietas)
vec3 resbalan(vec2 p, float t, float alto) {
	float ancho_col = 0.032;
	float col = floor(p.x / ancho_col);
	vec3 n = hash3(vec2(col, 3.7));
	// 6-oct (Esteban: "le falta el movimiento, el goteo"): antes cada columna esperaba 16-38 s y casi
	// nunca bajaba nada; ahora columnas más angostas, cada 4-9 s y casi siempre baja una gota
	float fase_t = t / (4.0 + 5.0 * n.y) + n.x * 5.0;
	float ciclo = floor(fase_t);
	float fase = fract(fase_t);
	vec3 m = hash3(vec2(col, ciclo + 0.5));
	if (m.z < 0.18) { return vec3(0.0); }
	float x0 = (col + 0.3 + 0.4 * m.x) * ancho_col;
	float s = m.y * 6.28;
	float y0 = alto * (0.03 + 0.45 * m.y);
	// baja durante la primera mitad del ciclo, a tirones y cada vez más rápido
	float viaje = clamp(fase / 0.5, 0.0, 1.0);
	float pasos = 8.0 + 7.0 * m.x;
	float tt = viaje * pasos;
	float avance = (floor(tt) + smoothstep(0.0, 0.3, fract(tt))) / pasos;
	avance = avance * (0.6 + 0.4 * avance);
	float yd = mix(y0, alto + 0.03, avance);
	float seca = 1.0 - smoothstep(0.5, 0.95, fase);   // cuando la gota se fue, el camino se seca
	vec3 acc = vec3(0.0);
	// la gota: un poco alargada, más gorda abajo
	float r = 0.0055 + 0.002 * m.z;
	vec2 d = p - vec2(camino(yd, x0, s), yd);
	d.y *= d.y < 0.0 ? 0.65 : 0.95;
	acc.xy = gota(d, r) * step(fase, 0.5);
	// el camino que deja
	if (p.y > y0 && p.y < yd) {
		float detras = yd - p.y;
		float dx = abs(p.x - camino(p.y, x0, s));
		float ancho = 0.0017 * (1.0 - 0.45 * smoothstep(0.0, 0.3, detras));
		float f = exp(-detras * 5.0) * seca;
		acc.x = max(acc.x, smoothstep(ancho, ancho * 0.3, dx) * 0.4 * f);
		acc.y = max(acc.y, smoothstep(ancho * 0.6, 0.0, dx) * 0.3 * f);
		acc.z = smoothstep(0.007, 0.002, dx) * seca;
		// perlitas sueltas a lo largo del camino
		float seg = 0.011;
		float k = floor(p.y / seg);
		vec3 b = hash3(vec2(col * 13.0 + k, ciclo));
		float yb = (k + 0.5) * seg;
		if (b.x > 0.5 && yb < yd - 0.012) {
			vec2 cb = vec2(camino(yb, x0, s) + (b.y - 0.5) * 0.0025, yb);
			float fb = exp(-detras * 1.8) * seca;
			acc.xy = max(acc.xy, gota(p - cb, 0.0013 + 0.0017 * b.z) * fb);
		}
	}
	return acc;
}

// LA LLUVIA QUE CAE afuera, entre el farol y el vidrio (6-oct): cada gota es una rayita fina y rápida,
// un poco inclinada por el viento, que cruza la luz de la ventana. Devuelve su sombra (0..1).
float cae(vec2 p, float t, float alto) {
	float acc = 0.0;
	for (int i = 0; i < 2; i++) {
		float fi = float(i);
		float ancho_col = 0.011 + 0.006 * fi;
		vec2 q = vec2(p.x + p.y * 0.12, p.y);                  // el viento las inclina
		float col = floor(q.x / ancho_col);
		vec3 n = hash3(vec2(col, 17.0 + fi * 5.0));
		float vel = (1.6 + 0.9 * n.y) * (1.0 - 0.3 * fi);       // las de más lejos, más lentas y tenues
		float largo = 0.07 + 0.06 * n.z;
		float tramo = alto + 0.2;
		float punta = fract(t * vel / tramo + n.x) * tramo - 0.1;   // dónde va la gota en su caída
		float x0 = (col + 0.2 + 0.6 * n.z) * ancho_col;
		float dx = abs(q.x - x0);
		float dy = punta - q.y;                                // 0 = la punta; la estela queda arriba
		float traza = smoothstep(0.0026, 0.0008, dx) * smoothstep(largo, 0.0, dy) * step(0.0, dy);
		acc = max(acc, traza * step(0.5, n.y + 0.25) * (0.9 - 0.35 * fi));
	}
	return acc;
}

void fragment() {
	// dónde cae UV dentro del paralelogramo de la ventana (st en 0..1)
	mat2 m = mat2(v_ancho, v_alto);
	vec2 st = inverse(m) * (UV - v_origen);
	float borde = smoothstep(0.0, 0.07, st.x) * smoothstep(1.0, 0.93, st.x) * smoothstep(0.0, 0.05, st.y) * smoothstep(1.0, 0.86, st.y);
	float marco = smoothstep(0.012, 0.03, abs(st.x - 0.5)) * smoothstep(0.012, 0.03, abs(st.y - 0.42));
	// unidades cuadradas: la pantalla es 16:9
	float alto = length(v_alto * vec2(16.0, 9.0)) / length(v_ancho * vec2(16.0, 9.0));
	vec2 p = vec2(st.x, st.y * alto);
	vec2 a1 = quietas(p, 0.034, TIME, 0.0);
	vec2 a2 = quietas(p + 0.013, 0.021, TIME * 1.2, 11.0);
	vec3 a3 = resbalan(p, TIME, alto);
	float limpio = 1.0 - a3.z;
	// las ráfagas: la lluvia que cae sube y baja de a poco (nunca para del todo)
	float rafaga = 0.55 + 0.45 * smoothstep(-0.6, 0.8, sin(TIME * 0.21) + 0.6 * sin(TIME * 0.53 + 1.3));
	float cayendo = cae(p, TIME, alto) * rafaga;
	float sombra_g = max(max(max(a1.x, a2.x * 0.8) * limpio, a3.x), cayendo);
	float luz_g = max(max(a1.y, a2.y * 0.8) * limpio, a3.y);
	float vidrio = borde * marco * (1.0 - 0.55 * sombra_g * lluvia);
	vec3 c = calle.rgb * ventana * vidrio * (1.0 + 0.9 * luz_g * lluvia);
	c += vec3(0.75, 0.85, 1.0) * destello * (0.10 + 0.6 * vidrio);
	float r = length((UV - lampara) * vec2(1.55, 1.0));
	c += calida.rgb * brillo * (1.0 - smoothstep(0.0, 0.5, r));
	COLOR = vec4(c, 1.0);
}
"""


static func capa_luz(tam: Vector2, codigo: String) -> ColorRect:
	var r := ColorRect.new()
	r.size = tam
	r.color = Color.WHITE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = codigo
	var m := ShaderMaterial.new()
	m.shader = sh
	r.material = m
	return r


## La casilla de una opción (14×14): un cuadrito de papel con borde de tinta; marcada, un visto a mano
## en tinta azul que se sale un poco del cuadro, como cuando uno marca un formulario.
static func casilla(marcada: bool) -> Texture2D:
	var k := "casilla_%s" % marcada
	if _texturas.has(k):
		return _texturas[k]
	var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var papel := Color("f6efdb")
	var tinta := Color("4a3a1c")
	for y in range(2, 13):
		for x in range(1, 12):
			var borde := x == 1 or x == 11 or y == 2 or y == 12
			img.set_pixel(x, y, tinta if borde else papel)
	if marcada:
		var azul := Color("1c3d6e")
		var pts := [Vector2(3, 7), Vector2(4, 8), Vector2(5, 9), Vector2(6, 10), Vector2(7, 8), Vector2(8, 6),
			Vector2(9, 4), Vector2(10, 3), Vector2(11, 2), Vector2(12, 1)]
		for q in pts:
			for d in [Vector2(0, 0), Vector2(1, 0), Vector2(0, -1)]:
				var r: Vector2 = q + d
				if r.x >= 0 and r.x < 14 and r.y >= 0 and r.y < 14:
					img.set_pixel(int(r.x), int(r.y), azul)
	_texturas[k] = ImageTexture.create_from_image(img)
	return _texturas[k]


## Una chincheta roja (9×10) para lo que se clava al sobre en el fundamento.
static func chincheta() -> Texture2D:
	if _texturas.has("chincheta"):
		return _texturas["chincheta"]
	var img := Image.create(9, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 10:
		for x in 9:
			var d := Vector2(x - 4, y - 3.5).length()
			if d < 3.6:
				img.set_pixel(x, y, Color("d03030") if d < 2.6 else Color("8a1c1c"))
	img.set_pixel(3, 2, Color(1, 1, 1, 0.9))
	for y in range(7, 10):
		img.set_pixel(4, y, Color("8a8a8a"))
	_texturas["chincheta"] = ImageTexture.create_from_image(img)
	return _texturas["chincheta"]


## Una bolita suave (blanca al centro, transparente en el borde): para el vapor y las motas de polvo.
static func bola_suave() -> Texture2D:
	if _texturas.has("bola"):
		return _texturas["bola"]
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var tx := GradientTexture2D.new()
	tx.gradient = g
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(1.0, 0.5)
	tx.width = 24
	tx.height = 24
	_texturas["bola"] = tx
	return tx


## Lo común a todas las pantallas: la letra a máquina como fuente por defecto (nada sale con la de
## Godot) y deslizadores de latón sobre una ranura de madera.
static func tema_base(th: Theme) -> void:
	var f := fuente(F_MAQUINA)
	if f:
		th.default_font = f
	var ranura := StyleBoxFlat.new()
	ranura.bg_color = Color("2a1a0e")
	ranura.border_color = Color("120a04")
	ranura.set_border_width_all(1)
	ranura.set_corner_radius_all(3)
	ranura.content_margin_top = 3
	ranura.content_margin_bottom = 3
	th.set_stylebox("slider", "HSlider", ranura)
	var lleno := StyleBoxFlat.new()
	lleno.bg_color = Color("b88a3a")
	lleno.set_corner_radius_all(3)
	lleno.content_margin_top = 3
	lleno.content_margin_bottom = 3
	th.set_stylebox("grabber_area", "HSlider", lleno)
	th.set_stylebox("grabber_area_highlight", "HSlider", lleno)
	th.set_icon("grabber", "HSlider", perilla(false))
	th.set_icon("grabber_highlight", "HSlider", perilla(true))


## La perilla de latón de un deslizador (14 px).
static func perilla(brillo: bool) -> Texture2D:
	var clave := "perilla%s" % brillo
	if _texturas.has(clave):
		return _texturas[clave]
	var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	var c := Vector2(6.5, 6.5)
	for y in 14:
		for x in 14:
			var d := Vector2(x, y).distance_to(c)
			if d > 6.5:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var luz := clampf(1.0 - Vector2(x, y).distance_to(Vector2(4.5, 4.0)) / 9.0, 0.0, 1.0)
			var col := Color("8a6420").lerp(Color("f6dc8a"), luz)
			if brillo:
				col = col.lightened(0.15)
			if d > 5.6:
				col = Color("4a3008")
			img.set_pixel(x, y, col)
	var t := ImageTexture.create_from_image(img)
	_texturas[clave] = t
	return t


## La barra de desplazamiento de todo el juego (REDISENO #9): una ranura fina de madera oscura y un
## tirador de latón redondeado, en vez de la barra gris de Godot.
static func barra_laton(sc: ScrollContainer) -> void:
	for barra in [sc.get_v_scroll_bar(), sc.get_h_scroll_bar()]:
		barra_laton_v(barra)


## La misma barra de latón para una ScrollBar suelta (p. ej. la de un RichTextLabel).
static func barra_laton_v(barra: ScrollBar) -> void:
	var ranura := StyleBoxFlat.new()
	ranura.bg_color = Color(0.16, 0.1, 0.05, 0.35)
	ranura.set_corner_radius_all(3)
	ranura.content_margin_left = 2
	ranura.content_margin_right = 2
	var tirador := StyleBoxFlat.new()
	tirador.bg_color = Color("b88a3a")
	tirador.border_color = Color("6a4a18")
	tirador.set_border_width_all(1)
	tirador.set_corner_radius_all(3)
	tirador.content_margin_left = 2
	tirador.content_margin_right = 2
	var brillo := tirador.duplicate()
	brillo.bg_color = Color("dcb060")
	barra.add_theme_stylebox_override("scroll", ranura)
	barra.add_theme_stylebox_override("scroll_focus", ranura)
	barra.add_theme_stylebox_override("grabber", tirador)
	barra.add_theme_stylebox_override("grabber_highlight", brillo)
	barra.add_theme_stylebox_override("grabber_pressed", brillo)
	barra.custom_minimum_size = Vector2(5, 5)


## Una ItemList con aspecto de fichero: fondo de cuero oscuro, letra a máquina y selección en latón.
static func lista(il: ItemList) -> void:
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color("24170d")
	fondo.border_color = Color("6a5030")
	fondo.set_border_width_all(1)
	fondo.set_corner_radius_all(2)
	fondo.set_content_margin_all(3)
	il.add_theme_stylebox_override("panel", fondo)
	var sel := StyleBoxFlat.new()
	sel.bg_color = Color("c9a24b")
	sel.set_corner_radius_all(2)
	il.add_theme_stylebox_override("selected", sel)
	il.add_theme_stylebox_override("selected_focus", sel)
	var hov := StyleBoxFlat.new()
	hov.bg_color = Color(1, 1, 1, 0.07)
	hov.set_corner_radius_all(2)
	il.add_theme_stylebox_override("hovered", hov)
	il.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	il.add_theme_color_override("font_color", Color("e4d6b0"))
	il.add_theme_color_override("font_hovered_color", Color("fff0c8"))
	il.add_theme_color_override("font_selected_color", Color("2a1c08"))
	il.add_theme_color_override("guide_color", Color(1, 1, 1, 0.06))
	poner_fuente(il, F_MAQUINA, 8)
