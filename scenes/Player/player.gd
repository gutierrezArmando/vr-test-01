extends XROrigin3D


@export var velocidad_movimiento: float = 3.0
@export var velocidad_giro: float = 2.0
@export var zona_muerta: float = 0.15


@export var activo: bool = true

# Giro por saltos (menos mareo). false = giro suave continuo.
@export var usar_giro_por_pasos: bool = false
@export var angulo_paso: float = 45.0

# --- Fisica / colisiones ---
@export var gravedad: float = 9.8
@export var velocidad_caida_maxima: float = 20.0
# La capsula mide lo mismo que tu cabeza sobre el piso, limitada a este rango (en metros).
@export var altura_cuerpo_minima: float = 0.6
@export var altura_cuerpo_maxima: float = 2.2

# Los nombres deben coincidir EXACTO con los de Player.tscn (Godot distingue mayusculas)
@onready var head: XRCamera3D = $Head
@onready var left_hand: XRController3D = $left_Hand
@onready var right_hand: XRController3D = $right_Hand
@onready var cuerpo: CharacterBody3D = $Cuerpo
@onready var forma_cuerpo: CollisionShape3D = $Cuerpo/CollisionShape3D

var puede_girar_paso: bool = true
var velocidad_vertical: float = 0.0

func _physics_process(delta: float) -> void:
	if activo:
		procesar_giro(delta)
	procesar_cuerpo(delta)

func procesar_cuerpo(delta: float) -> void:
	# 1) La capsula se ajusta a la altura real de la cabeza (agacharte en la vida real la achica)
	var capsula := forma_cuerpo.shape as CapsuleShape3D
	var altura: float = clampf(head.position.y, altura_cuerpo_minima, altura_cuerpo_maxima)
	capsula.height = altura
	forma_cuerpo.position.y = altura * 0.5

	# 2) El cuerpo se coloca justo debajo de la cabeza, a la altura de los pies del XROrigin3D.
	#    Asi tambien cuenta si el jugador camina fisicamente dentro de su espacio de juego.
	var destino: Vector3 = head.global_position
	destino.y = global_position.y
	cuerpo.global_position = destino

	# 3) Velocidad: stick (horizontal) + gravedad (vertical)
	var horizontal: Vector3 = leer_movimiento() if activo else Vector3.ZERO
	if cuerpo.is_on_floor():
		velocidad_vertical = 0.0
	else:
		velocidad_vertical = maxf(velocidad_vertical - gravedad * delta, -velocidad_caida_maxima)
	cuerpo.velocity = horizontal + Vector3.UP * velocidad_vertical
	cuerpo.move_and_slide()

	# 4) El XROrigin3D se mueve lo mismo que realmente se movio el cuerpo
	#    (si choco con una pared, esa diferencia ya viene recortada por la colision).
	global_position += cuerpo.global_position - destino

# Devuelve la velocidad horizontal deseada en m/s (Vector3.ZERO si no hay input)
func leer_movimiento() -> Vector3:
	if not left_hand or not left_hand.get_is_active():
		return Vector3.ZERO

	var stick: Vector2 = left_hand.get_vector2("primary")
	if stick.length() < zona_muerta:
		return Vector3.ZERO


	var frente := -head.global_transform.basis.z
	frente.y = 0.0
	frente = frente.normalized()

	var derecha := head.global_transform.basis.x
	derecha.y = 0.0
	derecha = derecha.normalized()


	var direccion := frente * stick.y + derecha * stick.x
	if direccion.length() > 1.0:
		direccion = direccion.normalized()

	return direccion * velocidad_movimiento

func procesar_giro(delta: float) -> void:
	if not right_hand or not right_hand.get_is_active():
		return
		
	var giro_x: float = right_hand.get_vector2("primary").x

	if usar_giro_por_pasos:
		if abs(giro_x) > 0.7:
			if puede_girar_paso:
				var signo := -1.0 if giro_x > 0.0 else 1.0
				rotar_alrededor_de_cabeza(deg_to_rad(angulo_paso) * signo)
				puede_girar_paso = false
		else:
			puede_girar_paso = true
	else:
		if abs(giro_x) > zona_muerta:
			rotar_alrededor_de_cabeza(-giro_x * velocidad_giro * delta)


func rotar_alrededor_de_cabeza(angulo_rad: float) -> void:
	var antes := head.global_position
	rotate_y(angulo_rad)
	global_position += antes - head.global_position
