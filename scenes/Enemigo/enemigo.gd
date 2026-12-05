class_name Enemigo
extends CharacterBody3D
## Enemigo tipo goomba / tortuga. El modelo se arma por codigo (no hay assets de enemigos).
##
## COLOR = RESISTENCIA:   nivel 1 verde  -> muere de 1 espadazo
##                        nivel 2 azul   -> muere de 2 espadazos
##                        nivel 3 rojo   -> muere de 3 espadazos
## Al morir suelta una moneda (res://scenes/MonedaDiana/Moneda.tscn).

enum Tipo { GOOMBA, TORTUGA }

## Colores por nivel (indice 0 = nivel 1). Cambialos aqui si quieres otros.
const COLORES_NIVEL: Array[Color] = [
	Color(0.2, 0.75, 0.25),   # nivel 1: verde
	Color(0.2, 0.45, 0.95),   # nivel 2: azul
	Color(0.9, 0.15, 0.15),   # nivel 3: rojo
]

const ESCENA_MONEDA: PackedScene = preload("res://scenes/MonedaDiana/Moneda.tscn")

@export var escala_modelo: float = 1.3
@export var velocidad_goomba: float = 1.3
@export var velocidad_tortuga: float = 0.9
## Distancia (m) a la que te pega.
@export var alcance_ataque: float = 0.8
## Segundos entre un ataque y el siguiente.
@export var pausa_ataque: float = 1.3
## Si te alejas mas de esto (m) el enemigo desaparece (p. ej. al cambiar de sala).
@export var distancia_maxima: float = 40.0

var tipo: int = Tipo.GOOMBA
var nivel: int = 1
var vida: int = 1

var _visual: Node3D
var _materiales: Array[StandardMaterial3D] = []
var _muerto: bool = false
var _inmune: float = 0.0
var _aturdido: float = 0.0
var _espera_ataque: float = 0.0
var _empuje: Vector3 = Vector3.ZERO
var _velocidad: float = 1.2
var _fase: float = 0.0
var _t_chequeo: float = 0.0


## Llamar ANTES de add_child().
func configurar(nuevo_tipo: int, nuevo_nivel: int) -> void:
	tipo = nuevo_tipo
	nivel = clampi(nuevo_nivel, 1, 3)
	vida = nivel


func _ready() -> void:
	add_to_group("enemigos")
	_velocidad = velocidad_goomba if tipo == Tipo.GOOMBA else velocidad_tortuga
	_construir_colision()
	_construir_visual()
	# Animacion de aparicion (crece)
	_visual.scale = Vector3.ONE * escala_modelo * 0.1
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3.ONE * escala_modelo, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- comportamiento
func _physics_process(delta: float) -> void:
	if _muerto:
		return
	_inmune = maxf(0.0, _inmune - delta)
	_espera_ataque = maxf(0.0, _espera_ataque - delta)

	# Limpieza si quedo lejos / se cayo del mapa
	_t_chequeo += delta
	if _t_chequeo >= 1.0:
		_t_chequeo = 0.0
		var cab := Juego.pos_cabeza()
		if global_position.distance_to(cab) > distancia_maxima or global_position.y < cab.y - 30.0:
			queue_free()
			return

	var objetivo: Vector3 = Juego.pos_cabeza()
	var hacia: Vector3 = objetivo - global_position
	hacia.y = 0.0
	var dist: float = hacia.length()
	var jugando: bool = Juego.estado == Juego.Estado.JUGANDO

	# Gravedad
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y = maxf(velocity.y - 20.0 * delta, -25.0)

	var horizontal: Vector3 = Vector3.ZERO
	if _aturdido > 0.0:
		_aturdido -= delta
		horizontal = _empuje
		_empuje = _empuje.move_toward(Vector3.ZERO, 14.0 * delta)
	elif jugando and dist > alcance_ataque:
		horizontal = hacia / dist * _velocidad

	velocity.x = horizontal.x
	velocity.z = horizontal.z
	move_and_slide()

	# Mirar hacia el jugador (el frente del modelo es -Z)
	if dist > 0.1:
		var yaw: float = atan2(-hacia.x, -hacia.z)
		rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, 8.0 * delta))

	# Atacar
	if jugando and _aturdido <= 0.0 and _espera_ataque <= 0.0 and dist <= alcance_ataque \
			and absf(objetivo.y - global_position.y) < 2.2:
		_atacar()


