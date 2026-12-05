extends Node3D
## Pantalla START (y GAME OVER). Va como hija de la cabeza (XRCamera3D): queda fija frente a tu vista.
## Se empieza con el boton A del control derecho (o la tecla A del teclado, para probar sin visor).
## El boton lo lee el autoload Juego; este script solo dibuja la pantalla.

@export var titulo: String = "AVENTURA VR"
## Distancia (m) frente a tus ojos.
@export var distancia: float = 1.6

var _lbl_titulo: Label3D
var _lbl_extra: Label3D
var _lbl_accion: Label3D
var _lbl_info: Label3D
var _t: float = 0.0


func _ready() -> void:
	position = Vector3(0, 0, -distancia)
	_construir()
	Juego.estado_cambiado.connect(_on_estado)
	_on_estado(Juego.estado)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_lbl_accion.modulate.a = 0.55 + 0.45 * (0.5 + 0.5 * sin(_t * 4.0))


func _on_estado(estado: int) -> void:
	visible = estado != Juego.Estado.JUGANDO
	if estado == Juego.Estado.INICIO:
		_lbl_titulo.text = titulo
		_lbl_titulo.modulate = Color(1.0, 0.85, 0.2)
		_lbl_extra.text = ""
		_lbl_accion.text = "Presiona  A  para empezar"
		_lbl_info.text = "Stick izquierdo: moverte    Stick derecho: girar\nAgita la espada para vencer a los enemigos"
	elif estado == Juego.Estado.GAME_OVER:
		_lbl_titulo.text = "GAME OVER"
		_lbl_titulo.modulate = Color(1.0, 0.25, 0.25)
		_lbl_extra.text = "Monedas: %d" % Juego.monedas
		_lbl_accion.text = "Presiona  A  para reintentar"
		_lbl_info.text = ""


func _construir() -> void:
	var fondo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.4, 1.4)
	fondo.mesh = q
	fondo.material_override = _material(Color(0.02, 0.02, 0.08, 0.85), 100)
	add_child(fondo)

	_lbl_titulo = _etiqueta(96, 0.003, Vector3(0, 0.38, 0.001))
	_lbl_extra = _etiqueta(56, 0.003, Vector3(0, 0.12, 0.001))
	_lbl_accion = _etiqueta(56, 0.003, Vector3(0, -0.12, 0.001))
	_lbl_info = _etiqueta(28, 0.0028, Vector3(0, -0.45, 0.001))


func _material(color: Color, prioridad: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = prioridad
	m.albedo_color = color
	return m


func _etiqueta(tam_fuente: int, tam_pixel: float, pos: Vector3) -> Label3D:
	var l := Label3D.new()
	l.font_size = tam_fuente
	l.pixel_size = tam_pixel
	l.outline_size = 12
	l.outline_modulate = Color.BLACK
	l.no_depth_test = true
	l.shaded = false
	l.render_priority = 101
	l.outline_render_priority = 100
	l.position = pos
	add_child(l)
	return l
