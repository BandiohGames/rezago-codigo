## audio_manager.gd
## ★ AUTOLOAD — registrado como "Audio" en project.godot.
##
## Motor de sonido central. Reproduce por NOMBRE LOGICO, no por ruta — el resto
## del codigo nunca sabe si el archivo es .ogg/.wav/.mp3 ni donde vive.
## ★ TOLERANTE A ARCHIVOS FALTANTES: si el sonido no existe, no pasa nada.
## ★ REEMPLAZABLE: para cambiar un sonido basta sustituir el archivo en
##   audio/sfx/ o audio/ambience/ con el MISMO nombre. Cero codigo. Cuando haya
##   audio contratado, se reemplaza archivo por archivo.
##
## ----- CONFIG POR SONIDO (ajustable en vivo desde el panel F2 > AUDIO) -----
## Cada sonido puede tener su ajuste individual en SOUND_CFG:
##   vol   : volumen relativo en db (0 = como viene el archivo)
##   start : recorte del INICIO en segundos (0 = desde el principio)
##   end   : recorte del FINAL en segundos desde el inicio del archivo
##           (0 = hasta el final; ej: start=0.2, end=1.5 reproduce 0.2s→1.5s)
##   delay : retardo antes de sonar, en segundos
## Los valores que encuentres jugando: COPIAR en el panel y pegarlos aqui como
## nueva config base (o pegarmelos en el chat y los integro yo).
##
## API:
##   Audio.play("nombre", vol_extra_db)        → SFX (pool de 8 voces)
##   Audio.start_ambience("nombre")            → loop de ambiente DEL MUNDO
##   Audio.stop_ambience()
##   Audio.start_tension("nombre")             → cama de tension (sube con sospecha)
##   Audio.set_tension(0..1) / stop_tension()
##   Audio.set_master_sfx(db) / set_master_ambience(db)  → volumen general
##   Audio.preview(nombre) / sfx_names() / get_cfg() / set_cfg()  → para el panel
##   Audio.start_music("nombre") / stop_music()         → la radio (música de audio/music/)
##   Audio.set_eventos([...])                            → sonidos lejanos que suenan de vez en cuando
##   Audio.set_ajuste("sfx"|"ambiente"|"musica", 0..1)   → los deslizadores del menú (se guardan solos)
##
## VARIANTES: si existen `nombre`, `nombre_2`, `nombre_3`… cada vez suena una distinta (nunca la misma
## dos veces seguidas), para que un papel o un clic repetido no suene a máquina.

extends Node

const SFX_DIR      := "res://audio/sfx/"
const AMBIENCE_DIR := "res://audio/ambience/"
const MUSIC_DIR    := "res://audio/music/"
const AJUSTES      := "user://ajustes.cfg"
const EXTENSIONS    := ["ogg", "wav", "mp3"]
const POOL_SIZE     := 8

# ----- VOLUMEN GENERAL (config base; el panel F2 los ajusta en vivo) -----
var master_sfx_db      : float = -19.0   # calibrado a oido
var master_ambience_db : float = -22.0   # Rezago: lluvia/reloj normalizados a pico -6 dB; sin oírlo, afinar de oído
var tension_min_db     : float = -40.0   # cama de tension con sospecha 0
var tension_max_db     : float = -8.0    # cama de tension con sospecha al tope
var music_db           : float = -14.0   # la radio: más baja que los efectos, es compañía
# lo que elige el jugador en el menú (1 = como viene; 0 = silencio)
var ajuste_sfx      : float = 0.5
var ajuste_ambiente : float = 0.5
var ajuste_musica   : float = 0.5   # = la perilla de volumen de la radio
var ajuste_interfaz : float = 0.5
var ajuste_voces    : float = 0.5
## Cada ajuste mueve el volumen de SU canal (bus): se aplica al instante a lo que ya suena.
const CANAL := {"sfx": "Efectos", "interfaz": "Interfaz", "ambiente": "Ambiente", "musica": "Radio", "voces": "Voces"}
## Lo que suena al pasar el ratón o tocar botones: se repite cientos de veces, va en su canal y bajo.
const SONIDOS_INTERFAZ := ["hover", "clic", "laton"]
signal volumen_cambiado(clave: String, v: float)

