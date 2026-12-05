# VoodoRobloxStuff

Roblox scripts, plus the Voodoo interface library they load.

## Layout

| Path | Contents |
| --- | --- |
| `Voodoo/` | the library: `Voodoo.lua`, `example.lua` (demo menu) and `README.md` (full docs) |
| `scripts/` | loose scripts, one file per script |

The library lives in its own folder so scripts can sit next to it without
mixing with library code.

## Load the library

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Voodoo/Voodoo.lua"))()
```

## Run the demo menu

The demo pulls the library from the URL above and builds every element once:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Voodoo/example.lua"))()
```
