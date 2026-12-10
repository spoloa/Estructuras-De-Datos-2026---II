class_name Player
extends CharacterBody2D
## Jugador: movimiento, vida, inventario de armas (DynamicArray), objetos usables y disparo hacia el mouse.

## Se emite cada vez que cambia la vida.
signal health_changed(current: int, maximum: int)
## Se emite al equipar o recoger un arma (slot = posición actual, total = armas en el inventario).
signal weapon_changed(weapon: WeaponData, slot: int, total: int)
## Se emite al recoger un objeto usable (ej. corazón).
signal consumable_added(data: ConsumableData)
## Se emite cuando se usa un objeto usable con éxito.
signal consumable_used(data: ConsumableData)
## Se emite cuando cambia la cantidad de unidades de un objeto (al recoger o al usar uno).
signal consumable_count_changed(data: ConsumableData, count: int)
## Se emite al cambiar el objeto seleccionado (tecla switch_item).
signal consumable_selected(data: ConsumableData)
## Se emite al conseguir una habilidad (por ejemplo, al recoger el dash del suelo).
signal ability_changed(data: AbilityData)
## Se emite cuando se usa la habilidad con éxito.
signal ability_used(data: AbilityData)
## Se emite cuando la vida llega a 0.
## Se emite cada vez que el jugador recibe daño (no al curarse). Rompe el combo del puntaje.
signal damaged(amount: int)
signal died

## Velocidad de movimiento en píxeles por segundo.
@export var speed: float = 300.0
## Multiplicador temporal de velocidad (1 = normal). Lo baja la granada aturdidora.
var speed_factor: float = 1.0
## Vida máxima base del personaje. La mejora "Mas vida" la sube a 10 (ver UpgradeCatalog.PLAYER).
## El valor efectivo se deriva del árbol de mejoras con _refresh_max_health().
@export var max_health: int = 5
## Escena del proyectil (Bullet.tscn).
@export var bullet_scene: PackedScene
## Armas con las que empieza el jugador (se cargan al inventario en _ready).
@export var starting_weapons: Array[WeaponData] = []
## Objetos con los que empieza el jugador (opcional).
@export var starting_consumables: Array[ConsumableData] = []
## Habilidad con la que empieza el jugador (opcional, por ejemplo Dash.tres; sirve para probar).
@export var starting_ability: AbilityData

var health: int
var weapon: WeaponData  # arma equipada actualmente
## Inventario de armas: arreglo dinámico propio (ver DynamicArray.gd).
var inventory: DynamicArray = DynamicArray.new()
# --- SISTEMA DE TRUCOS (GTA STYLE) ---
var is_invincible: bool = false
var _cheat_buffer: String = ""
const CHEAT_CODE: String = "polohp"
const CHEAT_BOSS: String = "tanqeta"
const CHEAT_MAX: String = "op"
## Truco: salta la fase de los agentes y pelea directo con la tanqueta.
const CHEAT_TANK: String = "tanqueta"
## Truco: desbloquea todos los personajes.
const CHEAT_UNLOCK: String = "volamos"
# -------------------------------------
## Objetos usables que lleva el jugador (ej. corazón con cooldown).
var consumables: Array[ConsumableData] = []
## Máximo de unidades que se pueden llevar de cada objeto (corazón, bomba).
const MAX_CONSUMABLE_STACK: int = 9
## Unidades que tienes de cada objeto: {ConsumableData: cantidad}. Un objeto se queda en
## `consumables` aunque llegue a 0 (así sigues teniéndolo "descubierto" y sus mejoras cuentan).
var _consumable_counts: Dictionary = {}
## Posición del objeto seleccionado dentro de consumables.
var _selected_item: int = 0

var _slot: int = 0          # posición del arma equipada dentro del inventario
var _cooldown: float = 0.0  # segundos que faltan para poder volver a disparar (del arma equipada)
## Cuándo (ms) estará lista cada arma que NO está equipada. Cada arma lleva su propio cooldown:
## al cambiar de arma, la nueva dispara al instante (no hereda la espera del arma anterior).
var _weapon_cooldowns: Dictionary = {}
var _reload_ui: ReloadIndicator
## Segundos que le faltan a cada objeto usable para poder usarse otra vez.
var _item_cooldowns: Dictionary = {}

## Habilidad que tiene el jugador (null = ninguna). Se usa con la acción "dash" (Shift izquierdo).
var ability: AbilityData = null
## Segundos que le faltan a la habilidad para poder usarse otra vez.
var _ability_cooldown: float = 0.0

## Segundos de invencibilidad total que quedan tras recibir daño (mejora "Piel dura").
## Mientras sea mayor que 0, take_damage no resta vida. Se decrementa en _physics_process.
var _hurt_iframes_left: float = 0.0

## Efecto de cámara lenta de la Plantita (null si no está activa).
var _plant_effect: Node = null
const PLANT_EFFECT := preload("res://scripts/items/PlantaEffect.gd")
const PERKS := preload("res://scripts/player/CharacterPerks.gd")
## Personaje activo (id de Skins.gd). Define su habilidad inicial y sus ventajas (CharacterPerks).
var character_id: String = ""
## Escudo de caneca (Primera Línea): balas que aún no le hacen daño en esta sala.
const SHIELD_MAX: int = 4
## Balas que Primera Línea todavía puede ignorar en esta sala (0 para los demás personajes).
var shield_charges: int = 0

