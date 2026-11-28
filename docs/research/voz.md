# Investigación: chat de voz en Roblox

Fecha de consulta de la documentación oficial: 2026-11-28.
Estado: solo investigación. Lo que no se pudo confirmar va marcado como **NO VERIFICADO**.

Fuentes oficiales consultadas:
- https://create.roblox.com/docs/chat/voice-chat (versión .md)
- https://create.roblox.com/docs/chat/spatial-voice (mismo contenido)
- https://create.roblox.com/docs/reference/engine/classes/VoiceChatService
- https://create.roblox.com/docs/reference/engine/classes/AudioDeviceInput
- https://create.roblox.com/docs/tutorials/use-case-tutorials/audio/add-voice-chat
- Skills locales `roblox-audio` y `roblox-text-chat` (solo apoyo; no contradicen la documentación).
- No accesible: Voice Chat FAQs de help.roblox.com (HTTP 403) y `/docs/audio/voice-chat` (404). La página de `AudioInteractionGroup` dio 404.

## 1. Activación y requisitos

**Activación en la experiencia**
- Studio: `File > Experience Settings > Communication > Enable Voice Chat`, y publicar el place. Opcional: `Enable Camera` (anima el avatar con el movimiento de la cara del jugador).
- Está **activada por defecto** en places nuevos con máximo 100 jugadores.
- Solo funciona en places con **máximo 100 jugadores**. Nuestro juego (2-8) cumple.
- Para desactivarla por place: insertar `VoiceChatService` (Show Services), poner `EnableDefaultVoice = false`, publicar y reiniciar servidores.

**Requisitos de los jugadores**
- Según la documentación: usuarios de 13 años o más con verificación de edad completada, en un conjunto de países; fuera de ellos hace falta verificación de ID. La lista de países no está en la documentación de creadores; remite al FAQ de ayuda (no accesible desde aquí).
- El tutorial indica que la verificación es por teléfono o documento de identidad según el país.
- Los jugadores hacen opt-in desde Ajustes de cuenta o desde dentro de un juego con voz.
- Lista de países y detalle de teléfono/ID: **NO VERIFICADO** (consultar el FAQ de Roblox).

## 2. API para scripts

**VoiceChatService** (servicio no creable)
- `IsVoiceEnabledForUserIdAsync(userId): boolean` (yields). Responde si ese usuario tiene voz habilitada. En cliente solo se puede consultar al jugador local; en servidor, a jugadores de ese servidor. Puede lanzar error: usar `pcall`. **Sí se puede saber si un jugador puede usar voz.**
- `GetChatGroupsAsync(players): {{string}}` (yields, servidor). Devuelve grupos de IDs; jugadores que comparten ID pueden hablarse por voz (según edad, elegibilidad y ajustes). Los IDs son específicos del universo, cambian y no deben guardarse. Requiere activar `Chat & Voice Groups APIs` en Communication y aceptar términos. En Studio solo funciona en Team Test. La página incluye un ejemplo que teletransporta a un jugador al servidor con más usuarios compatibles.
- `EnableDefaultVoice: boolean`. Cada jugador elegible se oye como si hablara desde su personaje (espacial por proximidad). Con `UseAudioApi` activado, ponerlo en false desactiva la configuración por defecto pero `AudioDeviceInput` sigue funcionando. Con `UseAudioApi` desactivado, ponerlo en false desactiva la voz por completo.
- `UseAudioApi: Enum.AudioApiRollout`. Con `Enabled`, la voz se controla con objetos: un `AudioDeviceInput` bajo cada `Player` elegible, un `AudioEmitter` bajo cada personaje y un `AudioListener` bajo `Workspace.CurrentCamera`. `Automatic` equivale hoy a `Disabled`.
- `DefaultDistanceAttenuation`: curva de atenuación de los emitters por defecto (solo con `EnableDefaultVoice` y `UseAudioApi` activos).
- `EnableVoiceVolumeControls` (RolloutState, solo lectura, requiere Script Security): controla si aparecen los controles de volumen integrados (global y por usuario). Con `Disabled` se ocultan y el creador puede hacer los suyos. Sin `UseAudioApi` no tiene efecto y los controles se ocultan.

**AudioDeviceInput**
- Propiedades: `Muted` (scriptable; la doc trae un ejemplo de push-to-talk), `Player`, `Volume` (0 a 3), `AccessType` (lista de permitidos o bloqueados), `IsReady`, `Active` (solo lo fija Roblox).
- Métodos: `SetUserIdAccessList(userIds)` y `GetUserIdAccessList()`. `AccessType` y la lista deben asignarse desde el **servidor** para que repliquen.
- Una salida (`Output`) que se conecta con `Wire` a otros objetos de audio (efectos, `AudioFader`, `AudioEmitter`, `AudioDeviceOutput`).

**Preguntas concretas**
- Silenciar: `AudioDeviceInput.Muted` (requiere `UseAudioApi = Enabled`). El silenciado por usuario lo ofrece la UI integrada de Roblox.
- Ocultar el icono/botón de micrófono de Roblox: **NO VERIFICADO**. La documentación consultada no menciona ningún API para ocultar el icono ni el botón de mute. Lo único documentado es ocultar los controles de volumen con `EnableVoiceVolumeControls`.
- Voz espacial (por defecto, por proximidad) vs. no espacial: la doc da un script de servidor que desactiva la voz por defecto (`EnableDefaultVoice = false`), crea un `AudioDeviceInput` por jugador y los cablea con `Wire` a un `AudioFader` compartido y a un `AudioDeviceOutput`; todos se oyen con el mismo volumen. Hace falta un LocalScript (StarterPlayerScripts) que destruya los `Wire` que devolverían al jugador su propia voz.
- Voz por sala/equipo: la doc da un ejemplo "team-based": un Script en `ServerScriptService` pone `device.AccessType = Enum.AccessModifierType.Allow` y `device:SetUserIdAccessList(allowed)` con los UserIds de los compañeros, y lo actualiza cuando alguien entra o sale del equipo. Es la forma documentada de restringir quién oye a quién. Un sistema de canales con nombre: no consta en la documentación consultada (**NO VERIFICADO**).
- `AudioInteractionGroup` (lo menciona el skill local): su página dio 404, **NO VERIFICADO**. No lo usaremos.

