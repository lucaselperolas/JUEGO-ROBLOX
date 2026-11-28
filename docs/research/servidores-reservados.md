# Investigación: servidores reservados (un place, dos modos)

Fecha: 2026-11-28. Objetivo: validar el diseño del GDD sección 8 (lobby en servidor público, partida en servidor reservado del mismo place, 2-8 jugadores, salas por código privadas, vuelta al lobby).

Criterio: manda la documentación oficial. Lo que solo aparece en skills o foros se marca **NO VERIFICADO**.

## Fuentes oficiales consultadas
- https://create.roblox.com/docs/projects/teleporting (guía de teletransporte)
- https://create.roblox.com/docs/reference/engine/classes/TeleportService
- https://create.roblox.com/docs/reference/engine/classes/TeleportOptions
- https://create.roblox.com/docs/reference/engine/classes/DataModel (PrivateServerId, PrivateServerOwnerId, JobId)
- https://create.roblox.com/docs/reference/engine/classes/Player (GetJoinData)
- https://create.roblox.com/docs/reference/engine/enums/TeleportResult
- Secundarias (no oficiales, solo orientativas): DevForum, hilo "TeleportPartyAsync supports 50 players..."; skills locales roblox-teleport-matchmaking y roblox-security.

## 1. API a usar

| API | Dónde | Notas verificadas |
| --- | --- | --- |
| `TeleportService:TeleportAsync(placeId, players, teleportOptions?)` | Servidor | Yield. Solo desde servidor (el `Teleport()` de cliente está deprecado). |
| `TeleportOptions.ReservedServerId` (string) | Servidor | GUID de `HttpService:GenerateGUID(false)`. El primer teletransporte con un ID nuevo crea el servidor; reutilizar el ID envía a más jugadores al mismo. |
| `TeleportOptions:SetTeleportData(variant)` / `GetTeleportData()` | Servidor | Datos "básicos, no seguros", visibles para el cliente y sin cifrar. |
| `Player:GetJoinData().TeleportData` | Servidor (destino) | Lectura al llegar. También trae `SourcePlaceId`. |
| `TeleportService:GetLocalPlayerTeleportData()` | Cliente (destino) | Solo informativo en cliente. |
| `TeleportService.TeleportInitFailed(player, teleportResult, errorMessage, placeId, teleportOptions)` | Servidor | Se dispara cuando un teletransporte que parecía empezar falla al final sin lanzar error; el jugador se queda en el servidor. |
| `Enum.TeleportResult` | | Success, Failure, GameNotFound, GameEnded, GameFull, Unauthorized, Flooded, IsTeleporting. |

Deprecados (no usar): `ReserveServer`, `ReserveServerAsync`, `TeleportOptions.ReservedServerAccessCode`, `TeleportOptions.ShouldReserveServer`, `Teleport`, `TeleportPartyAsync`, `TeleportToPlaceInstance`, `TeleportToPrivateServer`.
Conclusión: **no hace falta `ReserveServer`/código de acceso**. Basta un GUID propio en `ReservedServerId`.

`TeleportOptions` también tiene `VipServerId`, `ServerInstanceId` y `ForcePublicServer`. La guía describe `ReservedServerId`, `VipServerId` y `ServerInstanceId` como destinos alternativos. La regla "como máximo uno a la vez" la cita la skill local; **NO VERIFICADO** en la doc oficial (por seguridad, fijar solo uno).

### Lobby -> partida (servidor)

```luau
--!strict
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")

local ATTEMPTS = 5
local RETRY_DELAY = 1

-- Devuelve el id de la sala reservada si el teletransporte se aceptó.
local function startMatch(placeId: number, players: { Player }, matchId: string): string?
	local reservedId = HttpService:GenerateGUID(false)
	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = reservedId
	options:SetTeleportData({ matchId = matchId }) -- solo una referencia, no el estado de la sala

	for _ = 1, ATTEMPTS do
		local ok, err = pcall(function()
			return TeleportService:TeleportAsync(placeId, players, options)
		end)
		if ok then
			return reservedId
		end
		warn("TeleportAsync falló:", err)
		task.wait(RETRY_DELAY)
	end
	return nil
end

return startMatch
```

### Reintentos de último momento

