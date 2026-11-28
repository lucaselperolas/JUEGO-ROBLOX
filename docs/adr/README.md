# Registros de decisiones de arquitectura (ADR)

Cada ADR sigue el formato Contexto / Decisión / Alternativas / Consecuencias / Estado. Los ADR aceptados no se editan: si cambia la decisión, se escribe uno nuevo que lo sustituya.

## Índice

| ADR | Título | Estado | Fecha |
|-----|--------|--------|-------|
| [0001](0001-un-place-dos-modos.md) | Un único place con dos modos (lobby y partida) | Aceptada (puntos abiertos no bloqueantes) | 2026-11-28 |
| [0002](0002-seguridad-del-teletransporte.md) | Seguridad del teletransporte y datos de la sala | Propuesta — pendiente de verificar | 2026-11-28 |
| [0003](0003-capas-y-arranque.md) | Capas del código y punto único de arranque | Aceptada | 2026-11-28 |
| [0004](0004-logica-pura-testeable.md) | Lógica de partida pura y testeable | Aceptada | 2026-11-28 |
| [0005](0005-voz-por-defecto-en-el-mvp.md) | Voz por defecto de Roblox en el MVP | Propuesta — pendiente de verificar | 2026-11-28 |
| [0006](0006-balance-en-modulos-de-datos.md) | Balance en módulos de datos, sin números mágicos | Aceptada | 2026-11-28 |

## Estados

- **Propuesta — pendiente de verificar:** depende de algo marcado NO VERIFICADO en `docs/research/`.
- **Aceptada:** decidida o respaldada por documentación oficial ya verificada.
- **Sustituida / Obsoleta / Rechazada:** según el ciclo de vida habitual.

## Pendientes que bloquean pasar de Propuesta a Aceptada

- ADR-0002: leer la documentación de MemoryStore (TTL y límites); tamaño del teleport data; jugadores por teletransporte.
- ADR-0005: probar la voz tras teletransportar con cuentas reales; icono de voz; requisitos por país y obligaciones de moderación.

## Fuentes

`docs/GDD.md`, `docs/DECISIONES.md`, `docs/research/servidores-reservados.md`, `docs/research/voz.md`, `AGENTS.md`, `src/shared/`.