func _atacar() -> void:
	_espera_ataque = pausa_ataque
	Juego.recibir_dano(1)
	# Embestida corta hacia adelante (-Z local)
	var tw := create_tween()
	tw.tween_property(_visual, "position:z", -0.3, 0.08)
	tw.tween_property(_visual, "position:z", 0.0, 0.18)


func _process(delta: float) -> void:
	if _muerto or _visual == null:
		return
	var moviendo: bool = Vector2(velocity.x, velocity.z).length() > 0.1
	if moviendo:
		_fase += delta * (10.0 if tipo == Tipo.GOOMBA else 7.0)
		_visual.rotation.z = sin(_fase) * (0.12 if tipo == Tipo.GOOMBA else 0.06)
		_visual.position.y = absf(sin(_fase)) * 0.06
	else:
		_visual.rotation.z = lerpf(_visual.rotation.z, 0.0, minf(1.0, 10.0 * delta))
		_visual.position.y = lerpf(_visual.position.y, 0.0, minf(1.0, 10.0 * delta))


# ---------------------------------------------------------------- recibir golpes
## Lo llama la espada. Devuelve true si el golpe conto.
func recibir_golpe(direccion: Vector3) -> bool:
	if _muerto or _inmune > 0.0:
		return false
	_inmune = 0.4
	vida -= 1
	Sfx.jugar_en("espada_golpe", global_position + Vector3.UP * 0.5)
	_destello()
	direccion.y = 0.0
	if direccion.length() > 0.01:
		_empuje = direccion.normalized() * 4.0
	_aturdido = 0.25
	if vida <= 0:
		_morir()
	return true


func _destello() -> void:
	var tw := create_tween().set_parallel(true)
	for m in _materiales:
		tw.tween_property(m, "emission_energy_multiplier", 0.0, 0.25).from(2.5)


func _morir() -> void:
	_muerto = true
	collision_layer = 0
	collision_mask = 0
	remove_from_group("enemigos")
	Sfx.jugar_en("enemigo_muere", global_position + Vector3.UP * 0.4)
	_soltar_moneda()
	# Se aplasta y desaparece
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3(1.5, 0.12, 1.5) * escala_modelo, 0.15)
	tw.tween_interval(0.2)
	tw.tween_callback(queue_free)


func _soltar_moneda() -> void:
	var moneda := ESCENA_MONEDA.instantiate()
	get_tree().current_scene.add_child(moneda)
	moneda.call("iniciar_como_botin", global_position)


# ---------------------------------------------------------------- modelo (por codigo)
func _construir_colision() -> void:
	var forma := CapsuleShape3D.new()
	forma.radius = 0.3 * escala_modelo
	forma.height = 0.85 * escala_modelo
	var col := CollisionShape3D.new()
	col.shape = forma
	col.position.y = forma.height * 0.5
	add_child(col)


func _construir_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var color: Color = COLORES_NIVEL[nivel - 1]
	if tipo == Tipo.GOOMBA:
		_modelo_goomba(color)
	else:
		_modelo_tortuga(color)