## Nombre de la acción de teclado de la habilidad.
const ABILITY_ACTION: String = "dash"
## Opacidad del jugador mientras hace el dash.
const DASH_ALPHA: float = 0.45
## Segundos que le faltan al dash actual (0 = no está haciendo dash).
var _dash_time_left: float = 0.0
var _dash_velocity: Vector2 = Vector2.ZERO
var _dash_invulnerable: bool = false
## true durante el dash "Bomba de humo" (nivel 3): atraviesa balas y enemigos.
var _dash_phasing: bool = false
var _saved_collision_layer: int = 1
var _trail_timer: float = 0.0
## Cada cuántos segundos deja una nube de humo mientras hace el dash de humo.
const SMOKE_TRAIL_INTERVAL: float = 0.035
## Opacidad del jugador mientras es humo.
const SMOKE_ALPHA: float = 0.25

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	add_to_group("player")  # para que los drops sepan qué armas y habilidades ya tienes
	_ensure_ability_action()
	# La vida máxima sale del árbol de mejoras: 5 de base, 10 con la mejora "Mas vida".
	# (Al añadir un Player a la escena, UpgradeManager.reset() borra las compras, así que al
	# iniciar la stat devuelve 5, que es lo correcto para una partida nueva.)
	_refresh_max_health()
	_refresh_speed()
	health = max_health
	# Refresca el máximo y la velocidad si se compran mejoras a mitad de partida.
	UpgradeManager.upgrade_purchased.connect(_on_upgrade_purchased)
	for w in starting_weapons:
		inventory.add(w)
	equip_weapon(0)
	for c in starting_consumables:
		add_consumable(c)
	if starting_ability != null:
		add_ability(starting_ability)
	_apply_character()
	_reload_ui = ReloadIndicator.new()
	add_child(_reload_ui)
	_reload_ui.position = Vector2(0, -70)
	# Avisa al HUD de la vida inicial y su máximo (dibuja la barra correctamente).
	health_changed.emit(health, max_health)


## Aplica al personaje elegido su habilidad inicial y deja anotadas sus ventajas (CharacterPerks).
## El Parcero y La Parcera no llevan ninguna. Las ventajas de Medicina, Hacker y Profe son pasivas.
func _apply_character() -> void:
	character_id = preload("res://scripts/player/Skins.gd").selected_id()
	PERKS.current = character_id
	ItemDrop.reset_chances()   # recalcula la probabilidad de corazones (Medicina)
	_set_bomb_look(character_id == "capucho")
	match character_id:
		"primera_linea":
			# Escudo de caneca (pasivo): las primeras 4 balas de cada sala no le hacen daño.
			shield_charges = SHIELD_MAX


## El Capucho ve sus bombas como molotovs (el ícono del objeto compartido se cambia y se restaura).
static var _bomb_icon_original: Texture2D = null
func _set_bomb_look(molotov: bool) -> void:
	var bomb: ConsumableData = ItemDrop.DROP_BOMB
	if _bomb_icon_original == null:
		_bomb_icon_original = bomb.icon
	bomb.icon = ItemDrop.ABILITY_MOLOTOV.icon if molotov else _bomb_icon_original
	bomb._icon_cache = null   # fuerza a recalcular el ícono recortado


## Disparos por segundo del arma con sus mejoras (y la puntería de La Parcera con la pistola).
func _fire_rate_of(w: WeaponData) -> float:
	return UpgradeManager.stat(w.weapon_name, "fire_rate", w.fire_rate) * PERKS.pistol_rate_mult(w.weapon_name)


## Recalcula la vida máxima efectiva desde el árbol de mejoras del personaje (base 5).
func _refresh_max_health() -> void:
	max_health = roundi(UpgradeManager.stat("Personaje", "max_health", 5))


## Recalcula la velocidad efectiva desde el árbol de mejoras del personaje (base 300).
## La mejora "Pies ligeros" suma a move_speed. No toca speed_factor (chicle/aturdidora)
## ni el dash (usa _dash_velocity, independiente de speed).
func _refresh_speed() -> void:
	speed = UpgradeManager.stat("Personaje", "move_speed", 300.0)


## Al comprar una mejora del personaje, recalcula el máximo. Si subió, cura la diferencia
## (para que el corazón extra no quede vacío) y avisa al HUD.
func _on_upgrade_purchased(_data: UpgradeData) -> void:
	var previous: int = max_health
	_refresh_max_health()
	_refresh_speed()
	if max_health > previous:
		health = mini(max_health, health + (max_health - previous))
		health_changed.emit(health, max_health)


