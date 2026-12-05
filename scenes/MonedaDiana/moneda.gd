extends StaticBody3D
## Script de Moneda.tscn.
##  - La moneda GIRA sobre su propio centro (el modelo del .glb esta descentrado,
##    asi que se re-centra automaticamente en un nodo "Pivote" al iniciar).
##  - Flota suavemente arriba y abajo.
##  - Se recoge al acercar la cabeza, el pecho o cualquiera de las manos.
##  - Las monedas que suelta un enemigo hacen un saltito y desaparecen a los N segundos.

## Velocidad de giro (radianes por segundo). 4.0 = una vuelta cada ~1.6 s.
@export var velocidad_giro: float = 4.0
@export var flotar: bool = true
@export var amplitud_flotacion: float = 0.05
## Distancia (m) a la que se recoge.
@export var radio_recoleccion: float = 0.6
## Segundos antes de desaparecer. 0 = nunca (las monedas puestas a mano en main).
@export var tiempo_de_vida: float = 0.0

var _pivote: Node3D
var _centro: Vector3 = Vector3.ZERO
var _t: float = 0.0
var _edad: float = 0.0
var _recogida: bool = false


func _ready() -> void:
	# Que no estorbe al caminar ni a los enemigos: se recoge por distancia.
	collision_layer = 0
	collision_mask = 0
	_crear_pivote()


func _crear_pivote() -> void:
	var modelo := get_node_or_null("Moneda_mario") as Node3D
	if modelo == null:
		return
	var mallas := modelo.find_children("*", "MeshInstance3D", true, false)
	if mallas.is_empty():
		return
	var mi := mallas[0] as MeshInstance3D

	# Centro real de la moneda y su eje "grosor" (el lado mas delgado) en el espacio de este nodo
	var caja: AABB = mi.get_aabb()
	var centro_mundo: Vector3 = mi.global_transform * caja.get_center()
	var centro: Vector3 = global_transform.affine_inverse() * centro_mundo
	var tam: Vector3 = caja.size
	var eje: Vector3 = Vector3.UP
	if tam.x <= tam.y and tam.x <= tam.z:
		eje = Vector3.RIGHT
	elif tam.z <= tam.y and tam.z <= tam.x:
		eje = Vector3.BACK
	var normal: Vector3 = (global_transform.basis.inverse() * (mi.global_transform.basis * eje)).normalized()

	var original: Transform3D = modelo.transform
	_pivote = Node3D.new()
	_pivote.name = "Pivote"
	add_child(_pivote)
	_pivote.position = centro
	_centro = centro
	modelo.reparent(_pivote, false)

	# Mover el modelo para que su centro quede en el pivote y dejar la moneda parada
	# (la cara mira a +-X, asi al girar sobre Y se ve como moneda de Mario).
	var enderezar := Transform3D(Basis(Quaternion(normal, Vector3.RIGHT)), Vector3.ZERO)
	modelo.transform = enderezar * Transform3D(Basis.IDENTITY, -centro) * original


func _process(delta: float) -> void:
	_t += delta
	_edad += delta

	if _pivote != null and not _recogida:
		_pivote.rotation.y += velocidad_giro * delta
		if flotar:
			_pivote.position.y = _centro.y + sin(_t * 2.5) * amplitud_flotacion

	if _recogida:
		return

	# Desaparicion de las monedas de botin (parpadea los ultimos 3 s)
	if tiempo_de_vida > 0.0:
		if _edad >= tiempo_de_vida:
			queue_free()
			return
		if _edad > tiempo_de_vida - 3.0:
			visible = int(_edad * 8.0) % 2 == 0

	if Juego.estado != Juego.Estado.JUGANDO:
		return
	var centro_mundo: Vector3 = global_position if _pivote == null else _pivote.global_position
	for punto in Juego.puntos_de_recoleccion():
		if punto.distance_to(centro_mundo) <= radio_recoleccion:
			_recoger()
			return


func _recoger() -> void:
	_recogida = true
	Juego.sumar_moneda(1)
	Sfx.jugar("moneda_recoger", -2.0)
	# Giro rapido, sube y se encoge
	var tw := create_tween().set_parallel(true)
	if _pivote != null:
		tw.tween_property(_pivote, "rotation:y", _pivote.rotation.y + TAU * 2.0, 0.25)
	var encoger: Node3D = _pivote if _pivote != null else self
	tw.tween_property(encoger, "scale", Vector3.ONE * 0.01, 0.25).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(queue_free)


## La llama el enemigo al morir: la moneda salta y queda flotando a la altura del pecho.
func iniciar_como_botin(pos: Vector3, escala_moneda: float = 0.32, altura_final: float = 0.8) -> void:
	scale = Vector3.ONE * escala_moneda
	tiempo_de_vida = 25.0
	# El centro de la moneda no esta en el origen del nodo: compensamos para que quede justo en `pos`
	var desfase: float = 0.0
	if _pivote != null:
		desfase = (global_transform.basis * _centro).y
	global_position = pos + Vector3.UP * 0.4 - Vector3(0.0, desfase, 0.0)
	Sfx.jugar_en("moneda_suelta", pos + Vector3.UP * 0.5, -3.0)
	var tw := create_tween()
	tw.tween_property(self, "global_position:y", pos.y + 1.3 - desfase, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position:y", pos.y + altura_final - desfase, 0.25) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
