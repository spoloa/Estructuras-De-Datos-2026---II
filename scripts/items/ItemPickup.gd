class_name ItemPickup
extends Area2D
## Ítem recolectable en el suelo. Se crea completo desde código (no necesita escena).
## Tipos:
##   CONSUMABLE -> objeto usable con cooldown (ej. corazón): va al inventario de consumibles.
##   WEAPON     -> arma: se agrega al inventario de armas (Player.add_weapon).
##   ABILITY    -> habilidad (ej. dash): se usa con Shift izquierdo (Player.add_ability).

enum Kind { CONSUMABLE, WEAPON, ABILITY }

## Se emite cuando el jugador recoge el ítem (justo antes de desaparecer).
signal picked_up(item: ItemPickup)

## Tipo de ítem.
@export var kind: Kind = Kind.CONSUMABLE
## Objeto que entrega (solo para CONSUMABLE).
@export var consumable: ConsumableData
## Arma que entrega (solo para WEAPON).
@export var weapon: WeaponData
## Habilidad que entrega (solo para ABILITY).
@export var ability: AbilityData
## Bandera auxiliar para otros usos. NOTA: para WEAPON ya NO permite recoger un arma repetida:
## la regla "una de cada arma como máximo" aplica siempre (ver _on_body_entered rama WEAPON).
@export var allow_duplicate: bool = false

## Ítems que hay en el suelo (o a punto de ponerse). Sirve para que no haya dos armas ni dos
## dash iguales regados: ItemDrop no suelta uno si ya hay otro, y al recoger uno se borran los demás.
static var _on_floor: Array = []

## Textura del arma en el suelo (ajusta la ruta a tu PNG).
const WEAPON_TEXTURE: Texture2D = preload("res://assets/items/escopeta.png")
## Radio de colisión del ítem en píxeles.
const RADIUS: float = 45.0
## Tamaño en el suelo de las armas (lado más grande, en píxeles).
const WEAPON_SIZE: float = 150.0
## Tamaño en el suelo de los objetos (corazón, bomba). Su imagen está recortada a su
## contenido, así que se ve más grande que el arma con el mismo número: por eso es menor.
## Si todavía se ven grandes, baja este número; si se ven chicos, súbelo.
const CONSUMABLE_SIZE: float = 65.0
## Multiplicador individual por arma en el suelo (1.0 = tamaño base de WEAPON_SIZE).
## Cambia la clave según la propiedad de nombre que tenga tu WeaponData (ej. "weapon_name", "name" o "id").
const WEAPON_SIZE_MULTIPLIERS: Dictionary = {
	"bate": 0.5,
	"bazuca": 0.9,
	"escopeta": 1.0,
}


## Segundos que parpadea una habilidad soltada antes de desaparecer.
const EXPIRE_SECONDS: float = 5.0
## Segundos después de soltarse durante los que no se puede recoger (para no volver a tomarla al instante).
const DROP_GRACE: float = 0.7
## Distancia a la que cae la habilidad soltada, en píxeles.
const DROP_DISTANCE: float = 110.0
var _expire_left: float = -1.0   # < 0 = no desaparece
var _blink: float = 0.0


## Suelta una habilidad cerca del jugador: parpadea EXPIRE_SECONDS y luego desaparece.
## Se puede volver a recoger (eso hace caer la que lleves en ese momento).
static func drop_ability(player: Player, data: AbilityData, expires: bool = true) -> void:
	if player == null or not player.is_inside_tree() or data == null:
		return
	var scene: Node = player.get_tree().current_scene
	if scene == null:
		return
	var item := ItemPickup.new()
	item.kind = Kind.ABILITY
	item.ability = data
	item._expire_left = EXPIRE_SECONDS if expires else -1.0   # expires=false: no parpadea ni desaparece (truco "op")
	item.monitoring = false   # no se puede recoger al instante (se reactiva en _ready)
	register(item)
	scene.add_child(item)
	# Primer lado libre (sin pared) alrededor del jugador, empezando por uno al azar.
	var start: float = randf() * TAU
	var spot: Vector2 = player.global_position + Vector2.DOWN * DROP_DISTANCE
	for i in 8:
		var dir: Vector2 = Vector2.from_angle(start + i * TAU / 8.0)
		if not player.test_move(player.global_transform, dir * DROP_DISTANCE):
			spot = player.global_position + dir * DROP_DISTANCE
			break
	item.global_position = spot
	item.get_tree().create_timer(DROP_GRACE, true, false, true).timeout.connect(func() -> void:
		if is_instance_valid(item):
			item.monitoring = true)


## Anota un ítem recién creado en la lista del suelo (lo llama ItemDrop).
static func register(item: ItemPickup) -> void:
	item._registered_frame = Engine.get_process_frames()
	_on_floor.append(item)


## true si ya hay en el suelo (o a punto de ponerse) un arma / habilidad igual a resource.
static func is_on_floor(item_kind: Kind, resource: Resource) -> bool:
	_on_floor = _on_floor.filter(func(i: Variant) -> bool: return is_instance_valid(i) and i.is_active())
	for other in _on_floor:
		if other.kind == item_kind and other.get_payload() == resource:
			return true
	return false


