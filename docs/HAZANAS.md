# Hazañas

> Capa oculta de progresión. Complementa la progresión visible (skills por uso, descubrimiento "1 de 3", `docs/GDD.md`) con momentos especiales en combate que dan recompensas **generadas y distintas para cada personaje**.
>
> Código: `game/scripts/data/style_profile.gd` (perfil de estilo y vocabulario de etiquetas), `game/scripts/data/feat_reward_db.gd` (piezas, modificadores de habilidad y presupuesto), `game/scripts/data/feat_reward_generator.gd` (la oferta). Tests: `game/tools/validate_feat_rewards.tscn` (suite `feats` de `run_tests.ps1`).

## Dos capas, a propósito

| | Progresión visible | Hazañas |
|---|---|---|
| Qué es | Skills por uso, tope 100 c/u y 700 total, descubrimiento "1 de 3" al cruzar 25/50/75 | Momentos de combate que despiertan algo propio del personaje |
| Se puede rastrear | Sí. Meta, guías y theorycrafting están bien | No. No hay lista, ni barra, ni logro |
| Igual para todos | Sí, mismo catálogo (`SkillDB`) | Mismo **poder**, distinta **forma** |

La idea viene de Shangri-La Frontier: el jugador hace algo notable y el mundo le responde con algo que nadie más tiene exactamente igual.

## Requisitos

1. **No se muestra como sistema.** Nada de lista de hazañas, barras de progreso ni logros. La recompensa llega narrada ("algo despertó en vos…") y el jugador elige entre las opciones que le ofrece.
2. **No es explotable.** Aunque alguien sepa qué dispara una hazaña, no puede saber qué le va a tocar ni farmearla:
   - la oferta sale de la semilla del personaje, así que dos personajes que hacen lo mismo reciben cosas distintas;
   - es determinista, así que volver a pedirla da exactamente lo mismo (no hay reroll por reintentar);
   - cada hazaña se gana una vez por personaje; `feat_count` existe para las que en el futuro se puedan ganar más de una vez y cambia la oferta cada vez.
3. **Ultrabalanceada.** Regla de poder horizontal del GDD: todas las recompensas pesan lo mismo, cambia la forma.
4. **De la mano del arquetipo.** La oferta se inclina hacia cómo juega el personaje (perfil de estilo), con un **20 % de comodines** que vienen de afuera del perfil para sorprender.

## Perfil de estilo

Cómo pelea el personaje, como una distribución sobre el vocabulario de etiquetas. Se deriva cada vez que hace falta (`StyleProfile.build()`, `Player.style_profile()`); no se guarda.

| Fuente | Cómo suma |
|---|---|
| Puntos de skill de combate | `heavy_swords`→melee, `spellcraft`→magia, `archery`→distancia. Una skill al tope (100) aporta 1,0. |
| Habilidades conocidas | Cada una aporta 0,25, repartido entre sus etiquetas (`"tags"` en `SkillDB`). |
| Eventos de combate (pendiente) | Esquivas, bloqueos, distancia de pelea, como promedio móvil. Solo contra enemigos que pueden matarte, nunca muñecos. |

Las skills de recolección, la artesanía y la vitalidad no dicen nada del estilo y no suman.

Lo usan dos sistemas:
- **El descubrimiento "1 de 3"** (`Player._discovery_candidates()`): cada candidata pesa `1 + 2 × afinidad`, o sea hasta 3 veces más si encaja con el perfil. Reemplaza el viejo peso "mismo kit / otro kit": ya no depende de `LOADOUTS`, así que puede haber habilidades que solo se descubren.
- **Las hazañas**: la oferta se inclina hacia el perfil (ver más abajo).

El perfil y el vocabulario pueden estar en el cliente. La tabla de piezas no.

## Anatomía de una recompensa

Hay dos formas de recompensa. La **clásica** tiene exactamente una pieza de cada tipo:

| Tipo | Qué aporta | Ejemplo |
|---|---|---|
| Disparador | **Cuándo** se activa, y su recarga interna base | "cuando esquivás un golpe en el último instante" |
| Efecto | **Qué** hace. Da el sustantivo y el género del nombre | "te cubre una égida que absorbe daño equivalente al 18 % de tu vida" |
| Modificador | Un giro extra. Da el adjetivo, que concuerda en género | "y además te devuelve algo de maná" |
| Contrapartida | Lo que te cuesta. Resta poder | "Pero los enemigos cercanos se fijan en vos" |

