# Merge a Duck

A Roblox duck collector simulator: hatch eggs, merge ducks, rebirth and unlock islands.

This repository is a snapshot of the game's Luau scripts, laid out like the Studio Explorer.
It does not contain the 3D world, models or uploaded assets, so it is for reading and review
and will not run on its own.

| Folder | Contents |
| --- | --- |
| `ReplicatedStorage/` | `GameConfig` (every tunable number) and `DuckBuilder` (duck accessories) |
| `ServerScriptService/` | Core loop, saving, shop, progression, rewards, island crystals, hub features (fusion, boosts, Golden Duck, tutorial) |
| `StarterGui/HUD/` | HUD, panels, icons, world effects and duck animation |

File names follow the Rojo convention: `.server.luau` is a Script, `.client.luau` a
LocalScript and `.luau` a ModuleScript.