func _physics_process(delta: float) -> void:
	# Cámara lenta de la Plantita: el mundo va lento pero el jugador NO. Todo lo del jugador (movimiento,
	# recargas, animación) se compensa con "comp"; con el mundo normal comp vale 1 y no cambia nada.
	var comp: float = _world_comp()
	var d: float = delta * comp
	if _dash_time_left > 0.0:
		_dash_step(d)  # durante el dash no se controla el movimiento
	else:
		_move()
	# Solo el arma equipada reduce su tiempo de recarga
	if weapon != null:
		if not _weapon_cooldowns.has(weapon):
			_weapon_cooldowns[weapon] = 0.0
		if _weapon_cooldowns[weapon] > 0.0:
			_weapon_cooldowns[weapon] = maxf(0.0, _weapon_cooldowns[weapon] - d)
		_cooldown = _weapon_cooldowns[weapon]
	else:
		_cooldown = 0.0
		
	# --- Actualizar el indicador visual ---
	if _reload_ui != null:
		if weapon != null:
			var total_reload = 1.0 / maxf(0.05, _fire_rate_of(weapon))
			if total_reload > 1.0: # Solo mostrar en armas lentas (Sniper)
				_reload_ui.update_indicator(_cooldown, total_reload)
			else:
				_reload_ui.visible = false
		else:
			_reload_ui.visible = false
	_update_item_cooldowns(d)
	_ability_cooldown = maxf(0.0, _ability_cooldown - d)
	_hurt_iframes_left = maxf(0.0, _hurt_iframes_left - d)
	if sprite != null:
		sprite.speed_scale = comp
	if Input.is_action_pressed("shoot") and _cooldown <= 0.0:
		_shoot()


func _unhandled_input(event: InputEvent) -> void:
	# --- LÓGICA DEL TRUCO (POLOMARICON) ---
	if event is InputEventKey and event.pressed and not event.echo:
		var key_str = String.chr(event.unicode).to_lower()
		if key_str.length() > 0 and key_str >= "a" and key_str <= "z":
			_cheat_buffer += key_str
			if _cheat_buffer.length() > 20:
				_cheat_buffer = _cheat_buffer.substr(-20)
				
			if _cheat_buffer.ends_with(CHEAT_CODE):
				_activate_cheat()
				_cheat_buffer = ""
			elif _cheat_buffer.ends_with(CHEAT_BOSS): # <--- NUEVO
				_jump_to_boss()
				_cheat_buffer = ""
			elif _cheat_buffer.ends_with(CHEAT_TANK):
				_jump_to_tank_phase()
				_cheat_buffer = ""
			elif _cheat_buffer.ends_with(CHEAT_UNLOCK):
				_unlock_all_characters()
				_cheat_buffer = ""
			elif _cheat_buffer.ends_with(CHEAT_MAX): # <--- NUEVO
				_max_out_all_upgrades()
				_cheat_buffer = ""
	# --------------------------------------

	if event.is_action_pressed("switch_weapon"):
		equip_weapon(_next_distinct_slot())
	elif event.is_action_pressed("switch_item"):
		select_next_consumable()
	elif event.is_action_pressed("use_item"):
		use_selected_consumable()
	elif event.is_action_pressed(ABILITY_ACTION):
		use_ability()

## Recupera vida sin pasar del máximo. Lo usarán ítems como el corazón.
func heal(amount: int) -> void:
	if health <= 0:
		return # Un jugador muerto no se cura

	health = mini(max_health, health + amount)
	health_changed.emit(health, max_health)

## Agrega un arma al inventario (por ejemplo, al recogerla del suelo).
func add_weapon(new_weapon: WeaponData) -> void:
	inventory.add(new_weapon)
	weapon_changed.emit(weapon, _slot, inventory.size())


## Agrega unidades de un objeto usable (por ejemplo, al recogerlo del suelo). Las unidades
## se apilan: 3 corazones son una sola entrada con cantidad 3.
## Devuelve false si no se pudo (objeto nulo o ya llevas el máximo), para que el ítem siga en el suelo.
func add_consumable(data: ConsumableData, amount: int = 1) -> bool:
	if data == null or amount <= 0:
		return false
	var current: int = get_consumable_count(data)
	if current >= MAX_CONSUMABLE_STACK:
		return false
	if not consumables.has(data):
		consumables.append(data)
		if not _item_cooldowns.has(data):
			_item_cooldowns[data] = 0.0  # si ya lo tuvo antes, conserva su recarga (no se salta el cooldown)
		if consumables.size() == 1:
			_selected_item = 0
			consumable_selected.emit(data)
	_consumable_counts[data] = mini(MAX_CONSUMABLE_STACK, current + amount)
	consumable_added.emit(data)
	consumable_count_changed.emit(data, _consumable_counts[data])
	return true


## Cuántas unidades tienes de un objeto (0 si no lo tienes).
func get_consumable_count(data: ConsumableData) -> int:
	return _consumable_counts.get(data, 0)


## Cambia al siguiente objeto usable del inventario.
func select_next_consumable() -> void:
	if consumables.size() < 2:
		return
	_selected_item = (_selected_item + 1) % consumables.size()
	consumable_selected.emit(consumables[_selected_item])


## Objeto usable seleccionado (null si no hay ninguno).
func get_selected_consumable() -> ConsumableData:
	if consumables.is_empty():
		return null
	return consumables[clampi(_selected_item, 0, consumables.size() - 1)]


## Usa el objeto seleccionado. Devuelve true si se usó.
func use_selected_consumable() -> bool:
	var data := get_selected_consumable()
	return data != null and use_consumable(data)