# ----- CONFIG BASE POR SONIDO (vol db / start s / end s / delay s) -----
# Solo hace falta listar los que se apartan del default {0,0,0,0}.
var SOUND_CFG: Dictionary = {
	# Rezago: grabaciones reales preparadas con herramientas/preparar_audio.py (ya vienen recortadas
	# y normalizadas). TODO ajustado sin oírlo: afinar de oído en el primer playtest.
	# Sin entradas = volumen 0. Subir o bajar uno es un número acá, no un archivo.
}

var _pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _cache: Dictionary = {}   # nombre → AudioStream o null (ya probado, no existe)

var _ambience_player: AudioStreamPlayer = null
var _ambience_name  : String = ""
var _tension_player  : AudioStreamPlayer = null

var _music_player: AudioStreamPlayer = null
var _music_name: String = ""
var _variantes: Dictionary = {}      # nombre -> Array[AudioStream]
var _ultima: Dictionary = {}         # nombre -> índice de la última variante que sonó
## Un relámpago cae (la luz llega antes que el sonido): el escritorio lo usa para destellar.
signal relampago(fuerza: float)
## La radio se enciende sola al empezar; si el jugador la apaga, se queda apagada.
var radio_apagada := false
var _eventos: Array = []             # [{snd, min, max, vol, falta}]

var _tension_level : float = 0.0
var _tension_smooth: float = 0.0
var _tension_active : bool = false


func _ready() -> void:
	_crear_canales()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = CANAL["sfx"]
		add_child(p)
		_pool.append(p)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = CANAL["ambiente"]
	add_child(_ambience_player)

	_tension_player = AudioStreamPlayer.new()
	_tension_player.bus = CANAL["sfx"]
	_tension_player.volume_db = -80.0
	add_child(_tension_player)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = CANAL["musica"]
	_music_player.volume_db = -80.0
	add_child(_music_player)
	_cargar_ajustes()


func _process(delta: float) -> void:
	if _roce != null and _roce.playing:   # el roce de la perilla se apaga solo al dejar de girar
		_roce_vol = maxf(_roce_vol - delta * 6.0, 0.0)
		_roce.volume_db = master_sfx_db - 10.0 + linear_to_db(maxf(_roce_vol, 0.001))
		if _roce_vol <= 0.0:
			_roce.stop()
	for e in _eventos:
		e["falta"] -= delta
		if e["falta"] <= 0.0:
			e["falta"] = randf_range(e["min"], e["max"])
			if e["snd"] == "ev_trueno":
				# primero la luz; el trueno llega un rato después (más lejos = más tarde)
				var retraso := randf_range(0.7, 2.6)
				relampago.emit(clampf(1.2 - retraso * 0.3, 0.35, 1.0))
				get_tree().create_timer(retraso).timeout.connect(play.bind(e["snd"], e["vol"], 0.03))
			else:
				play(e["snd"], e["vol"], 0.03)
	if not _tension_active:
		return
	_tension_smooth = lerpf(_tension_smooth, _tension_level, clampf(delta * 1.8, 0.0, 1.0))
	# silencio (tension_min_db) con sospecha baja -> presente (tension_max_db) al tope,
	# y un pitch levemente mas alto: la tension "aprieta" sin gritar.
	_tension_player.volume_db  = lerpf(tension_min_db, tension_max_db, _tension_smooth)
	_tension_player.pitch_scale = lerpf(0.96, 1.10, _tension_smooth)


# ── SFX de un disparo ────────────────────────────────────────────────────────

