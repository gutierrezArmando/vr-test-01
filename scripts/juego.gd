extends Node
## Autoload "Juego": estado global (vida, monedas, pantallas START / GAME OVER).
## Todo lo demas (HUD, enemigos, monedas, espada) le pregunta a este script.

signal estado_cambiado(nuevo_estado: int)
signal vida_cambiada(vida: int, vida_maxima: int)
signal monedas_cambiadas(total: int)
signal jugador_herido
signal jugador_teletransportado

enum Estado { INICIO, JUGANDO, GAME_OVER }

## Golpes que aguantas antes de perder.
const VIDA_MAXIMA: int = 8
## Segundos de inmunidad despues de recibir un golpe (para que no te maten 3 a la vez).
const INMUNIDAD_TRAS_GOLPE: float = 1.0
## Segundos tras el GAME OVER en los que A no reinicia (evita reiniciar sin querer).
const BLOQUEO_GAME_OVER: float = 1.2

var estado: int = Estado.INICIO
var vida: int = VIDA_MAXIMA
var monedas: int = 0

# El Jugador los registra en su _ready()
var jugador: XROrigin3D
var cabeza: XRCamera3D
var mano_izq: XRController3D
var mano_der: XRController3D

var _inmune_hasta: float = 0.0
var _bloqueado_hasta: float = 0.0


func _ahora() -> float:
	return Time.get_ticks_msec() / 1000.0


func registrar_jugador(origen: XROrigin3D, cam: XRCamera3D, izq: XRController3D, der: XRController3D) -> void:
	jugador = origen
	cabeza = cam
	mano_izq = izq
	mano_der = der
	if der != null and not der.button_pressed.is_connected(_on_boton):
		der.button_pressed.connect(_on_boton)


# --- Boton A (mano derecha) o tecla A del teclado (para probar sin visor) ---
func _on_boton(nombre: String) -> void:
	if nombre == "ax_button":
		_pulsar_empezar()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_A:
		_pulsar_empezar()


func _pulsar_empezar() -> void:
	if estado == Estado.JUGANDO:
		return
	if _ahora() < _bloqueado_hasta:
		return
	iniciar()


# --- Flujo del juego ---
func iniciar() -> void:
	vida = VIDA_MAXIMA
	monedas = 0
	_inmune_hasta = 0.0
	vida_cambiada.emit(vida, VIDA_MAXIMA)
	monedas_cambiadas.emit(monedas)
	_cambiar_estado(Estado.JUGANDO)
	Sfx.jugar("inicio")


func recibir_dano(cantidad: int = 1) -> void:
	if estado != Estado.JUGANDO or _ahora() < _inmune_hasta:
		return
	_inmune_hasta = _ahora() + INMUNIDAD_TRAS_GOLPE
	vida = maxi(0, vida - cantidad)
	vida_cambiada.emit(vida, VIDA_MAXIMA)
	jugador_herido.emit()
	vibrar(mano_izq, 0.3, 1.0)
	vibrar(mano_der, 0.3, 1.0)
	if vida <= 0:
		Sfx.jugar("game_over")
		_bloqueado_hasta = _ahora() + BLOQUEO_GAME_OVER
		_cambiar_estado(Estado.GAME_OVER)
	else:
		Sfx.jugar("jugador_herido")
		if vida == 1:
			Sfx.jugar("vida_baja", -2.0)


func sumar_moneda(cantidad: int = 1) -> void:
	monedas += cantidad
	monedas_cambiadas.emit(monedas)


func _cambiar_estado(nuevo: int) -> void:
	estado = nuevo
	estado_cambiado.emit(nuevo)


# --- Utilidades ---
func vibrar(mano: XRController3D, duracion: float = 0.1, intensidad: float = 1.0) -> void:
	if mano != null and mano.get_is_active():
		mano.trigger_haptic_pulse("haptic", 0.0, intensidad, duracion, 0.0)


func pos_cabeza() -> Vector3:
	if cabeza == null:
		return Vector3.ZERO
	return cabeza.global_position


## Altura del piso donde estan los pies del jugador.
func suelo_y() -> float:
	if jugador == null:
		return 0.0
	return jugador.global_position.y


## Puntos del cuerpo que recogen monedas: cabeza, pecho y las dos manos.
func puntos_de_recoleccion() -> Array[Vector3]:
	var puntos: Array[Vector3] = []
	if cabeza == null:
		return puntos
	puntos.append(cabeza.global_position)
	puntos.append(cabeza.global_position + Vector3.DOWN * 0.4)
	if mano_izq != null:
		puntos.append(mano_izq.global_position)
	if mano_der != null:
		puntos.append(mano_der.global_position)
	return puntos
