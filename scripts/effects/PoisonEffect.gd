class_name PoisonEffect
extends Node
## Infección por óxido del "Machete oxidado" (mejora nivel 3 del Machete).
##
## Se añade como HIJO del enemigo infectado y le resta vida cada cierto tiempo usando
## su propio take_damage(), de modo que la XP y los ítems se cuentan por el camino normal
## (una sola vez por muerte). Mientras dura, tiñe al enemigo de verde y al terminar le
## devuelve su color y se autodestruye.
##
## Uso:  PoisonEffect.apply(enemigo, daño_por_tic, intervalo, duración)
## Si el enemigo ya está infectado, REFRESCA la duración en vez de apilar otra infección.

## Color verdoso del veneno mientras la infección está activa.
const POISON_TINT: Color = Color(0.45, 1.0, 0.45)

var damage_per_tick: int = 1
var interval: float = 0.5
var duration: float = 3.0

var _tick_timer: float = 0.0
var _sprite: CanvasItem = null
var _saved_modulate: Color = Color.WHITE


## Infecta al objetivo. Si ya tiene una infección activa, le refresca duración y parámetros
## en lugar de añadir otra. Devuelve el componente usado (o null si el objetivo no es válido).
static func apply(target: Node, dmg: int, tick_interval: float, total_duration: float) -> PoisonEffect:
	if target == null or not is_instance_valid(target):
		return null
	if not target.has_method("take_damage"):
		return null
	# ¿Ya está infectado? -> refrescar en vez de apilar.
	for child in target.get_children():
		if child is PoisonEffect:
			var existing: PoisonEffect = child
			existing.refresh(dmg, tick_interval, total_duration)
			return existing
	var effect := PoisonEffect.new()
	effect.damage_per_tick = maxi(1, dmg)
	effect.interval = maxf(0.05, tick_interval)
	effect.duration = maxf(0.0, total_duration)
	target.add_child(effect)
	return effect


## Reinicia duración y parámetros de una infección ya activa (no la apila).
func refresh(dmg: int, tick_interval: float, total_duration: float) -> void:
	damage_per_tick = maxi(1, dmg)
	interval = maxf(0.05, tick_interval)
	duration = maxf(0.0, total_duration)
	_tick_timer = minf(_tick_timer, interval)


func _ready() -> void:
	_sprite = _find_sprite()
	if _sprite != null:
		_saved_modulate = _sprite.modulate
		_apply_tint()
	# Chispitas verdes y aviso visual al infectar.
	var owner_node: Node2D = get_parent() as Node2D
	if owner_node != null:
		GameFeel.burst(owner_node.global_position, POISON_TINT, 10, 150.0, 4.0)
		ComboPopup.spawn(owner_node.get_tree().current_scene, owner_node.global_position, "¡INFECTADO!", POISON_TINT, 20)


func _process(delta: float) -> void:
	var parent: Node = get_parent()
	if parent == null or not is_instance_valid(parent):
		queue_free()
		return

	duration -= delta
	if duration <= 0.0:
		_end()
		return

	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = interval
		if parent.has_method("take_damage"):
			parent.take_damage(damage_per_tick)
	# El tic pudo haber matado (y liberado) al enemigo: el mismo nodo se va con él,
	# pero reaplicamos el tinte por si GameFeel.flash lo cambió durante el golpe.
	if is_instance_valid(parent):
		_apply_tint()


## Mantiene el tinte verde del veneno sin pelear con GameFeel.flash (que usa el meta
## "rest_modulate" y deja su propio tween): solo lo refrescamos si no hay un flash en curso.
func _apply_tint() -> void:
	if _sprite == null or not is_instance_valid(_sprite):
		return
	if _sprite.has_meta("flash_tween"):
		var tw: Variant = _sprite.get_meta("flash_tween")
		if tw is Tween and (tw as Tween).is_valid():
			return  # hay un destello activo; no lo pisamos
	_sprite.modulate = Color(POISON_TINT.r, POISON_TINT.g, POISON_TINT.b, _sprite.modulate.a)


## Restaura el color del sprite y se autodestruye.
func _end() -> void:
	if _sprite != null and is_instance_valid(_sprite):
		var rest: Color = _sprite.get_meta("rest_modulate", Color.WHITE)
		rest.a = _sprite.modulate.a
		_sprite.modulate = rest
	queue_free()


## Busca el sprite del enemigo al que está pegado (la mayoría usa $AnimatedSprite2D).
func _find_sprite() -> CanvasItem:
	var parent: Node = get_parent()
	if parent == null:
		return null
	if parent.has_node("AnimatedSprite2D"):
		return parent.get_node("AnimatedSprite2D") as CanvasItem
	if parent.has_node("Body"):
		return parent.get_node("Body") as CanvasItem
	return null
