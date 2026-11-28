# ADR-0001: Un único place con dos modos (lobby y partida)

- **Estado:** Aceptada (con puntos abiertos listados abajo; ninguno bloquea la implementación)
- **Fecha:** 2026-11-28

## Contexto

El GDD (sección 8) define un lobby con salas públicas y por código, y partidas de 2 a 8 jugadores donde cada partida corre en su propio servidor. `docs/DECISIONES.md` registró "un place con dos modos" como decisión del autor, marcada "a verificar en la Fase 2". La investigación `docs/research/servidores-reservados.md` la verificó contra la documentación oficial de Roblox (TeleportService, TeleportOptions, DataModel, Player).

Hechos verificados en esa investigación:
- `TeleportAsync` con `TeleportOptions.ReservedServerId` (un GUID propio de `HttpService:GenerateGUID(false)`) abre un servidor reservado del mismo place. No hace falta `ReserveServer` ni código de acceso (están deprecados).
- Se distingue el modo en el servidor con `game.PrivateServerId` y `game.PrivateServerOwnerId`, que fija Roblox y el cliente no controla:
  - Público (lobby): `PrivateServerId == ""`.
  - Reservado (partida): `PrivateServerId ~= ""` y `PrivateServerOwnerId == 0`.
  - VIP (servidor privado de pago): `PrivateServerId ~= ""` y `PrivateServerOwnerId ~= 0`.

## Decisión

Un único place con dos modos, decididos al arrancar el servidor:

1. **Lobby:** servidor público. Partida rápida, crear sala, unirse con código. No decide nada del juego.
2. **Partida:** servidor reservado abierto por el servidor del lobby con `TeleportAsync` + `ReservedServerId`. Existe mientras dura la partida.
3. El modo se detecta **solo** con `PrivateServerId` / `PrivateServerOwnerId`, nunca con el teleport data (no es fiable, ver ADR-0002).
4. El caso VIP (`PrivateServerOwnerId ~= 0`) se trata explícitamente en el detector. Si no se activan servidores privados de pago en el place, no aparece. Qué hacer con él (lobby privado o bloqueo) es una decisión pendiente.
5. La vuelta al lobby usa `TeleportAsync(game.PlaceId, players)` sin `ReservedServerId`. Las recompensas se guardan en DataStore antes de teletransportar; no viajan en el teleport data.
6. Reintentos: los del ejemplo oficial `SafeTeleport` (5 intentos, 1 s de espera, 15 s para `Flooded`); solo se reintenta `Failure` y `Flooded`.
7. Para probar en Studio se usa un atributo de configuración de desarrollo que fuerza el "modo partida", porque `PrivateServerId` y `JobId` se comportan distinto en pruebas.

## Alternativas

- **Dos places en el mismo universo (Lobby como start place, Partida como place secundario) con "Secure within universe only".** Añade protección de acceso a nivel de plataforma y permite "Max Players" distinto por place. Coste: dos places que mantener y publicar, con código compartido por Rojo (`src/shared`). **Es el plan B:** usa exactamente la misma API (`TeleportAsync` + `ReservedServerId`) y solo cambia el `placeId` de destino. Se migra si el control de acceso o la capacidad dan problemas.
- **Un servidor = una partida sin lobby:** descartada; no permite salas por código ni partida rápida (GDD sección 8).

## Consecuencias

**Positivas**
- Un solo despliegue y un solo place que publicar.
- Servidores reservados reales: la voz y el estado de la partida quedan aislados de otros jugadores sin código extra (ver ADR-0005).
- El paso al plan B es barato: cambia el `placeId`, no la API.

**Negativas / riesgos**
- Con un único place (el start place), el ajuste de acceso "Secure within universe only" no protege (la doc lo describe para places que no son el start place). La seguridad descansa en validar en el servidor de partida (ADR-0002).
- Capacidad: "Max Players" es un ajuste del place y vale para ambos modos. Cómo tener un lobby grande y una partida de 8 es **NO VERIFICADO**; puede resolverse validando en servidor y rechazando exceso.

**Puntos abiertos (NO VERIFICADO en `docs/research/servidores-reservados.md`)**
- Máximo de jugadores por llamada a `TeleportAsync` (irrelevante para 2-8).
- Exclusividad entre `ReservedServerId`, `VipServerId` y `ServerInstanceId` (mientras tanto, fijar solo uno).
- Cierre automático del servidor reservado al quedar vacío.
- Comportamiento de `ReservedServerId` en playtest: confirmarlo empíricamente.

## Relacionadas

- ADR-0002 (seguridad del teletransporte), ADR-0005 (voz).
- Fuentes: `docs/GDD.md` sección 8, `docs/DECISIONES.md`, `docs/research/servidores-reservados.md` secciones 1, 2, 3, 5 y 6.
