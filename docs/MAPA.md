# Mapa de la isla (greybox del tablero)

> Documento de la Fase 3. Los números salen de `lune run tools/board-stats` (que lee `src/shared/BoardData.luau`, `Board.luau` y `Config.luau`); si cambian los datos, se vuelve a ejecutar el script y se actualizan las tablas. Lo marcado **[SUPOSICIÓN]** no sale del código del juego y hay que comprobarlo en Studio.

## 1. Plano

Vista desde arriba: eje x hacia la derecha, eje z hacia abajo (hacia el jugador). El anillo se recorre en sentido horario: 01 está a la derecha (x = 35, z = 0), 08 abajo, 15 a la izquierda y 22 arriba. Los puntos `.` son los dos atajos (arcos curvados hacia el centro por el interior). Esquema aproximado: no está a escala exacta, las posiciones reales están en la tabla de la sección 2.

```
                 21   22   23
             20               .24
         19                   .    25
                         ..36.
      18           ...35              26
   17.....33....34                       27

  16                                      28

 15                                        01

  14                                      02

   13                       30....29.....03
      12              31...           04
                .32..
         11    .                   05
             10.               06
                 09   08   07
```

- **Anillo:** casillas 1 a 28 (28 vuelve a 1), radio 35 studs, centro en el origen.
- **Atajo A:** bifurcación en la 3, entra por 29, 30, 31, 32 y sale en la 10. Ahorra 2 casillas.
- **Atajo B:** bifurcación en la 17, entra por 33, 34, 35, 36 y sale en la 24. Ahorra 2 casillas.
- En las bifurcaciones `next[1]` sigue por el anillo y `next[2]` entra al atajo. Los atajos son libres (sin peaje).

## 2. Las 36 casillas

Posición en studs (y = 0 es la cara superior del suelo de la casilla). `next` entre paréntesis.

| id | Tipo | x | z | next |
|---|---|---|---|---|
| 1 | Neutral (salida) | 35,00 | 0,00 | 2 |
| 2 | Coins | 34,12 | 7,79 | 3 |
| 3 | Neutral (bifurcación A) | 31,53 | 15,19 | 4, 29 |
| 4 | Coins | 27,36 | 21,82 | 5 |
| 5 | Loss | 21,82 | 27,36 | 6 |
| 6 | Coins | 15,19 | 31,53 | 7 |
| 7 | Event | 7,79 | 34,12 | 8 |
| 8 | Star | 0,00 | 35,00 | 9 |
| 9 | Coins | -7,79 | 34,12 | 10 |
| 10 | Event (unión A) | -15,19 | 31,53 | 11 |
| 11 | Coins | -21,82 | 27,36 | 12 |
| 12 | Event | -27,36 | 21,82 | 13 |
| 13 | Coins | -31,53 | 15,19 | 14 |
| 14 | Star | -34,12 | 7,79 | 15 |
| 15 | Event | -35,00 | 0,00 | 16 |
| 16 | Coins | -34,12 | -7,79 | 17 |
| 17 | Neutral (bifurcación B) | -31,53 | -15,19 | 18, 33 |
| 18 | Coins | -27,36 | -21,82 | 19 |
| 19 | Loss | -21,82 | -27,36 | 20 |
| 20 | Coins | -15,19 | -31,53 | 21 |
| 21 | Event | -7,79 | -34,12 | 22 |
| 22 | Star | 0,00 | -35,00 | 23 |
| 23 | Coins | 7,79 | -34,12 | 24 |
| 24 | Event (unión B) | 15,19 | -31,53 | 25 |
| 25 | Coins | 21,82 | -27,36 | 26 |
| 26 | Loss | 27,36 | -21,82 | 27 |
| 27 | Coins | 31,53 | -15,19 | 28 |
| 28 | Event | 34,12 | -7,79 | 1 |
| 29 | Coins (atajo A) | 21,19 | 14,10 | 30 |
| 30 | Loss (atajo A) | 10,86 | 15,31 | 31 |
| 31 | Star (atajo A) | 1,05 | 18,74 | 32 |
| 32 | Coins (atajo A) | -7,78 | 24,24 | 10 |
| 33 | Coins (atajo B) | -21,19 | -14,10 | 34 |
| 34 | Loss (atajo B) | -10,86 | -15,31 | 35 |
| 35 | Star (atajo B) | -1,05 | -18,74 | 36 |
| 36 | Coins (atajo B) | 7,78 | -24,24 | 24 |

