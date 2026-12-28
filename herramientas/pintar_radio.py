"""La radio Golondrina PINTADA (6-oct, noche, 2.ª). Esteban: "mejorar las perillas, se ven feas (círculos
de distintos tamaños)", "mejorar en calidad, diseño, textura", "mejorar la aguja y el vidrio", "los textos,
que no sean letras encima y ya", "quizás una antena", y el ojo mágico fuera (una radio de la época no
trae esa ayuda: ahora va fuera, en el panel).

Misma caja de diseño que `radio_dibujo.gd` (100×56; el parlante, la escala y las perillas en el mismo
lugar), para que el icono del escritorio y el panel sean la misma radio. Piezas:

  radio_frente(_chica)   el gabinete de nogal lustrado con su veta, el marco de bronce, la tela del parlante
                         detrás de los listones, la escala impresa (530-1600 kHz, con las emisoras) detrás
                         del vidrio, la placa "Golondrina", lo impreso en pan de oro bajo cada perilla, el
                         piloto y las patas. Sin aguja ni perillas (las dibuja el juego, se mueven).
  radio_vidrio           el vidrio de la escala: reflejos y la sombra del marco (va ENCIMA de la aguja)
  radio_perilla          la perilla de baquelita (moleteado y la raya de marfil): GIRA
  radio_perilla_luz      su luz y su sombra (NO gira: la luz viene siempre de la ventana)
  radio_antena           la antena telescópica cromada, con su rótula

Uso:  python herramientas/pintar_radio.py
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pintar_objetos as po   # noqa: E402
from pintar_objetos import SS, lienzo, hex_, guardar, bakelita, _bisel, _redondeado, _encima, relieve   # noqa: E402

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FUENTES = os.path.join(RAIZ, "art", "fonts")
# 7-oct (mismos números en `radio_dibujo.gd`): el medidor de señal entre las perillas y el piloto, al lado
# de la placa
MEDIDOR = (62.5, 39.6, 76.5, 49.4)      # 7-oct, 2.ª: un poco más chico (Esteban)
PIVOTE = (69.5, 48.9)
ARCO_MEDIDOR = 50.0
R_ARCO = 6.3
PILOTO = (88.5, 32.4)
R_PERILLA = 5.8                         # 7-oct, 2.ª: antes 6,6; deja aire para el nombre curvo y la escala
# 7-oct, 3.ª: el recorrido de la perilla de volumen, en grados de pantalla (mismos números en radio_dibujo.gd):
# apagada apunta al −; el volumen va del primer punto (160°) al último (380° = 20°); el + después, a 38°
VOL_APAGADA = 142.0
VOL_DESDE = 160.0
VOL_HASTA = 380.0
TAPA = 7.0                              # la cara de ARRIBA del gabinete, vista un poco desde arriba


def texto(w, h, F, items):
    """Máscara (grilla sobremuestreada) con textos: [(x, y, txt, tam, fuente, anclaje)] en unidades de diseño."""
    img = Image.new("L", (w * SS, h * SS), 0)
    d = ImageDraw.Draw(img)
    for (x, y, t, tam, fu, an) in items:
        f = ImageFont.truetype(os.path.join(FUENTES, fu), max(4, int(tam * F * SS)))
        d.text((x * F * SS, y * F * SS), t, font=f, fill=255, anchor=an)
    return np.asarray(img, dtype=float) / 255.0


def veta(xs, ys, F, semilla=7):
    """Nogal: anillos estirados a lo largo, deformados por ruido, con poros y alguna franja más oscura."""
    n1 = po._ruido_como(xs, 30 * F, 3, semilla)
    n2 = po._ruido_como(xs, 3 * F, 2, semilla + 1)
    v = np.sin((ys / F) * 0.75 + n1 * 2.2 + np.sin(xs / F * 0.03) * 0.8)
    v = (0.5 + 0.5 * v) ** 1.6
    v = 0.75 * v + 0.25 * (0.5 + 0.5 * np.sin((ys / F) * 6.0 + n1 * 9.0))       # vetas finas encima
    oscuro, claro = hex_("#5a3016"), hex_("#7e4c26")
    col = oscuro[None, None, :] * (1 - v[..., None]) + claro[None, None, :] * v[..., None]
    col *= (0.92 + 0.08 * n2)[..., None]
    poros = (po._ruido_como(xs, 0.6 * F, 1, semilla + 2) > 0.55)
    col[poros] *= 0.82
    return col


_MADERA = None


def veta_foto(X, Y, semilla=0):
    """7-oct (Esteban: "plana, como dibujo con papel de diario"): la veta sale de la FOTO de nogal CC0 de
    `art/texturas/madera.jpg`, no de senos. Enchapado en espejo al centro (como los muebles finos), con la
    paleta de nogal lustrado."""
    global _MADERA
    if _MADERA is None:
        _MADERA = np.asarray(Image.open(os.path.join(RAIZ, "art", "texturas", "madera.jpg")).convert("L"), dtype=float) / 255.0
    t = _MADERA
    alto, ancho = t.shape
    u = ((np.abs(X - 50.0) * 7.0 + semilla * 97) % ancho).astype(int)
    v = ((Y * 7.0 + semilla * 53) % alto).astype(int)
    g = t[v, u]
    g = np.clip(0.5 + 0.24 * (g - g.mean()) / (g.std() + 1e-6), 0, 1)
    oscuro, claro = hex_("#45230e"), hex_("#8a5428")
    return oscuro[None, None, :] * (1 - g[..., None]) + claro[None, None, :] * g[..., None]


def _hash(i, semilla):
    v = np.sin(i * 12.9898 + semilla * 78.233) * 43758.5453
    return v - np.floor(v)


def tela_tejida(X, Y, base="#8a7550", p=0.5):
    """La tela del parlante tejida de verdad (tafetán): cada hilo pasa por arriba y por abajo, cada hilo con
    su tono, en vez de una cuadrícula de senos parejos (eso era lo que se leía como papel de diario)."""
    ix, iy = np.floor(X / p), np.floor(Y / p)
    fx, fy = (X / p) % 1.0, (Y / p) % 1.0
    arriba = ((ix + iy) % 2) == 0
    urdimbre = np.sin(np.pi * fx) ** 0.7 * (0.8 + 0.35 * _hash(ix, 1))
    trama = np.sin(np.pi * fy) ** 0.7 * (0.8 + 0.35 * _hash(iy, 2))
    vis = np.where(arriba, urdimbre, trama)
    return hex_(base)[None, None, :] * (0.62 + 0.38 * vis)[..., None]


LUZ_CALIDA = np.array([1.06, 0.98, 0.86])
SOMBRA_FRIA = np.array([0.78, 0.8, 0.9])


def luz_de_lampara(rgb, X, Y):
    """7-oct, 3.ª (Esteban: "falta iluminarla correctamente, con sus colores, más sombras y luces"): UNA luz
    para toda la pieza. La lámpara está arriba a la izquierda: ahí la luz es más fuerte y cálida; hacia abajo a
    la derecha se apaga y la sombra toma un tono frío. Se aplica igual a madera, bronce, tela y escala."""
    lejos = np.clip(0.62 * (X / 100.0) + 0.38 * ((Y + TAPA) / (56.0 + TAPA)), 0, 1)
    fuerza = 1.12 - 0.42 * lejos
    tinte = LUZ_CALIDA[None, None, :] * (1 - lejos[..., None]) + SOMBRA_FRIA[None, None, :] * lejos[..., None]
    return np.clip(rgb * (fuerza[..., None] * tinte), 0, 1)


def texto_curvo(w, h, F, cx, cy, r, txt, tam, fuente="special_elite.ttf", centro=90.0, abajo=True):
    """Texto que sigue un arco (en grados de pantalla: 90 = abajo). Abajo se lee normal con la cabeza de
    cada letra hacia el centro; arriba, con los pies hacia el centro."""
    f = ImageFont.truetype(os.path.join(FUENTES, fuente), max(4, int(tam * F * SS)))
    anchos = [f.getlength(c) / (F * SS) for c in txt]
    total = sum(anchos) * 1.08
    img = Image.new("L", (w * SS, h * SS), 0)
    pos = -total / 2.0
    for c, an in zip(txt, anchos):
        medio = pos + an * 0.54
        pos += an * 1.08
        if abajo:
            th = np.radians(centro) - medio / r
            rot = np.degrees(th) - 90.0
        else:
            th = np.radians(centro) + medio / r
            rot = np.degrees(th) + 90.0
        lado = int(tam * F * SS * 2.2)
        letra = Image.new("L", (lado, lado), 0)
        ImageDraw.Draw(letra).text((lado / 2, lado / 2), c, font=f, fill=255, anchor="mm")
        letra = letra.rotate(-rot, resample=Image.BICUBIC)
        x = (cx + np.cos(th) * r) * F * SS - lado / 2
        y = (cy + np.sin(th) * r) * F * SS - lado / 2
        img.paste(255, (int(x), int(y)), letra)
    return np.asarray(img, dtype=float) / 255.0


def sombra_interior(mascara, F, cuanto=0.5):
    """La sombra que el marco (arriba a la izquierda, contra la lámpara) deja dentro de un hueco."""
    fuera = ndimage.shift((~mascara).astype(float), (0.7 * F * SS, 0.5 * F * SS), order=1, cval=1.0)
    return ndimage.gaussian_filter(fuera, 0.6 * F * SS) * mascara * cuanto


def radio_frente(w=400, h=224, nombre="radio_frente", detalle=True):
    F = w / 100.0
    xs, ys = lienzo(w, h)
    X, Y = xs / F, ys / F                                                    # en unidades de diseño
    caja = _redondeado(X, Y, 0, 0, 100, 56, 5)
    # 7-oct: abombado también de lado a lado. Sin eso el frente era plano y el barniz nunca reflejaba la
    # ventana (el reflejo aparece donde la superficie mira hacia ella: arriba a la izquierda)
    domo = np.clip(1 - ((Y - 28) / 40) ** 2, 0, 1) * 6.0 + np.clip(1 - ((X - 50) / 62) ** 2, 0, 1) * 9.0
    hcaja = _bisel(caja, 3.0 * F) + F * domo * caja
    frente = _redondeado(X, Y, 3.2, 3.2, 96.8, 52.8, 3.2)
    hcaja = np.where(frente, hcaja - 0.6 * F, hcaja)                        # el frente, un pelo hundido
    col = veta_foto(X, Y)
    col *= (0.78 + 0.22 * np.clip(_bisel(caja, 6.0 * F) / (6.0 * F), 0, 1))[..., None]   # cantos gastados, más oscuros
    # el filete de bronce alrededor del frente
    filete = frente & ~_redondeado(X, Y, 3.7, 3.7, 96.3, 52.3, 2.8)
    col[filete] = po.LATON if hasattr(po, "LATON") else hex_("#b8954c")
    col[filete] = hex_("#b8954c")
    P = (6, 9, 40, 48)
    par = _redondeado(X, Y, P[0], P[1], P[2], P[3], 2.2)
    # 7-oct, 2.ª (Esteban: "no se entiende que está por debajo"): el frente baja hacia el hueco (un canto
    # redondeado que la luz marca abajo a la derecha y deja en sombra arriba a la izquierda)
    hcaja = hcaja - (1.4 * F - _bisel(~par, 1.4 * F)) * 1.3 * caja
    # 7-oct: barniz que refleja la ventana en la cara (antes 0,55: no se veía); en el canto curvo, el brillo
    # de antes (con 2,4 ahí el reflejo saturaba y parecía una mancha de pintura)
    # 7-oct, 3.ª (Esteban: "la esquina del reflejo se ve súper rara"): el barniz no es un espejo. El reflejo
    # de la ventana se separa, se DESENFOCA (brillo difuso de laca) y se desvanece suave hacia los cantos
    # (antes el reflejo tenía bordes duros y en la esquina hacía una forma ondulada)
    capa = bakelita(hcaja, caja, col, brillo=0.55, ambiente=0.42)
    reflejo = np.clip(bakelita(hcaja, caja, col, brillo=2.4, ambiente=0.42)[..., :3] - capa[..., :3], 0, 1)
    reflejo = np.dstack([ndimage.gaussian_filter(reflejo[..., i], 2.2 * F * SS) for i in range(3)])
    t_c = np.clip(_bisel(caja, 9.0 * F) / (9.0 * F), 0, 1)
    capa[..., :3] = np.clip(capa[..., :3] + reflejo * (t_c * t_c * (3 - 2 * t_c))[..., None] * 0.9, 0, 1)

    # el parlante: tela (trama de hilos) hundida, con los listones de madera delante y su sombra
    tela = tela_tejida(X, Y)
    oro = (np.floor(X / 0.5) % 7) == 3                                           # un hilo dorado cada tanto, apenas
    tela[oro] = tela[oro] * 0.75 + hex_("#c9a864") * 0.25
    listones = np.zeros_like(X, dtype=bool)
    hl = np.zeros_like(X)
    for i in range(5):
        y0 = P[1] + 3.2 + i * 8.0
        m = _redondeado(X, Y, P[0] - 0.8, y0, P[2] + 0.8, y0 + 3.0, 1.2)
        hl = np.where(m, 1.6 * F * np.sqrt(np.clip(1 - ((Y - y0 - 1.5) / 1.5) ** 2, 0, 1)) + 1.0 * F, hl)
        listones |= m
    # la tela está HONDA: los listones le dejan sombras más lejos y más blandas, y el borde del hueco
    # (arriba a la izquierda, contra la lámpara) la oscurece
    somb = ndimage.shift(ndimage.gaussian_filter(listones.astype(float), 1.0 * F * SS), (2.0 * F * SS, 1.0 * F * SS), order=1)
    tela *= (1 - 0.6 * somb * par)[..., None]
    tela *= (1 - sombra_interior(par, F * 2.2, 0.7))[..., None]
    tela *= 0.82
    # el canto del corte en la madera, visible por dentro del hueco: arriba e izquierda en sombra
    canto = par & ~ndimage.shift(par, (0.9 * F * SS, 0.7 * F * SS), order=0, cval=False)
    tela[canto] = veta_foto(X, Y, 5)[canto] * 0.45
    capa_tela = np.dstack([np.clip(tela, 0, 1), par.astype(float)])
    capa_list = bakelita(hl, listones, veta_foto(X, Y + 13, 3), brillo=0.5, ambiente=0.45)

    # la escala: tarjeta crema impresa detrás del vidrio, con su marco de bronce
    E = (45, 9, 94, 24)
    marco = _redondeado(X, Y, E[0] - 1.3, E[1] - 1.3, E[2] + 1.3, E[3] + 1.3, 2.0)
    capa_marco = bakelita(_bisel(marco, 1.0 * F) + 0.5 * F, marco, hex_("#b8954c"), brillo=1.1, ambiente=0.5)
    tarj = _redondeado(X, Y, *E, 1.0)
    papel = hex_("#eadcb4")[None, None, :] * (0.95 + 0.05 * po._ruido_como(xs, 3 * F, 2, 3))[..., None]
    x0, ancho = E[0] + 3.0, (E[2] - E[0]) - 6.0
    rayas = np.zeros_like(X)
    for k in range(0, 108):                                                  # cada 10 kHz
        fk = 530 + k * 10
        if fk > 1600:
            break
        x = x0 + (fk - 530) / 1070 * ancho
        largo = 3.2 if fk % 100 == 0 else (2.2 if fk % 50 == 0 else 1.2)
        rayas = np.maximum(rayas, ((np.abs(X - x) < 0.13) & (Y > E[3] - 1.4 - largo) & (Y < E[3] - 1.4)).astype(float))
    rayas = np.maximum(rayas, ((np.abs(Y - (E[3] - 1.4)) < 0.12) & (X > x0) & (X < x0 + ancho)).astype(float))
    items = []
    if detalle:
        for fk in [550, 700, 900, 1100, 1300, 1600]:
            items.append((x0 + (fk - 530) / 1070 * ancho, E[3] - 5.3, str(fk // 10), 2.4, "special_elite.ttf", "ms"))
        items.append((E[0] + 1.6, E[1] + 2.9, "kc", 1.9, "special_elite.ttf", "ls"))
        items.append((E[2] - 1.6, E[1] + 2.9, "ONDA MEDIA", 1.7, "special_elite.ttf", "rs"))
    letras = texto(w, h, F, items)
    emis = json.load(open(os.path.join(RAIZ, "datos", "radio.json"), encoding="utf-8"))["emisoras"]
    puntos = np.zeros_like(X)
    for e in emis:                                                           # cada emisora: su rombito rojo
        x = x0 + float(e["dial"]) * ancho
        puntos = np.maximum(puntos, ((np.abs(X - x) + np.abs(Y - (E[1] + 4.4))) < 0.75).astype(float))
    papel = papel * (1 - 0.85 * np.maximum(rayas, letras))[..., None] + hex_("#2a1c0c")[None, None, :] * (0.85 * np.maximum(rayas, letras))[..., None]
    papel = papel * (1 - puntos[..., None]) + hex_("#a8281c")[None, None, :] * puntos[..., None]
    papel *= (1 - sombra_interior(tarj, F, 0.45))[..., None]                  # hundida bajo su marco
    capa_esc = np.dstack([np.clip(papel, 0, 1), tarj.astype(float)])

    # la placa "Golondrina" (donde estaba el ojo mágico) y lo impreso en pan de oro
    placa = (((X - 69.5) / 12.4) ** 2 + ((Y - 32.4) / 4.7) ** 2) < 1       # 7-oct, 2.ª: más ancha (la G se cortaba)
    hp = _bisel(placa, 0.9 * F) + 0.4 * F
    lp = texto(w, h, F, [(70.0, 33.8, "Golondrina", 4.7, "yesteryear.ttf", "ms")])
    hp -= ndimage.gaussian_filter(lp, 0.3 * SS) * 0.2 * F * placa         # 7-oct, 3.ª: grabado más suave (sus brillos cortaban la G)
    colp = np.broadcast_to(hex_("#c9a85a"), X.shape + (3,)).copy()
    colp[lp > 0.3] = hex_("#4e3812")
    capa_placa = bakelita(hp, placa, colp, brillo=1.2, ambiente=0.5)
    # 7-oct, 2.ª (Esteban: el nombre "encima y ya", pisando el filete): el nombre va CURVO siguiendo la
    # perilla por abajo, en pan de oro; el volumen lleva su escala de puntos de − a +, la sintonía una
    # corona de rayitas (da vueltas enteras)
    impreso = np.zeros_like(X)
    if detalle:
        impreso = np.maximum(texto_curvo(w, h, F, 52.5, 43.0, 7.9, "VOLUMEN", 1.75),
                             texto_curvo(w, h, F, 86.5, 43.0, 7.9, "SINTONÍA", 1.75))
        # 7-oct, 2.ª (Esteban: que no le dé TOC a nadie): 9 puntos parejos en el recorrido real de la perilla
        # (de 157° a 400°, por arriba), creciendo; el − y el + en el MISMO aro, con el mismo aire a cada lado
        for k in range(9):
            a = np.radians(VOL_DESDE + k * (VOL_HASTA - VOL_DESDE) / 8)
            r0 = 0.26 + 0.045 * k
            impreso = np.maximum(impreso, (((X - 52.5 - np.cos(a) * 7.35) ** 2 + (Y - 43 - np.sin(a) * 7.35) ** 2) < r0 ** 2).astype(float))
        signos = []
        for ang, sig in ((VOL_APAGADA, "−"), (VOL_HASTA - 342.0, "+")):
            signos.append((52.5 + np.cos(np.radians(ang)) * 7.35, 43 + np.sin(np.radians(ang)) * 7.35 + 0.55, sig, 2.0, "special_elite.ttf", "mm"))
        impreso = np.maximum(impreso, texto(w, h, F, signos))
        rs = np.sqrt((X - 86.5) ** 2 + (Y - 43) ** 2)
        an_s = np.degrees(np.arctan2(Y - 43, X - 86.5)) % 360
        corona = (rs > 6.95) & (rs < 7.7) & ((an_s % 15) < 1.6) & ((an_s < 55) | (an_s > 125))
        impreso = np.maximum(impreso, corona.astype(float))
    capa_imp = np.dstack([np.broadcast_to(hex_("#e2c47e"), X.shape + (3,)), impreso * 0.9])
    # los asientos de las perillas (aros de bronce)
    asientos = np.zeros_like(X, dtype=bool)
    for cx in (52.5, 86.5):
        rr = np.sqrt((X - cx) ** 2 + (Y - 43) ** 2)
        asientos |= (rr < R_PERILLA + 0.7) & (rr > R_PERILLA - 0.3)
    capa_as = bakelita(_bisel(asientos, 0.5 * F), asientos, hex_("#a8844a"), brillo=1.0, ambiente=0.5)
    # 7-oct: el MEDIDOR DE SEÑAL entre las perillas (reemplaza la antenita con ondas de fuera de la radio):
    # una esfera crema hundida en su bisel de bronce, con un arco "− SEÑAL +"; la aguja la pone el juego
    M = MEDIDOR
    bis = _redondeado(X, Y, M[0] - 1.1, M[1] - 1.1, M[2] + 1.1, M[3] + 1.1, 1.8)
    capa_bis = bakelita(_bisel(bis, 0.9 * F) + 0.4 * F, bis, hex_("#b8954c"), brillo=1.1, ambiente=0.5)
    esfera = _redondeado(X, Y, *M, 1.0)
    cara = hex_("#ece0bc")[None, None, :] * (0.95 + 0.05 * po._ruido_como(xs, 3 * F, 2, 5))[..., None]
    px, py = PIVOTE
    rr = np.sqrt((X - px) ** 2 + (Y - py) ** 2)
    an = np.degrees(np.arctan2(X - px, py - Y))                                   # 0 = hacia arriba
    arco = (np.abs(rr - R_ARCO) < 0.11) & (np.abs(an) < ARCO_MEDIDOR)
    rayitas = np.zeros_like(X, dtype=bool)
    rojas = np.zeros_like(X, dtype=bool)
    for k in range(11):
        a = -ARCO_MEDIDOR + k * ARCO_MEDIDOR * 2 / 10
        m = (np.abs(an - a) < 0.9 * R_ARCO / np.maximum(rr, 0.1)) & (rr > R_ARCO) & (rr < R_ARCO + (1.1 if k % 5 == 0 else 0.65))
        (rojas if k >= 9 else rayitas).__ior__(m)
    tinta = arco | rayitas
    letras_m = texto(w, h, F, [(px, py - 2.6, "SEÑAL", 1.35, "special_elite.ttf", "ms"),
                               (M[0] + 1.4, M[1] + 2.3, "−", 1.8, "special_elite.ttf", "ls"),
                               (M[2] - 1.4, M[1] + 2.3, "+", 1.8, "special_elite.ttf", "rs")]) if detalle else np.zeros_like(X)
    cara = cara * (1 - 0.85 * np.maximum(tinta, letras_m)[..., None]) + hex_("#2a1c0c")[None, None, :] * (0.85 * np.maximum(tinta, letras_m))[..., None]
    cara[rojas] = hex_("#a8281c")
    cara *= (1 - sombra_interior(esfera, F, 0.5))[..., None]
    capa_med = np.dstack([np.clip(cara, 0, 1), esfera.astype(float)])
    # el piloto: una GEMA de vidrio rubí facetada en su bisel de bronce (antes, un vidrio liso: con la luz
    # encima se veía como tres círculos)
    gx, gy = PILOTO
    rp = np.sqrt((X - gx) ** 2 + (Y - gy) ** 2)
    bisel_p = (rp < 2.3) & (rp >= 1.45)
    capa_bp = bakelita(_bisel(bisel_p, 0.4 * F) + 0.3 * F, bisel_p, hex_("#b8954c"), brillo=1.2, ambiente=0.5)
    gema = rp < 1.5
    ap = np.arctan2(Y - gy, X - gx)
    centro_faceta = (np.floor((ap + np.pi) / (2 * np.pi) * 8) + 0.5) / 8 * 2 * np.pi - np.pi
    rproy = rp * np.cos(ap - centro_faceta)
    hg = np.where(rp < 0.55, 1.15, 1.15 - (rproy - 0.55) * 1.1) * F
    capa_pil = bakelita(hg * gema, gema, hex_("#6a120c"), brillo=1.8, ambiente=0.55)
    # las patas
    patas = _redondeado(X, Y, 8, 54.5, 18, 56, 0.6) | _redondeado(X, Y, 82, 54.5, 92, 56, 0.6)
    capa_pat = relieve(patas, 0.5 * F, hex_("#1a120a"), brillo=0.2, dureza=20)
    pieza = _encima(capa_pat, capa, capa_tela, capa_list, capa_marco, capa_esc, capa_placa, capa_imp, capa_as,
                    capa_bis, capa_med, capa_bp, capa_pil)
    pieza[..., :3] = luz_de_lampara(pieza[..., :3], X, Y + TAPA * 0.0)
    guardar(nombre, pieza, w, h, recortar=False)


def radio_cuerpo(w=400, h=252):
    """7-oct, 2.ª (Esteban: "la cara de arriba no se entiende como el volumen de la radio"): el VOLUMEN del
    gabinete detrás del frente, visto un poco desde arriba. La silueta del frente se empuja hacia atrás en
    capas (cada una un poco más angosta: perspectiva) y cada punto toma la luz de la lámpara según hacia dónde
    mira esa parte de la superficie: la cara de arriba, clara; las esquinas redondeadas, oscureciéndose al
    girar (la derecha, lejos de la lámpara, más). La veta corre a lo largo. 100 × (56 + TAPA) de diseño; el
    frente pintado va ENCIMA y tapa todo lo que no es volumen."""
    F = w / 100.0
    xs, ys = lienzo(w, h)
    X = xs / F
    Y = ys / F - TAPA
    L = np.array([-0.45, -0.89])                                              # la lámpara: arriba a la izquierda
    col = np.zeros(X.shape + (3,))
    alfa = np.zeros(X.shape)
    N = 56
    for i in range(N, 0, -1):                                                 # de atrás hacia adelante
        t = i / N
        px = (X - 50.0) / (1.0 - 0.07 * t) + 50.0
        py = Y + t * TAPA
        qx = np.abs(px - 50.0) - 45.0
        qy = np.abs(py - 28.0) - 23.0
        dist = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - 5.0
        dentro = dist < 0
        nx = np.maximum(qx, 0)
        ny = np.maximum(qy, 0)
        recto = (nx == 0) & (ny == 0)
        nx = np.where(recto & (qx > qy), 1.0, nx)
        ny = np.where(recto & (qx <= qy), 1.0, ny)
        largo = np.hypot(nx, ny) + 1e-9
        nx = nx / largo * np.sign(px - 50.0)
        ny = ny / largo * np.sign(py - 28.0)
        dif = np.clip(nx * L[0] + ny * L[1], 0, 1)
        c = veta_foto(px, np.full_like(px, t * TAPA * 3.0 + 200.0), 7)
        # la luz directa de la lámpara (cálida) más la del cuarto (fría y débil): la cara de arriba, clara; la
        # esquina de la derecha, que mira lejos de la lámpara, casi solo con la fría
        luz = np.array([0.30, 0.31, 0.38])[None, None, :] + np.array([1.12, 0.98, 0.76])[None, None, :] * (dif ** 1.2)[..., None]
        barniz = 0.22 * np.exp(-((px - 32.0) / 18.0) ** 2) * np.clip(-ny, 0, 1) * (1 - t)   # la lámpara reflejada arriba
        c = c * luz * (1.0 - 0.36 * t) + np.array([1.0, 0.9, 0.72]) * barniz[..., None]
        col[dentro] = c[dentro]
        alfa[dentro] = 1.0
    # el canto de atrás: una línea más oscura donde termina el volumen
    borde = (alfa > 0.5) & ~ndimage.binary_erosion(alfa > 0.5, iterations=int(0.35 * F * SS))
    col[borde] *= 0.55
    col = luz_de_lampara(col, X, Y)
    a = ndimage.gaussian_filter(alfa, 0.45 * SS)
    guardar("radio_cuerpo", np.dstack([np.clip(col, 0, 1), a]), w, h, recortar=False)


def radio_vidrio(w=196, h=60):
    """El vidrio de la escala (49×15 de diseño, ×4): un reflejo ancho en diagonal, uno fino, y la sombra
    del marco sobre la tarjeta."""
    F = w / 49.0
    xs, ys = lienzo(w, h)
    X, Y = xs / F, ys / F
    m = _redondeado(X, Y, 0, 0, 49, 15, 1.0)
    d = X * 0.55 + Y * 1.0
    refl = np.exp(-((d - 9.0) / 2.6) ** 2) * 0.32 + np.exp(-((d - 14.5) / 0.5) ** 2) * 0.22 + np.exp(-((d - 33) / 4.0) ** 2) * 0.08
    borde = np.clip(1 - _bisel(m, 1.2 * F) / (1.2 * F), 0, 1)
    a = np.clip(refl + borde * 0.5, 0, 1) * m
    col = np.dstack([np.where(refl[..., None] > borde[..., None] * 0.5, 1.0, 0.0)] * 3)
    col = np.where(np.broadcast_to(refl[..., None] > borde[..., None] * 0.5, col.shape), np.array([1.0, 0.98, 0.92]), np.array([0.08, 0.05, 0.02]))
    guardar("radio_vidrio", np.dstack([col, a]), w, h, recortar=False)


def radio_medidor_vidrio(w=56, h=39):
    """El vidrio del medidor (14×9,8 de diseño, ×4): reflejo en diagonal y la sombra del bisel; va
    ENCIMA de la aguja. Con el casquete de bronce que tapa el eje de la aguja."""
    F = w / 14.0
    xs, ys = lienzo(w, h)
    X, Y = xs / F, ys / F
    m = _redondeado(X, Y, 0, 0, 14, 9.8, 1.0)
    d = X * 0.6 + Y * 1.0
    refl = np.exp(-((d - 4.5) / 1.6) ** 2) * 0.30 + np.exp(-((d - 8.0) / 0.35) ** 2) * 0.2
    borde = np.clip(1 - _bisel(m, 0.9 * F) / (0.9 * F), 0, 1)
    a = np.clip(refl + borde * 0.45, 0, 1) * m
    col = np.where(np.broadcast_to(refl[..., None] > borde[..., None] * 0.45, X.shape + (3,)), np.array([1.0, 0.98, 0.92]), np.array([0.08, 0.05, 0.02]))
    px, py = PIVOTE[0] - MEDIDOR[0], PIVOTE[1] - MEDIDOR[1]
    eje = ((X - px) ** 2 + (Y - py) ** 2) < 1.05 ** 2
    cas = bakelita(_bisel(eje, 0.6 * F) + 0.3 * F, eje, hex_("#a8844a"), brillo=1.1, ambiente=0.5)
    rgba = _encima(np.dstack([col, a]), cas)
    guardar("radio_medidor_vidrio", rgba, w, h, recortar=False)


def radio_luz(w=64, h=64):
    """Un halo blanco de caída gaussiana (sin anillos): el juego lo tiñe y lo estira para la ampolleta
    detrás de la escala y para el piloto encendido."""
    xs, ys = lienzo(w, h)
    u = (xs / w - 0.5) * 2
    v = (ys / h - 0.5) * 2
    a = np.exp(-(u ** 2 + v ** 2) / (2 * 0.33 ** 2))
    a = np.clip((a - 0.01) / 0.99, 0, 1)
    guardar("radio_luz", np.dstack([np.ones_like(u), np.ones_like(u), np.ones_like(u), a]), w, h, recortar=False)


def _perilla_alto(X, Y, R):
    r = np.sqrt(X ** 2 + Y ** 2)
    falda = r < R
    tapa = r < R * 0.72
    h = np.where(falda, 1.2 * np.sqrt(np.clip(1 - (r / R) ** 4, 0, 1)) + 1.0, 0.0)
    h = np.where(tapa, 2.6 + 0.8 * np.sqrt(np.clip(1 - (r / (R * 0.72)) ** 2, 0, 1)), h)
    return h, falda, tapa, r


def radio_perilla(w=60, h=60):
    """La perilla (R 6.6 de diseño en 15×15, ×4): la parte que GIRA, de color plano (la luz va aparte):
    el moleteado de la falda y la raya de marfil incrustada en la tapa."""
    F = w / 15.0
    xs, ys = lienzo(w, h)
    X, Y = xs / F - 7.5, ys / F - 7.5
    R = R_PERILLA
    hh, falda, tapa, r = _perilla_alto(X, Y, R)
    ang = np.arctan2(Y, X)
    mol = 0.5 + 0.5 * np.sin(ang * 32)
    col = np.broadcast_to(hex_("#3a2214"), X.shape + (3,)).copy()
    col[falda & ~tapa] *= (0.7 + 0.5 * mol[falda & ~tapa])[..., None]
    # 7-oct, 3.ª (Esteban: "la línea se ve muy plana"): marfil INCRUSTADO en un surco, más ancho hacia
    # afuera, con las puntas redondeadas, el surco oscuro alrededor y redondeado (claro al centro)
    x0, x1 = 1.0, R * 0.70
    u = np.clip((X - x0) / (x1 - x0), 0, 1)
    ancho = 0.24 + 0.2 * u
    dist = np.hypot(X - np.clip(X, x0, x1), Y)
    raya = tapa & (dist < ancho)
    surco = tapa & (dist < ancho + 0.22) & ~raya
    col[surco] = hex_("#140a05")
    perfil = np.clip(1 - (dist / np.maximum(ancho, 1e-3)) ** 2, 0, 1)
    tono = 0.72 + 0.28 * perfil * (0.85 + 0.15 * u)
    col[raya] = hex_("#efe4c8") * tono[raya][:, None]
    a = ndimage.gaussian_filter(falda.astype(float), 0.4 * SS)
    guardar("radio_perilla", np.dstack([col, a]), w, h, recortar=False)


def radio_perilla_luz(w=60, h=60):
    """La luz de la perilla (no gira): baquelita brillante sobre gris medio, pasada a luces y sombras."""
    F = w / 15.0
    xs, ys = lienzo(w, h)
    X, Y = xs / F - 7.5, ys / F - 7.5
    R = R_PERILLA
    hh, falda, tapa, r = _perilla_alto(X, Y, R)
    g = bakelita(hh * F, falda, np.array([0.5, 0.5, 0.5]), brillo=1.0, ambiente=0.35)
    L = g[..., :3].mean(2)
    ref = 0.42
    luz = np.clip((L - ref) / (1 - ref), 0, 1)
    sombra = np.clip((ref - L) / ref, 0, 1)
    col = np.where((luz > 0)[..., None], np.array([1.0, 0.97, 0.9]), np.array([0.0, 0.0, 0.0]))
    a = np.maximum(luz, sombra * 0.85) * g[..., 3]
    guardar("radio_perilla_luz", np.dstack([col, a]), w, h, recortar=False)


def radio_antena(w=20, h=240):
    """La antena telescópica (5×60 de diseño, ×4), parada; el juego la inclina desde la rótula (abajo)."""
    F = w / 5.0
    xs, ys = lienzo(w, h)
    X, Y = xs / F - 2.5, ys / F
    hh = np.zeros_like(X)
    m = np.zeros_like(X, dtype=bool)
    for (y0, y1, r) in [(44, 57, 0.75), (28, 44.5, 0.6), (12, 28.5, 0.47), (2.2, 12.5, 0.36)]:
        tramo = (np.abs(X) < r) & (Y > y0) & (Y < y1)
        hh = np.where(tramo, r * F * np.sqrt(np.clip(1 - (X / r) ** 2, 0, 1)), hh)
        m |= tramo
        cuello = (np.abs(X) < r + 0.12) & (np.abs(Y - y0) < 0.35)                 # el anillito de cada tramo
        hh = np.where(cuello, (r + 0.12) * F * np.sqrt(np.clip(1 - (X / (r + 0.12)) ** 2, 0, 1)), hh)
        m |= cuello
    bola = (X ** 2 + (Y - 1.4) ** 2) < 1.1 ** 2
    hh = np.where(bola, F * np.sqrt(np.clip(1.21 - X ** 2 - (Y - 1.4) ** 2, 0, None)), hh)
    m |= bola
    rot = (X ** 2 + ((Y - 57.5) / 1.0) ** 2) < 1.6 ** 2                          # la rótula
    hh = np.where(rot, 1.4 * F * np.sqrt(np.clip(1 - (X ** 2 + (Y - 57.5) ** 2) / 2.56, 0, 1)), hh)
    m |= rot
    rgba = bakelita(hh, m, hex_("#b8bcc4"), brillo=1.5, ambiente=0.55)
    guardar("radio_antena", rgba, w, h, recortar=False)


if __name__ == "__main__":
    radio_frente()
    radio_frente(124, 70, "radio_frente_chica", False)
    radio_cuerpo()
    radio_vidrio()
    radio_medidor_vidrio()
    radio_luz()
    radio_perilla()
    radio_perilla_luz()
    radio_antena()