func _modelo_goomba(color: Color) -> void:
	var crema := _mat(Color(0.96, 0.82, 0.62))
	var gorro := _mat(color)
	var pie := _mat(Color(0.2, 0.12, 0.08))
	var blanco := _mat(Color(1, 1, 1))
	var negro := _mat(Color(0.04, 0.04, 0.04))

	_pieza(_cilindro(0.15, 0.17, 0.34), crema, Vector3(0, 0.22, 0))                      # tallo
	_pieza(_esfera(0.34), gorro, Vector3(0, 0.5, 0), Vector3(1, 0.75, 1))                # cabeza
	for lado: float in [-1.0, 1.0]:
		_pieza(_esfera(0.11), pie, Vector3(0.13 * lado, 0.07, -0.04), Vector3(1.0, 0.6, 1.5))  # pies
		_pieza(_esfera(0.07), blanco, Vector3(0.1 * lado, 0.5, -0.30), Vector3(1.0, 1.3, 0.6)) # ojos
		_pieza(_esfera(0.035), negro, Vector3(0.095 * lado, 0.49, -0.335))                      # pupilas
		# Cejas enojadas: el extremo interior mas bajo
		_pieza(_caja(Vector3(0.14, 0.03, 0.03)), negro, Vector3(0.1 * lado, 0.6, -0.31),
			Vector3.ONE, Vector3(0, 0, 25.0 * lado))


func _modelo_tortuga(color: Color) -> void:
	var caparazon := _mat(color)
	var borde := _mat(Color(0.98, 0.9, 0.65))
	var piel := _mat(Color(0.95, 0.8, 0.25))
	var blanco := _mat(Color(1, 1, 1))
	var negro := _mat(Color(0.04, 0.04, 0.04))

	_pieza(_esfera(0.34), caparazon, Vector3(0, 0.42, 0.04), Vector3(1, 0.8, 1.15))      # caparazon
	_pieza(_cilindro(0.13, 0.13, 0.03, 6), borde, Vector3(0, 0.685, 0.04))               # hexagono
	_pieza(_toro(0.26, 0.34), borde, Vector3(0, 0.3, 0.04), Vector3(1, 1, 1.15))         # borde
	_pieza(_esfera(0.1), piel, Vector3(0, 0.4, -0.32), Vector3(1, 1.2, 1))               # cuello
	_pieza(_esfera(0.15), piel, Vector3(0, 0.55, -0.42))                                 # cabeza
	_pieza(_esfera(0.07), borde, Vector3(0, 0.5, -0.55), Vector3(1.2, 0.8, 1))           # hocico
	_pieza(_esfera(0.07), piel, Vector3(0, 0.25, 0.44), Vector3(0.8, 0.8, 1.2))          # cola
	for lado: float in [-1.0, 1.0]:
		_pieza(_esfera(0.05), blanco, Vector3(0.08 * lado, 0.6, -0.52))                  # ojos
		_pieza(_esfera(0.025), negro, Vector3(0.08 * lado, 0.6, -0.565))                 # pupilas
		_pieza(_esfera(0.1), piel, Vector3(0.17 * lado, 0.08, -0.15), Vector3(1, 0.6, 1.5))  # pies delanteros
		_pieza(_esfera(0.1), piel, Vector3(0.17 * lado, 0.08, 0.25), Vector3(1, 0.6, 1.4))   # pies traseros


# Material con "emision" para poder hacer el destello blanco al recibir un golpe
func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.7
	m.emission_enabled = true
	m.emission = Color.WHITE
	m.emission_energy_multiplier = 0.0
	_materiales.append(m)
	return m


func _pieza(malla: Mesh, mat: Material, pos: Vector3, esc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = mat
	mi.position = pos
	mi.scale = esc
	mi.rotation_degrees = rot
	_visual.add_child(mi)
	return mi


func _esfera(radio: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radio
	s.height = radio * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s


func _cilindro(radio_arriba: float, radio_abajo: float, alto: float, segmentos: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = radio_arriba
	c.bottom_radius = radio_abajo
	c.height = alto
	c.radial_segments = segmentos
	c.rings = 1
	return c


func _caja(tam: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = tam
	return b


func _toro(radio_interior: float, radio_exterior: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = radio_interior
	t.outer_radius = radio_exterior
	t.rings = 16
	t.ring_segments = 8
	return t