Reparto (`Config.Board.KindCounts`): 16 Coins, 5 Loss, 7 Event, 5 Star, 3 Neutral (salida y las dos bifurcaciones). Contenido de los atajos (riesgo y recompensa): cada uno tiene 2 Coins, 1 Loss y 1 Star (A: Loss 30, Star 31; B: Loss 34, Star 35); `BoardSpec` exige exactamente 1 Star y 1 Loss por atajo. Para conservar el reparto, la Loss del atajo A salió de la casilla 12 y la Star del atajo B de la 28 (las dos pasan a Event). Por tipo:

| Tipo | Anillo | Atajo A | Atajo B | Total |
|---|---|---|---|---|
| Coins | 12 (2, 4, 6, 9, 11, 13, 16, 18, 20, 23, 25, 27) | 2 (29, 32) | 2 (33, 36) | 16 |
| Loss | 3 (5, 19, 26) | 1 (30) | 1 (34) | 5 |
| Event | 7 (7, 10, 12, 15, 21, 24, 28) | 0 | 0 | 7 |
| Star | 3 (8, 14, 22) | 1 (31) | 1 (35) | 5 |
| Neutral | 3 (1, 3, 17) | 0 | 0 | 3 |

Las Star del anillo (8, 14, 22) quedan a 6, 8 y 14 casillas entre sí (vuelta circular; `BoardSpec` exige al menos 4). Las 8 y 22 están en los tramos que saltan los atajos A y B: quien toma el atajo cambia esa Star del anillo por la del atajo y la Loss que la acompaña.

## 3. Medidas del tablero (salida del script)

| Medida | Valor |
|---|---|
| Longitud del anillo completo (28 tramos) | 219,44 studs |
| Tramo del anillo (mín / máx / medio) | 7,832 / 7,840 / 7,837 studs |
| Vuelta completa a 16 studs/s, sin pausas | 13,71 s |
| Separación entre casillas consecutivas (mín / máx), con atajos | 7,83 / 10,40 studs (límite de Config: 6 a 10,5) |
| Separación entre casillas de un atajo | 10,40 studs (todos los tramos iguales) |
| Distancia mínima entre casillas no enlazadas | 9,88 studs (4-29, 9-32, 18-33, 23-36; mínimo de Config: 9,5) |
| Distancia máxima en línea recta entre dos casillas | 70,00 studs (casillas 1 y 15) |
| Radio de las casillas del anillo | 35,00 studs |
| Radio mínimo de las casillas de atajo | 18,77 studs (casillas 30, 31, 34 y 35) |

### Atajos frente al tramo que saltan

| | Atajo A (3 → 10) | Atajo B (17 → 24) |
|---|---|---|
| Pasos por el atajo | 5 | 5 |
| Pasos por el anillo | 7 | 7 |
| Studs por el atajo | 51,99 | 51,99 |
| Studs por el anillo | 54,86 | 54,86 |
| Ahorro | 2 casillas, 2,87 studs (5,2 %) | 2 casillas, 2,87 studs (5,2 %) |
| Ahorro en tiempo (con pausas) | 0,88 s | 0,88 s |

Lectura: el atajo ahorra **casillas**, no distancia. Casi toda la ventaja es que se avanzan 2 casillas más hacia la meta con la misma tirada; el gasto de studs apenas cambia (2,87 studs). Por eso el atractivo debe venir de lo que hay en el atajo, no del tiempo de camino. Los dos atajos son equivalentes en contenido: cada uno lleva una Star y una Loss (A: 31 y 30; B: 35 y 34).

