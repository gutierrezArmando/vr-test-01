class_name Jugador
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

# --- Fade (pantalla en negro) ---
var _fade_malla: MeshInstance3D
var _fade_material: StandardMaterial3D
var _fade_tween: Tween

func _ready() -> void:
	crear_fade()
	# Registro en el juego (HUD, enemigos, monedas y el boton A lo usan)
	add_to_group("jugador")
	Juego.registrar_jugador(self, head, left_hand, right_hand)
	Juego.estado_cambiado.connect(_on_estado_juego)
	activo = Juego.estado == Juego.Estado.JUGANDO   # en la pantalla START no te mueves

func _on_estado_juego(estado: int) -> void:
	activo = estado == Juego.Estado.JUGANDO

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


# ---------------------------------------------------------------------------
#  FADE Y TELETRANSPORTE (usados por las puertas)
# ---------------------------------------------------------------------------

# Esfera negra invertida pegada a la camara. En VR no sirve un ColorRect (UI 2D),
# por eso el fade es un objeto 3D que rodea la cabeza.
func crear_fade() -> void:
	var esfera := SphereMesh.new()
	esfera.radius = 0.4
	esfera.height = 0.8
	esfera.radial_segments = 16
	esfera.rings = 8

	_fade_material = StandardMaterial3D.new()
	_fade_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fade_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fade_material.cull_mode = BaseMaterial3D.CULL_FRONT   # se ve el interior de la esfera
	_fade_material.no_depth_test = true                    # se dibuja sobre todo
	_fade_material.render_priority = 127
	_fade_material.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	esfera.material = _fade_material

	_fade_malla = MeshInstance3D.new()
	_fade_malla.name = "Fade"
	_fade_malla.mesh = esfera
	_fade_malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fade_malla.visible = false
	head.add_child(_fade_malla)

# alfa_destino: 1.0 = pantalla negra (fade out), 0.0 = pantalla normal (fade in).
# Se puede usar con await:  await jugador.fundido(1.0, 0.3)
func fundido(alfa_destino: float, duracion: float) -> void:
	if _fade_material == null:
		return
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_malla.visible = true
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_material, "albedo_color:a", alfa_destino, duracion)
	await _fade_tween.finished
	if alfa_destino <= 0.0:
		_fade_malla.visible = false

# Coloca al jugador con la CABEZA sobre `punto_en_el_piso` (X,Z) y los PIES a su altura (Y).
# `giro_y` (radianes) gira al jugador alrededor de su cabeza; con 0.0 se conserva
# exactamente el angulo al que estaba mirando la camara.
func teletransportar(punto_en_el_piso: Vector3, giro_y: float = 0.0) -> void:
	if not is_zero_approx(giro_y):
		rotar_alrededor_de_cabeza(giro_y)

	# La cabeza (no el origen) es la que debe quedar en el destino: asi tambien
	# funciona si el jugador esta desplazado dentro de su espacio de juego fisico.
	var desplazamiento := Vector3(
		punto_en_el_piso.x - head.global_position.x,
		0.0,
		punto_en_el_piso.z - head.global_position.z)
	global_position += desplazamiento
	global_position.y = punto_en_el_piso.y

	# Limpia la fisica para que el cuerpo no "arrastre" la posicion vieja
	velocidad_vertical = 0.0
	cuerpo.velocity = Vector3.ZERO
	cuerpo.global_position = Vector3(head.global_position.x, global_position.y, head.global_position.z)

	# Avisa a los enemigos (los de la sala anterior desaparecen)
	Juego.jugador_teletransportado.emit()