## Intenta usar un objeto. Devuelve true si se usó.
## Su cooldown es propio: no afecta al cooldown de disparo de las armas.
func use_consumable(data: ConsumableData) -> bool:
	if health <= 0 or not consumables.has(data) or get_consumable_count(data) <= 0:
		return false  # sin unidades no se puede usar
	if get_item_cooldown_left(data) > 0.0:
		return false  # todavía en cooldown
	match data.effect:
		ConsumableData.Effect.HEAL:
			if health >= max_health:
				return false  # vida llena: no gasta el cooldown
			heal(roundi(UpgradeManager.stat(data.display_name, "heal_amount", data.heal_amount)))
			AudioManager.play("heal", -2.0)
		ConsumableData.Effect.BOMB:
			if not _throw_bomb(data):
				return false
		ConsumableData.Effect.FLAME_VOMIT:
			if not _spew_flames(data):
				return false
	_consumable_counts[data] = get_consumable_count(data) - 1  # gasta una unidad
	_item_cooldowns[data] = get_item_cooldown(data)
	consumable_count_changed.emit(data, _consumable_counts[data])
	consumable_used.emit(data)
	return true


## Cooldown total del objeto con las mejoras compradas (mínimo 1 segundo).
func get_item_cooldown(data: ConsumableData) -> float:
	return maxf(1.0, UpgradeManager.stat(data.display_name, "cooldown", data.cooldown))


## Segundos restantes de cooldown de un objeto (útil para el HUD).
func get_item_cooldown_left(data: ConsumableData) -> float:
	return _item_cooldowns.get(data, 0.0)


## Consigue una habilidad (la reemplaza si ya tenías otra distinta).
func add_ability(data: AbilityData) -> void:
	if data == null or ability == data:
		return
	ability = data
	_ability_cooldown = 0.0
	ability_changed.emit(data)


## Usa la habilidad (Shift izquierdo). Devuelve true si se usó.
## Su cooldown es propio: no afecta a las armas ni a los objetos.
func use_ability() -> bool:
	if ability == null or health <= 0 or _ability_cooldown > 0.0:
		return false
	match ability.kind:
		AbilityData.Kind.DASH:
			if not _start_dash(ability):
				return false
		AbilityData.Kind.SLOW:
			_start_plantita(ability)
	_ability_cooldown = get_ability_cooldown()
	ability_used.emit(ability)
	return true


## Cooldown total de la habilidad con las mejoras compradas (mínimo medio segundo).
func get_ability_cooldown() -> float:
	if ability == null:
		return 0.0
	return maxf(0.5, UpgradeManager.stat(ability.display_name, "cooldown", ability.cooldown))


## Plantita: cámara lenta para todo el mundo (menos el jugador) con tinte verde.
## Si ya estaba activa, solo reinicia el tiempo.
func _start_plantita(data: AbilityData) -> void:
	var duration: float = maxf(1.0, UpgradeManager.stat(data.display_name, "slow_duration", data.slow_duration))
	var factor: float = clampf(UpgradeManager.stat(data.display_name, "slow_factor", data.slow_factor), 0.1, 0.9)
	# "Fumada gruesa" (nivel 3): nube de humo con daño por segundo. Sin la mejora, smoke_damage vale 0.
	var smoke_damage: float = UpgradeManager.stat(data.display_name, "smoke_damage", 0.0)
	var smoke_radius: float = UpgradeManager.stat(data.display_name, "smoke_radius", 230.0)
	if _plant_effect != null and is_instance_valid(_plant_effect):
		_plant_effect.refresh(duration, factor)
		return
	_plant_effect = PLANT_EFFECT.new()
	_plant_effect.setup(duration, factor, self, smoke_damage, smoke_radius)
	get_tree().current_scene.add_child(_plant_effect)
	ComboPopup.spawn(get_tree().current_scene, global_position + Vector2(0, -60), "¡PLANTITA!", Color(0.45, 1.0, 0.5), 28)


## true mientras la cámara lenta de la Plantita está activa.
func is_plantita_active() -> bool:
	return _plant_effect != null and is_instance_valid(_plant_effect)


## Segundos restantes de cooldown de la habilidad (útil para el HUD).
func get_ability_cooldown_left() -> float:
	return _ability_cooldown


## Crea la acción de teclado de la habilidad (Shift izquierdo) si no existe en el Input Map.
## Así funciona sin tocar project.godot; si ya la creaste a mano, se respeta la tuya.
func _ensure_ability_action() -> void:
	if InputMap.has_action(ABILITY_ACTION):
		return
	InputMap.add_action(ABILITY_ACTION)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SHIFT
	key.location = KEY_LOCATION_LEFT  # solo el Shift izquierdo
	InputMap.action_add_event(ABILITY_ACTION, key)

func _update_item_cooldowns(delta: float) -> void:
	for data in _item_cooldowns.keys():
		_item_cooldowns[data] = maxf(0.0, _item_cooldowns[data] - delta)

## Siguiente posición con un arma distinta a la equipada (las recompensas repetidas no se recorren dos veces).
func _next_distinct_slot() -> int:
	var total: int = maxi(1, inventory.size())
	for step in range(1, total + 1):
		var s: int = (_slot + step) % total
		if inventory.get_at(s) != weapon:
			return s
	return _slot


## Equipa el arma que está en la posición slot del inventario.
func equip_weapon(slot: int) -> void:
	if inventory.is_empty():
		return
		
	var new_weapon: WeaponData = inventory.get_at(slot)
	if new_weapon == weapon:
		return # Ya está equipada
		
	_slot = slot
	weapon = new_weapon
	
	# Magia: si cambiamos a un arma que estaba recargando, reiniciamos su cuenta al máximo.
	var max_reload: float = 1.0 / maxf(0.05, _fire_rate_of(weapon))
	if _weapon_cooldowns.has(weapon) and _weapon_cooldowns[weapon] > 0.0:
		_weapon_cooldowns[weapon] = max_reload
		
	_cooldown = _weapon_cooldowns.get(weapon, 0.0)
	weapon_changed.emit(weapon, _slot, inventory.size())


