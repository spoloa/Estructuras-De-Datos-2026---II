class_name BombRainEvent
extends RefCounted
## Evento "Lluvia de bombas": durante el evento caen bombas del cielo cerca del jugador (dentro de
## lo que se ve en pantalla). Son bombas ROJAS (para distinguirlas de las que se recogen): no se
## pueden recoger, explotan al caer y dañan al jugador si está dentro del radio marcado en el suelo.

const INTERVAL: float = 0.4      # segundos entre una bomba y la siguiente (menos = más bombas)
const FALL_TIME: float = 0.85
const FALL_HEIGHT: float = 760.0
const MIN_FROM_PLAYER: float = 110.0
const BLAST_RADIUS: float = 120.0   # radio de la explosión (el círculo rojo del suelo)
const BLAST_DAMAGE: int = 1
const BOMB_PATH := "res://resources/consumables/BombaObjeto.tres"


static func start(host: Node, id: String, params: Dictionary, register: Callable) -> void:
	var duration: float = float(params.get("duration", 6.0))
	var count: int = maxi(6, int(duration / INTERVAL))
	for i in count:
		_drop_later(host, id, i, register)


static func _drop_later(host: Node, id: String, i: int, register: Callable) -> void:
	await host.get_tree().create_timer(0.4 + INTERVAL * i + randf() * 0.25, false).timeout
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var player := host.get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var target: Vector2 = _pick_target(host.get_tree().current_scene, player)
	var bomb := FallingBomb.new()
	host.get_tree().current_scene.add_child(bomb)
	bomb.start(target, FALL_TIME, FALL_HEIGHT, BLAST_RADIUS, BLAST_DAMAGE)
	register.call("%s_b%d" % [id, i], bomb)


## Punto dentro de lo que se ve en pantalla, dentro del mapa y no encima del jugador.
static func _pick_target(scene: Node, player: Node2D) -> Vector2:
	var area := Rect2(-600, -300, 1200, 600)
	for n in scene.find_children("*", "WaveManager", true, false):
		area = (n as WaveManager).arena_rect
	area = area.grow(-60.0)
	var best: Vector2 = player.global_position + Vector2(160, 0)
	for attempt in 30:
		var p: Vector2 = player.global_position + Vector2(randf_range(-480.0, 480.0), randf_range(-240.0, 240.0))
		if area.has_point(p) and p.distance_to(player.global_position) >= MIN_FROM_PLAYER:
			return p
	return best


## Bomba roja que cae: círculo de peligro en el suelo + la bomba bajando; al llegar EXPLOTA.
class FallingBomb extends Node2D:
	const RED := Color(1.0, 0.18, 0.12)
	var _target: Vector2
	var _fall_time: float = 0.85
	var _height: float = 760.0
	var _radius: float = 120.0
	var _damage: int = 1
	var _t: float = 0.0
	var _icon: Texture2D
	var _boom: float = -1.0   # >= 0 mientras se ve la explosión

	func start(target: Vector2, fall_time: float, height: float, radius: float, damage: int) -> void:
		_target = target
		_fall_time = fall_time
		_height = height
		_radius = radius
		_damage = damage
		_icon = load(BOMB_PATH).get("icon")
		global_position = target
		z_index = 4
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		AudioManager.play("swing", -9.0, 0.05, 0.4)   # silbido de caída

	func _process(delta: float) -> void:
		if _boom >= 0.0:
			_boom += delta
			if _boom >= 0.35:
				queue_free()
				return
			queue_redraw()
			return
		_t += delta
		if _t >= _fall_time:
			_explode()
			return
		queue_redraw()

	func _draw() -> void:
		if _boom >= 0.0:
			var f: float = _boom / 0.35
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.8))
			draw_circle(Vector2.ZERO, _radius * (0.6 + 0.4 * f), Color(1.0, 0.45, 0.1, 0.55 * (1.0 - f)))
			draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 48, Color(1.0, 0.85, 0.3, 1.0 - f), 4.0)
			return
		var k: float = clampf(_t / _fall_time, 0.0, 1.0)
		# zona de peligro: el radio real de la explosión, más intensa al acercarse la bomba
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.8))
		draw_circle(Vector2.ZERO, _radius, Color(RED.r, RED.g, RED.b, 0.10 + 0.22 * k))
		draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 48, Color(RED.r, RED.g, RED.b, 0.5 + 0.5 * k), 3.0)
		draw_circle(Vector2.ZERO, 10.0 + 14.0 * k, Color(0, 0, 0, 0.2 + 0.3 * k))
		# la bomba (teñida de rojo) bajando con un giro
		var y: float = -_height * (1.0 - k * k)
		draw_set_transform(Vector2(0.0, y - 20.0), k * 6.0, Vector2.ONE)
		if _icon != null:
			var s: float = 78.0 / maxf(_icon.get_width(), _icon.get_height())
			var size: Vector2 = _icon.get_size() * s
			draw_texture_rect(_icon, Rect2(-size * 0.5, size), false, Color(1.0, 0.25, 0.2))

	func _explode() -> void:
		_boom = 0.0
		AudioManager.play("explosion", -5.0, 0.1)
		GameFeel.shake(6.0, 0.2)
		GameFeel.burst(_target, Color(1.0, 0.5, 0.15), 18, 260.0, 5.0)
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null and player.global_position.distance_to(_target) <= _radius and player.has_method("take_damage"):
			player.take_damage(_damage)
