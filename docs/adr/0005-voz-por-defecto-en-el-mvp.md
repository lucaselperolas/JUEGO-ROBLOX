# ADR-0005: Voz por defecto de Roblox en el MVP

- **Estado:** Propuesta — pendiente de verificar (continuidad de la voz al teletransportar, icono de voz, requisitos por país y obligaciones de moderación, sin confirmar)
- **Fecha:** 2026-11-28

## Contexto

El GDD (sección 9) quiere chat de voz opcional, sin que el juego dependa de él. La investigación `docs/research/voz.md` consultó la documentación oficial (voice-chat, VoiceChatService, AudioDeviceInput) y concluye:

- La voz está activada por defecto en places nuevos de máximo 100 jugadores; nuestro juego (2-8) cumple.
- Los jugadores necesitan 13+ años y verificación según su país, y hacen opt-in ellos mismos.
- La voz por defecto es espacial (por proximidad al personaje) y es **por servidor**: en el servidor reservado de una partida solo están los jugadores de esa sala, así que queda aislada sin código extra.
- Un botón propio de silenciar con `AudioDeviceInput.Muted` exige `UseAudioApi = Enabled`; los controles integrados de Roblox ya incluyen silenciar.
- La moderación de voz la hace Roblox.

**NO VERIFICADO** según `docs/research/voz.md`: qué pasa con la voz al teletransportar; si hay API para ocultar el icono de voz de Roblox; lista de países y requisitos de verificación (FAQ no accesible); obligaciones de la experiencia en moderación; si `EnableDefaultVoice` y `UseAudioApi` son por place o por universo; si `IsVoiceEnabledForUserIdAsync` devuelve algo útil en Studio.

## Decisión

**MVP**
1. Usar la **voz por defecto de Roblox**: `Enable Voice Chat` activo y `EnableDefaultVoice` y `UseAudioApi` sin tocar. Cero código de voz.
2. Silenciar mediante los controles integrados de Roblox; no se crea botón propio en el MVP.
3. Consulta opcional de `IsVoiceEnabledForUserIdAsync` (en `pcall`, cliente) solo para mostrar un aviso informativo "Voz disponible". Nunca es requisito: si falla o devuelve false, no se muestra nada ni se bloquea nada.
4. **El juego funciona igual sin voz.** Ninguna mecánica, información ni puntuación pasa solo por voz. La coordinación se apoya en reacciones, emotes, pronósticos, marcadores visibles y chat de texto de `TextChatService`. El caso base de pruebas es una partida de 8 sin voz.
5. La voz es una capa de presentación separada de la lógica de sala; se puede desactivar por place sin tocar el código del juego.

**Después del MVP** (requiere trabajo y pruebas multicliente)
- Voz no espacial para todos (`UseAudioApi = Enabled`, voz por defecto desactivada, `AudioDeviceInput` cableado a un `AudioFader` compartido y un LocalScript anti-eco).
- Voz por equipo o por sala con `SetUserIdAccessList` (listas construidas en servidor con UserIds de la sala).
- Controles de volumen propios (`EnableVoiceVolumeControls = Disabled`) y botón de silenciar propio.

**No se ofrece ni se promete**
- Ocultar el icono de voz de Roblox (no documentado).
- Continuidad de la voz entre teletransportes (no documentado).
- Moderación propia de voz.

## Alternativas

- **Voz no espacial propia desde el MVP:** más control, pero cableado de audio, anti-eco y pruebas con varias cuentas reales; se pospone.
- **Sin voz:** descartada; es parte del pilar de diversión social del GDD.
- **`AudioInteractionGroup`:** su página de documentación dio 404 (NO VERIFICADO); no se usará.

## Consecuencias

**Positivas**
- Coste de implementación nulo y riesgo bajo en el MVP.
- La partida aísla la voz gracias al servidor reservado (ADR-0001).

**Negativas / riesgos**
- En el lobby (servidor normal) se oye a gente ajena a la sala si se mantiene la voz por defecto; aceptado en el MVP o limitado más adelante con listas de acceso.
- En un tablero con jugadores dispersos, la voz espacial por proximidad puede resultar poco útil (motivo de la posible voz no espacial posterior).
- No se puede probar la voz con un solo cliente; hay que usar cuentas reales elegibles y el juego publicado.

**Para cerrar los NO VERIFICADO** (`docs/research/voz.md`, apartado final)
1. Leer el FAQ oficial de voz en help.roblox.com.
2. Probar en el juego publicado con 2 cuentas elegibles la voz tras `TeleportAsync` de lobby a partida.
3. Confirmar si existe API para ocultar el icono.
4. Confirmar en Community Standards las obligaciones para experiencias con voz.

## Relacionadas

- ADR-0001 (servidor reservado aísla la voz).
- Fuentes: `docs/GDD.md` sección 9, `docs/research/voz.md` secciones 1 a 6.