## Frame en que se creó (para no contar ítems que nunca llegaron a la escena).
var _registered_frame: int = -100


## El recurso que entrega según su tipo.
func get_payload() -> Resource:
	match kind:
		Kind.WEAPON:
			return weapon
		Kind.ABILITY:
			return ability
	return consumable


## true si está en la escena, o se creó hace un instante y está por entrar.
func is_active() -> bool:
	return is_inside_tree() or Engine.get_process_frames() - _registered_frame <= 2


func _exit_tree() -> void:
	_on_floor.erase(self)


## Sprite del ítem y estado "detrás del gas" (se tiñe y se dibuja sobre la nube para no perderse de vista).
var _sprite: Sprite2D
var _in_gas := false
var _gas_check := 0.0
const GAS_TINT := Color(0.55, 1.0, 0.45, 0.85)


func _process(delta: float) -> void:
	if _expire_left >= 0.0:
		# Habilidad soltada: parpadea cada vez más rápido y desaparece (tiempo REAL, aunque haya cámara lenta).
		var real: float = delta / maxf(Engine.time_scale, 0.001)
		_expire_left -= real
		if _expire_left <= 0.0:
			queue_free()
			return
		_blink += real * lerpf(3.0, 11.0, 1.0 - _expire_left / EXPIRE_SECONDS)
		if _sprite != null:
			_sprite.visible = fmod(_blink, 1.0) < 0.6
	_gas_check -= delta
	if _gas_check > 0.0 or _sprite == null:
		return
	_gas_check = 0.15
	var inside := false
	for cloud in get_tree().get_nodes_in_group("gas_cloud"):
		if cloud.has_method("contains_point") and cloud.contains_point(global_position):
			inside = true
			break
	if inside == _in_gas:
		return
	_in_gas = inside
	_sprite.modulate = GAS_TINT if inside else Color.WHITE
	z_index = 4 if inside else 0   # por encima del humo (z 3) pero con otro color: "está tras la nube"


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)

	var sprite := Sprite2D.new()
	match kind:
		Kind.CONSUMABLE:
			if consumable != null:
				sprite.texture = consumable.get_icon()
		Kind.ABILITY:
			if ability != null:
				sprite.texture = ability.get_icon()
		Kind.WEAPON:
			# Cada arma puede traer su propia imagen (WeaponData.icon).
			if weapon != null and weapon.icon != null:
				sprite.texture = weapon.icon
			else:
				sprite.texture = WEAPON_TEXTURE
	if sprite.texture != null:
		var target_size: float = WEAPON_SIZE if kind == Kind.WEAPON else CONSUMABLE_SIZE
		var tex_size: Vector2 = sprite.texture.get_size()
		var factor: float = target_size / maxf(tex_size.x, tex_size.y)
		if kind == Kind.WEAPON and weapon != null:
			factor *= _get_weapon_multiplier(weapon)
		sprite.scale = Vector2(factor, factor)
	add_child(sprite)
	_sprite = sprite

	body_entered.connect(_on_body_entered)


func _get_weapon_multiplier(w: WeaponData) -> float:
	for prop in ["weapon_name", "id", "name", "resource_name"]:
		var val: Variant = w.get(prop)
		if val != null and String(val) != "":
			var key := String(val).strip_edges().to_lower()
			if WEAPON_SIZE_MULTIPLIERS.has(key):
				return float(WEAPON_SIZE_MULTIPLIERS[key])
	return 1.0


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	if player == null:
		return  # solo el jugador recoge ítems

	match kind:
		Kind.CONSUMABLE:
			# Los objetos se apilan (3 corazones, 5 bombas). Si ya llevas el máximo se queda en el suelo.
			if consumable == null or not player.add_consumable(consumable):
				return
		Kind.WEAPON:
			# Una de cada arma como máximo: si el jugador ya la tiene, NUNCA se agrega (aunque
			# allow_duplicate sea true). El bloqueo por inventory.contains(weapon) aplica siempre.
			if weapon == null or player.inventory.contains(weapon):
				return  # no repetir armas (usa DynamicArray.contains)
			player.add_weapon(weapon)
			_remove_duplicates()
		Kind.ABILITY:
			if ability == null or player.ability == ability:
				return  # no repetir la misma habilidad
			# Solo se puede llevar UNA habilidad: la que ya tenías se cae al suelo y parpadea
			# EXPIRE_SECONDS segundos antes de desaparecer (tiempo para decidir cuál prefieres).
			var previous: AbilityData = player.ability
			player.add_ability(ability)
			_remove_duplicates()
			if previous != null:
				ItemPickup.drop_ability.call_deferred(player, previous)
	AudioManager.play("pickup")
	picked_up.emit(self)
	queue_free()


## Al recoger un arma o habilidad, borra del suelo las demás iguales para que no queden regadas.
func _remove_duplicates() -> void:
	for other in _on_floor:
		if other != self and is_instance_valid(other) and other.kind == kind and other.get_payload() == get_payload():
			other.queue_free()
