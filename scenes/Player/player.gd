extends XROrigin3D

# Stick IZQUIERDO  -> movimiento (adelante/atras/lados, segun hacia donde mira la cabeza)
# Stick DERECHO    -> camara, SOLO izquierda/derecha (el eje vertical se ignora)

@export var velocidad_movimiento: float = 3.0
@export var velocidad_giro: float = 2.0
@export var zona_muerta: float = 0.15

# Si algun menu necesita bloquear al jugador, que ponga activo = false.
# Ahora es true por defecto: antes era false y nada lo activaba, por eso no se movia.
@export var activo: bool = true

# Giro por saltos (menos mareo). false = giro suave continuo.
@export var usar_giro_por_pasos: bool = false
@export var angulo_paso: float = 45.0

# Los nombres deben coincidir EXACTO con los de Player.tscn (Godot distingue mayusculas)
@onready var head: XRCamera3D = $Head
@onready var left_hand: XRController3D = $left_Hand
@onready var right_hand: XRController3D = $right_Hand

var puede_girar_paso: bool = true

func _physics_process(delta: float) -> void:
	if not activo:
		return
	procesar_movimiento(delta)
	procesar_giro(delta)

func procesar_movimiento(delta: float) -> void:
	if not left_hand or not left_hand.get_is_active():
		return

	var stick: Vector2 = left_hand.get_vector2("primary")
	if stick.length() < zona_muerta:
		return


	var frente := -head.global_transform.basis.z
	frente.y = 0.0
	frente = frente.normalized()

	var derecha := head.global_transform.basis.x
	derecha.y = 0.0
	derecha = derecha.normalized()


	var direccion := frente * stick.y + derecha * stick.x
	if direccion.length() > 1.0:
		direccion = direccion.normalized()

	global_position += direccion * velocidad_movimiento * delta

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
