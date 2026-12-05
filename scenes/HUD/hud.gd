extends Node3D
## HUD en 3D (en VR no sirven los Control 2D). Va como hijo de la cabeza (XRCamera3D).
## Muestra tu vida (8 cuadritos = 8 golpes) y las monedas, y flashea rojo cuando te pegan.
## Flota abajo a la izquierda y te sigue con un poco de retraso para no marear.

@export var distancia: float = 0.8
## Posicion respecto a tu vista: x = derecha(+)/izquierda(-), y = arriba(+)/abajo(-).
@export var desplazamiento: Vector2 = Vector2(-0.24, -0.2)
@export var suavizado: float = 7.0

var _cabeza: Node3D
var _segmentos: Array[MeshInstance3D] = []
var _mat_lleno: StandardMaterial3D
var _mat_vacio: StandardMaterial3D
var _lbl_vida: Label3D
var _lbl_monedas: Label3D
var _destello: MeshInstance3D
var _mat_destello: StandardMaterial3D
var _listo: bool = false


func _ready() -> void:
	top_level = true
	_cabeza = get_parent() as Node3D
	_construir()
	Juego.vida_cambiada.connect(_on_vida)
	Juego.monedas_cambiadas.connect(_on_monedas)
	Juego.jugador_herido.connect(_on_herido)
	Juego.estado_cambiado.connect(_on_estado)
	_on_vida(Juego.vida, Juego.VIDA_MAXIMA)
	_on_monedas(Juego.monedas)
	_on_estado(Juego.estado)


func _process(delta: float) -> void:
	if not visible or _cabeza == null:
		return
	var objetivo: Transform3D = _cabeza.global_transform * Transform3D(
		Basis.IDENTITY, Vector3(desplazamiento.x, desplazamiento.y, -distancia))
	if not _listo or global_position.distance_to(objetivo.origin) > 1.5:
		global_transform = objetivo
		_listo = true
	else:
		global_transform = global_transform.interpolate_with(objetivo, 1.0 - exp(-suavizado * delta))


# ------------------------------------------------------------------ eventos
func _on_estado(estado: int) -> void:
	visible = estado == Juego.Estado.JUGANDO
	_listo = false


func _on_vida(vida: int, _maxima: int) -> void:
	for i in _segmentos.size():
		_segmentos[i].material_override = _mat_lleno if i < vida else _mat_vacio
	_lbl_vida.modulate = Color(1.0, 0.35, 0.35) if vida <= 2 else Color.WHITE


func _on_monedas(total: int) -> void:
	_lbl_monedas.text = "x %d" % total
	var tw := create_tween()
	tw.tween_property(_lbl_monedas, "scale", Vector3.ONE, 0.2).from(Vector3.ONE * 1.35)


func _on_herido() -> void:
	_destello.visible = true
	var tw := create_tween()
	tw.tween_property(_mat_destello, "albedo_color:a", 0.0, 0.45).from(0.55)
	tw.tween_callback(func() -> void: _destello.visible = false)


# ------------------------------------------------------------------ construccion
func _construir() -> void:
	_mat_lleno = _material(Color(0.95, 0.15, 0.2, 1.0), 3)
	_mat_vacio = _material(Color(0.25, 0.25, 0.3, 0.7), 3)

	# Panel de fondo
	var panel := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.13)
	panel.mesh = q
	panel.material_override = _material(Color(0.0, 0.0, 0.05, 0.55), 1)
	add_child(panel)

	# Vida: etiqueta + 8 cuadritos (uno por golpe que aguantas)
	_lbl_vida = _etiqueta("VIDA", Vector3(-0.155, 0.032, 0.001))
	for i in Juego.VIDA_MAXIMA:
		var seg := MeshInstance3D.new()
		var sq := QuadMesh.new()
		sq.size = Vector2(0.022, 0.03)
		seg.mesh = sq
		seg.position = Vector3(-0.065 + i * 0.027, 0.032, 0.001)
		add_child(seg)
		_segmentos.append(seg)

	# Monedas: icono + contador
	var moneda := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = 0.02
	cil.bottom_radius = 0.02
	cil.height = 0.004
	cil.rings = 1
	moneda.mesh = cil
	moneda.material_override = _material(Color(1.0, 0.8, 0.1, 1.0), 4)
	moneda.rotation_degrees = Vector3(90, 0, 0)
	moneda.position = Vector3(-0.13, -0.032, 0.001)
	add_child(moneda)
	_lbl_monedas = _etiqueta("x 0", Vector3(-0.1, -0.032, 0.001))

	# Flash rojo al recibir un golpe (pegado a la cabeza, no al HUD)
	_mat_destello = _material(Color(1.0, 0.0, 0.0, 0.0), 50)
	_destello = MeshInstance3D.new()
	var flash := QuadMesh.new()
	flash.size = Vector2(2.5, 2.5)
	_destello.mesh = flash
	_destello.material_override = _mat_destello
	_destello.position = Vector3(0, 0, -0.25)
	_destello.visible = false
	_cabeza.add_child.call_deferred(_destello)   # el padre aun esta preparando a sus hijos


func _material(color: Color, prioridad: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = prioridad
	m.albedo_color = color
	return m


func _etiqueta(texto: String, pos: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = texto
	l.font_size = 64
	l.pixel_size = 0.0007
	l.outline_size = 10
	l.outline_modulate = Color.BLACK
	l.no_depth_test = true
	l.shaded = false
	l.render_priority = 5
	l.outline_render_priority = 4
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.position = pos
	add_child(l)
	return l