## Resta vida. Si llega a 0, el jugador muere.
## El 2º parámetro opcional mantiene la firma uniforme con el resto de
## receptores de daño; el jugador no usa pierce_shield.
func take_damage(amount: int, _pierce_shield: bool = false) -> void:
	if health <= 0:
		return
		
	# --- ESCUDO DEL TRUCO ---
	if is_invincible:
		# Efecto visual para que sepas que el daño rebotó
		if sprite != null:
			sprite.modulate = Color(0.5, 1.0, 0.5) # Se pone verde un instante
			var tween = create_tween()
			tween.tween_property(sprite, "modulate", Color.WHITE, 0.2)
		return
	# -------------------------

	if _dash_invulnerable and _dash_time_left > 0.0:
		return  # el dash esquiva el daño mientras dura

	# Invencibilidad total tras recibir daño (mejora "Piel dura"): mientras dura, el daño no entra.
	if _hurt_iframes_left > 0.0:
		return

	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	damaged.emit(amount)
	GameFeel.player_hurt(sprite)  # el parpadeo ya sirve de aviso visual de los i-frames
	# Arranca los i-frames si el personaje tiene la mejora y sigue vivo.
	var iframes: float = UpgradeManager.stat("Personaje", "hurt_iframes", 0.0)
	if iframes > 0.0 and health > 0:
		_hurt_iframes_left = iframes
	if health == 0:
		died.emit()
		set_physics_process(false)

## Cuánto hay que compensar al jugador para que no le afecte la cámara lenta (1 = mundo normal).
func _world_comp() -> float:
	return 1.0 / maxf(GameFeel.world_speed, 0.05)


func _move() -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed * speed_factor * _world_comp()
	move_and_slide()
	_update_animation(direction)

func _update_animation(direction: Vector2) -> void:
	if sprite == null:
		return
	var anim := "walk" if direction != Vector2.ZERO else "idle"
	if sprite.animation != anim:
		sprite.play(anim)
	# Mira hacia donde apunta el mouse, que es donde dispara
	sprite.flip_h = get_global_mouse_position().x < global_position.x

## Lanza la bomba hacia el mouse (llega hasta donde esté el mouse, en toda la pantalla). Devuelve true si se lanzó.
func _throw_bomb(data: ConsumableData) -> bool:
	if data.bomb_scene == null:
		push_warning("Player: el objeto '%s' es bomba pero no tiene bomb_scene" % data.display_name)
		return false
	var to_mouse: Vector2 = get_global_mouse_position() - global_position
	var target: Vector2 = global_position + to_mouse
	if character_id == "capucho":
		# El Capucho convierte sus bombas en Molotovs: la botella deja un charco de fuego en el suelo.
		# Las mejoras de la Bomba (daño y radio) escalan el fuego.
		var fire: AbilityData = ItemDrop.ABILITY_MOLOTOV
		var dmg_k: float = UpgradeManager.stat(data.display_name, "damage", data.damage) / maxf(1.0, float(data.damage))
		# Mismo alcance (hasta el mouse), velocidad, radio y daño que la bomba, con sus mismas mejoras;
		# la diferencia es el fuego que queda ardiendo en el suelo.
		var blast_r: float = UpgradeManager.stat(data.display_name, "blast_radius", data.blast_radius)
		Molotov.throw(get_tree().current_scene, global_position, target, self, blast_r, fire.fire_duration, roundi(fire.fire_damage * dmg_k), roundi(fire.fire_burn * dmg_k), data.throw_speed, roundi(UpgradeManager.stat(data.display_name, "damage", data.damage)))
		if sprite != null:
			GameFeel.flash(sprite, Color(1.5, 1.0, 0.7), 0.15)
		return true
	var bomb: Bomb = data.bomb_scene.instantiate()
	get_tree().current_scene.add_child(bomb)
	bomb.global_position = global_position
	var bomb_damage: int = roundi(UpgradeManager.stat(data.display_name, "damage", data.damage))
	var bomb_radius: float = UpgradeManager.stat(data.display_name, "blast_radius", data.blast_radius)
	bomb.setup(target, data.throw_speed, bomb_damage, bomb_radius, self)
	return true


