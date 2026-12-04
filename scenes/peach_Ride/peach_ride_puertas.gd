extends Node

@export var jugador: Jugador

@export var boton_interaccion: String = "ax_button"

@export var margen_interaccion: float = 0.35

@export var distancia_salida: float = 1.0

@export var duracion_fade: float = 0.3

@export var conservar_angulo_camara: bool = true

const MEDIO_ANCHO := 1.05
const MEDIA_ALTURA := 1.8
const MEDIO_GROSOR := 0.15

@onready var puerta_a: Node3D = $pr_doorA
@onready var puerta_b: Node3D = $pr_doorB

var _en_transicion: bool = false

func _ready() -> void:
	if jugador == null:
		var origenes := get_tree().root.find_children("*", "XROrigin3D", true, false)
		if origenes.size() > 0:
			jugador = origenes[0] as Jugador
	if jugador == null:
		push_error("peach_ride_puertas: no encontre al Jugador. Asignalo en el Inspector.")
		return

	for mano in [jugador.get_node("left_Hand"), jugador.get_node("right_Hand")]:
		(mano as XRController3D).button_pressed.connect(_on_boton_presionado.bind(mano))

func _on_boton_presionado(nombre: String, mano: XRController3D) -> void:
	if _en_transicion or nombre != boton_interaccion:
		return
	if _mano_toca_puerta(mano, puerta_a):
		_viajar(puerta_a, puerta_b)
	elif _mano_toca_puerta(mano, puerta_b):
		_viajar(puerta_b, puerta_a)

func _mano_toca_puerta(mano: Node3D, puerta: Node3D) -> bool:
	var escala := puerta.global_basis.get_scale().abs()
	var sin_escala := Transform3D(puerta.global_basis.orthonormalized(), puerta.global_position)
	var local := sin_escala.affine_inverse() * mano.global_position
	return absf(local.x) <= MEDIO_ANCHO * escala.x + margen_interaccion \
		and absf(local.y) <= MEDIA_ALTURA * escala.y + margen_interaccion \
		and absf(local.z) <= MEDIO_GROSOR * escala.z + margen_interaccion

func _viajar(origen: Node3D, destino: Node3D) -> void:
	_en_transicion = true
	var estaba_activo := jugador.activo
	jugador.activo = false                     

	await jugador.fundido(1.0, duracion_fade)  

	var giro := 0.0 if conservar_angulo_camara else _giro_entre(origen, destino)
	jugador.teletransportar(_punto_de_salida(destino), giro)

	await jugador.fundido(0.0, duracion_fade)   

	jugador.activo = estaba_activo
	_en_transicion = false

func _punto_de_salida(puerta: Node3D) -> Vector3:
	var frente := puerta.global_basis.z
	frente.y = 0.0
	var punto := puerta.global_position + frente.normalized() * distancia_salida
	punto.y = puerta.global_position.y - MEDIA_ALTURA * puerta.global_basis.get_scale().y
	return punto

func _giro_entre(origen: Node3D, destino: Node3D) -> float:
	var entrada := -origen.global_basis.z
	var salida := destino.global_basis.z
	entrada.y = 0.0
	salida.y = 0.0
	return entrada.signed_angle_to(salida, Vector3.UP)
