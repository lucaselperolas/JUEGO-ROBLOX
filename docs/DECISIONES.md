# Registro de decisiones

Formato: decisión · alternativas · motivo. Fecha de las decisiones: 2026-11-28.

## Proceso y herramientas
- **Toolchain con Rokit** (Rojo 7.7.1, Wally, Selene, StyLua, Lune, luau-lsp) · alternativas: instalar a mano · Motivo: versiones fijadas en `rokit.toml` y CI reproducible.
- **CI sin acciones de terceros** (Rokit descargado del release oficial) · alternativas: action de terceros sin revisar · Motivo: regla de no instalar a ciegas.
- **Skills instaladas (46, todas gratuitas, MIT/Apache)** en `~/.claude/skills`, fuera del repo: 23 de `EL4CTEO/roblox-skills`, `roblox-building`, 8 de `blender-skills` y 14 de la biblioteca genérica · Descartadas: `MSayib/roblox-dev-skill` (solapa), MCP de Blender (se decide en la Fase 4), Trove/ProfileStore/Blink/Fusion (Fases 6–7).
- **Repo público** por decisión del autor, tras revisar que no hay secretos.

## Concepto
- **Juego de fiesta con tablero y minijuegos** · alternativas: obby cooperativo, supervivencia por oleadas, tycoon-roguelite, criador de dragones · Motivo: elección del autor. Los dragones pasan al backlog.
- **Hasta 8 jugadores** · alternativas: 4, 2–6 · Motivo: elección del autor; condiciona el ritmo de turnos.
- **Turnos individuales con límite de 10 s** · alternativas: ronda simultánea, equipos de 2 · Motivo: elección del autor (fidelidad al formato); se mitiga la espera con reacciones y pronóstico.
- **Servidores: un place con dos modos (lobby y partida)** · alternativas: dos places, un servidor = una partida · Motivo: un solo despliegue y servidores reservados reales con salas por código. *A verificar en la Fase 2.*
- **Catálogo de 12 minijuegos para el lanzamiento, hito de 6** · alternativas: pocos minijuegos · Motivo: petición del autor de que se sienta completo; hito intermedio para probar pronto.
- **Identidad visual: diorama acogedor** · alternativas: papercraft, libro de cuentos, cartoon genérico · Motivo: único, relajante y viable en Roblox.
- **Monetización solo cosmética y de comodidad, sin ventajas** · alternativas: ventajas de pago, cofres aleatorios · Motivo: en un juego de fiesta la ventaja de pago rompe la partida; los cofres exigen probabilidades visibles y vía gratuita.
- **Sin elementos de Nintendo** · Motivo: propiedad intelectual; Roblox retira juegos que la infringen. Se conservan las mecánicas y el formato como inspiración.

## Pendientes de verificar
- Requisitos de edad y ajustes de la voz (documentación oficial).
- Servidores reservados al mismo place: apertura y tiempos de espera.
- Rendimiento de profundidad de campo y luz en móvil de gama baja.

## Fase 2 — decisiones por defecto de la partida (2026-11-28)
Tomadas para poder cerrar el servicio; todas son fáciles de cambiar con tests.
- **Bajar del mínimo de jugadores a mitad de partida** → pasa a resultados finales. Motivo: no dejar una partida injugable colgada.
- **Empate total** → se comparte la victoria. Motivo: lo más simple y justo; un desempate extra se puede añadir después.
- **Orden de turnos** → el de llegada, sin rotar. Motivo: predecible para el MVP.
- **Movimiento tras la tirada** → sin plazo propio todavía; se decide en la Fase 3 con el tablero.
- **Ganador desconectado y recompensas** → se decide en la Fase 6 con los datos de jugador.
- **Jugadores no esperados** → se rechazan; la lista de esperados real vendrá del lobby con el teletransporte (ADR-0002).
- **Minijuego en la Fase 2** → simulado, de duración fija, sin puntuación.

## Prueba en Studio (2026-11-28, Studio 0.748, `build.rbxl` abierto con "Abrir desde archivo")
**Verificado en playtest (Play):**
- El servidor arranca en **modo Lobby** (`PrivateServerId` vacío): `[Server] ... arrancado en modo Lobby` y `[Lobby] Servidor de lobby listo; no se crea ninguna partida.`
- El cliente arranca: `[Client] JUEGO-ROBLOX arrancado`.
- Los `require` por instancia, la estructura `Services`/`Controllers` de Rojo y `Lifecycle` (Init/Start) funcionan sin errores de nuestro código.
- Aviso ajeno: `ContentId rbxassetid://81504106 ... not found` (Studio; nuestro código no referencia assets).

**Aún sin probar:**
- Modo Partida (`MatchRunnerService`) y VIP en Studio: falta el atributo de desarrollo que fuerza el modo (ADR-0001, punto 7).
- Los eventos `Players` y `Heartbeat` con jugadores reales y varios clientes.
- `luau-lsp` sobre los scripts de arranque.
- El plugin de Rojo no se instaló: `rojo plugin install` falla con Studio instalado en `Program Files`; se prueba abriendo `build.rbxl`.

## Fase 3 — tablero de la isla (2026-11-28)
- **Forma: circuito con atajos** · alternativas: camino con bifurcaciones, circuito simple · Motivo: todos vuelven a pasar por las mismas zonas, la estrella puede moverse y nadie queda descartado por distancia.
- **Atajos libres, sin peaje** · alternativa: casilla de atajo con coste o suerte · Motivo: elección del autor; mantiene la decisión del jugador sin otra regla que equilibrar.
- **Tipos de casilla del MVP: monedas, pérdida, estrella, evento y neutra** · alternativa: añadir casilla de atajo y de objeto · Motivo: pocos tipos bien hechos; el resto al backlog.
- **36 casillas: anillo de 28 + 2 atajos de 4** (bifurcaciones en 3 y 17, que vuelven a 10 y 24) · alternativas: 24 o 48 · Motivo: con dado 1–6 y 6 rondas cada jugador recorre ~21 casillas, casi una vuelta.
- **El tablero es un dato** (`BoardData.luau`) validado por tests y construido por código, no colocado a mano en Studio · Motivo: cambios rápidos y comprobables, y el mismo dato sirve para la lógica y para el greybox.