Nombre resultante: **Égida del Paso Justo, Arcana** (o **Velo del Paso Justo, Arcano**).

### Modificadores de habilidad

La segunda forma cambia una habilidad que el personaje **ya conoce**: modificador de habilidad + modificador + contrapartida. La habilidad hace de disparador, así que el costo del modificador de habilidad cubre las dos cosas. Mismo presupuesto, mismos pares prohibidos, misma regla de variación.

> **Bruma de Frost Nova, Arcana**: Cuando usás Frost Nova, deja también una bruma que ralentiza un 30 % a quien la pise durante 3 s, y además te devuelve algo de maná. Pero los enemigos cercanos se fijan en vos.

- Un modificador de habilidad le sirve a una habilidad si ella tiene alguna de las etiquetas de `requires` (vacío = cualquiera), o si lo fija a una habilidad concreta con el campo `ability`.
- Su recarga interna es **siempre la propia**, y el test exige que sea mayor o igual que la recarga de cualquier habilidad a la que le sirva. Así la misma Brasa se activa igual de seguido sobre Smite (1 s) que sobre Frost Nova (8 s).
- Tabla actual: 8 modificadores de habilidad (Bruma, Onda, Esquirla, Brasa, Resguardo, Abrojo, Retorno, Envión). Cada habilidad admite al menos 4. Son 4032 combinaciones contra las 7 habilidades, de las que 955 son legales.
- En una oferta, una opción que no es comodín se vuelve modificador de habilidad con probabilidad 0,35, como máximo una por oferta y nunca como comodín. Resultado: ~61 % de las ofertas trae uno. Si el personaje no conoce ninguna habilidad compatible, la oferta es idéntica a la del generador clásico.
- Así dos magos con el mismo perfil pero habilidades distintas reciben cosas distintas: el de Frost Nova puede ver Bruma, el de Smite puede ver Esquirla.

### Presupuesto de poder

- Cada pieza tiene un costo entero; las contrapartidas son negativas.
- Una combinación es legal solo si la suma cae en **[7, 8]** y ninguna pareja de sus piezas está en `INCOMPATIBLE`.
- `INCOMPATIBLE` prohíbe lo que se anula ("égida" + "recibís más daño"), lo que se apila en algo degenerado ("marca" + "crítico seguro" = un solo golpe que mata) y lo que se contradice ("eco de tu habilidad" + "no podés lanzar hechizos"), incluidos los disparadores que la propia contrapartida desactiva.
- Tabla actual: 7 disparadores × 10 efectos × 8 modificadores × 9 contrapartidas = **5040 combinaciones, 1354 legales**, con 16 pares prohibidos.

### Variación por personaje

Cada recompensa generada lleva una variación de **±15 %** que multiplica la magnitud del efecto **y** la recarga interna del disparador por el mismo factor. Una égida un 12 % más fuerte tarda un 12 % más en volver: magnitud / recarga, que es el poder en el tiempo, no cambia nunca. Lo verifica el test.

### Etiquetas

Vocabulario único (`StyleProfile.TAGS`, con alias `FeatRewardDB.TAGS`): `melee`, `ranged`, `magic`, `area`, `single`, `control`, `mobility`, `defense`, `sustain`, `burst`. Lo usan el perfil de estilo, las filas de `SkillDB` y las piezas de hazaña.

Cada arquetipo tiene tres efectos propios para que ninguno reciba cosas de su estilo menos seguido que otro:
- **Melee:** Égida, Impulso, Tajo.
- **Distancia:** Velo, Marca, Aguijón.
- **Magia:** Estallido, Cadena, Eco.
- **Neutro:** Savia.

## Cómo se genera la oferta

`FeatRewardGenerator.generate_options(character_seed, feat_id, feat_count, profile, feat_tags, count = 3)`