## Vomita un cono de fuego hacia el mouse (Cachaza): daña y prende a los enemigos y, a cambio,
## te nubla la vista medio segundo. Devuelve true si se ejecutó (si no, no gasta cooldown/unidad).
func _spew_flames(data: ConsumableData) -> bool:
	var to_mouse: Vector2 = get_global_mouse_position() - global_position
	var aim: Vector2 = Vector2.RIGHT if to_mouse == Vector2.ZERO else to_mouse.normalized()

	var flame_damage: int = roundi(UpgradeManager.stat(data.display_name, "flame_damage", data.flame_damage))
	var flame_radius: float = UpgradeManager.stat(data.display_name, "flame_radius", data.flame_radius)
	var flame_range: float = UpgradeManager.stat(data.display_name, "flame_range", data.flame_range)
	var flame_burn: int = roundi(UpgradeManager.stat(data.display_name, "flame_burn", data.flame_burn))
	var flame_burn_interval: float = UpgradeManager.stat(data.display_name, "flame_burn_interval", data.flame_burn_interval)
	var flame_burn_duration: float = UpgradeManager.stat(data.display_name, "flame_burn_duration", data.flame_burn_duration)
	var flame_duration: float = UpgradeManager.stat(data.display_name, "flame_duration", data.flame_duration)
	var blind_time: float = maxf(0.0, UpgradeManager.stat(data.display_name, "blind_time", data.blind_time))

	FlameArea.spawn(get_tree().current_scene, global_position, aim, flame_damage, flame_radius, flame_range, flame_duration, flame_burn, flame_burn_interval, flame_burn_duration, self)
	BlindOverlay.spawn(self, blind_time)

	# Retroceso/tinte cálido breve del sprite (sin tocar la skin ni la animación).
	if sprite != null:
		GameFeel.flash(sprite, Color(1.6, 1.0, 0.6), 0.18)
	return true


## Primera Línea: recarga las 4 balas del escudo (la llama CampusRun al empezar cada sala).
func refill_shield() -> void:
	if character_id != "primera_linea":
		return
	shield_charges = SHIELD_MAX


## Primera Línea: ¿esta bala enemiga se absorbe sin daño? Da igual desde dónde llegue.
## Devuelve true y gasta una carga; con el dash, los i-frames o sin cargas devuelve false (flujo normal).
func absorb_bullet() -> bool:
	if shield_charges <= 0 or health <= 0 or is_invincible:
		return false
	if _dash_invulnerable and _dash_time_left > 0.0:
		return false
	if _hurt_iframes_left > 0.0:
		return false
	shield_charges -= 1
	GameFeel.burst(global_position, Color(0.85, 0.9, 1.0), 8, 160.0, 2.5)
	AudioManager.play("click", -6.0, 0.2, 1.6)
	if sprite != null:
		GameFeel.flash(sprite, Color(0.8, 0.9, 1.6), 0.15)
	var text: String = "¡BLOQUEADA! (%d)" % shield_charges if shield_charges > 0 else "¡ESCUDO ROTO!"
	ComboPopup.spawn(get_tree().current_scene, global_position + Vector2(0, -60), text, Color(0.8, 0.88, 1.0), 22)
	return true


## Impulso rápido (dash) en la dirección en que te mueves; si estás quieto, hacia el mouse.
func _start_dash(data: AbilityData) -> bool:
	if _dash_time_left > 0.0:
		return false  # ya está en un dash
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir == Vector2.ZERO:
		dir = (get_global_mouse_position() - global_position).normalized()
	if dir == Vector2.ZERO:
		return false
	var duration: float = maxf(data.dash_duration, 0.01)
	var distance: float = UpgradeManager.stat(data.display_name, "dash_distance", data.dash_distance)
	_dash_velocity = dir.normalized() * (distance / duration)
	_dash_time_left = duration
	_dash_invulnerable = data.dash_invulnerable
	# Mejora nivel 3 ("Bomba de humo"): durante el impulso te vuelves humo. Se pone la capa de
	# colisión en 0: las balas, los enemigos y las zonas de peligro dejan de "verte" y te atraviesan.
	_dash_phasing = UpgradeManager.stat(data.display_name, "dash_phase", 0.0) > 0.0
	if _dash_phasing:
		_dash_invulnerable = true
		_saved_collision_layer = collision_layer
		collision_layer = 0
		_trail_timer = 0.0
		SmokePuff.spawn(get_tree().current_scene, global_position, 1.2)
		AudioManager.play("smoke", -3.0, 0.05)
	else:
		AudioManager.play("dash", -4.0, 0.06)
	if sprite != null:
		sprite.modulate.a = SMOKE_ALPHA if _dash_phasing else DASH_ALPHA
	return true


## Avanza el dash un frame. Al terminar, el jugador vuelve a ser controlable.
func _dash_step(delta: float) -> void:
	_dash_time_left -= delta
	velocity = _dash_velocity * _world_comp()
	move_and_slide()
	if _dash_phasing:
		_trail_timer -= delta
		if _trail_timer <= 0.0:
			_trail_timer = SMOKE_TRAIL_INTERVAL
			SmokePuff.spawn(get_tree().current_scene, global_position, 0.8)
	if _dash_time_left <= 0.0:
		_dash_time_left = 0.0
		_dash_invulnerable = false
		velocity = Vector2.ZERO
		if _dash_phasing:
			_dash_phasing = false
			collision_layer = _saved_collision_layer  # vuelve a ser sólido
			SmokePuff.spawn(get_tree().current_scene, global_position, 1.0)
		if sprite != null:
			sprite.modulate.a = 1.0


## Ataca según los datos del arma equipada (disparo o golpe cuerpo a cuerpo).
func _shoot() -> void:
	if weapon == null:
		return
	var reload_time: float = 1.0 / maxf(0.05, _fire_rate_of(weapon))
	_weapon_cooldowns[weapon] = reload_time
	_cooldown = reload_time
	
	if weapon.attack_type == WeaponData.AttackType.MELEE:
		AudioManager.play("swing", -2.0, 0.1)
		_melee_attack()
	else:
		AudioManager.play(weapon.shoot_sound, weapon.shoot_volume_db, 0.06)
		_fire_projectiles()