### Tiempos de desplazamiento

Supuestos: WalkSpeed 16 studs/s (**medido en Studio**) y **[SUPOSICIÓN]** pausa de 0,35 s por casilla (salto). Media sobre las 36 casillas de salida con la política "siempre por el anillo" (es la ligeramente más rápida: tomar atajos tarda un poco más en tiradas largas, hasta +0,18 s con tirada 6); entre paréntesis el total medio si se toma siempre el atajo en las bifurcaciones.

| Tirada | Studs medios | Caminar (s) | Pausas (s) | Total medio (s) | Mín (s) | Máx (s) |
|---|---|---|---|---|---|---|
| 1 | 8,41 | 0,53 | 0,35 | 0,88 (0,88) | 0,84 | 1,00 |
| 2 | 16,67 | 1,04 | 0,70 | 1,74 (1,77) | 1,68 | 2,00 |
| 3 | 24,79 | 1,55 | 1,05 | 2,60 (2,65) | 2,52 | 3,00 |
| 4 | 32,77 | 2,05 | 1,40 | 3,45 (3,54) | 3,36 | 4,00 |
| 5 | 40,61 | 2,54 | 1,75 | 4,29 (4,42) | 4,20 | 4,84 |
| 6 | 48,44 | 3,03 | 2,10 | 5,13 (5,31) | 5,04 | 5,68 |

Tiempo medio de movimiento por turno con dado uniforme 1-6: **3,01 s** por el anillo (3,09 s tomando atajos). El mínimo y el máximo cambian poco porque el anillo es casi regular: lo que domina es la pausa por casilla, no la distancia.

## 4. Duración estimada de la partida

Fijo de `Config.Match`: cuenta atrás 5 s + resultados 5 s × 6 rondas + resultado final 10 s = 45 s (sin la espera de lobby de 60 s). Por turno completo = tiempo de decisión + movimiento medio (3,01 s) + sobrecarga **[SUPOSICIÓN]** de 2 s (cámara y resolver la casilla). Objetivo del GDD: 15-20 minutos. 8 jugadores × 6 rondas = 48 turnos.

| Escenario | Turno completo | Tablero por ronda | Partida | Frente al objetivo |
|---|---|---|---|---|
| Peor caso (10 s de límite de turno) + minijuego simulado de 5 s | 15,01 s | 2,00 min | 13,26 min | por debajo |
| Peor caso (10 s) + minijuego realista de 45 s | 15,01 s | 2,00 min | 17,26 min | dentro |
| Decisión media de 4 s [SUPOSICIÓN] + minijuego simulado de 5 s | 9,01 s | 1,20 min | 8,46 min | por debajo |
| Decisión media de 4 s [SUPOSICIÓN] + minijuego realista de 45 s | 9,01 s | 1,20 min | 12,46 min | por debajo |

- Suposiciones: decisión media de 4 s, sobrecarga de 2 s por turno, minijuego realista de 45 s (el GDD da entre 30 y 60 s por minijuego), las 6 rondas con 8 jugadores y todos tirando. No incluye lobby, ni pausas por eventos de casilla largos, ni desconexiones.
- Con 8 jugadores el único escenario que cae en 15-20 min es el de **todos agotando el límite de 10 s** y minijuegos de unos 45 s. Si la gente decide rápido (4 s de media) la partida queda en ≈12 min: se compensa con minijuegos de 60 s, más eventos de casilla o una ronda final más larga.
- Presupuesto: para no pasar de 20 min con minijuegos de 45 s, el turno completo no debe superar **18,44 s**.
- El GDD (sección 4) estima 8 turnos × 10-15 s por ronda. El turno de 15,01 s del peor caso encaja en el extremo alto de esa estimación.
- Con menos jugadores la partida es proporcionalmente más corta (la parte de tablero escala con el número de jugadores; la de minijuegos no).

## 5. Escala del personaje (referencia)

