extends Node
# Va en el nodo "PeachRide" de main.tscn.
#
# Con la mano (izq. o der.) cerca de una puerta + presionar el boton configurado:
#   fade a negro -> teletransporte frente a la puerta PAREJA -> fade de vuelta.
#
# Las puertas se emparejan de dos en dos segun su orden en la lista `puertas`:
#   [0] <-> [1]     [2] <-> [3]     [4] <-> [5] ...
# Pueden estar en cualquier parte de la escena (no tienen que ser hijas de este nodo).
@export var puertas: Array[NodePath] = []
var _puertas: Array[Node3D] = []   # las rutas de arriba ya resueltas a nodos

@export var jugador: Jugador

# Nombre de la accion de OpenXR: "ax_button" (A / X), "by_button" (B / Y),
# "trigger_click", "grip_click", "primary_click", "menu_button"...
@export var boton_interaccion: String = "ax_button"

# Que tan cerca (en metros) debe estar la mano de la puerta para poder usarla.
@export var margen_interaccion: float = 0.35

# A que distancia de la puerta de destino aparece el jugador (por su lado +Z).
@export var distancia_salida: float = 1.0

# Duracion de cada mitad del fade (negro y regreso), en segundos.
@export var duracion_fade: float = 0.3

# true  = el jugador sigue mirando EXACTAMENTE hacia el mismo lado del mundo.
# false = se gira para quedar con el mismo angulo respecto a la puerta (estilo portal);
#         util si algun dia las puertas ya no quedan enfrentadas a 180 grados.
@export var conservar_angulo_camara: bool = true

# Medias dimensiones de PuertaCuartos.glb (unidades locales, antes de la escala de la instancia)
const MEDIO_ANCHO := 1.05
const MEDIA_ALTURA := 1.8
const MEDIO_GROSOR := 0.15

var _en_transicion: bool = false

func _ready() -> void:
	for ruta in puertas:
		var nodo := get_node_or_null(ruta) as Node3D
		if nodo == null:
			push_warning("peach_ride_puertas: no encontre la puerta '%s'" % ruta)
		_puertas.append(nodo)
	if puertas.size() % 2 != 0:
		push_warning("peach_ride_puertas: la lista 'puertas' tiene un numero impar; la ultima no tiene pareja.")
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
	for i in _puertas.size():
		var pareja := i ^ 1                      # 0<->1, 2<->3, 4<->5...
		if pareja >= _puertas.size():
			continue
		if _puertas[i] and _puertas[pareja] and _mano_toca_puerta(mano, _puertas[i]):
			_viajar(_puertas[i], _puertas[pareja])
			return

# Caja orientada de la puerta (en metros) + margen, contra la posicion de la mano.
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
	jugador.activo = false                      # sin caminar/girar mientras esta en negro

	await jugador.fundido(1.0, duracion_fade)   # fade out

	var giro := 0.0 if conservar_angulo_camara else _giro_entre(origen, destino)
	jugador.teletransportar(_punto_de_salida(destino), giro)

	await jugador.fundido(0.0, duracion_fade)   # fade in

	jugador.activo = estaba_activo
	_en_transicion = false

# Punto en el PISO, frente a la puerta (por su lado +Z, que es el lado de la sala).
func _punto_de_salida(puerta: Node3D) -> Vector3:
	var frente := puerta.global_basis.z
	frente.y = 0.0
	var punto := puerta.global_position + frente.normalized() * distancia_salida
	punto.y = puerta.global_position.y - MEDIA_ALTURA * puerta.global_basis.get_scale().y
	return punto

# Angulo para pasar de "cruzar la puerta de origen" a "salir por la puerta de destino".
func _giro_entre(origen: Node3D, destino: Node3D) -> float:
	var entrada := -origen.global_basis.z
	var salida := destino.global_basis.z
	entrada.y = 0.0
	salida.y = 0.0
	return entrada.signed_angle_to(salida, Vector3.UP)
