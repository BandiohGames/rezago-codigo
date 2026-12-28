// EL TELÉFONO, PINTADO CON LUZ: cada pieza es una forma (una distancia con signo) que se convierte en
// un relieve; del relieve salen las normales y con ellas la luz de la lámpara (arriba a la izquierda):
// difusa, el brillo duro de la baquelita, el reflejo cálido del cuarto y el borde con fresnel. Así las
// piezas tienen volumen y no se ven como polígonos planos.
// `capa` 0 = el cuerpo con la alcancía y la copa (y su sombra en la mesa); 1 = el auricular (y su sombra).
shader_type canvas_item;

uniform vec2 tam = vec2(214.0, 232.0);
uniform int capa = 0;
uniform vec2 aur_c = vec2(90.0, 47.0);
uniform float aur_ang = 0.0;
uniform float aur_esc = 1.0;
uniform float alza = 0.0;        // 0 = el auricular en la horquilla, 1 = en la mano
uniform float brillo = 0.0;      // un resplandor tibio que invita a tocar el auricular

const vec3 LUZ = vec3(-0.45, -0.62, 0.75);

float sd_caja(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// la cara de arriba del cuerpo: un trapecio redondeado (más ancho abajo)
float sd_cuerpo(vec2 p) {
	float t = clamp((p.y - 72.0) / 142.0, 0.0, 1.0);
	float hw = mix(56.0, 84.0, t);
	vec2 q = vec2(abs(p.x - 90.0) - hw, abs(p.y - 143.0) - 71.0);
	float r = 18.0;
	q += r;
	return (length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r) * 0.96;
}

float sd_faldon(vec2 p) { return sd_caja(p - vec2(90.0, 217.0), vec2(84.0, 13.0), 9.0); }
// la alcancía va ATORNILLADA al costado del cuerpo (5-oct: antes quedaba aparte, como otra caja)
float sd_alcancia(vec2 p) { return sd_caja(p - vec2(176.0, 138.0), vec2(17.0, 50.0), 4.0); }
float sd_copa(vec2 p) { return sd_caja(p - vec2(176.0, 207.0), vec2(14.0, 11.0), 6.0); }

// un borde redondeado: 0 afuera, sube como un cuarto de círculo en `ancho` px hacia adentro
float bisel(float d, float ancho) {
	float x = clamp(-d / ancho, 0.0, 1.0);
	return sqrt(1.0 - (1.0 - x) * (1.0 - x));
}

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

// el auricular, en el espacio propio: mango arqueado y dos copas. Las copas van a ±46, justo sobre las
// dos horquillas del lomo (x 44 y 136): el auricular DESCANSA en ellas (5-oct: antes iban a ±60, más
// anchas que el cuerpo, y el auricular parecía flotar, "no encaja").
float sd_auricular(vec2 p) {
	vec2 q = p - aur_c;
	float c = cos(-aur_ang), s = sin(-aur_ang);
	q = vec2(c * q.x - s * q.y, s * q.x + c * q.y) / aur_esc;
	vec2 m = q;
	m.y += 3.0 * (1.0 - pow(clamp(m.x / 34.0, -1.0, 1.0), 2.0));
	float d = sd_caja(m, vec2(35.0, 6.2), 5.5);
	float e1 = length((q - vec2(-46.0, 0.0)) * vec2(1.0, 1.13)) - 15.5;
	float e2 = length((q - vec2(46.0, 0.0)) * vec2(1.0, 1.13)) - 15.5;
	return smin(d, min(e1, e2), 7.0) * aur_esc;
}

// relieve y material del cuerpo en un punto: x = altura, y = material
// (0 nada · 1 baquelita · 2 latón · 3 cromo · 4 hueco oscuro · 5 faldón)
vec2 cuerpo(vec2 p) {
	float h = 0.0;
	float mat = 0.0;
	float d = sd_cuerpo(p);
	if (d < 0.0) {
		h = 8.0 * bisel(d, 13.0) + 2.5 * (1.0 - pow((p.x - 90.0) / 90.0, 2.0)) * bisel(d, 30.0);
		mat = 1.0;
		// el anillo hundido alrededor del disco
		float dr = length(p - vec2(90.0, 146.0)) - 67.0;
		if (dr < 0.0) { h -= 2.5 * bisel(dr, 3.0); }
	} else if (sd_faldon(p) < 0.0 && p.y > 190.0) {
		mat = 5.0;
		h = 1.0;
	}
	// el lomo con la horquilla
	float dl = sd_caja(p - vec2(90.0, 68.0), vec2(58.0, 13.0), 9.0);
	if (dl < 0.0) { h = max(h, 9.0 + 4.0 * bisel(dl, 7.0)); mat = 1.0; }
	for (int i = 0; i < 2; i++) {
		float x = i == 0 ? 44.0 : 136.0;
		float df = sd_caja(p - vec2(x, 55.0), vec2(11.0, 7.0), 5.0);
		if (df < 0.0) { h = max(h, 13.0 + 3.0 * bisel(df, 4.0)); mat = 1.0; }
		float db = sd_caja(p - vec2(x, 56.0 - 2.5 * alza), vec2(4.0, 3.0), 1.5);
		if (db < 0.0) { h = max(h, 15.0 + 2.0 * alza + bisel(db, 1.5)); mat = 3.0; }
	}
	// la alcancía de latón, con su reborde y la ranura
	float da = sd_alcancia(p);
	if (da < 0.0) {
		h = 6.0 * bisel(da, 5.0) + 0.7 * (1.0 - smoothstep(0.0, 1.3, abs(da + 4.5)));
		mat = 2.0;
		float ds = sd_caja(p - vec2(176.0, 104.0), vec2(9.0, 2.2), 1.0);
		if (ds < 0.0) { mat = 4.0; h -= 3.0; }
		float dm = sd_caja(p - vec2(176.0, 104.0), vec2(12.0, 5.0), 2.0);
		if (dm < 0.0 && ds >= 0.0) { h -= 1.2 * bisel(dm, 2.0); }
		for (int i = 0; i < 4; i++) {   // los tornillos
			vec2 t = vec2(i % 2 == 0 ? 164.0 : 188.0, i < 2 ? 94.0 : 182.0);
			float dt = length(p - t) - 1.8;
			if (dt < 0.0) { h += 1.2 * bisel(dt, 1.0); }
		}
	}
	// la copa de devolución
	float dc = sd_copa(p);
	if (dc < 0.0) {
		h = 5.0 * bisel(dc, 4.0);
		mat = 2.0;
		float dh = sd_caja(p - vec2(176.0, 207.0), vec2(10.0, 7.0), 4.0);
		if (dh < 0.0) { mat = 4.0; h = 1.0 + 2.0 * bisel(-dh - 7.0, 4.0); }
	}
	return vec2(h, mat);
}

vec2 escena(vec2 p) {
	if (capa == 0) { return cuerpo(p); }
	float d = sd_auricular(p);
	if (d >= 0.0) { return vec2(0.0); }
	vec2 q = p - aur_c;
	float c = cos(-aur_ang), s = sin(-aur_ang);
	q = vec2(c * q.x - s * q.y, s * q.x + c * q.y) / aur_esc;
	float h = 9.0 * bisel(d, 11.0);
	// la junta de cada copa con el mango: una ranura fina
	for (int i = 0; i < 2; i++) {
		float r = length((q - vec2(i == 0 ? -46.0 : 46.0, 0.0)) * vec2(1.0, 1.13));
		h -= 0.7 * (1.0 - smoothstep(0.0, 1.0, abs(r - 11.5)));
	}
	return vec2(h, 1.0);
}

// la silueta de todo lo que hace sombra en la mesa (para la sombra blanda)
float silueta(vec2 p) {
	if (capa == 0) {
		return min(min(min(sd_cuerpo(p), sd_faldon(p)), sd_alcancia(p) + 1.0), sd_copa(p) + 2.0);
	}
	return sd_auricular(p);
}

vec3 pintar(vec2 p, vec2 hm) {
	float e = 0.6;
	float hx = escena(p + vec2(e, 0.0)).x;
	float hy = escena(p + vec2(0.0, e)).x;
	vec3 n = normalize(vec3(-(hx - hm.x) / e, -(hy - hm.x) / e, 1.0));
	int mat = int(hm.y + 0.5);
	if (mat == 5) {   // el faldón: la cara de adelante, mira hacia abajo y un poco curva en los costados
		n = normalize(vec3((p.x - 90.0) / 140.0, 0.8, 0.55));
	}
	vec3 l = normalize(LUZ);
	vec3 v = vec3(0.0, 0.0, 1.0);
	vec3 hv = normalize(l + v);
	float dif = max(dot(n, l), 0.0);
	float nh = max(dot(n, hv), 0.0);
	vec3 r = reflect(-v, n);
	// el cuarto que se refleja: penumbra cálida abajo, la lámpara arriba
	vec3 cuarto = mix(vec3(0.05, 0.04, 0.03), vec3(1.0, 0.82, 0.58), smoothstep(-0.1, 0.9, -r.y));
	float fres = pow(1.0 - clamp(n.z, 0.0, 1.0), 3.0);
	vec3 col;
	if (mat == 2) {          // latón cepillado
		vec3 b = vec3(0.66, 0.48, 0.17);
		col = b * (0.30 + 0.75 * dif) + mix(b, vec3(1.0), 0.3) * (pow(nh, 28.0) * 0.8) + b * cuarto * 0.35;
	} else if (mat == 3) {   // cromo
		col = vec3(0.35) * (0.4 + 0.6 * dif) + cuarto * 0.7 + vec3(pow(nh, 60.0));
	} else if (mat == 4) {   // un hueco
		col = vec3(0.025, 0.02, 0.015) * (0.5 + dif);
	} else {                 // baquelita negra, brillante
		vec3 b = vec3(0.038, 0.036, 0.044);
		col = b * (0.35 + 0.9 * dif) + vec3(pow(nh, 90.0) * 0.95 + pow(nh, 12.0) * 0.10) + cuarto * (0.05 + 0.40 * fres);
		if (mat == 5) { col *= 0.75; }
	}
	return col;
}

void fragment() {
	vec2 p = UV * tam;
	vec2 hm = escena(p);
	if (hm.y > 0.0) {
		vec3 col = pintar(p, hm);
		// un poco de oclusión en los pies de cada pieza (donde el relieve es bajo)
		col *= mix(0.72, 1.0, smoothstep(0.0, 3.0, hm.x));
		if (capa == 1 && brillo > 0.0) {
			col += vec3(1.0, 0.75, 0.4) * brillo * 0.12;
		}
		COLOR = vec4(col, 1.0);
	} else {
		// la sombra en la mesa: la silueta corrida hacia abajo a la derecha, blanda (más lejos y más
		// blanda cuanto más alto está el auricular)
		vec2 corr = capa == 0 ? vec2(4.0, 7.0) : vec2(3.0, 5.0) + vec2(6.0, 13.0) * alza;
		float blando = capa == 0 ? 9.0 : 5.0 + 9.0 * alza;
		float d = silueta(p - corr);
		float a = (1.0 - smoothstep(-blando, blando, d)) * (capa == 0 ? 0.55 : 0.42 - 0.15 * alza);
		COLOR = vec4(0.0, 0.0, 0.0, a);
	}
}
