# ADR-0004: Lógica de partida pura y testeable

- **Estado:** Aceptada
- **Fecha:** 2026-11-28

## Contexto

El GDD (sección 10) pide tests puros con Lune de puntuación, orden de turnos, reparto de equipos y economía, y pruebas con desconexiones a mitad de partida. La investigación de servidores (`docs/research/servidores-reservados.md`, sección 5) recomienda separar la lógica en módulos con dependencias inyectadas para probarla sin teletransportar.

Estado actual en `src/shared`:
- `MatchStateMachine.luau`: estados `Lobby -> Starting -> Round (BoardTurns -> Minigame -> RoundResults) -> FinalResults -> Closing`. Las operaciones inválidas devuelven un `Result` con código de error en vez de lanzar excepciones. Los desconectados conservan sus puntos y se les saltan los turnos. La clasificación ordena por estrellas, desempata por monedas y luego por orden de llegada.
- `TurnOrder.luau`: turnos individuales con límite de tiempo, dado automático al agotarse y salto de jugadores desconectados.
- Ambos declaran en su cabecera que no usan APIs de Roblox.
- En el árbol de trabajo hay además `tests/Runner.luau`, `tests/run.luau` y `tests/specs/` (aún sin confirmar en git).

## Decisión

1. La máquina de estados y el orden de turnos son **lógica pura**: sin APIs de Roblox (sin `task`, `os.clock`, `Players`, etc.).
2. **El tiempo se inyecta** como parámetro (`now`, en segundos) y **la aleatoriedad se inyecta** como función `rng(min, max)`; el módulo no lee reloj ni genera números por su cuenta.
3. Las funciones devuelven resultados con código de error en lugar de lanzar excepciones, de modo que el servidor decide cómo reaccionar ante entradas inválidas.
4. Los tests corren con **Lune** y un **mini-runner propio** (`tests/Runner.luau`, `tests/run.luau`, specs en `tests/specs/`), sin dependencias externas.
5. Las capas de Roblox (servicios del servidor) son una envoltura fina que conecta eventos reales (reloj, jugadores, remotes) con esta lógica.

## Alternativas

- **Jest Lua / TestEZ dentro de Studio:** exige ejecutar Roblox; más lento y difícil en CI. Queda como opción para pruebas que sí necesiten el motor.
- **Lógica mezclada con servicios de Roblox:** no se puede probar sin motor ni reproducir casos de desconexión o tiempo agotado de forma determinista.
- **Librería de tests externa:** descartada de momento (`AGENTS.md`: no instalar librerías sin revisar su fuente y pedir confirmación).

## Consecuencias

**Positivas**
- Tests deterministas y rápidos de turnos, tiempos agotados, desconexiones y desempates.
- Reutilizable por servidor y, si hiciera falta, por cliente.

**Negativas / riesgos**
- Hay que mantener la disciplina de no introducir APIs de Roblox en estos módulos.
- Decisión de diseño abierta (marcada en `MatchStateMachine.canContinue`): qué hacer si los jugadores conectados bajan del mínimo. Hoy solo se informa.
- El runner propio es código que mantener.
- Al escribir este ADR, `tests/` aún no figuraba en git; este ADR no asume que los tests pasen, solo la decisión de estructura.

## Relacionadas

- ADR-0003 (capas), ADR-0006 (valores en `Config`).
- Fuentes: `src/shared/MatchStateMachine.luau`, `src/shared/TurnOrder.luau`, `docs/GDD.md` sección 10.

## Actualización 2026-11-28

Nota posterior; el texto anterior se conserva tal como se aceptó. La advertencia de «tests/ aún no figuraba en git» ya no aplica: `tests/` está en git y se ejecuta en CI (`lune run tests/run`). La lógica pura cubierta incluye ahora también el tablero (`Board`, `BoardData`, `GreyboxLayout`) y el reparto en casilla (`TileSlots`).
