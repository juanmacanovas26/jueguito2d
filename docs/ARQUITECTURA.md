# Arquitectura técnica

## Decisión de engine

**Godot 4.x** (ver `docs/ENGINE.md`).

---

# Contrato de netcode-readiness (OBLIGATORIO)

Todo el código se escribe para que el paso a servidor autoritativo sea **rápido y sin romper nada**.
Estas reglas son la "costura" donde después se enchufa el netcode.

## 1. La simulación es dueña del estado; la presentación solo lo lee

- **Estado** (dueño): `Health`, `Inventory`, `Skills`, posición, `Kit`/`DefendStyle`.
- **Presentación** (solo lee): `Polygon2D` (colores), `FloatingText`, `Hitbox` debug, HUD.
- Prohibido: que un nodo visual decida daño/loot/vida. El daño se calcula en scripts de lógica
  (`Health.take_damage`, `Hitbox`, `Projectile`) y la UI escucha señales.

## 2. Lógica en `_physics_process` (tick fijo), nunca en `_process`

Combate, movimiento, cooldowns y recolecta viven en `_physics_process` (timestep fijo = el "tick"
que el servidor puede reproducir). `_process` es solo para animación cosmética (bob, fade).

## 3. Acceso a mundo y entidades SOLO por `Game` (autoload)

- **Prohibido:** `get_tree().current_scene`, `get_nodes_in_group("player")`.
- **Permitido:** `Game.get_world()`, `Game.get_local_player()`, `Game.spawn()`.
- En netcode, `get_local_player()` se convierte en "mi entidad por id de red", y `spawn()` en un
  mensaje de spawn del servidor. No hay que tocar el resto.

## 4. Todo spawn dinámico pasa por `Game.spawn()`

Loot, proyectiles, textos flotantes — cualquier nodo creado en runtime se crea con `Game.spawn(scene, pos)`.
Ahí se emitirá el RPC de spawn cuando exista red.

## 5. Comunicación entre sistemas por señales

El daño, el inventario y los toasts ya viajan por señales de `Game` (`player_stats_changed`,
`inventory_changed`, `toast_msg`). Mantener este patrón: los sistemas no se llaman directo entre sí.

## 6. Random por `Game` (servidor como única fuente)

- Regla a futuro: usar `Game.randf()`, `Game.randi_range()` en vez de `randf()`/`randi_range()` globales,
  para que el servidor sea la única fuente de aleatoriedad (drops, críticos, miss).
- Hoy el código mezcla ambos; ir migrando progresivamente.

## 7. Inputs como comandos (a futuro)

La intención del jugador (move dir, ataque, dodge) se captura como **datos** (Vector2 / enums),
no como efectos directos. Hoy ya se hace en `_get_move_input()` y los `_try_*`. El paso siguiente
será empaquetar esos comandos y reejecutarlos en el server.

---

# Presentación: que se vea estable en cualquier pantalla

El juego se diseña a 1280×720 y se estira a la ventana (`stretch/mode = canvas_items`, `aspect = expand`), así que casi nadie lo ve a escala entera: 1366×768 = 1,07×, 1600×900 = 1,25×, 1080p maximizada = 1,40×, 1080p pantalla completa = 1,5×. Estas reglas evitan que el personaje tiemble al caminar en cualquiera de ellas y con cualquier frecuencia de monitor:

