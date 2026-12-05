class_name Espada
extends Node3D
## Espada de la mano derecha. Va como hija de "right_Hand" (XRController3D) en Player.tscn.
## Golpea cuando la zona de la hoja toca un enemigo Y la espada se mueve lo bastante rapido
## (no basta con "recargarla" sobre el enemigo: hay que dar el espadazo).

## Inclinacion de la hoja respecto al control: + = la punta sube, - = baja.
## Si la espada se ve chueca en tu visor, cambia este numero (o rota el nodo "Pivote").
@export var inclinacion_grados: float = 25.0
## Velocidad minima de la punta (m/s) para que cuente como espadazo.
@export var velocidad_minima_golpe: float = 1.8
## Velocidad (m/s) a partir de la cual suena el "whoosh".
@export var velocidad_whoosh: float = 3.0
@export var pausa_whoosh: float = 0.35
@export var vibracion: bool = true

@onready var pivote: Node3D = $Pivote
@onready var punta: Marker3D = $Pivote/PuntaFilo
@onready var zona_golpe: Area3D = $Pivote/ZonaGolpe

var _controlador: XRController3D
var _origen: XROrigin3D
var _pos_anterior: Vector3 = Vector3.ZERO
var _tiene_anterior: bool = false
var _velocidad: float = 0.0
var _t_whoosh: float = 0.0


func _ready() -> void:
	pivote.rotation_degrees.x = inclinacion_grados
	_controlador = get_parent() as XRController3D
	var n: Node = get_parent()
	while n != null and not (n is XROrigin3D):
		n = n.get_parent()
	_origen = n as XROrigin3D


func _physics_process(delta: float) -> void:
	if _origen == null or delta <= 0.0:
		return

	# Velocidad de la punta medida respecto al origen XR (asi caminar o girar no cuenta como espadazo)
	var pos_local: Vector3 = _origen.to_local(punta.global_position)
	if _tiene_anterior:
		var bruta: float = pos_local.distance_to(_pos_anterior) / delta
		_velocidad = lerpf(_velocidad, bruta, 0.5)
	_pos_anterior = pos_local
	_tiene_anterior = true

	if Juego.estado != Juego.Estado.JUGANDO:
		return

	_t_whoosh -= delta
	if _velocidad > velocidad_whoosh and _t_whoosh <= 0.0:
		_t_whoosh = pausa_whoosh
		Sfx.jugar_en("espada_aire", punta.global_position, -4.0)

	if _velocidad < velocidad_minima_golpe:
		return
	for cuerpo in zona_golpe.get_overlapping_bodies():
		var enemigo := cuerpo as Enemigo
		if enemigo != null:
			var dir: Vector3 = enemigo.global_position - Juego.pos_cabeza()
			if enemigo.recibir_golpe(dir) and vibracion:
				Juego.vibrar(_controlador, 0.12, 0.9)
