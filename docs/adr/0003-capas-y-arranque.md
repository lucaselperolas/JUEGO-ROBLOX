# ADR-0003: Capas del código y punto único de arranque

- **Estado:** Aceptada
- **Fecha:** 2026-11-28

## Contexto

El proyecto usa Rojo + Luau con `--!strict` (`AGENTS.md`). El GDD (sección 10) exige servidor autoritativo y remotes validados, y ya existe lógica compartida en `src/shared` (`Config`, `TurnOrder`, `MatchStateMachine`). Hace falta una estructura que separe lo que corre en cada lado y evite acoplamientos que dificulten probar y mantener.

## Decisión

Tres capas:

1. **`shared`:** configuración (`Config`), tipos y lógica pura. No depende de `server` ni de `client`.
2. **`server`:** servicios con ciclo de vida `Init` y `Start`. Es la autoridad: dados, movimiento, puntos y resultados.
3. **`client`:** controladores (presentación, entrada, UI). No toma decisiones de juego.

Reglas:
- **Un único punto de arranque por lado** (un script de servidor y uno de cliente). Primero se llama a `Init` en todos los módulos y después a `Start`, de modo que `Init` no depende del orden de carga.
- **Sin dependencias circulares:** la dirección es `server`/`client` hacia `shared`, nunca al revés ni entre servicios en ciclo.
- **`--!strict`** en todos los módulos Luau.
- Todo remote valida tipo, rango y frecuencia en el servidor (`AGENTS.md`, GDD sección 10).

## Alternativas

- **Varios scripts independientes con su propio arranque:** orden de ejecución impredecible y mayor riesgo de condiciones de carrera.
- **Framework externo de servicios/controladores:** descartado por ahora; `AGENTS.md` prohíbe instalar librerías sin leer su fuente y pedir confirmación, y la estructura necesaria es pequeña.

## Consecuencias

**Positivas**
- El orden de arranque es explícito y reproducible.
- La lógica en `shared` se puede probar sin Roblox (ADR-0004).
- Es más fácil razonar sobre qué corre en el servidor y qué en el cliente.

**Negativas / riesgos**
- Disciplina necesaria para no importar `server` desde `client` ni crear ciclos; se vigila en revisión de código y con el análisis estricto de Luau.
- Los detalles concretos (nombres de carpetas y de los scripts de arranque) se fijan al implementarlos; este ADR fija solo las reglas.

## Relacionadas

- ADR-0004 (lógica pura), ADR-0006 (balance en datos).
- Fuentes: `AGENTS.md`, `docs/GDD.md` sección 10.