## Reproduce un sonido por nombre logico. volume_db es un ajuste RELATIVO extra
## que hace el codigo que llama (encima del master y de la config del sonido).
## pitch_variance añade variacion aleatoria de tono para no sonar a disco rayado.
func play(snd: String, volume_db: float = 0.0, pitch_variance: float = 0.06) -> void:
	var cfg := _cfg(snd)
	var delay: float = float(cfg.get("delay", 0.0))
	if delay > 0.0:
		# retardo configurado: programa el disparo real y sal
		get_tree().create_timer(delay).timeout.connect(
			_play_now.bind(snd, volume_db, pitch_variance), CONNECT_ONE_SHOT)
		return
	_play_now(snd, volume_db, pitch_variance)


func _play_now(snd: String, volume_db: float, pitch_variance: float) -> void:
	var stream := _elegir(snd)
	if stream == null:
		return
	var cfg := _cfg(snd)
	var p := _next_player()
	p.stream = stream
	p.bus = _canal_de(snd)
	p.volume_db = master_sfx_db + float(cfg.get("vol", 0.0)) + volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_variance, pitch_variance)
	var start: float = maxf(float(cfg.get("start", 0.0)), 0.0)
	p.play(start)
	# recorte del final: si end > start, corta el sonido a esa marca del archivo
	var end: float = float(cfg.get("end", 0.0))
	if end > start:
		var dur: float = (end - start) / p.pitch_scale
		get_tree().create_timer(dur).timeout.connect(
			func() -> void:
				# solo cortar si el player sigue con ESTE sonido (el pool rota)
				if is_instance_valid(p) and p.playing and p.stream == stream:
					p.stop(),
			CONNECT_ONE_SHOT)


## Una de las variantes del sonido (`snd`, `snd_2`, …), distinta de la última que sonó.
func _elegir(snd: String) -> AudioStream:
	if not _variantes.has(snd):
		var lista: Array = []
		var base := _load(SFX_DIR, snd)
		if base != null:
			lista.append(base)
		for i in range(2, 9):
			var v := _load(SFX_DIR, "%s_%d" % [snd, i])
			if v == null:
				break
			lista.append(v)
		_variantes[snd] = lista
	var l: Array = _variantes[snd]
	if l.is_empty():
		return null
	if l.size() == 1:
		return l[0]
	var i := randi() % l.size()
	if i == int(_ultima.get(snd, -1)):
		i = (i + 1) % l.size()
	_ultima[snd] = i
	return l[i]


func _db(v: float) -> float:
	return linear_to_db(maxf(v, 0.0001))


func _next_player() -> AudioStreamPlayer:
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	return p


# ── Ambiente en loop (EL MUNDO, no la estafa) ────────────────────────────────
# El ambiente pertenece al mundo 3D: lo arranca test_world al cargar y suena
# constante. Las estafas NO lo tocan (solo usan la cama de tension).

func start_ambience(snd: String) -> void:
	var stream := _load(AMBIENCE_DIR, snd)
	if stream == null:
		return
	_ambience_name = snd
	if stream is AudioStreamOggVorbis:
		stream.loop = true          # el bucle del propio archivo: sin el micro-silencio de volver a empezar
	_ambience_player.stream = stream
	_ambience_player.volume_db = master_ambience_db + float(_cfg(snd).get("vol", 0.0))
	if not _ambience_player.finished.is_connected(_ambience_player.play):
		_ambience_player.finished.connect(_ambience_player.play)
	_ambience_player.play()


## Sonidos lejanos que suenan de vez en cuando (un trueno, un auto, la campana de la iglesia).
## lista: [{ "snd": "ev_trueno", "min": 70, "max": 140, "vol": -6, "primero": 30 }]
func set_eventos(lista: Array) -> void:
	_eventos = []
	for e in lista:
		_eventos.append({"snd": e["snd"], "min": float(e["min"]), "max": float(e["max"]), "vol": float(e.get("vol", 0.0)),
			"falta": float(e.get("primero", randf_range(e["min"], e["max"])))})


func detener_eventos() -> void:
	_eventos = []


# ── La radio: música en bucle, con fundido ──────────────────────────────────

