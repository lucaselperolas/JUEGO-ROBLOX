# GDD — Juego de fiesta (nombre provisional)

> Documento vivo. Estado: **diseño aprobado por el autor, pendiente de revisión final del MVP.**
> Las cifras marcadas como *estimación* se revisan al terminar el primer minijuego.

## 1. Visión

Juego de fiesta para Roblox con **tablero y minijuegos**, para **2 a 8 jugadores**, inspirado en el formato de los juegos de fiesta clásicos pero con identidad propia. Una partida dura 15–20 minutos. El juego debe sentirse **muy bonito, único y relajante**.

- **Plataformas:** PC y móvil (UI pensada primero para táctil).
- **Servidores:** lobby con salas públicas y por código; cada partida corre en su propio servidor.
- **Voz:** chat de voz opcional; el juego funciona igual sin ella.

## 2. Pilares (máximo 3)

1. **Bonito y relajante.** Identidad visual de diorama acogedor, ritmo calmado, música suave.
2. **Diversión social.** Remontadas, momentos graciosos y voz para jugar con amigos.
3. **Variedad sin repetición.** Catálogo amplio de minijuegos que no se repiten en partidas seguidas.

## 3. Bucles

**Bucle de 30 s:** tirar el dado, moverse, resolver una casilla o jugar un minijuego corto.

**Bucle de sesión (≈18 min, 6 rondas):**
1. Lobby: elegir o crear sala, personalizar personaje.
2. Ronda: turnos individuales en el tablero (límite 10 s por turno) → minijuego para todos.
3. Ronda final con eventos de remontada.
4. Resultados: gana quien tenga más estrellas (las monedas desempatan). Recompensas guardadas y vuelta al lobby.

## 4. Tablero y turnos

- Turnos **individuales** con límite de 10 s; si no se tira, el dado se lanza solo.
- La cámara sigue al jugador activo con transiciones cortas.
- Mientras esperan, los demás pueden usar emotes/reacciones y un **mini-pronóstico** opcional con monedas.
- Casillas: monedas, evento, trampa, atajo, objeto. Sin ventajas de pago.
- *Estimación:* 8 turnos × 10–15 s ≈ 1,5–2 min de tablero por ronda + ≈1 min de minijuego.

## 5. Catálogo de minijuegos (12 para el lanzamiento)

Mecánicas clásicas con **nombre, arte y reglas propios**. Cada uno debe funcionar de 2 a 8 jugadores o declarar un mínimo.

| # | Nombre provisional | Tipo | Duración |
|---|---|---|---|
| 1 | Pista Resbalosa | Todos contra todos | 45 s |
| 2 | Suelo Esponjoso | Todos contra todos | 60 s |
| 3 | Lluvia de Caramelos | Todos contra todos | 40 s |
| 4 | Rodillo Loco | Todos contra todos | 45 s |
| 5 | Tira y Afloja Gigante | Equipos | 30 s |
| 6 | Relevo de Cajas | Equipos | 60 s |
| 7 | Tiro al Globo | Equipos | 45 s |
| 8 | El Gigante | Uno contra todos | 50 s |
| 9 | Cazador de Sombras | Uno contra todos | 60 s |
| 10 | Torre Común | Cooperativo | 60 s |
| 11 | Puente Roto | Cooperativo | 50 s |
| 12 | Memoria de Luces | Habilidad rápida | 30 s |

**Hito jugable (6 minijuegos): 1, 2, 3, 5, 8 y 12.** Los otros 6 entran por lotes.

## 6. Progreso y monetización

**Gratis (se gana jugando):** monedas por puesto, nivel de jugador, pase de temporada gratuito, logros y rachas diarias suaves.

**Robux (solo cosmético o comodidad):** emotes, poses de victoria, efectos de pasos, estelas, skins de dado y ficha, marcos y títulos; pase de temporada premium; VIP (salas privadas, color de nombre); salas privadas de pago; suscripción mensual opcional; anuncios con recompensa opcionales.

**Reglas:**
- Nada compra ventaja en el tablero ni en los minijuegos.
- Sin cofres aleatorios de pago en el MVP. Si llegan: probabilidades visibles y vía gratuita en regiones restringidas (`PolicyService`).
- Precios leídos del catálogo de Roblox, nunca fijos en el código.
- Toda compra la concede el servidor, es idempotente y se guarda antes de confirmarla.
- La monetización entra **después** de que la partida sea divertida.

## 7. Dirección de arte: diorama acogedor

- Mundos como **maquetas en miniatura** con materiales tipo madera, fieltro y arcilla.
- Paleta limitada y coherente; luz cálida de atardecer; `Atmosphere`, `Bloom` y corrección de color sutiles; profundidad de campo suave.
- Movimientos lentos, animaciones con rebote amable, partículas discretas (hojas, luciérnagas).
- Música ambiental suave y efectos redondos, sin estridencias.
- Primer tablero: **isla de juguete** (arena, palmeras, casitas de bloques). Decisión fácil de cambiar.
- Dos niveles de calidad: completa en PC y ligera en móvil, conservando paleta y ambiente.
- Límites técnicos: 20 000 triángulos y 2 048 studs por lado; pocos materiales y texturas pequeñas.

## 8. Servidores y salas

Un único place con **dos modos**:
- **Lobby:** servidor normal. Partida rápida, crear sala, unirse con código. No decide nada del juego.
- **Partida:** servidor reservado abierto por teletransporte con los datos de la sala (jugadores, tablero, reglas). Existe solo mientras dura la partida.
- Salas de 2 a 8 con anfitrión; las de código son privadas. Al terminar, los jugadores vuelven al lobby con las recompensas ya guardadas.

## 9. Voz

Activada por servidor (Experience Settings → Communication) y solo para jugadores que cumplan los requisitos de Roblox (13+, verificación de edad, activación propia). En el MVP se usa la **voz por defecto de Roblox**, que ya incluye silenciar; un botón propio exigiría `UseAudioApi`. El servidor reservado de la partida aísla la voz sin código extra. Ninguna mecánica depende de hablar: se coordina con reacciones, emotes y chat de texto. Ver `docs/research/voz.md`.

**Sin verificar (probar en un place publicado con cuentas reales):** continuidad de la voz al teletransportar, ocultar el icono de Roblox, lista de países con verificación y obligaciones de moderación.

## 10. Seguridad y calidad

- Servidor autoritativo: dados, movimiento, puntos y resultados.
- Cada remote valida tipo, rango y frecuencia.
- Modelo de amenazas antes de la tienda: duplicación de compras, spam de remotes, teletransporte/velocidad en minijuegos.
- Tests puros (Lune) de puntuación, orden de turnos, reparto de equipos y economía.
- Pruebas multijugador con 2, 5 y 8 clientes y con desconexión a mitad de partida.

## 11. Qué NO hará el juego

- No usará nombres, logos, personajes, música, sonidos ni escenarios de Nintendo ni de ningún otro juego. Los guiños son originales.
- No venderá ventajas de juego.
- No incluye en el MVP: dragones y cruces, cofres aleatorios de pago, más de un tablero, bots.

## 12. Riesgos

- **Alcance:** 12 minijuegos pulidos es el mayor coste. Se mitiga con hitos de 6 y 12.
- **Rendimiento en móvil** con efectos de luz y 8 jugadores.
- **Reparto de equipos** con 5 o 7 jugadores y desconexiones.
- **Voz:** depende de requisitos de Roblox no verificados aún.
- **Espera en turnos** con 8 jugadores: mitigada con límite de tiempo, reacciones y pronóstico.