## 3. Encaje con el modelo del proyecto (lobby + servidor reservado)

- La voz es **por servidor**. En el servidor reservado de una partida solo están los jugadores de esa sala (2-8), así que la voz de la partida queda aislada sin código extra.
- En el lobby (servidor normal) se oiría a gente ajena a la sala. Opciones: aceptarlo con voz por defecto, o limitar con listas de acceso por script.
- `EnableDefaultVoice` y `UseAudioApi` son ajustes del **place**. Si lobby y partida son places distintos, pueden configurarse distinto; si es el mismo place, la separación se hace por script. Que sean por place o por universo: **NO VERIFICADO** en detalle.
- Qué pasa con la voz al teletransportar: la documentación consultada **no lo describe** (**NO VERIFICADO**). Esperable: se recrean los objetos de voz en el servidor nuevo, con un posible hueco breve. Debe probarse en el juego publicado. No guardar chat group IDs entre servidores (la doc lo desaconseja).
- `GetChatGroupsAsync` tiene un ejemplo oficial de teletransporte por compatibilidad de voz; no hace falta en el MVP.

## 4. Moderación y seguridad

- La documentación de creadores consultada **no define obligaciones específicas de la experiencia** para voz (ni moderación propia ni reportes). Obligaciones exactas: **NO VERIFICADO**; revisar Community Standards y Términos de uso.
- La moderación de voz la hace Roblox (detección automática y reportes). Los hilos del DevForum no son fuente oficial y solo describen suspensiones por reportes y apelaciones poco claras.
- Bloqueos y reportes: los hacen los jugadores con las herramientas de Roblox. Detalle exacto: **NO VERIFICADO** (FAQ no accesible).
- Texto asociado (nombres de sala, etc.): seguir el filtrado con `TextService:FilterStringAsync` y `TextChatService` (skill `roblox-text-chat`). La voz no sustituye esa regla.
- Si se usan listas de acceso, construirlas en servidor con UserIds de la sala, nunca con datos del cliente.
- Menores de 13 no tienen voz; el juego no debe pedirla ni asumirla.

## 5. Limitaciones de prueba en Studio

- Documentado: `GetChatGroupsAsync` solo funciona en **Team Test**.
- El tutorial oficial propone probar con un par de amigos (clientes reales) y no da instrucciones de micrófono en Studio.
- Un solo cliente en Play no permite comprobar quién oye a quién. No hay forma documentada de simular 8 voces. Hay que probar con varias cuentas reales elegibles y, para el flujo de teletransporte, en el juego publicado.
- Si `IsVoiceEnabledForUserIdAsync` devuelve algo útil en Studio: **NO VERIFICADO**.

## 6. Veredicto

**MVP (bajo riesgo)**
- Voz por defecto de Roblox: dejar `Enable Voice Chat` activo y `EnableDefaultVoice` y `UseAudioApi` sin tocar. Cero código; el servidor reservado ya limita a la sala.
- Consulta opcional con `IsVoiceEnabledForUserIdAsync` (en `pcall`, cliente) para mostrar un aviso informativo "Voz disponible"; nunca como requisito.
- La opción de silenciar del GDD: usar los controles integrados de Roblox. Un botón propio con `AudioDeviceInput.Muted` exige `UseAudioApi = Enabled`.

**Después del MVP (requiere trabajo y pruebas multicliente)**
- Voz no espacial para todos (en un tablero de fiesta los jugadores están dispersos): `UseAudioApi = Enabled`, voz por defecto desactivada, `AudioDeviceInput` cableado a un `AudioFader` compartido y LocalScript anti-eco.
- Voz por equipo o por sala con `SetUserIdAccessList`.
- Controles de volumen propios (`EnableVoiceVolumeControls = Disabled`).

**No ofrecer ni prometer**
- Ocultar el icono de voz de Roblox (no documentado).
- Continuidad de la voz entre teletransportes (no documentado).
- Moderación propia de voz (la hace Roblox).

**Diseño para que el juego funcione igual sin voz**
- Ninguna mecánica depende de hablar; ninguna información ni puntuación pasa solo por voz.
- Coordinación por señales no vocales: reacciones/emotes, pronósticos, marcadores visibles y chat de texto de `TextChatService` (Quick Words para todas las edades).
- La UI de voz es solo informativa y opcional; si `IsVoiceEnabledForUserIdAsync` falla o da false, no se muestra nada ni se bloquea nada.
- Probar siempre una partida de 8 sin ninguna voz como caso base.
- La voz es una capa de presentación separada de la lógica de sala; se puede desactivar por place sin tocar el código del juego.

## Pendiente para cerrar los NO VERIFICADO
1. Leer el FAQ oficial de voz en help.roblox.com (países, ID, teléfono, bloqueos, reportes).
2. Probar en el juego publicado con 2 cuentas elegibles: voz tras `TeleportAsync` de lobby a partida.
3. Confirmar si existe API para ocultar el icono (hoy no consta).
4. Confirmar en Community Standards las obligaciones para experiencias con voz.
