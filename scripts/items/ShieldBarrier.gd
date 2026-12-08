class_name ShieldBarrier
extends Node2D
## Escudo de caneca de Primera Línea (habilidad integrada del personaje): una tapa de caneca va siempre
## delante del jugador (hacia el mouse) y destruye las balas enemigas que llegan de frente.
## Aguanta MAX_CHARGES balas por sala; al entrar a una sala nueva se recarga (refill). Va como hijo del jugador.

const ICON: Texture2D = preload("res://assets/items/escudo_caneca.png")
const MAX_CHARGES: int = 4
const HALF_ARC: float = deg_to_rad(80.0)   # ángulo a cada lado del frente que queda cubierto
const MIN_DIST: float = 14.0
const MAX_DIST: float = 74.0
const HOLD_DIST: float = 46.0

var charges: int = MAX_CHARGES
var _aim: Vector2 = Vector2.RIGHT
var _sprite: Sprite2D
var _flash: float = 0.0


func _ready() -> void:
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite = Sprite2D.new()
	_sprite.texture = ICON
	_sprite.scale = Vector2.ONE * 0.2
	add_child(_sprite)


## Devuelve el escudo a su carga completa (se llama al entrar a una sala nueva).
func refill() -> void:
	if charges >= MAX_CHARGES:
		return
	charges = MAX_CHARGES
	_flash = 1.0
	var player := get_parent() as Node2D
	if player != null and player.is_inside_tree():
		ComboPopup.spawn(player.get_tree().current_scene, player.global_position + Vector2(0, -60), "¡ESCUDO RECARGADO!", Color(0.8, 0.88, 1.0), 24)
		AudioManager.play("pickup", -6.0, 0.0, 0.8)
	queue_redraw()


func _physics_process(delta: float) -> void:
	var player := get_parent() as Node2D
	if player == null:
		return
	var to_mouse: Vector2 = get_global_mouse_position() - player.global_position
	if to_mouse.length() > 1.0:
		_aim = to_mouse.normalized()
	_sprite.position = _aim * HOLD_DIST
	_sprite.rotation = _aim.angle() + PI * 0.5
	_flash = maxf(0.0, _flash - delta * 4.0)
	# sin cargas el escudo queda gris y apagado (ya no protege hasta la próxima sala)
	if charges > 0:
		_sprite.modulate = Color(1.0 + _flash, 1.0 + _flash, 1.0 + _flash, 1.0)
	else:
		_sprite.modulate = Color(0.45, 0.45, 0.5, 0.45)
	queue_redraw()
	if charges <= 0:
		return
	# balas enemigas que llegan de frente
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as Node2D
		if bullet == null or not is_instance_valid(bullet):
			continue
		var rel: Vector2 = bullet.global_position - player.global_position
		var dist: float = rel.length()
		if dist < MIN_DIST or dist > MAX_DIST:
			continue
		if absf(_aim.angle_to(rel)) > HALF_ARC:
			continue
		GameFeel.burst(bullet.global_position, Color(0.85, 0.9, 1.0), 6, 140.0, 2.5)
		AudioManager.play("click", -6.0, 0.2, 1.6)
		_flash = 1.0
		bullet.queue_free()
		charges -= 1
		if charges <= 0:
			break


## Cuatro puntitos junto al escudo: llenos = balas que aún aguanta.
func _draw() -> void:
	var base: Vector2 = _aim * (HOLD_DIST + 22.0)
	var perp: Vector2 = _aim.orthogonal()
	for i in MAX_CHARGES:
		var pos: Vector2 = base + perp * ((i - (MAX_CHARGES - 1) * 0.5) * 9.0)
		if i < charges:
			draw_circle(pos, 3.2, Color(0.85, 0.93, 1.0))
		else:
			draw_circle(pos, 3.2, Color(0.2, 0.2, 0.25, 0.7))
		draw_arc(pos, 3.2, 0, TAU, 10, Color(0, 0, 0, 0.8), 1.0)
