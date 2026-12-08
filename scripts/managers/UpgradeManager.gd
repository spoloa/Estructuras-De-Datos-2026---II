extends Node
## XP del jugador y árbol de mejoras (NaryTree) de la partida en curso.

signal xp_changed(new_xp: int)
signal upgrade_purchased(data: UpgradeData)

const OPEN_ACTION: String = "open_upgrades"
const OPEN_KEY: Key = KEY_F

enum Status { OWNED, AVAILABLE, NO_XP, LOCKED }

## XP actual del jugador.
var xp: int = 0
## MULTIPLICADOR DE XP (para el evento "Conocimiento Doble")
var xp_multiplier: float = 1.0 
## Árbol de mejoras (raíz -> categorías -> objeto base -> niveles 2 a 5).
var tree: NaryTree

var _purchased: Dictionary = {}
var _base_nodes: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_open_action()
	tree = UpgradeCatalog.build_tree()
	for node in tree.preorder():
		var data: UpgradeData = node.value
		if data.level == 1:
			_base_nodes[data.item_key] = node
	# Un Player nuevo en la escena = partida nueva (al jugar o al "Reintentar"): se descarta la XP
	# y las mejoras de la anterior sin depender de GameFlow, EndScreen o PauseMenu.
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is Player:
		reset()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(OPEN_ACTION):
		return
	var top: Control = ScreenManager.top_screen()
	if top is UpgradeScreen:
		ScreenManager.pop_screen()
	elif top == null and ScreenManager.pause_enabled and get_player() != null:
		ScreenManager.push_screen(UpgradeScreen.new())
	else:
		return
	get_viewport().set_input_as_handled()


## Empieza una partida nueva: sin mejoras compradas y, por defecto, la XP vuelve a 0
## (cada partida empieza de cero; Reintentar, volver al menú y cambiar de perfil también reinician).
func reset(keep_xp: bool = false) -> void:
	if not keep_xp:
		xp = 0
	xp_multiplier = 1.0 # <--- Nos aseguramos de reiniciar el multiplicador
	_purchased.clear()
	xp_changed.emit(xp)


## Suma XP (no permite números negativos). Aplica el multiplicador si está activo.
func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	# AQUÍ SE APLICA EL MULTIPLICADOR
	var final_amount: int = int(amount * xp_multiplier)
	xp += final_amount
	xp_changed.emit(xp)


## Un enemigo muerto suelta una cantidad al azar.
func drop_xp(source: Node2D, xp_min: int, xp_max: int) -> int:
	var base_amount: int = randi_range(mini(xp_min, xp_max), maxi(xp_min, xp_max))
	base_amount = roundi(base_amount * preload("res://scripts/player/CharacterPerks.gd").xp_drop_mult())   # Profe: doble XP
	# Calculamos el monto final para mostrarlo correctamente en el texto flotante
	var final_amount: int = int(base_amount * xp_multiplier)
	
	add_xp(base_amount) # add_xp se encarga de multiplicar internamente
	_spawn_popup(source, final_amount) # El popup muestra la cantidad con el multiplicador
	return final_amount


func get_player() -> Player:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("player") as Player


func item_node(item_key: String) -> NaryNode:
	return _base_nodes.get(item_key)


func is_owned(node: NaryNode) -> bool:
	var data: UpgradeData = node.value
	if data.level == 0:
		return true
	if data.level == 1:
		return _has_item(data)
	return _purchased.has(data.id)


func get_status(node: NaryNode) -> Status:
	if is_owned(node):
		return Status.OWNED
	var level: int = (node.value as UpgradeData).level
	if level <= 1 or node.parent == null or not is_owned(node.parent):
		return Status.LOCKED
	var data: UpgradeData = node.value
	return Status.AVAILABLE if xp >= data.cost else Status.NO_XP


func can_buy(node: NaryNode) -> bool:
	var data: UpgradeData = node.value
	return data.level >= 2 and get_status(node) == Status.AVAILABLE


func buy(node: NaryNode) -> bool:
	if not can_buy(node):
		return false
	var data: UpgradeData = node.value
	xp -= data.cost
	_purchased[data.id] = true
	xp_changed.emit(xp)
	upgrade_purchased.emit(data)
	return true


func level_of(item_key: String) -> int:
	var base: NaryNode = item_node(item_key)
	if base == null or not is_owned(base):
		return 0
	var best: int = 1
	for node in tree.preorder(base):
		var data: UpgradeData = node.value
		if _purchased.has(data.id):
			best = maxi(best, data.level)
	return best


func stat(item_key: String, stat_name: String, base: float) -> float:
	var value: float = base
	var start: NaryNode = item_node(item_key)
	if start == null:
		return value
	for node in tree.preorder(start):
		var data: UpgradeData = node.value
		if _purchased.has(data.id) and data.mods.has(stat_name):
			value += float(data.mods[stat_name])
	return value


func _has_item(data: UpgradeData) -> bool:
	var player: Player = get_player()
	if player == null:
		return false
	match data.kind:
		UpgradeData.Kind.WEAPON:
			for i in player.inventory.size():
				var w: WeaponData = player.inventory.get_at(i)
				if w != null and w.weapon_name == data.item_key:
					return true
		UpgradeData.Kind.CONSUMABLE:
			for c in player.consumables:
				if c.display_name == data.item_key:
					return true
		UpgradeData.Kind.ABILITY:
			return player.ability != null and player.ability.display_name == data.item_key
		UpgradeData.Kind.PLAYER:
			return true  # el personaje siempre se posee en nivel 1 (hay jugador: comprobado arriba)
	return false


func _spawn_popup(source: Node2D, amount: int) -> void:
	if source == null or not source.is_inside_tree():
		return
	var label := Label.new()
	label.text = "+%d XP" % amount
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.85, 0.68, 0.30))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.z_index = 100
	label.position = source.global_position + Vector2(-30, -60)
	source.get_tree().current_scene.add_child(label)
	var tween: Tween = label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 50.0, 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.9)
	tween.chain().tween_callback(label.queue_free)


func _ensure_open_action() -> void:
	if InputMap.has_action(OPEN_ACTION):
		return
	InputMap.add_action(OPEN_ACTION)
	var key := InputEventKey.new()
	key.physical_keycode = OPEN_KEY
	InputMap.action_add_event(OPEN_ACTION, key)

## Truco: Desbloquea todas las mejoras del árbol n-ario al nivel máximo.
func unlock_all_upgrades() -> void:
	for node in tree.preorder():
		var data: UpgradeData = node.value
		# Los niveles 2 a 5 son los que se compran en el árbol (el nivel 1 es la base)
		if data.level >= 2:
			_purchased[data.id] = true
	xp_changed.emit(xp) # Actualiza el HUD
	print("[TRUCO] Todos los items mejorados al máximo")
