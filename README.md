# TapRace
**Roblox · Luau · Rojo**

A reaction-timing race: wait for the flash, tap in the valid window, and advance along a ten-line track. Server and client scripts separate race state from the player interface.

## Project layout

| Path | Purpose |
| --- | --- |
| [GameServer.server.lua](src/ServerScriptService/GameServer.server.lua) | Race loop, remote events, player actions |
| [GameClient.client.lua](src/StarterPlayerScripts/GameClient.client.lua) | HUD, tap input, and ability controls |
| [GameConfig.lua](src/ReplicatedStorage/Modules/GameConfig.lua) | Timing, track settings, and placeholder IDs |
| [default.project.json](default.project.json) | Rojo mapping into Roblox services |
| [aftman.toml](aftman.toml) | Pinned Rojo tool version |

## Open in Studio

Requires Roblox Studio, Aftman, and the Rojo Studio plugin.

```bash
aftman install
rojo serve default.project.json
```

In a local Studio place, connect the Rojo plugin to the server and sync the project. Use Studio's Play mode for a local trial. To produce a place file instead:

```bash
rojo build default.project.json -o TapRace.rbxlx
```

Tap with the on-screen button, **Space**, or **F**. Inspect the client script for ability shortcuts.

## Configuration and readiness

The committed configuration allows one player for testing and up to eight players. It contains a note to restore the intended multiplayer minimum before publishing. Flash timing, countdown, intermission, and track geometry are configurable.

Gamepass and badge IDs are **zero placeholders**. These integrations require real IDs and separate verification before release. No public playable deployment is claimed here.

This README documents the current prototype; it does not change gameplay, purchases, or publishing settings.