1. **Semilla:** FNV-1a de 32 bits sobre `"semilla|hazaña|veces"`, y de ahí un xorshift32. Los dos son triviales de reimplementar en cualquier lenguaje, así que el servidor puede re-derivar la oferta exacta y rechazar a un cliente que diga haber recibido otra. Por eso no se usa `RandomNumberGenerator` de Godot.
2. **Perfil mezclado:** 75 % el perfil de estilo del personaje y 25 % las etiquetas de la hazaña (lo que acaba de hacer). Se normaliza, así que no importa la escala ni el orden de las claves.
3. **Por cada opción, en dos etapas:**
   - **Efecto:** con 20 % de probabilidad es un comodín, sorteado entre los efectos cuya afinidad con el perfil es ≤ 0,25. Si no, se sortea con peso `1 + 4 × afinidad`.
   - **Cómo se completa:** se sortea entre las combinaciones legales de disparador, modificador y contrapartida para ese efecto. Pesan disparador y modificador por afinidad; la contrapartida no, para que la recompensa no castigue ni proteja sistemáticamente tu propio estilo.
   - Sortear el efecto primero evita que los efectos baratos (con pocas combinaciones legales) casi no salgan nunca.
4. Las opciones de una misma oferta **nunca repiten efecto**.

La afinidad de una pieza es el peso de su mejor etiqueta dividido por el de la etiqueta principal del perfil. Se usa la mejor y no la suma para que las piezas con muchas etiquetas no salgan favorecidas solo por tenerlas.

### Calibración (medida por la suite)

| Métrica | Valor | Umbral del test |
|---|---|---|
| Combinaciones legales | 1354 de 5040 | ≥ 600 |
| Combinaciones por efecto | todas ≥ 40 | ≥ 40 |
| 500 jugadores idénticos: primeras opciones distintas | ~354 | ≥ 250 |
| 500 jugadores idénticos: ofertas distintas | 500 | ≥ 495 |
| Efectos del propio arquetipo (sin comodines) | ~60 % (vs ~30 % sin perfil) | ≥ 1,5× |
| Comodines | ~19 % | 16–24 % |
| Ofertas con un modificador de habilidad (mago con 1 habilidad) | ~61 % | 50–75 % |
| Descubrimiento: Whirlwind vs Frost Nova con 40 pts de espada | 0,62 | ±0,08 del valor predicho |

## Reglas que no se negocian

- Las condiciones de las hazañas y esta tabla de piezas **nunca viajan al cliente** cuando haya servidor. El cliente recibe solo el nombre y el texto de las opciones.
- **Nunca reroll ni poder en el cash shop.**
- Datos como filas (igual que `SkillDB`/`ItemDB`): agregar una pieza es una fila, no código. Toda pieza nueva tiene que pasar la suite exhaustiva (presupuesto, piezas sin usar, textos, concordancia).

## Pendientes

**Hecho:**
- Perfil de estilo derivado de puntos de skill y habilidades conocidas, con etiquetas en todas las filas de `SkillDB`.
- El descubrimiento "1 de 3" pondera por perfil en vez de por kit.
- Modificadores de habilidad, cubiertos por el test exhaustivo.

**Siguiente:**
- Sumar eventos de combate al perfil (promedio móvil, solo contra enemigos que pueden matarte).
- `FeatSystem`: detectar hazañas desde señales de combate, con carga oculta y mínimo garantizado, enfriamiento oculto y cada hazaña una vez por personaje. Le pasa al generador `style_profile()` y `known_abilities`.
- Semilla del personaje en el save y en el creador de personaje.
- Ejecutar los efectos en combate (magnitud, recarga interna, contrapartida), incluidos los modificadores de habilidad.
- Slots: 1 activo + 2 pasivos.
- UI narrada de la oferta.

**Decidido:** lo conocido no se olvida. Una habilidad aprendida queda para siempre, así que un modificador de habilidad nunca se queda sin su habilidad.

**Preguntas abiertas:**
- ¿Las skills de recolección y artesanía deberían alimentar algún perfil propio (para hazañas fuera del combate)?

> Nota: la primera versión de estos archivos se perdió antes de commitearse y se reconstruyó el 16/12/2026 a partir del diseño. Las piezas y los números de esta tabla son los de la reconstrucción.