func start_music(snd: String) -> void:
	var stream := _load(MUSIC_DIR, snd)
	if stream == null:
		return
	_music_name = snd
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_music_player.stream = stream
	_music_player.volume_db = -60.0
	_music_player.play()
	if _tw_musica:
		_tw_musica.kill()
	_tw_musica = create_tween()
	_tw_musica.tween_property(_music_player, "volume_db", music_db, 1.2)


func stop_music(fundido := 0.8) -> void:
	radio_apagar()
	_music_name = ""
	if _music_player.playing:
		if _tw_musica:
			_tw_musica.kill()
		_tw_musica = create_tween()
		_tw_musica.tween_property(_music_player, "volume_db", -60.0, fundido).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_tw_musica.tween_callback(_music_player.stop)


## El tema de REZAGO: suena en el título y en el final, no en la mesa (ahí está la radio). Entra
## despacio. Los candidatos están en audio/music/ (tema_piano_a, tema_piano_b, tema_guitarra): se cambia TEMA.
const TEMA := "tema_guitarra"   # Esteban quiere probarlo en el juego
var _tw_musica: Tween


func tocar_tema(entrada := 4.0) -> void:
	if _music_name == TEMA and _music_player.playing:
		return
	start_music(TEMA)
	_tw_musica.kill()
	_tw_musica = create_tween()
	_tw_musica.tween_property(_music_player, "volume_db", music_db, entrada).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func music_activa() -> bool:
	return (_music_name != "" and _music_player.playing) or not _radio_players.is_empty()


# ── La radio de verdad: cada emisora transmite todo el tiempo (su programa en bucle); la perilla solo
#    decide cuánto de cada una se oye. Si te vas de una emisora y vuelves, el programa siguió.

var _radio_players: Dictionary = {}     # id de la emisora -> AudioStreamPlayer


## Prende la radio con sus emisoras: { id: nombre del programa en audio/music/ }.
func radio_encender(programas: Dictionary) -> void:
	radio_apagar()
	for id in programas:
		var st := _load(MUSIC_DIR, str(programas[id]))
		if st == null:
			continue
		if st is AudioStreamOggVorbis:
			st.loop = true
		var pl := AudioStreamPlayer.new()
		pl.stream = st
		pl.bus = _radio_bus()   # Por el filtro de la radio: se abre al afinar
		pl.volume_db = -80.0
		add_child(pl)
		pl.play(radio_posicion(str(id), st.get_length()))
		_radio_players[id] = pl


## Dónde va el programa de una emisora AHORA: un reloj global (desde que se abrió el juego) más un
## desfase fijo por emisora, para que no vayan todas a la par. Apagas, vuelves en un minuto, y la
## canción siguió sonando sin ti.
func radio_posicion(id: String, largo: float) -> float:
	if largo <= 1.0:
		return 0.0
	var desfase := float(absi(hash(id)) % 1000) / 1000.0 * largo
	return fmod(Time.get_ticks_msec() / 1000.0 + desfase, largo)


## En qué segundo va de verdad el programa de esa emisora (-1 si la radio no lo está tocando).
func radio_en(id: String) -> float:
	var pl: AudioStreamPlayer = _radio_players.get(id)
	return pl.get_playback_position() if pl and pl.playing else -1.0


func radio_apagar() -> void:
	for id in _radio_players:
		_radio_players[id].queue_free()
	_radio_players.clear()


## La radio se va despacio (Esteban: al pasar al final la música se cortaba en seco): el bus baja en `dur`
## segundos y recién ahí se apaga; después el bus vuelve a su volumen para la próxima vez.
func radio_salir(dur := 3.0) -> void:
	var i := AudioServer.get_bus_index(_radio_bus())
	var desde := db_to_linear(AudioServer.get_bus_volume_db(i))
	var tw := create_tween()
	tw.tween_method(func(v: float): AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001))), desde, 0.0001, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		radio_apagar()
		AudioServer.set_bus_volume_db(i, 0.0))