| Dato | Valor | Estado |
|---|---|---|
| Tamaño de un personaje (caja envolvente) | 4,75 × 5,57 × 2,91 studs (ancho con brazos × alto × fondo) | **MEDIDO en Studio** (2026-11-28, `Character:GetExtentsSize()` con un avatar real; varía según avatar y accesorios) |
| `Humanoid.WalkSpeed` por defecto | 16 studs/s | **MEDIDO en Studio** (2026-11-28) |
| `Humanoid.JumpPower` por defecto | 50 (`UseJumpPower = true`) | **MEDIDO en Studio** (2026-11-28) |
| Puerta / techo / camino mínimo (guía de la skill) | puerta 4×7, techo 10-14, camino ≥ 6 studs | guía de skill, no oficial |

**Por qué las casillas miden 6×6** (coincide con `Config.Greybox.TileSize`):
- ~~Caben 9 personajes en una cuadrícula 3×3 de 2×2 studs.~~ **Falso tras medir en Studio:** un personaje ocupa ≈ 4,75 × 2,91 studs, así que en una casilla de 6×6 solo cabe uno sin solaparse. **Solución adoptada (estado real):** HOY solo está implementado que los jugadores **no colisionan entre sí**; el reparto en círculo dentro de la casilla está calculado y probado en `TileSlots`, pero **ningún código lo aplica todavía** (se usará cuando exista el movimiento por casillas). Hasta entonces, los avatares no se reparten por la casilla.
  - `PlayerCollisionService` (servidor, solo en modo Match) registra en `workspace` el grupo de colisión `Config.PlayerCollision.GroupName` (`"MatchPlayers"`), lo hace no colisionable consigo mismo (sí con el tablero y el resto del mundo) y lo asigna a toda `BasePart` de cada personaje, también a las que se añaden después (accesorios) y en cada respawn.
  - `TileSlots` (lógica pura, `src/shared`; **sin consumidor todavía**, solo tests con Lune) da las posiciones: con 1 jugador el centro; con 2-8, un círculo alrededor del centro con el hueco 1 delante de la casilla, vecinos a `Config.TileSlots.PreferredSpacing` = 2,5 studs y sin pasar del radio permitido (lado menor / 2 − `EdgeMargin` 0,5 = 2,5 studs). Con 8 jugadores el radio llega a ese máximo y los vecinos quedan a ≈ 1,91 studs: los avatares se solapan visualmente, pero no se empujan.
  - **Sin probar en Studio** (ni la ausencia de colisión entre jugadores ni, cuando exista, el reparto): hay que comprobarlo con varios clientes (Test → Servidor local).
- Es algo más de una altura de personaje (≈ 5 studs) por lado: se lee desde la cámara de turnos y se distingue el tipo de casilla desde lejos.
- Un camino de 6+ studs es la guía de la skill para pasillos que no agobian.

**Por qué la separación es de 7,83 a 10,40 studs (límite 6-10,5):**
- Con casillas de 6 studs, 7,83-10,40 studs centro a centro deja entre ≈ 1,8 y ≈ 4,4 studs de hueco entre bordes (aproximado: las casillas del anillo están giradas respecto a la línea que las une). Es el espacio justo para un conector fino (`Config.Greybox.LinkWidth` = 1,5) y para que se vea el "camino" sin que parezcan casillas pegadas.
- Una separación grande (> 10,5 studs) alarga la animación de salto; una pequeña (< 6 studs) solaparía las casillas. Por eso `Config.Board` fija 6 a 10,5.
- El anillo da 7,83-7,84 studs porque 28 casillas en un círculo de radio 35 dan un paso de ≈ 7,84 studs; los atajos dan 10,40 porque son arcos (flecha `Config.Board.ShortcutBulge` = 7) con 4 casillas más.

## 6. Zonas y puntos de interés propuestos