```luau
--!strict
local TeleportService = game:GetService("TeleportService")

TeleportService.TeleportInitFailed:Connect(function(player, teleportResult, errorMessage, placeId, options)
	if teleportResult == Enum.TeleportResult.Flooded then
		task.wait(15)
	elseif teleportResult == Enum.TeleportResult.Failure then
		task.wait(1)
	else
		warn(`Teletransporte no reintentable [{teleportResult.Name}]: {errorMessage}`)
		return
	end
	pcall(function()
		TeleportService:TeleportAsync(placeId, { player }, options :: TeleportOptions)
	end)
end)
```

Parámetros de reintento (5 intentos, 1 s de espera, 15 s para `Flooded`) vienen del módulo de ejemplo `SafeTeleport` de la guía oficial.

### Vuelta al lobby
`TeleportAsync(game.PlaceId, players)` sin `ReservedServerId`: los jugadores caen en un servidor público del mismo place (el matchmaking de Roblox elige cuál). Se pueden pasar datos con `SetTeleportData`, pero las recompensas deben estar ya guardadas en DataStore antes de teletransportar, no viajar en el teleport data.

## 2. Detectar lobby o partida

Verificado en la doc oficial de `DataModel` (ejemplo "Detecting Private Servers"):

```luau
--!strict
local function serverKind(): "Lobby" | "Match" | "Vip"
	if game.PrivateServerId ~= "" then
		if game.PrivateServerOwnerId ~= 0 then
			return "Vip"
		end
		return "Match" -- servidor reservado
	end
	return "Lobby" -- servidor público
end
```

- Público: `PrivateServerId == ""`.
- Reservado: `PrivateServerId ~= ""` y `PrivateServerOwnerId == 0`.
- VIP (servidor privado comprado): `PrivateServerId ~= ""` y `PrivateServerOwnerId ~= 0`.

Fiabilidad:
- **Fiable:** `PrivateServerId` y `PrivateServerOwnerId`, porque los fija Roblox en el servidor y no los controla el cliente. Es la forma correcta de decidir el modo.
- **No fiable:** el teleport data (lo origina y puede alterar el cliente, ver sección 4). No lo uses para decidir el modo.
- Si el place admite servidores VIP de pago, un servidor VIP también tiene `PrivateServerId`; el caso `PrivateServerOwnerId ~= 0` debe tratarse explícitamente (p. ej. como lobby privado o bloquear). Si no se activan servidores privados en el place, ese caso no aparece. Decisión de diseño pendiente.
- `PrivateServerId` y `JobId` se comportan distinto en pruebas de Studio (guía oficial).

Lectura de la sala en la partida: usar `game.PrivateServerId` como clave de la sala en MemoryStore/DataStore (ver sección 4), no el teleport data.

## 3. Límites, tiempos y fallos

- **Jugadores por teletransporte:** la documentación oficial de TeleportService y de la guía **no indica máximo**. Una fuente secundaria (DevForum, y una skill de terceros) habla de 50 por llamada de grupo. **NO VERIFICADO oficialmente.** Para 2-8 jugadores no es relevante.
- **Capacidad del servidor reservado:** depende del "Max Players" configurado del place (no verificado en esta ronda). Con 8 jugadores por sala, el place debe permitir al menos 8 y el lobby suele querer más; si se quiere lobby grande y partida de 8, hay que comprobar cómo limitar un servidor reservado a 8 (**NO VERIFICADO**; puede resolverse validando en servidor y rechazando exceso).
- **Tamaño del teleport data:** la doc oficial **no establece un límite** en las páginas consultadas. Un límite de 16 KB que circula en la comunidad es **NO VERIFICADO**. Recomendación: mantenerlo diminuto (solo un `matchId`).
- **Tiempos:** la doc no da tiempos de llegada. Hay que asumir latencia variable y diseñar espera con tiempo máximo en la partida (ver abajo). Los reintentos recomendados son los del ejemplo oficial.
- **Fallos:** `TeleportAsync` puede lanzar error (envolver en `pcall`) o fallar después (`TeleportInitFailed`). Resultados posibles: `Failure`, `GameNotFound`, `GameEnded`, `GameFull`, `Unauthorized`, `Flooded`, `IsTeleporting`. Reintentar solo `Failure` y `Flooded`; el resto no se arregla reintentando. La doc no detalla el significado de cada uno.
- **Si un jugador no llega:** la doc oficial no describe el caso. Diseño recomendado (propio, no oficial): la partida guarda la lista esperada de `UserId` (en MemoryStore keyed por `PrivateServerId`), espera con timeout (p. ej. 20-30 s), arranca con quien haya llegado si hay al menos 2 y trata a los ausentes como desconectados (misma lógica que una desconexión a mitad de partida del GDD sección 10). Si el teletransporte de un jugador falla (`TeleportInitFailed` irrecuperable), seguir en el lobby y sacarlo de la sala.
- **Salir y volver:** un jugador que cierra el juego pierde su sitio; si se vuelve a unir, caerá en lobby. Hay que contemplar reconexión como mejora futura (no verificado cómo reunirse con un reservado ya iniciado: habría que teletransportarlo de nuevo con el mismo `ReservedServerId`, que la guía describe como válido mientras el servidor exista).
- **Vida del servidor reservado:** se cierra solo cuando queda vacío (comportamiento conocido, no confirmado textualmente en las páginas consultadas: **NO VERIFICADO**).