## Dispara balas (pistola, escopeta) o un cohete (bazuca).
func _fire_projectiles() -> void:
	if weapon.rocket_scene == null and bullet_scene == null:
		return
	var base_dir := (get_global_mouse_position() - global_position).normalized()
	# Estadísticas con las mejoras compradas (ver UpgradeManager.stat).
	var key: String = weapon.weapon_name
	var pellets: int = maxi(1, roundi(UpgradeManager.stat(key, "bullets_per_shot", weapon.bullets_per_shot)))
	var damage: int = roundi(UpgradeManager.stat(key, "damage", weapon.damage)) + PERKS.pistol_bonus_damage(key)
	var blast: float = UpgradeManager.stat(key, "blast_radius", weapon.blast_radius)
	var pierce: int = roundi(UpgradeManager.stat(key, "pierce", 0.0))  # enemigos que atraviesa cada bala
	var pierce_shield: bool = UpgradeManager.stat(key, "pierce_shield", 0.0) > 0.0 # <--- NUEVA LÍNEA
	
	# Hacker: balas y cohetes más rápidos; la vida baja en la misma proporción para que el ALCANCE no cambie.
	var speed_mult: float = PERKS.bullet_speed_mult()
	var shot_speed: float = weapon.bullet_speed * speed_mult
	var shot_life: float = weapon.bullet_lifetime / speed_mult

	for i in pellets:
		var angle := deg_to_rad(randf_range(-weapon.spread_degrees, weapon.spread_degrees))
		var dir := base_dir.rotated(angle)
		if weapon.rocket_scene != null:
			var rocket: Rocket = weapon.rocket_scene.instantiate()
			get_tree().current_scene.add_child(rocket)
			rocket.global_position = global_position
			rocket.setup(dir, shot_speed, damage, shot_life, self, blast)
		else:
			var bullet: Bullet = bullet_scene.instantiate()
			get_tree().current_scene.add_child(bullet)
			bullet.global_position = global_position
			bullet.setup(dir, shot_speed, damage, shot_life, self)
			bullet.pierce_left = pierce
			bullet.pierce_shield = pierce_shield


## Golpe cuerpo a cuerpo: daña a todo lo que esté dentro del alcance y del arco hacia el mouse.
func _melee_attack() -> void:
	var aim := (get_global_mouse_position() - global_position).normalized()
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	var melee_range: float = UpgradeManager.stat(weapon.weapon_name, "melee_range", weapon.melee_range)
	var melee_damage: int = roundi(UpgradeManager.stat(weapon.weapon_name, "damage", weapon.damage))

	# Efecto visual del golpe.
	var swing := MeleeSwing.new()
	add_child(swing)
	swing.play(aim, melee_range, weapon.melee_arc_degrees)

	# Todo lo que toque el círculo de alcance...
	var shape := CircleShape2D.new()
	shape.radius = melee_range
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, global_position)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hits: Array[Dictionary] = get_world_2d().direct_space_state.intersect_shape(query, 64)

	# ...y que además esté dentro del arco, recibe el daño (una sola vez por cuerpo).
	var half_arc: float = deg_to_rad(weapon.melee_arc_degrees) / 2.0
	var already_hit: Dictionary = {}
	for hit in hits:
		var target: Object = hit.collider
		if target == self or target is Player or already_hit.has(target):
			continue
		already_hit[target] = true
		if not target.has_method("take_damage"):
			continue
		var to_target: Vector2 = (target as Node2D).global_position - global_position
		if to_target == Vector2.ZERO or absf(aim.angle_to(to_target)) <= half_arc:
			target.take_damage(melee_damage)
			# Daño por el tiempo del Machete: sangrado (rojo) de base/nivel 2 que el
			# "Machete oxidado" (nivel 3) convierte en veneno/infección (verde), que los
			# niveles 4 ("Filo serrado") y 5 ("Veneno de barrio") siguen reforzando.
			# Para cualquier otra arma, poison y bleed valen 0 y no pasa nada.
			if is_instance_valid(target as Node):
				var poison: int = roundi(UpgradeManager.stat(weapon.weapon_name, "poison", 0.0))
				if poison > 0:
					# El veneno prevalece sobre el sangrado (es la cúspide del DoT).
					var poison_duration: float = UpgradeManager.stat(weapon.weapon_name, "poison_duration", 3.0)
					var poison_interval: float = UpgradeManager.stat(weapon.weapon_name, "poison_interval", 0.5)
					PoisonEffect.apply(target as Node, poison, poison_interval, poison_duration, PoisonEffect.POISON_TINT, PoisonEffect.POISON_LABEL)
				else:
					# Sin veneno: si el arma sangra (Machete), deja un DoT rojo.
					var bleed: int = roundi(UpgradeManager.stat(weapon.weapon_name, "bleed", weapon.bleed))
					var bleed_duration: float = UpgradeManager.stat(weapon.weapon_name, "bleed_duration", weapon.bleed_duration)
					if bleed > 0 and bleed_duration > 0.0:
						var bleed_interval: float = UpgradeManager.stat(weapon.weapon_name, "bleed_interval", weapon.bleed_interval)
						PoisonEffect.apply(target as Node, bleed, bleed_interval, bleed_duration, PoisonEffect.BLEED_TINT, "¡SANGRADO!")