## La radio entra despacio (Esteban: al sentarse a la mesa la música entraba de golpe): el bus de la radio
## sube desde casi nada en `dur` segundos, mientras el tema del título termina de apagarse.
func radio_entrar(dur := 4.0) -> void:
	var i := AudioServer.get_bus_index(_radio_bus())
	AudioServer.set_bus_volume_db(i, -40.0)
	var tw := create_tween()
	tw.tween_method(func(v: float): AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.01))), 0.01, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Cuánto se oye cada emisora (0..1) y la estática.
func radio_mezcla(senales: Dictionary, ruido: float) -> void:
	for id in _radio_players:
		var v: float = clampf(float(senales.get(id, 0.0)), 0.0, 1.0)
		_radio_players[id].volume_db = music_db + linear_to_db(maxf(v, 0.0005))
	set_sintonia(0.0, ruido)


# ── Sintonía de la radio: cuánta señal hay (1 = emisora limpia, 0 = solo estática) ──

var _estatica_player: AudioStreamPlayer = null
var senal := 1.0
var _estatica_vol := 0.0   # 0..1 (radio apagada = 0)


## `musica`: si la emisora en la que está la aguja pone música. `ruido`: 0..1 de estática.
func set_sintonia(musica: float, ruido: float) -> void:
	senal = clampf(musica, 0.0, 1.0)
	_estatica_vol = clampf(ruido, 0.0, 1.0)
	if _estatica_player == null:
		_estatica_player = AudioStreamPlayer.new()
		_estatica_player.bus = _music_player.bus
		add_child(_estatica_player)
		var st := _load(SFX_DIR, "estatica")
		if st is AudioStreamWAV:   # 14 s hechos para cerrar en bucle: que vuelvan a empezar sin hueco
			var bucle: AudioStreamWAV = st.duplicate()
			bucle.loop_mode = AudioStreamWAV.LOOP_FORWARD
			bucle.loop_begin = 0
			bucle.loop_end = int(st.get_length() * st.mix_rate)
			_estatica_player.stream = bucle
		elif st:
			_estatica_player.stream = st
			_estatica_player.finished.connect(_estatica_player.play)
	if _music_player.playing and _music_name != "":
		_music_player.volume_db = music_db + linear_to_db(maxf(senal, 0.001))
	if _estatica_player.stream:
		if _estatica_vol > 0.01:
			_estatica_player.volume_db = music_db - 6.0 + linear_to_db(_estatica_vol)
			if not _estatica_player.playing:
				_estatica_player.play()
		elif _estatica_player.playing:
			_estatica_player.stop()


# ── Afinar: cómo suena una AM de verdad al sintonizar ──
# Cerca de una emisora la radio SILBA (heterodino): agudo lejos, cada vez más grave al acercarse, y
# desaparece justo encima. Desafinada, la música llega ahogada y rasposa; afinada, se abre. Al girar la
# perilla se oye su roce. El bucle del escritorio (`sintonia_bucle.wav`) se hizo con estas mismas curvas
# (`herramientas/sonidos_radio.py`): suena igual pasar el ratón que sintonizar de verdad.

var _bus_radio := ""
var _fx_lp: AudioEffectLowPassFilter
var _fx_dist: AudioEffectDistortion
var _silbido: AudioStreamPlayer
var _roce: AudioStreamPlayer
var _roce_vol := 0.0


func _radio_bus() -> String:
	if _bus_radio == "":
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, "RadioFiltro")
		AudioServer.set_bus_send(i, CANAL["musica"])
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = 220.0
		AudioServer.add_bus_effect(i, hp)
		_fx_lp = AudioEffectLowPassFilter.new()
		_fx_lp.cutoff_hz = 4800.0
		AudioServer.add_bus_effect(i, _fx_lp)
		_fx_dist = AudioEffectDistortion.new()
		_fx_dist.mode = AudioEffectDistortion.MODE_OVERDRIVE
		_fx_dist.drive = 0.05
		_fx_dist.post_gain = -1.0
		AudioServer.add_bus_effect(i, _fx_dist)
		_bus_radio = "RadioFiltro"
	return _bus_radio


