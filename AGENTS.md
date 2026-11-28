# AGENTS.md — JUEGO-ROBLOX

Proyecto de Roblox con Rojo + Luau (`--!strict`) y assets 3D low-poly desde Blender.

## Fuente de verdad
- Plan por fases y reglas de trabajo: [PROMPT-MAESTRO.md](PROMPT-MAESTRO.md). Léelo antes de actuar.
- Si una skill contradice la documentación oficial de Roblox (create.roblox.com/docs), gana la documentación.

## Reglas clave
- Servidor autoritativo; todo remote valida tipo, rango y frecuencia.
- No instales skills, MCP ni librerías sin leer su fuente y pedir confirmación.
- Sin secretos en el repo. Sin `push --force`. Trabajo en ramas `fase-N/<tema>` y PR a `main`.
- Antes de `git push`, PR o publicar en Roblox: mostrar qué se sube y esperar confirmación.
- Límites de assets: 20 000 triángulos y 2 048 studs por lado.

## Estructura
- `src/shared` · `src/server` · `src/client` (sincronizados por Rojo, ver `default.project.json`)
- `assets/` fuentes FBX/PNG · `blender/` `.blend` (LFS) · `docs/` · `tests/`

## Comandos
- Build: `rojo build -o build.rbxl`
- Lint: `selene src tests tools` · Formato: `stylua --check src tests tools`
- Herramientas fijadas en `rokit.toml` (instalar con `rokit install`)