Propuesta de decorado para la isla de juguete del GDD (arena, palmeras, casitas de bloques), con materiales de madera, fieltro y arcilla y luz cálida. Solo ideas y primitivas (partes y mallas propias, sin assets de terceros). El anillo ocupa un círculo de radio 35 studs: el interior libre alcanza ≈ 14,5 studs de radio (los atajos llegan hasta 18,77 y una casilla de 6×6 girada como sea sobresale hasta media diagonal, 3·√2 ≈ 4,24: 18,77 − 4,24 ≈ 14,5), y alrededor queda el borde de la isla (las esquinas exteriores del anillo llegan a 35 + 4,24 ≈ 39,2).

| Zona | Casillas | Idea de decorado | Qué aporta al juego |
|---|---|---|---|
| Playa de salida | 28, 1 a 7 | Arena clara, tres palmeras y tumbonas de bloques, una pequeña barca de madera en la orilla. La casilla 1 con un arco de bloques tipo "meta". | Entrada al tablero; bifurcación A (casilla 3) con un cartel de madera que indica el atajo. Casilla 5 (Loss) junto a un charco o ola de arcilla. |
| Pueblo de bloques | 8 a 14 | Casitas de bloques de colores apagados con tejados de fieltro, una plazoleta con farolillos cálidos en la casilla 8 (Star). | Zona de mayor densidad de Coins: ambiente más "vivo" y farolas cálidas para el atardecer. |
| Cala y puente | 15 a 21 | Laguna de agua suave dentro del anillo, un embarcadero de tablones, juncos y luciérnagas (partículas discretas). Bifurcación B en la casilla 17. | Zona tranquila; el atajo B cruza por un puente de madera. Casilla 15 (Event) con una fogata de bloques. |
| Colina del faro | 22 a 27 | Una colina baja de "fieltro" con un faro de bloques, hojas que caen, rocas de arcilla; la casilla 22 (Star) a sus pies. | Hito visual para orientar la cámara; posición ideal para la Star más lejana al inicio. |
| Plaza central | interior, r < 14,5 | Fuente o volcán de juguete de arcilla en el centro, con un anillo de arena; los atajos A y B pasan por el borde como arcos. | Punto de referencia desde cualquier casilla; el interior no tiene casillas, solo decorado y la cámara general de resultados. |
| Borde de isla | r > 39,2 | Arena en pendiente suave, palmeras y rocas pequeñas, mar plano alrededor; la base del greybox sobresale `Config.Greybox.BaseMargin` = 15 studs del anillo. | Delimita el mapa para que nadie se salga; la cámara de vuelo queda dentro de unos 100 studs de diámetro. |

Notas de decorado:
- Mantener libres los 6×6 studs de cada casilla y los conectores (nada que sobresalga ni tape el hueco).
- El decorado va por zonas con colores limitados (paleta pocas tonalidades), para que las casillas (Coins amarillo, Loss rojo, Star dorado, Event azul) sigan destacando.
- Presupuesto: 20 000 triángulos y 2 048 studs por lado (AGENTS.md); la isla es muy pequeña frente al límite de lado.

## 7. Riesgos

- **Partida demasiado larga con 8 jugadores.** Con el límite de 10 s por turno, el tablero por ronda son ≈ 2,00 min en el peor caso. La partida entera (17,26 min con minijuegos de 45 s) está en el límite alto del objetivo si todos agotan el turno, y con minijuegos de 60 s pasaría de 20 min. Mitigación: tirar solo cuando se agote el tiempo, límite de turno ajustable por `Config.Turn.TimeLimitSeconds`, menos sobrecarga entre turnos.
- **Espera en turnos.** Cada jugador espera 7 turnos ajenos (≈ 15 s cada uno en el peor caso) ≈ 105 s entre su turno y el siguiente en cada ronda. Mitigación del GDD: emotes, reacciones y pronóstico con monedas; cámara que sigue al activo con transiciones cortas.
- **Casillas de atajo cerca del anillo (corregido en datos).** Con los atajos curvados, las casillas 4 y 29 están a 9,88 studs (antes 6,17), igual que 9-32, 18-33 y 23-36; ningún otro par no enlazado baja de 12 studs. `Board.validate` exige ahora `Config.Board.MinTileClearance` = 9,5 entre casillas no enlazadas (error `tiles_too_close`). Aun así, revisar en Studio que el atajo no parezca pisable desde el anillo.
- **Estimación basada en suposiciones.** La decisión media (4 s), la sobrecarga por turno (2 s), y la pausa de 0,35 s no están verificadas (el WalkSpeed de 16 sí se midió en Studio el 2026-11-28, junto con JumpPower 50 y el personaje ≈ 4,75 × 5,57 × 2,91 studs); hay que medirlas en Studio con jugadores reales antes de decidir la duración de los minijuegos.
- **Diseño del atajo.** El atajo ahorra solo 2 casillas y 2,87 studs; si se quiere que sea una decisión importante, hace falta valor dentro del atajo. Equilibrado en `BoardData` (respetando `KindCounts`): cada atajo lleva una Star y una Loss (riesgo y recompensa). Falta comprobar en partidas reales si basta para que la decisión pese.

