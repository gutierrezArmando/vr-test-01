extends Node3D
## Hace aparecer enemigos (goombas y tortugas) cerca del jugador, en el piso donde esta.
## Va en el nodo "Spawner" de main.tscn.
##
## Como aparecen alrededor de TI (y solo en puntos con piso y a la vista),
## siempre salen en la parte del mapa donde estas. Si cruzas una puerta
## (teletransporte), los enemigos de la sala anterior desaparecen.

const ESCENA_ENEMIGO: PackedScene = preload("res://scenes/Enemigo/Enemigo.tscn")

# ===================== LOS 3 AJUSTES DE LA TASA DE APARICION =====================
@export_group("Tasa de aparicion")
## 1) Cada cuantos segundos aparece una oleada de enemigos.
@export_range(0.5, 60.0, 0.1) var intervalo_aparicion: float = 3.0
## 2) Cuantos enemigos aparecen en cada oleada.
@export_range(1, 10) var enemigos_por_oleada: int = 1
## 3) Maximo de enemigos vivos al mismo tiempo (si ya hay tantos, no aparecen mas).
@export_range(1, 50) var maximo_enemigos: int = 8
# =================================================================================

@export_group("Zona de aparicion")
## Distancia minima / maxima (metros) a la que aparecen respecto a ti.
@export var distancia_minima: float = 3.0
@export var distancia_maxima: float = 8.0

@export_group("Variedad")
## 0 = solo goombas, 1 = solo tortugas.
@export_range(0.0, 1.0, 0.05) var probabilidad_tortuga: float = 0.4
## Peso de cada nivel de enemigo: x = nivel 1 (verde, 1 espadazo),
## y = nivel 2 (azul, 2 espadazos), z = nivel 3 (rojo, 3 espadazos).
@export var pesos_nivel: Vector3 = Vector3(6.0, 3.0, 1.0)

const INTENTOS_POR_ENEMIGO: int = 12

var _t: float = 0.0


func _ready() -> void:
	Juego.estado_cambiado.connect(_on_estado)
	Juego.jugador_teletransportado.connect(_limpiar)


func _on_estado(nuevo: int) -> void:
	_limpiar()
	# El primer enemigo llega ~1.5 s despues de empezar
	_t = maxf(0.0, intervalo_aparicion - 1.5)


func _process(delta: float) -> void:
	if Juego.estado != Juego.Estado.JUGANDO or Juego.jugador == null:
		return
	_t += delta
	if _t < intervalo_aparicion:
		return
	_t = 0.0
	for i in enemigos_por_oleada:
		if _contar_vivos() >= maximo_enemigos:
			break
		_intentar_aparecer()


func _contar_vivos() -> int:
	return get_tree().get_nodes_in_group("enemigos").size()


func _limpiar() -> void:
	for e in get_tree().get_nodes_in_group("enemigos"):
		e.queue_free()


func _intentar_aparecer() -> void:
	var espacio := get_world_3d().direct_space_state
	var cabeza: Vector3 = Juego.pos_cabeza()
	var pies_y: float = Juego.suelo_y()

	for intento in INTENTOS_POR_ENEMIGO:
		var angulo := randf() * TAU
		var dist := randf_range(distancia_minima, distancia_maxima)
		var x := cabeza.x + cos(angulo) * dist
		var z := cabeza.z + sin(angulo) * dist

		# 1) Buscar el piso (a la altura de tus pies, +-1 m). Capa 1 = escenario.
		var piso := PhysicsRayQueryParameters3D.create(
			Vector3(x, pies_y + 1.5, z), Vector3(x, pies_y - 1.0, z), 1)
		var r := espacio.intersect_ray(piso)
		if r.is_empty():
			continue
		var punto: Vector3 = r["position"]
		var normal: Vector3 = r["normal"]
		if normal.y < 0.7:   # muy inclinado (pared o rampa fuerte)
			continue

		# 2) Que haya linea de vista (no aparecer detras de paredes / en otra sala)
		var vista := PhysicsRayQueryParameters3D.create(cabeza, punto + Vector3.UP * 0.6, 1)
		if not espacio.intersect_ray(vista).is_empty():
			continue

		_crear_enemigo(punto)
		return


func _crear_enemigo(punto: Vector3) -> void:
	var tipo: int = Enemigo.Tipo.TORTUGA if randf() < probabilidad_tortuga else Enemigo.Tipo.GOOMBA
	var e := ESCENA_ENEMIGO.instantiate() as Enemigo
	e.configurar(tipo, _nivel_aleatorio())
	add_child(e)
	e.global_position = punto + Vector3.UP * 0.05
	Sfx.jugar_en("enemigo_aparece", punto + Vector3.UP * 0.4, -4.0)


func _nivel_aleatorio() -> int:
	var total: float = pesos_nivel.x + pesos_nivel.y + pesos_nivel.z
	var r: float = randf() * total
	if r < pesos_nivel.x:
		return 1
	if r < pesos_nivel.x + pesos_nivel.y:
		return 2
	return 3
