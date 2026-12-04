# Entrega 3 — Mapa de la UNAL con Grafos

Cómo instalar: descomprime este zip **dentro de la carpeta del proyecto** (donde está `project.godot`) y
acepta reemplazar. Solo toca la carpeta `scripts/`. No hace falta editar escenas ni `project.godot`.
Abre el proyecto en Godot, espera que reimporte y juega (F5).

> Basado en el último commit del repo (`245d892 Intro, mejoras en los gases, en la tanqueta, en el HUD`). Si el equipo sube
> cambios nuevos a `wave_manager.gd`, `GameFlow.gd`, `ItemPickup.gd`, `ItemDrop.gd`, `HUD.gd`, `BossEncounter.gd` o `Player.gd`, ojo con
> sobrescribirlos: mezcla a mano los bloques marcados (busca `room_mode`, `allow_duplicate`, `set_wave_panel`, `start_boss_fight`).

## Qué trae

**Nuevos**
| Archivo | Qué hace |
|---|---|
| `scripts/data_structures/Graph.gd`, `GraphEdge.gd` | Grafo no dirigido (listas de adyacencia con `DynamicArray`, BFS con `Queue`, DFS con `Stack`) |
| `scripts/data_structures/test_graph.gd` | Pruebas del grafo, del generador y del escalado |
| `scripts/world/CampusData.gd` | Catálogo de 32 salas de la UNAL con su celda en el campus (**aquí se agregan/mejoran salas**) |
| `scripts/world/RoomData.gd` | Datos de cada sala: `id, nombre_unal, zona, tipo_sala, distancia_inicio, visitada, limpiada, dificultad, tiene_pedazo_llave...` |
| `scripts/world/CampusMapGenerator.gd` | Generación procedural (28–32 nodos), llaves por BFS y `validate()` |
| `scripts/world/CampusRun.gd` | Dirige la partida por habitaciones (puertas, combate, recompensas, jefe) |
| `scripts/world/Door.gd`, `KeyPiece.gd` | Puerta (abierta/cerrada/bloqueada) y pedazo de llave |
| `scripts/world/CampusHUD.gd` | Contador de llaves `0/5`, nombre de sala, **minimapa del grafo** |
| `scripts/world/EnemyScaler.gd` | Cantidad de enemigos y bufeos progresivos |

**Modificados (cambios pequeños, comentados)**
`wave_manager.gd` (modo salas), `managers/GameFlow.gd` (crea `CampusRun`), `items/ItemPickup.gd`
(`allow_duplicate` y señal `picked_up`), `items/ItemDrop.gd` (`pick_reward_weapon`), `boss/BossEncounter.gd`
(`start_boss_fight()`), `boss/BossArena.gd` (mapa por código), `ui/HUD.gd` (panel de salas), `player/Player.gd` (Q no recorre armas repetidas).

## Cómo funciona

- Empiezas en la **Plaza Central**. Cada puerta del grafo es una arista; las puertas siempre coinciden entre
  salas vecinas (es la misma arista vista desde los dos lados).
- Sala sin limpiar: se cierran las puertas (rojas), salen los bichos con aviso en el suelo. Al limpiar se abren
  (verdes) y aparece un **arma de recompensa** (y el **pedazo de llave** si la sala lo tiene).
- Los 5 pedazos están en salas lejanas y de ramas distintas (algoritmo: el primero lo más lejos posible del inicio,
  cada siguiente maximiza la distancia BFS a los anteriores).
- La **Portería de la Calle 26** tiene una sola puerta (dorada). Con menos de 5 llaves muestra `X/5` y un aviso;
  con 5/5 se abre y empieza la pelea con la tanqueta (la lógica del jefe no se tocó).
- Dificultad = distancia a la Plaza Central (1–10) + 1 nivel por llave. Sube cantidad/variedad de enemigos y
  los bufeos (vida, velocidad, cadencia, daño). Todo configurable en `EnemyScaler.gd`.
- Armas: si ya tienes todas, la recompensa se repite sin errores. **Los enemigos ya no sueltan armas ni dash**
  (solo bombas y corazones): las armas son la recompensa de sala y el **dash** aparece en las primeras 3 salas
  que limpies (hasta que lo recojas).
- **Mapas:** cada sala se dibuja por código (`RoomMap.gd` + `CampusLayouts.gd`), sin imágenes. Son recreaciones
  esquemáticas en vista cenital del campus real (la Plaza Che con el Auditorio León de Greiff al norte, la
  Biblioteca Central al sur, la Torre de Enfermería al occidente y el Edificio Uriel Gutiérrez al oriente, etc.).
  Geografía: Carrera 45 al occidente, Carrera 30 al oriente, Calle 45 al norte y Calle 26 al sur.
  Las posiciones son aproximadas: no hubo acceso a Google Earth ni a planos. Para cambiar un mapa, edita su lista
  en `CampusLayouts.gd` (el esquema está en la cabecera de `RoomMap.gd`).
- Las puertas se rediseñaron (portón con marco de piedra, luces verdes/rojas y candado dorado).
- Tecla **M**: mapa grande. **F9** (solo desde el editor): te da las 5 llaves para probar.

Opciones en el nodo `GameFlow` (Inspector): `Use Campus Map`, `Campus Nodes` (28–32), `Campus Seed` (0 = aleatorio,
otro número = mismo mapa siempre). Con `Use Campus Map` apagado vuelve el flujo viejo de 7 oleadas.

## Guía de pruebas

1. **Pruebas automáticas:** escena nueva con un `Node`, adjunta `scripts/data_structures/test_graph.gd`, F6.
   Debe terminar con `0 fallos`.
2. **Inicio en la Plaza Central:** al jugar, el título de arriba dice `PLAZA CENTRAL (PLAZA CHE)` y el minimapa la marca en amarillo.
3. **~30 nodos:** en la consola sale `Mapa generado: 30 salas`. Cambia `Campus Nodes` a 28 y 32 y repite.
4. **Transición entre puertas:** limpia una sala, cruza una puerta verde: fundido y apareces en la pared contraria.
   Vuelve por la misma puerta: la sala sigue limpia (no reaparecen enemigos).
5. **Puertas cerradas en combate:** entra a una sala nueva y trata de salir: no se puede hasta matar a todos.
6. **Recompensa de arma:** al limpiar aparece el arma con aro dorado. Dale `Campus Seed` fijo para repetir el mapa.
7. **Armas repetidas:** con el truco `maxitems` (ya tienes todas) limpia otra sala: la recompensa sigue apareciendo y se recoge.
8. **< 5 llaves en la puerta de la 26:** camina a la Portería sin llaves: la puerta dorada no deja pasar y dice `faltan N pedazos`.
9. **5/5 y tanqueta:** recoge los 5 (o F9) y entra por la puerta dorada: mensaje, fundido y pelea con la tanqueta; al ganarla, victoria.
10. **Escalado:** compara una sala junto a la Plaza Central con una lejana: más enemigos, tigres y más vida/velocidad.
11. **Casos borde:** dejar una llave/arma en el suelo, salir y volver (reaparecen hasta recogerlas); morir en una sala (Game Over normal);
    truco `tanqueta` (salta directo al jefe).

## Nota sobre el diseño del campus

La disposición del mapa es **esquemática** (cuadrícula: norte = Calle 45, sur = Calle 26, oeste = Cra. 30, este = Cra. 45) y
las adyacencias entre edificios son aproximadas. Si quieres corregir dónde está algo, solo cambia la `cell` de esa
sala en `CampusData.gd`; las puertas y el minimapa se recalculan solos.