- **La cámara es `PixelCamera`** (`scripts/player/pixel_camera.gd`), no el suavizado propio de `Camera2D`. El de Godot deja la cámara atrasada una fracción de píxel; cámara y personaje se redondean por separado y el personaje va y viene 1 px (medido: 30–74 idas y vueltas por recorrido). `PixelCamera` suaviza igual, pero se para a un número **entero de píxeles de pantalla** del jugador (escala de ventana × zoom), más una décima fija para no caer nunca justo en un empate de redondeo (pasaba a 1,25× y 1,5×). Así el personaje cae siempre en la misma fase de subpíxel: queda quieto en pantalla y no se deforma.
- **Interpolación de física prendida** (`physics/common/physics_interpolation`). El jugador, los mobs y los proyectiles se mueven en el tick de física (60 Hz). En un monitor de 144 Hz cada paso quedaba 2 o 3 cuadros y el mundo avanzaba a tirones: el suelo quedaba quieto en 21 de 54 cuadros a 97 fps. Con la interpolación, el motor dibuja cada cosa entre sus dos últimas posiciones de física. `PixelCamera` se ubica cada cuadro donde el motor dibuja al jugador, más la distancia entera; no deja que el motor interpole la cámara, porque interpolaría también esa distancia y el sprite se deformaba unos cuadros al arrancar y al frenar.
  - **Al teletransportar algo** (puertas, respawn, cargar partida, spawn después de `add_child`), llamar `reset_physics_interpolation()` sobre el nodo, o se dibuja un cuadro "deslizándose" desde donde estaba. `Game.spawn()`/`spawn_node()` ya lo hacen.
  - **Lo que se mueve en `_process`** (no en física) va con `physics_interpolation_mode = OFF`: botín que flota, fantasma de construcción, textos flotantes, apuntador de skills. Si no, se dibuja un tick atrasado y a saltos.
- **Se ajustan a píxel los vértices, no las transformaciones**: `snap_2d_vertices_to_pixel = true` (el pixel art no titila a escalas no enteras) y `snap_2d_transforms_to_pixel = false`. Este último redondea cada nodo en píxeles del mundo *antes* de escalar a la ventana, y con escala no entera vuelve el temblor de 1 px.

Al teletransportar al jugador (puertas, respawn), llamar `PixelCamera.snap_to_target()`; igual, un salto de más de `teleport_distance` en un tick se corta solo.

`validate_visuals` verifica todo esto. Para medir en una pantalla real: `tools/pixel_stability_probe.tscn` con `--resolution ANCHOxALTO` (necesita render, no `--headless`). Camina, frena y vuelve, e informa cuántas formas distintas tomó el sprite y cuántas veces fue y vino. También mide si el suelo se desplaza en todos los cuadros mientras el personaje camina ("world judder"). Esperable: 2 formas, 2 idas y vueltas (las del recorrido), 0 cuadros quietos, "STABLE".

Pendiente aparte: a escala no entera se ven líneas finas entre piezas de pared (`StructureTileset`). Las piezas miden 52 px con 32 px opacos, y el borde opaco cae entre píxeles de pantalla. No pasa a 1280×720 y es independiente del temblor.

## Plan de migración al netcode (cuando toque)

1. **Snapshots de estado**: serializar `Health`/`Inventory`/`Skills`/posición → un `StateSync` por entidad.
2. **Comandos de input**: empaquetar move/attack/dodge y enviarlos al server a tick fijo.
3. **Server headless**: correr el mismo `world_zone` sin render; el cliente solo interpola.
4. **Spawn/despawn**: `Game.spawn()` emite RPC; los entities se registran por id.
5. **Autoridad de daño/loot**: mover `Hitbox`/`Projectile`/`LootDrop` al server; cliente solo predice.

---

## Visión de sistema (objetivo)

```
[Cliente Godot]  ←→  [Game Server autoritativo]  ←→  [PostgreSQL]
      ↓                       ↓
  Steamworks              Redis (sesiones, AH, presencia)
```

- **100% server-authoritative** en combate, inventario, loot, trade.
- Cliente predice movimiento/dodge y reconcilia.
- Data-driven: items, mobs, spells en JSON/DB.

## Stack sugerido

| Capa | Opción |
|------|--------|
| Cliente | Godot 4 (GDScript) |
| Server | Godot headless (slice) → Rust/Go cuando escale |
| DB | PostgreSQL (+ Redis) |
| Auth | Steamworks + cuenta propia |
| Net | ENet/WebRTC, tick fijo |

## Estructura de repo

```
game/           # cliente + simulación
  autoload/game.gd   # seam central (world/entidades/spawn/rng)
  scripts/combat/    # lógica pura (Health, Hitbox, Hurtbox, Projectile)
  scripts/player/    # estado del jugador (Inventory, Skills)
  scripts/world/     # zone, resource nodes, loot
  scripts/ui/        # solo lectura + inputs
docs/
server/         # futuro servidor desacoplado
```

## Seguridad (desde día 1)

- Nunca confiar daño/loot del cliente.
- Rate limit de acciones.
- Trade con escrow.
- Logs de economía y frags (transparencia estilo Imperium).
