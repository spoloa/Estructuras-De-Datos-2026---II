class_name BossArena
extends Node2D
## Arena de la pelea contra el jefe. Está lejos del mapa de las oleadas: al terminar las oleadas
## el jugador se teletransporta aquí (ver BossEncounter).
##
## PARA PONER TU MAPA:
##   1. Arrastra tu imagen a 'Map Texture' en el Inspector (se estira al tamaño de la arena), o
##      pon tus propios nodos (TileMap, Sprite...) como hijos de este nodo.
##   2. Ajusta 'Arena Size' al tamaño jugable de tu mapa (las paredes invisibles se crean solas).
##   3. Mueve los Marker2D 'PlayerStart' (donde aparece el jugador) y 'BossStart' (donde aparece
##      la tanqueta).
## Si dibujas tus propias paredes, desactiva 'Build Walls'.

## Tamaño jugable (px), centrado en este nodo. 2300x1250 cabe entero en pantalla con el zoom actual de la cámara.
@export var arena_size: Vector2 = Vector2(2300, 1250):
	set(value):
		arena_size = value
		queue_redraw()
## Imagen del mapa. Si queda vacía se dibuja un piso de prueba.
@export var map_texture: Texture2D:
	set(value):
		map_texture = value
		queue_redraw()
## Crea paredes invisibles alrededor de la arena.
@export var build_walls: bool = true
@export var wall_thickness: float = 200.0

@onready var player_start: Marker2D = $PlayerStart
@onready var boss_start: Marker2D = $BossStart


func _ready() -> void:
	z_index = -10
	if build_walls:
		_build_walls()


## Rectángulo jugable en coordenadas globales.
func get_arena_rect() -> Rect2:
	return Rect2(global_position - arena_size * 0.5, arena_size)


func _build_walls() -> void:
	var walls := StaticBody2D.new()
	walls.name = "Paredes"
	add_child(walls)
	var half: Vector2 = arena_size * 0.5
	var t: float = wall_thickness
	# arriba, abajo, izquierda, derecha (por fuera del rectángulo jugable)
	var specs: Array[Array] = [
		[Vector2(0, -half.y - t * 0.5), Vector2(arena_size.x + t * 2.0, t)],
		[Vector2(0, half.y + t * 0.5), Vector2(arena_size.x + t * 2.0, t)],
		[Vector2(-half.x - t * 0.5, 0), Vector2(t, arena_size.y)],
		[Vector2(half.x + t * 0.5, 0), Vector2(t, arena_size.y)],
	]
	for spec in specs:
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = spec[1]
		shape.shape = rect
		shape.position = spec[0]
		walls.add_child(shape)


func _draw() -> void:
	var half: Vector2 = arena_size * 0.5
	var area := Rect2(-half, arena_size)
	if map_texture != null:
		draw_texture_rect(map_texture, area, false)
		return
	# Piso de prueba: calle de asfalto con baldosas, líneas de carril y bordillo.
	draw_rect(area.grow(400.0), Color(0.07, 0.07, 0.09))
	draw_rect(area, Color(0.17, 0.18, 0.22))
	var tile: float = 130.0
	var cols: int = int(ceil(arena_size.x / tile))
	var rows: int = int(ceil(arena_size.y / tile))
	for cx in cols:
		for cy in rows:
			if (cx + cy) % 2 == 0:
				var r := Rect2(-half + Vector2(cx, cy) * tile, Vector2(tile, tile)).intersection(area)
				draw_rect(r, Color(0.19, 0.20, 0.25))
	# líneas amarillas de carril
	for i in range(-2, 3):
		var y: float = float(i) * 260.0
		var x: float = -half.x + 60.0
		while x < half.x - 120.0:
			draw_rect(Rect2(x, y - 5.0, 90.0, 10.0), Color(0.85, 0.72, 0.20, 0.55))
			x += 200.0
	# bordillo rojo y blanco
	var curb: float = 22.0
	var x2: float = -half.x
	var flip: bool = false
	while x2 < half.x:
		var c := Color(0.8, 0.15, 0.15) if flip else Color(0.9, 0.9, 0.9)
		draw_rect(Rect2(x2, -half.y, 60.0, curb), c)
		draw_rect(Rect2(x2, half.y - curb, 60.0, curb), c)
		x2 += 60.0
		flip = not flip
	var y2: float = -half.y
	while y2 < half.y:
		var c2 := Color(0.8, 0.15, 0.15) if flip else Color(0.9, 0.9, 0.9)
		draw_rect(Rect2(-half.x, y2, curb, 60.0), c2)
		draw_rect(Rect2(half.x - curb, y2, curb, 60.0), c2)
		y2 += 60.0
		flip = not flip
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(-330.0, 20.0), "[ AQUÍ VA EL MAPA DEL JEFE ]", HORIZONTAL_ALIGNMENT_CENTER, 660.0, 38, Color(1, 1, 1, 0.12))
