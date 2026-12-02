class_name EnemyBody
extends RefCounted
## Cuerpo "no empujable" para enemigos y jefe.
## - Los enemigos no chocan entre sí (se quita la capa 2 de su máscara de colisión).
## - Enemigo/jefe y jugador se atraviesan: así nadie empuja a nadie ni queda "pegado".
##   El daño se hace con áreas y distancias, no empujando.
## Las paredes siguen bloqueando a todos (capa 1).

const ENEMY_LAYER_BIT: int = 2


## Se llama en el _ready de cada enemigo.
static func setup(body: CharacterBody2D) -> void:
	body.collision_mask &= ~ENEMY_LAYER_BIT
	link_player(body)


## Hace que 'body' y el jugador se atraviesen. Seguro de llamar varias veces.
static func link_player(body: CharacterBody2D) -> void:
	if not body.is_inside_tree():
		return
	var player := body.get_tree().get_first_node_in_group("player") as CharacterBody2D
	if player == null:
		return
	body.add_collision_exception_with(player)
	player.add_collision_exception_with(body)


## Separación suave: como los enemigos ya no chocan, cada uno se aparta SOLO un poco de los que
## tiene muy encima (así se ve cuántos hay). Es un ajuste de su propia velocidad: nunca empuja a otros.
## Uso: antes de move_and_slide() -> velocity = EnemyBody.with_spacing(self, velocity)
const SPACING_SPEED: float = 90.0   # px/s máximos con los que se aparta cuando está encima de otro

static func with_spacing(body: CharacterBody2D, vel: Vector2, radius: float = 56.0) -> Vector2:
	var away := Vector2.ZERO
	for other in body.get_tree().get_nodes_in_group("enemy"):
		if other == body or not (other is Node2D):
			continue
		var diff: Vector2 = body.global_position - (other as Node2D).global_position
		var d: float = diff.length()
		if d >= radius:
			continue
		if d < 0.5:
			# justo encima: cada uno elige una dirección distinta según su identidad
			diff = Vector2.RIGHT.rotated(float(body.get_instance_id() % 628) / 100.0)
			d = 0.5
		away += diff / d * (radius - d) / radius
	if away == Vector2.ZERO:
		return vel
	return vel + away.limit_length(1.0) * SPACING_SPEED
