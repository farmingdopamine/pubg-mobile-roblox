# PUBG Mobile Roblox architecture

Single-player battle-royale simulation with AI rivals. Pure shared modules own deterministic movement, looting, zone shrink, and combat; client modules own presentation and input.

## Modules

- `src/shared/Config.luau`: tuning constants.
- `src/shared/LevelData.luau`: maps, loot, vehicles, and zone data.
- `src/shared/Physics.luau`: movement and collision helpers.
- `src/shared/Simulation.luau`: deterministic battle-royale state machine.
- `src/client/Game.client.luau`: composition root.
- `src/client/WorldView.luau`: map, lighting, camera, effects.
- `src/client/EntityView.luau`: players, rivals, vehicles, effects.
- `src/client/HudView.luau`: health, ammo, alive count, zone, pause, win UI.
- `src/client/Input.luau`: keyboard, mouse, touch, gamepad.
- `src/client/Audio.luau`: music and sound cues.

Agents must only edit assigned files and run targeted checks where possible.