func _bucle(nombre: String, bus: String) -> AudioStreamPlayer:
	var pl := AudioStreamPlayer.new()
	pl.bus = bus
	add_child(pl)
	var st := _load(SFX_DIR, nombre)
	if st is AudioStreamWAV:
		var b: AudioStreamWAV = st.duplicate()
		b.loop_mode = AudioStreamWAV.LOOP_FORWARD
		b.loop_begin = 0
		b.loop_end = int(st.get_length() * st.mix_rate)
		pl.stream = b
	return pl


## `x`: la distancia de la aguja a la emisora más cercana, en anchos de emisora (0 = justo encima,
## 1 o más = entre emisoras). `k`: cuánto suena la radio (volumen × tubos calientes; 0 = apagada).
func radio_afinar(x: float, k: float) -> void:
	_radio_bus()
	var limpia := clampf(1.0 - x, 0.0, 1.0)
	_fx_lp.cutoff_hz = lerpf(900.0, 4800.0, pow(limpia, 1.5))
	_fx_dist.drive = lerpf(0.5, 0.05, limpia)
	if _silbido == null:
		_silbido = _bucle("silbido", _music_player.bus)
	var a := clampf((x - 0.02) / 0.10, 0.0, 1.0) * clampf((1.0 - x) / 0.4, 0.0, 1.0) * 0.5 * k
	if a > 0.01 and _silbido.stream:
		_silbido.volume_db = music_db - 14.0 + linear_to_db(a)
		_silbido.pitch_scale = 0.12 + 2.2 * x
		if not _silbido.playing:
			_silbido.play()
	elif _silbido.playing:
		_silbido.stop()


## Se giró la perilla de sintonía (`cuanto`: lo girado en este movimiento, en radianes).
func radio_roce(cuanto: float) -> void:
	if _roce == null:
		_roce = _bucle("roce", CANAL["musica"])
	if _roce.stream == null:
		return
	_roce_vol = clampf(maxf(_roce_vol, absf(cuanto) * 4.0), 0.0, 1.0)
	_roce.pitch_scale = clampf(0.8 + absf(cuanto) * 2.0, 0.8, 1.4)
	if not _roce.playing:
		_roce.play()


## Un deslizador del menú (o la perilla de la radio, que es el mismo valor que "musica"): v entre 0 y 1.
## Mueve el volumen de su canal, así que se aplica al instante a todo lo que ya suena. Se guarda solo.
func set_ajuste(clave: String, v: float) -> void:
	if not CANAL.has(clave):
		return
	v = clampf(v, 0.0, 1.0)
	set("ajuste_" + clave, v)
	_aplicar_canal(clave)
	var c := ConfigFile.new()
	c.load(AJUSTES)
	c.set_value("volumen", clave, v)
	c.save(AJUSTES)
	volumen_cambiado.emit(clave, v)


func _aplicar_canal(clave: String) -> void:
	var i := AudioServer.get_bus_index(CANAL[clave])
	var v: float = get("ajuste_" + clave)
	AudioServer.set_bus_volume_db(i, _db(v))
	AudioServer.set_bus_mute(i, v <= 0.001)


## Los canales: uno por familia de sonido, todos al Master. La radio tiene además su canal de filtros
## (`RadioFiltro`, ver `_radio_bus`) que desemboca en "Radio".
func _crear_canales() -> void:
	for clave in CANAL:
		if AudioServer.get_bus_index(CANAL[clave]) == -1:
			var i := AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, CANAL[clave])
			AudioServer.set_bus_send(i, "Master")


## A qué canal va un sonido suelto, por su nombre.
func _canal_de(snd: String) -> String:
	if snd in SONIDOS_INTERFAZ:
		return CANAL["interfaz"]
	if snd.begins_with("voz"):
		return CANAL["voces"]
	if snd.begins_with("ev_"):
		return CANAL["ambiente"]
	return CANAL["sfx"]


func _cargar_ajustes() -> void:
	var c := ConfigFile.new()
	c.load(AJUSTES)
	for clave in CANAL:
		set("ajuste_" + clave, float(c.get_value("volumen", clave, get("ajuste_" + clave))))
		_aplicar_canal(clave)


