# TBD

This project was refactored to use a domain-oriented `src/` layout while keeping Love2D entrypoint behavior unchanged.

## Structure

- `main.lua` – root bootstrap that loads `src.app.main`
- `src/app` – game entry/orchestration
- `src/core` – config and input abstractions
- `src/entities` – gameplay actors (player, enemies, hazards, pickups)
- `src/combat` – weapons, collision, projectile utilities
- `src/rendering` – renderer, effects, debug draw, layer system
- `src/ui` – HUD and menu overlays
- `src/shared` – cross-domain helpers
- `assets` – images/audio/shaders
- `lib` – third-party libraries
