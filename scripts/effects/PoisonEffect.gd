class_name PoisonEffect
extends Node
## Daño por el tiempo (DoT) que deja el Machete en los enemigos. Un mismo componente
## sirve para dos "sabores" según su tinte y etiqueta:
##   - SANGRADO (rojo): lo deja el Machete de base y su mejora nivel 2 ("Sangría").
##   - VENENO/INFECCIÓN (verde): lo deja la mejora nivel 3 ("Machete oxidado"), más fuerte.
##
## Se añade como HIJO del enemigo afectado y le resta vida cada cierto tiempo usando
## su propio take_damage(), de modo que la XP y los ítems se cuentan por el camino normal
## (una sola vez por muerte). Mientras dura, tiñe al enemigo con su color (verde o rojo) y
## al terminar le devuelve su color y se autodestruye.
##
## Uso (retrocompatible):  PoisonEffect.apply(enemigo, daño_por_tic, intervalo, duración)
##   -> por defecto es VENENO VERDE, igual que siempre.
## Uso con sabor:          PoisonEffect.apply(enemigo, daño, intervalo, duración, tinte, etiqueta)
##   -> p.ej. PoisonEffect.apply(e, 1, 0.5, 2.0, PoisonEffect.BLEED_TINT, "¡SANGRADO!")
## Si el enemigo ya tiene un DoT activo, REFRESCA sus parámetros (incluido el tinte) en vez
## de apilar otro: solo hay un efecto por enemigo.

## Color verdoso del veneno/infección mientras el DoT está activo (sabor por defecto).
const POISON_TINT: Color = Color(0.45, 1.0, 0.45)
## Color rojizo del sangrado (DoT del Machete base y nivel 2).
const BLEED_TINT: Color = Color(1.0, 0.3, 0.3)
## Etiqueta flotante por defecto (veneno). El sangrado pasa la suya al llamar apply().
const POISON_LABEL: String = "¡INFECTADO!"
## Color naranja de la quemadura (DoT que deja el vómito flamígero de la Cachaza).
const FIRE_TINT: Color = Color(1.0, 0.55, 0.15)
## Etiqueta flotante de la quemadura (la Cachaza la pasa al llamar apply()).
const BURN_LABEL: String = "¡EN LLAMAS!"

var damage_per_tick: int = 1
var interval: float = 0.5
var duration: float = 3.0
## Tinte del DoT: verde para veneno, rojo para sangrado.
var tint: Color = POISON_TINT
## Texto flotante que aparece al aplicar el efecto.
var label: String = POISON_LABEL

var _tick_timer: float = 0.0
var _sprite: CanvasItem = null
var _saved_modulate: Color = Color.WHITE


## Aplica el DoT al objetivo. Si ya tiene uno activo, le refresca duración y parámetros
## (incluido el tinte/etiqueta) en lugar de añadir otro. Los dos últimos argumentos son
## opcionales y por defecto reproducen el veneno verde de siempre.
## Devuelve el componente usado (o null si el objetivo no es válido).
static func apply(target: Node, dmg: int, tick_interval: float, total_duration: float, effect_tint: Color = POISON_TINT, effect_label: String = POISON_LABEL) -> PoisonEffect:
	if target == null or not is_instance_valid(target):
		return null
	if not target.has_method("take_damage"):
		return null
	# La tanqueta (TankBoss) es una máquina: no se desangra ni se intoxica. Solo admite la quemadura.
	if target is TankBoss and effect_tint != FIRE_TINT:
		return null
	# ¿Ya tiene un DoT activo? -> refrescar en vez de apilar.
	for child in target.get_children():
		if child is PoisonEffect:
			var existing: PoisonEffect = child
			existing.refresh(dmg, tick_interval, total_duration, effect_tint, effect_label)
			return existing
	var effect := PoisonEffect.new()
	effect.damage_per_tick = maxi(1, dmg)
	effect.interval = maxf(0.05, tick_interval)
	effect.duration = maxf(0.0, total_duration)
	effect.tint = effect_tint
	effect.label = effect_label
	target.add_child(effect)
	return effect


## Reinicia duración y parámetros de un DoT ya activo (no lo apila). Los dos últimos
## argumentos son opcionales para mantener la firma retrocompatible.
func refresh(dmg: int, tick_interval: float, total_duration: float, effect_tint: Color = POISON_TINT, effect_label: String = POISON_LABEL) -> void:
	damage_per_tick = maxi(1, dmg)
	interval = maxf(0.05, tick_interval)
	duration = maxf(0.0, total_duration)
	tint = effect_tint
	label = effect_label
	_tick_timer = minf(_tick_timer, interval)


func _ready() -> void:
	_sprite = _find_sprite()
	if _sprite != null:
		_saved_modulate = _sprite.modulate
		_apply_tint()
	# Chispitas del color del DoT y aviso visual al aplicarlo.
	var owner_node: Node2D = get_parent() as Node2D
	if owner_node != null:
		GameFeel.burst(owner_node.global_position, tint, 10, 150.0, 4.0)
		ComboPopup.spawn(owner_node.get_tree().current_scene, owner_node.global_position, label, tint, 20)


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


## Mantiene el tinte del DoT (verde o rojo) sin pelear con GameFeel.flash (que usa el meta
## "rest_modulate" y deja su propio tween): solo lo refrescamos si no hay un flash en curso.
func _apply_tint() -> void:
	if _sprite == null or not is_instance_valid(_sprite):
		return
	if _sprite.has_meta("flash_tween"):
		var tw: Variant = _sprite.get_meta("flash_tween")
		if tw is Tween and (tw as Tween).is_valid():
			return  # hay un destello activo; no lo pisamos
	_sprite.modulate = Color(tint.r, tint.g, tint.b, _sprite.modulate.a)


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