## 4. Seguridad

Lo que dice la doc oficial: `SetTeleportData` es para "datos básicos, no seguros", visible al cliente y sin cifrar; no pases datos seguros. Un `GetJoinData` de ejemplo comprueba `SourcePlaceId` contra una lista de places aprobados antes de confiar en el teleport data, y `LaunchData` se considera entrada no confiable.

Reglas para este juego:
1. **Nada de autoridad en el teleport data.** No pasar jugadores, tablero, reglas, ranking ni recompensas como verdad. Pasar como mucho un `matchId` opaco.
2. **Estado real de la sala en el servidor/almacén:** el lobby escribe la configuración (jugadores esperados, tablero, reglas) en un MemoryStore (o DataStore) con clave = el GUID de `ReservedServerId` antes de teletransportar. La partida lee `game.PrivateServerId` y carga esa configuración. Esto es patrón recomendado por la skill local; la doc oficial confirma `PrivateServerId` pero no prescribe el patrón: mantenerlo como decisión de diseño. Añadir TTL para que no queden datos huérfanos (MemoryStore tiene caducidad obligatoria; **ver la documentación de MemoryStore antes de implementar**, no investigada aquí).
3. **Validar al llegar** (servidor de partida): en `PlayerAdded`, comprobar que el `UserId` está en la lista esperada de esa sala. Si no, expulsar o devolver al lobby. Si `GetJoinData().TeleportData` trae algo, validar tipo y longitud (`typeof == "table"`, `matchId` string de longitud acotada) y que coincide con la sala cargada.
4. **Comprobar `SourcePlaceId`:** con un único place será `game.PlaceId`, así que no aporta separación; no es una defensa por sí sola.
5. **Evitar que alguien entre sin código:**
   - Un servidor reservado no aparece en la lista de servidores ni lo asigna el matchmaking público; solo se entra por `TeleportAsync` con su `ReservedServerId`. El GUID es aleatorio y solo lo conoce el servidor, así que el cliente no puede forzarlo desde fuera... pero **un cliente malicioso puede llamar a `TeleportService:Teleport()` por sí mismo** si el control de acceso del place lo permite. La doc oficial describe tres niveles de "Access Control for Places": Fully open, Limited to same universe, **Secure within universe only** (solo teletransportes iniciados por servidor). Esto aplica a places que no son el start place. Con un único place (el start place) ese ajuste **no protege** (la doc habla de "non-start places"). Por tanto la defensa real es la validación de la lista esperada (punto 3), no el control de acceso.
   - Que el código de sala sea válido lo comprueba el lobby en servidor (tabla de salas en MemoryStore, código de longitud/charset fijos, límite de intentos por jugador). No dar nunca el `ReservedServerId` al cliente.
   - Las salas por código "privadas": la privacidad se garantiza porque solo el servidor decide a quién teletransporta; la lista de esperados rechaza a cualquiera que llegue por otra vía.
6. Limitar la frecuencia de remotes de "crear sala", "unirse con código" y "empezar" (rate limit por jugador) y comprobar que solo el anfitrión (server-side) puede empezar.
7. Las recompensas se guardan en el servidor de partida con DataStore antes del teletransporte de vuelta; el teleport data de vuelta no lleva datos de progreso.

## 5. Pruebas en Studio

