# Hoja de ruta (estimación)

> Estimaciones de una persona con ayuda del agente. **Son orientativas y se recalibran al terminar el primer minijuego.** Sprint = 2 semanas.

## Hito 0 — Cimientos
Hecho: repo, toolchain, CI en verde (PR #1 fusionado).

## Hito 1 — Arquitectura y vertical slice (Fases 2–3) · ≈ 2 sprints
- Dos modos (lobby/partida) y máquina de estados de partida con tests.
- Arranque único por lado, servicios con `Init`/`Start`, config en módulos de datos.
- Tablero en greybox recorrible con turnos y dado.
- **Salida:** una partida vacía recorre lobby → rondas → resultados con 2 clientes en Studio.

## Hito 2 — Primer minijuego y calibración · ≈ 1 sprint
- Un minijuego completo (Memoria de Luces o Lluvia de Caramelos) para medir el coste real.
- **Salida:** tiempo real por minijuego anotado y estimaciones revisadas.

## Hito 3 — Partida completa con 6 minijuegos · ≈ 4–5 sprints
- Minijuegos 1, 2, 3, 5, 8 y 12; tablero con casillas y eventos; reparto de equipos; desconexiones.
- Datos de jugador con ProfileStore y red validada.
- **Salida:** playtest con amigos de una partida completa de 6 rondas.

## Hito 4 — Arte y ambiente (Fases 4–5) · ≈ 3 sprints, en paralelo con el hito 3
- Kit modular en Blender, isla de juguete, iluminación de diorama, versión ligera para móvil.
- **Salida:** primer tablero vestido, fluido en móvil de gama baja emulado.

## Hito 5 — UI, voz y tienda gratuita (Fases 6–7) · ≈ 3 sprints
- HUD y menús móvil primero, tutorial de 60 s, voz opcional, progreso gratuito.
- Modelo de amenazas antes de la tienda.

## Hito 6 — Resto de minijuegos y monetización (hasta 12) · ≈ 6–8 sprints
- Minijuegos 4, 6, 7, 9, 10 y 11, por tandas.
- Tienda de cosméticos, pase de temporada, VIP y salas privadas.

## Hito 7 — QA y lanzamiento (Fases 8–9) · ≈ 2–3 sprints
- Rendimiento, seguridad, pruebas con 8 clientes, ficha del juego y publicación (la confirmas tú).

**Total orientativo hasta 1.0:** entre **6 y 9 meses**. El primer momento en que se puede jugar una partida completa con amigos es al final del hito 3.
