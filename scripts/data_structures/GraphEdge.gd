class_name GraphEdge
extends RefCounted
## Arista (conexión bidireccional) de un Graph. Es UN SOLO objeto compartido por las dos
## listas de adyacencia de sus extremos: no puede quedar "desincronizada" (la puerta de A hacia B
## y la de B hacia A son la misma arista).
##
## En el juego una arista es una puerta entre dos habitaciones.

## Extremos de la arista.
var a: int
var b: int
## Dirección (Vector2i unitario: arriba (0,-1), abajo (0,1), izquierda (-1,0), derecha (1,0))
## en la que hay que salir de 'a' para llegar a 'b'. Desde 'b' es la dirección contraria.
var direction_from_a: Vector2i = Vector2i.ZERO
## true si la puerta necesita llaves para cruzarla.
var locked: bool = false
## Pedazos de llave necesarios (solo si locked).
var required_keys: int = 0


func _init(p_a: int, p_b: int) -> void:
	a = p_a
	b = p_b


## El extremo contrario a id.
func other(id: int) -> int:
	return b if id == a else a


## true si id es uno de los extremos.
func touches(id: int) -> bool:
	return id == a or id == b


## Dirección por la que se sale de id para cruzar la arista.
func direction_from(id: int) -> Vector2i:
	return direction_from_a if id == a else -direction_from_a
