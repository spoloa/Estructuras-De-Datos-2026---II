class_name TearGasCanister
extends GasGrenade
## Bote de gas lacrimógeno del EVENTO: llega volando en parábola desde fuera de la pantalla,
## como disparado con una pipeta lanzagás, y al caer suelta la nube con un siseo a presión.

## Se avisa con esta función cuando cae la nube, para que el evento pueda limpiarla al terminar.
var on_cloud: Callable = Callable()


func _land() -> void:
	_landed = true
	var cloud := GasCloud.new()
	cloud.radius = _cloud_radius
	cloud.stay_time = _cloud_time
	get_tree().current_scene.add_child(cloud)
	cloud.global_position = _to
	if on_cloud.is_valid():
		on_cloud.call(cloud)
	GameFeel.burst(_to, Color(0.9, 0.95, 0.6), 18, 220.0, 6.0)
	GameFeel.shake(4.0, 0.2)
	AudioManager.play("gas_hiss", -4.0, 0.06, 1.0)   # gas escapando del bote a presión
	queue_free()
