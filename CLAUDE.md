# CLAUDE.md

Lee [AGENTS.md](AGENTS.md) y [PROMPT-MAESTRO.md](PROMPT-MAESTRO.md) antes de actuar.

## Comandos
- Build: `rojo build -o build.rbxl`
- Servir a Studio: `rojo serve`
- Lint: `selene src tests tools` · Formato: `stylua --check src tests tools` (`stylua src tests tools` para aplicar)
- Tests (lógica pura): `lune run tests/run` · Formato incluye tests y tools: `stylua --check src tests tools`

## Convenciones
- Luau `--!strict` en todo módulo; código y API en inglés, docs y mensajes de commit en español.
- Capas: `src/shared` (config, tipos), `src/server` (servicios), `src/client` (controladores, UI).
- Commits Conventional (`feat:`, `fix:`, `chore:`, `docs:`). Ramas `fase-N/<tema>`, PR a `main`.
- Una fase cada vez; no instalar nada sin confirmación; confirmar antes de push, PR o publicar.
