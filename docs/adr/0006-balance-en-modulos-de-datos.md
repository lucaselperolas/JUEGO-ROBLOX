# ADR-0006: Balance en módulos de datos, sin números mágicos

- **Estado:** Aceptada
- **Fecha:** 2026-11-28

## Contexto

El GDD marca varias cifras como *estimación* que se revisarán al terminar el primer minijuego (por ejemplo, tiempos de turno y de ronda). Además, los precios deben leerse del catálogo de Roblox y no fijarse en el código (GDD sección 6). Hace falta un sitio único donde ajustar el balance sin tocar la lógica.

Estado actual: `src/shared/Config.luau` (`--!strict`) contiene `Match` (`MinPlayers = 2`, `MaxPlayers = 8`, `RoundCount = 6`) y `Turn` (`TimeLimitSeconds = 10`, `DiceMin = 1`, `DiceMax = 6`). `TurnOrder` y `MatchStateMachine` leen esos valores en lugar de usar literales.

## Decisión

1. Todo valor de balance y de reglas vive en módulos de datos de `shared`, empezando por `Config.luau`, agrupado por dominio (`Match`, `Turn`, ...).
2. El código de lógica y de servicios **no contiene números mágicos**: lee de `Config`.
3. Los valores de reglas se aplican siempre en el servidor (autoridad, ADR-0003); el cliente puede leerlos solo para mostrarlos.
4. Los precios de monetización no van en `Config`: se leen del catálogo de Roblox (GDD sección 6).
5. Los tests (ADR-0004) leen `Config` o parametrizan los valores, de modo que cambiar el balance no rompe los tests por literales duplicados.

## Alternativas

- **Constantes locales en cada módulo:** dispersan el balance y hacen difícil revisarlo.
- **Atributos en Instancias o valores editados en Studio:** menos trazables en git y no probables con Lune.
- **Config externa (Open Cloud / ConfigService):** posible para ajustes en vivo más adelante; no se necesita en el MVP.

## Consecuencias

**Positivas**
- Un único lugar para afinar el balance y revisar cambios en git.
- Lógica pura testeable con distintos valores.

**Negativas / riesgos**
- Un `Config` que crece sin orden se vuelve difícil de navegar; se mantiene agrupado por dominio y se divide en varios módulos si hace falta.
- Si el cliente lee `Config`, no debe tratarse como confidencial ni como fuente de verdad frente al servidor.

## Relacionadas

- ADR-0003 (capas), ADR-0004 (lógica pura).
- Fuentes: `src/shared/Config.luau`, `docs/GDD.md` secciones 4 y 6.

## Actualización 2026-11-28

Nota posterior; el texto anterior se conserva tal como se aceptó. «Estado actual» ya no se limita a `Match` y `Turn`: `src/shared/Config.luau` incluye además `Board`, `Greybox`, `Dev`, `TileSlots` y `PlayerCollision`. Los tests y los servicios siguen leyendo de `Config`; `Config.Dev.ForceMode` solo lo usa el servidor si `RunService:IsStudio()`.