## 8. Qué comprobar al recorrerlo en Studio

1. Con `rojo serve` (o `build.rbxl`), la salida en la casilla 1 (x = 35, z = 0) y la fila 1 → 28 en sentido horario visto desde arriba.
2. Medir el `WalkSpeed` por defecto y la altura/anchura del personaje (`print`), y confirmar las cifras de la sección 5.
3. Recorrer una vuelta completa a pie y cronometrar (esperado ≈ 13,71 s sin pausas a 16 studs/s) y un atajo (≈ 51,99 studs).
4. Ver desde la cámara de turnos si las casillas de 6×6 se distinguen por color y, cuando exista el movimiento por casillas que aplique `TileSlots` (hoy no se usa), si los jugadores repartidos (hasta 8 por casilla) se distinguen; mientras tanto, comprobar con varios clientes que no colisionan entre sí.
5. Comprobar los extremos de los atajos: 3 → 29 / 32 → 10 y 17 → 33 / 36 → 24 (casillas cercanas a 9,88 studs: 4-29, 9-32, 18-33, 23-36).
6. Que las bifurcaciones 3 y 17 se vean y se entiendan (casilla Neutral, `next[1]` sigue el anillo, `next[2]` entra al atajo).
7. Que el centro quede libre (≈ 14,5 studs de radio) para el decorado y que nada del decorado tape casillas.
8. Cronometrar un turno completo con 2 y con 8 jugadores para ajustar la sobrecarga y la espera real.
9. Rendimiento en móvil con el decorado de las zonas de la sección 6 (presupuesto de triángulos).

## 9. Resultado de la prueba en Studio (2026-11-28)

Playtest de `build.rbxl` con `Config.Dev.ForceMode = "Match"` (solo Studio):
- Salida: `[Server] Modo forzado por Config.Dev.ForceMode: Match`, `[Server] JUEGO-ROBLOX arrancado en modo Match`, `[Board] Greybox creado: 75 partes` (36 casillas + 38 conectores + disco base) y `[Client] JUEGO-ROBLOX arrancado`. Sin errores de nuestro código.
- El jugador aparece sobre la casilla verde de salida.
- Vista cenital: anillo completo y los dos atajos curvados hacia el centro; **ninguna casilla se toca**.
- Medido: `WalkSpeed` 16, `JumpPower` 50, personaje ≈ 4,75 × 5,57 × 2,91 studs.

**Sin comprobar todavía:** vuelta cronometrada a pie, una partida con 2 y con 8 jugadores (Test → Servidor local con varios clientes) y rendimiento en móvil.

**Problemas encontrados:**
1. Varios jugadores no caben en una casilla de 6×6 sin chocar (ver sección 5). *Abordado en parte: ya está en código la ausencia de colisión entre jugadores (`PlayerCollisionService`); el reparto en círculo (`TileSlots`) está calculado y probado pero aún no se aplica. Ambos pendientes de probar con varios clientes en Studio.*
2. Los atajos están desequilibrados: el A tiene una estrella (31) y el B solo una pérdida (34). *Corregido en datos: cada atajo tiene 1 Star y 1 Loss (sección 2).*
