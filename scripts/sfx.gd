extends Node
## Autoload "Sfx": reproduce los efectos de sonido.
##   Sfx.jugar("moneda_recoger")                  -> sonido normal (UI, monedas, vida)
##   Sfx.jugar_en("espada_golpe", posicion_3d)    -> sonido posicional en el mundo
## Para cambiar un sonido, reemplaza el .wav de res://assets/audio/sfx/ (mismo nombre).

const RUTA: String = "res://assets/audio/sfx/%s.wav"
const NOMBRES: Array[String] = [
	"espada_aire",       # whoosh al mover rapido la espada
	"espada_golpe",      # la espada pega a un enemigo
	"enemigo_aparece",   # un enemigo aparece
	"enemigo_muere",     # un enemigo muere
	"moneda_suelta",     # el enemigo suelta la moneda
	"moneda_recoger",    # recoges una moneda
	"jugador_herido",    # te pegan
	"vida_baja",         # te queda 1 golpe
	"game_over",         # se acaba la vida
	"inicio",            # presionas A para empezar
]

var _sonidos: Dictionary = {}


func _ready() -> void:
	for nombre in NOMBRES:
		var ruta: String = RUTA % nombre
		if ResourceLoader.exists(ruta):
			_sonidos[nombre] = load(ruta)
		else:
			push_warning("Sfx: no encontre '%s'" % ruta)


func jugar(nombre: String, volumen_db: float = 0.0, tono: float = 1.0) -> void:
	var sonido: AudioStream = _sonidos.get(nombre)
	if sonido == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = sonido
	p.volume_db = volumen_db
	p.pitch_scale = tono
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func jugar_en(nombre: String, posicion: Vector3, volumen_db: float = 0.0, variacion_tono: float = 0.08) -> void:
	var sonido: AudioStream = _sonidos.get(nombre)
	if sonido == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = sonido
	p.volume_db = volumen_db
	p.pitch_scale = randf_range(1.0 - variacion_tono, 1.0 + variacion_tono)
	p.unit_size = 4.0
	p.max_distance = 40.0
	add_child(p)
	p.global_position = posicion
	p.finished.connect(p.queue_free)
	p.play()