Verificado en la guía oficial:
- `TeleportAsync()` funciona en **Test** y **Team Test** (el destino se abre como un nuevo servidor de prueba; depurador y breakpoints continúan). No hace falta publicar para esto según la guía, pero el place debe pertenecer a un universo con un GameId (la guía indica que los teletransportes solo funcionan entre places que comparten el GameId del start place; con un único place aplica siempre).
- No soportados en pruebas: `Teleport()`, `TeleportPartyAsync()`, `TeleportToPlaceAsync()`, `GetPlayerPlaceInstanceAsync()`.
- Los teletransportes a servidores VIP fallan en pruebas (no hay propietario en Team Test): no usar VIP para probar.
- `PrivateServerId` y `JobId` se comportan distinto en pruebas que en producción: probar también en un servidor real (versión publicada en un place de pruebas).
- `TeleportAsync` a `ReservedServerId` en playtest: la guía lo lista como compatible con "todos los tipos de teletransporte" según la skill local; en las páginas oficiales consultadas solo se confirma TeleportAsync en Test/Team Test. Comprobarlo empíricamente.

Alternativas y estrategia:
- Separar la lógica en un módulo `MatchServer` con dependencia inyectada de `TeleportService`; probar la lógica (sala, lista esperada, timeouts) con tests Lune/Jest sin teletransportar.
- Un flag de configuración de desarrollo para forzar "modo partida" en Studio (leer un atributo, no `PrivateServerId`), y poder abrir una sesión de partida local sin teletransporte.
- Pruebas finales con 2+ jugadores reales en el place publicado (privado) y Team Test para el flujo completo.

## 6. Veredicto

**El diseño de un place con dos modos es viable** con la API actual:
- `TeleportAsync` + `ReservedServerId` (GUID propio) permite abrir un servidor reservado del mismo place para 2-8 jugadores.
- `game.PrivateServerId` / `PrivateServerOwnerId` permiten decidir el modo en el servidor de forma fiable.
- Todo es servidor-iniciado, con reintentos documentados.

Riesgos y puntos a resolver (ordenados):
1. **Datos de la sala:** no confiar en teleport data; usar almacén (MemoryStore/DataStore) con clave = `PrivateServerId`. Falta leer y verificar la documentación de MemoryStore (TTL, límites) antes de la Fase de implementación.
2. **Control de acceso:** con un único place no se puede usar "Secure within universe only" como protección. La seguridad descansa en la lista de esperados validada por el servidor de partida.
3. **Jugador que no llega / se desconecta:** timeout y arranque con quien llegó; diseño propio, no hay comportamiento oficial documentado.
4. **Capacidad:** verificar cómo limitar la partida a 8 y el lobby a un tamaño mayor si hace falta (**NO VERIFICADO**); por defecto Max Players es un ajuste del place y vale para ambos modos.
5. **Pruebas:** `PrivateServerId` y `JobId` difieren en Studio; la prueba real exige publicar.
6. **Servidores VIP de pago:** decidir si se activan; el detector debe tratar `PrivateServerOwnerId ~= 0`.
7. **Cuotas y fallos de teletransporte:** `Flooded`/`IsTeleporting` pueden aparecer con muchos grupos a la vez; usar los reintentos de la sección 1 y no teletransportar a un jugador que ya está en curso de teletransporte.

Alternativa si algo falla (p. ej. límites de capacidad o pruebas incómodas): usar dos places en el mismo universo (Lobby como start place y Partida como place secundario) con **Secure within universe only**, que añade la protección de acceso a nivel de plataforma y permite max players distintos por place. Coste: dos places que mantener y publicar, código compartido por Rojo (`src/shared`). Recomendación: empezar con un place; si el control de acceso o la capacidad dan problemas, migrar al esquema de dos places, que usa exactamente la misma API (`TeleportAsync` + `ReservedServerId`) cambiando solo el `placeId` de destino.

## Pendiente de verificar (marcado)
- Máximo de jugadores por `TeleportAsync` y tamaño máximo del teleport data (no están en la doc oficial consultada).
- Exclusividad entre `ReservedServerId`, `VipServerId` y `ServerInstanceId`.
- Cierre del servidor reservado al quedar vacío; cómo limitar la capacidad por modo.
- Documentación de MemoryStore (TTL y límites) para guardar la sala.