func stop_ambience() -> void:
	_ambience_name = ""
	if _ambience_player.finished.is_connected(_ambience_player.play):
		_ambience_player.finished.disconnect(_ambience_player.play)
	_ambience_player.stop()


# ── Cama de tension (sube con la sospecha) ──────────────────────────────────

func start_tension(snd: String) -> void:
	var stream := _load(AMBIENCE_DIR, snd)
	if stream == null:
		return
	_tension_player.stream = stream
	if not _tension_player.finished.is_connected(_tension_player.play):
		_tension_player.finished.connect(_tension_player.play)
	_tension_active = true
	_tension_smooth = 0.0
	_tension_level  = 0.0
	_tension_player.volume_db = -80.0
	_tension_player.play()


## level: 0.0 (calma) a 1.0 (sospecha al tope). Se suaviza solo.
func set_tension(level: float) -> void:
	_tension_level = clampf(level, 0.0, 1.0)


func stop_tension() -> void:
	_tension_active = false
	if _tension_player.finished.is_connected(_tension_player.play):
		_tension_player.finished.disconnect(_tension_player.play)
	_tension_player.stop()


# ── API para el panel F2 (ajuste en vivo) ────────────────────────────────────

func set_master_sfx(db: float) -> void:
	master_sfx_db = db


func set_master_ambience(db: float) -> void:
	master_ambience_db = db
	# aplicar en vivo al loop que ya suena
	if _ambience_name != "":
		_ambience_player.volume_db = master_ambience_db + float(_cfg(_ambience_name).get("vol", 0.0))


## Lista de todos los SFX disponibles en disco (para el dropdown del panel).
func sfx_names() -> Array[String]:
	return _names_in(SFX_DIR)


func _names_in(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if not dir.current_is_dir():
			var ext := f.get_extension().to_lower()
			if ext in EXTENSIONS:
				var base := f.get_basename()
				if not out.has(base):
					out.append(base)
		f = dir.get_next()
	out.sort()
	return out


## Config actual de un sonido (con defaults rellenos).
func get_cfg(snd: String) -> Dictionary:
	return _cfg(snd)


## Fija UN parametro de UN sonido (lo llama el panel). key: vol/start/end/delay.
func set_cfg(snd: String, key: String, value: float) -> void:
	if not SOUND_CFG.has(snd):
		SOUND_CFG[snd] = {"vol": 0.0, "start": 0.0, "end": 0.0, "delay": 0.0}
	SOUND_CFG[snd][key] = value
	# si es el ambiente sonando, aplicar el volumen en vivo
	if key == "vol" and snd == _ambience_name:
		_ambience_player.volume_db = master_ambience_db + value


## Escucha el sonido AHORA con su config actual (boton PROBAR del panel).
func preview(snd: String) -> void:
	# probar sin variacion de pitch: escuchas el ajuste puro
	play(snd, 0.0, 0.0)


## Duracion del archivo en segundos (para los rangos de los sliders de recorte).
func sound_length(snd: String) -> float:
	var stream := _load(SFX_DIR, snd)
	if stream == null:
		return 0.0
	return stream.get_length()


# ── Carga con cache (y tolerancia a archivo faltante) ───────────────────────

func _cfg(snd: String) -> Dictionary:
	var base := {"vol": 0.0, "start": 0.0, "end": 0.0, "delay": 0.0}
	if SOUND_CFG.has(snd):
		var c: Dictionary = SOUND_CFG[snd]
		for k in base.keys():
			if c.has(k):
				base[k] = float(c[k])
	return base


func _load(dir: String, snd: String) -> AudioStream:
	var key := dir + snd
	if _cache.has(key):
		return _cache[key]
	var stream: AudioStream = null
	for ext in EXTENSIONS:
		var path := "%s%s.%s" % [dir, snd, ext]
		if ResourceLoader.exists(path):
			stream = load(path)
			break
	_cache[key] = stream
	return stream
