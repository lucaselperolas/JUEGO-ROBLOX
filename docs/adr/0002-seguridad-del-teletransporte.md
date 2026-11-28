# ADR-0002: Seguridad del teletransporte y datos de la sala

- **Estado:** Propuesta — pendiente de verificar (depende de la documentación de MemoryStore, no investigada, y del tamaño del teleport data)
- **Fecha:** 2026-11-28

## Contexto

La documentación oficial indica que `SetTeleportData` es para datos "básicos, no seguros": son visibles para el cliente y no están cifrados, y `LaunchData` se considera entrada no confiable (`docs/research/servidores-reservados.md`, sección 4). Con un único place (ADR-0001), el ajuste "Secure within universe only" no protege, así que un cliente malicioso no queda frenado por el control de acceso de la plataforma.

Estado de lo investigado:
- Verificado: `PrivateServerId` lo fija Roblox y sirve como clave de sala.
- **NO VERIFICADO:** documentación de MemoryStore (TTL y límites). La investigación pide leerla antes de implementar.
- **NO VERIFICADO:** máximo de jugadores por teletransporte y tamaño máximo del teleport data (el límite de 16 KB que circula en la comunidad no es oficial).

## Decisión

1. **El teleport data no es autoridad.** Solo viaja un `matchId` opaco. No se pasan jugadores, tablero, reglas, ranking ni recompensas.
2. **La configuración de la sala vive en el servidor/almacén.** Antes de teletransportar, el lobby escribe la configuración (UserIds esperados, tablero, reglas) en MemoryStore (o DataStore) con clave igual al GUID de `ReservedServerId`, con TTL para no dejar datos huérfanos. El servidor de partida lee `game.PrivateServerId` y carga esa configuración.
3. **Validación al llegar** (servidor de partida, en `PlayerAdded`): el `UserId` debe estar en la lista esperada de la sala; si no, se expulsa o se devuelve al lobby. Si `GetJoinData().TeleportData` trae algo, se valida tipo y longitud (`table`, `matchId` string de longitud acotada) y que coincide con la sala cargada.
4. **El `ReservedServerId` nunca se entrega al cliente.** El código de sala lo valida el lobby en servidor (charset y longitud fijos, límite de intentos por jugador). Solo el anfitrión puede empezar, comprobado en servidor.
5. Rate limit por jugador en los remotes de crear sala, unirse con código y empezar.
6. Un jugador que no llega: la partida espera con timeout (la investigación sugiere 20-30 s, diseño propio), arranca si hay al menos 2 y trata a los ausentes como desconectados (misma lógica que una desconexión a mitad de partida).
7. Las recompensas se guardan en DataStore en el servidor de partida antes de volver al lobby.

## Alternativas

- **Meter la configuración en el teleport data:** descartada; es manipulable por el cliente.
- **Confiar en "Secure within universe only":** no aplica al start place; solo sería una capa extra con dos places (plan B del ADR-0001).
- **DataStore en lugar de MemoryStore:** posible; MemoryStore es más adecuado para datos efímeros con caducidad, pero hay que confirmarlo leyendo su documentación (pendiente).

## Consecuencias

**Positivas**
- Un cliente que falsee el teleport data no obtiene ventajas ni acceso a salas ajenas.
- La privacidad de las salas por código depende solo de decisiones del servidor.

**Negativas / riesgos**
- Depende de un almacén externo al servidor de partida: si la escritura falla antes del teletransporte, no se debe teletransportar.
- Límites y TTL de MemoryStore sin verificar; el diseño debe ajustarse tras leer su documentación.
- El timeout de llegada (20-30 s) es una propuesta propia, no un comportamiento oficial.

**Pendiente de verificar**
- Documentación de MemoryStore (TTL, límites de tamaño y de operaciones).
- Tamaño máximo del teleport data (se mantiene diminuto por precaución).
- Cuántos jugadores admite una llamada a `TeleportAsync`.

## Relacionadas

- ADR-0001 (un place, dos modos), ADR-0004 (la lógica de la sala se prueba sin teletransportar).
- Fuente: `docs/research/servidores-reservados.md` secciones 3, 4 y 6.