## Activa o desactiva el modo inmortal.
func _activate_cheat() -> void:
	is_invincible = not is_invincible
	var mensaje = "¡MODO DIOS ACTIVADO!" if is_invincible else "MODO DIOS DESACTIVADO"
	var color = Color.GOLD if is_invincible else Color.RED
	
	# Usamos tu clase ComboPopup para que salga el texto flotante bonito
	ComboPopup.spawn(get_tree().current_scene, global_position + Vector2(0, -60), mensaje, color, 34)
	AudioManager.play("combo", 0.0, 0.0, 1.5) # Un sonidito para confirmar
	print("[TRUCO] ", mensaje)

func _jump_to_boss() -> void:
	var run: Node = get_tree().get_first_node_in_group("campus_run")
	if run != null and run.has_method("grant_all_snacks"):
		run.grant_all_snacks()
	var wm = get_tree().get_first_node_in_group("wave_manager")
	if wm != null and wm.has_method("skip_to_boss_wave"):
		wm.skip_to_boss_wave()
		# Avisamos en pantalla
		ComboPopup.spawn(get_tree().current_scene, global_position + Vector2(0, -60), "¡SALTANDO AL JEFE!", Color.CYAN, 30)
		AudioManager.play("combo", 0.0, 0.0, 1.5)
		print("[TRUCO] Tanqueta invocada")

## Truco "tanqueta": si el jefe ya salió, se salta a su fase 2 (sin agentes); si no, primero se salta a la
## oleada del jefe y en cuanto aparece la tanqueta se salta su fase de agentes.
func _jump_to_tank_phase() -> void:
	var run: Node = get_tree().get_first_node_in_group("campus_run")
	if run != null and run.has_method("grant_all_snacks"):
		run.grant_all_snacks()
	ComboPopup.spawn(get_tree().current_scene, global_position + Vector2(0, -60), "¡DIRECTO A LA TANQUETA!", Color.ORANGE, 30)
	AudioManager.play("combo", 0.0, 0.0, 1.5)
	var tank: TankBoss = get_tree().get_first_node_in_group("boss") as TankBoss
	if tank == null:
		var wm = get_tree().get_first_node_in_group("wave_manager")
		if wm != null and wm.has_method("skip_to_boss_wave"):
			wm.skip_to_boss_wave()
	# Espera (hasta 30 s) a que la tanqueta esté en escena y en su fase 1
	for i in 150:
		tank = get_tree().get_first_node_in_group("boss") as TankBoss
		if tank != null and tank.phase == 1 and tank.skip_to_phase_two():
			print("[TRUCO] Fase de agentes saltada")
			return
		if tank != null and tank.phase != 1:
			return
		await get_tree().create_timer(0.2, false).timeout
		if not is_inside_tree():
			return

## Truco "volamos": desbloquea todos los personajes (se guardan en el perfil, también para próximas partidas).
func _unlock_all_characters() -> void:
	var now: Array[String] = preload("res://scripts/player/SkinUnlocks.gd").unlock_all()
	var text: String = "¡PERSONAJES DESBLOQUEADOS!" if not now.is_empty() else "Ya tienes todos los personajes"
	ComboPopup.spawn(get_tree().current_scene, global_position + Vector2(0, -60), text, Color(0.6, 0.9, 1.0), 28)
	AudioManager.play("combo", 0.0, 0.0, 1.3)
	print("[TRUCO] Personajes desbloqueados: ", now)


## Truco: Da todas las armas, objetos, habilidad y mejoras al máximo.
func _max_out_all_upgrades() -> void:
	# 1. Dar todas las armas disponibles en el juego
	for w in ItemDrop.DROP_WEAPONS:
		if not inventory.contains(w):
			add_weapon(w)
			
	# 2. Dar habilidad y objetos
	add_ability(ItemDrop.DROP_DASH)
	# La Plantita aparece junto al jugador (sin desaparecer) para poder recogerla y probarla.
	ItemPickup.drop_ability.call_deferred(self, ItemDrop.DROP_PLANTITA, false)
	add_consumable(ItemDrop.DROP_BOMB, 9) # Da 9 bombas
	add_consumable(ItemDrop.DROP_CONSUMABLE, 9) # Da 9 corazones
	add_consumable(ItemDrop.DROP_CACHAZA, 9) # Da 9 cachazas
	
	# 3. Desbloquear el árbol de mejoras
	if UpgradeManager != null and UpgradeManager.has_method("unlock_all_upgrades"):
		UpgradeManager.unlock_all_upgrades()

	# 3b. Refrescar la vida máxima: unlock_all_upgrades() marca la mejora "Mas vida"
	# como comprada pero no emite upgrade_purchased, así que recalculamos el máximo
	# aquí y curamos al tope (es un truco que lleva todo al máximo).
	_refresh_max_health()
	_refresh_speed()
	health = max_health
	health_changed.emit(health, max_health)

	# 4. Avisar visualmente
	ComboPopup.spawn(get_tree().current_scene, global_position + Vector2(0, -60), "¡ITEMS Y MEJORAS MAX! (recoge la Plantita)", Color.MAGENTA, 30)
	AudioManager.play("victory", 0.0, 0.0)
	print("[TRUCO] Max items activado")
