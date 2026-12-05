# VoodoRobloxStuff

Loose Roblox scripts at the root, and the Voodoo interface library in its own
folder so the two never mix.

## Layout

| Path | Contents |
| --- | --- |
| `Voodoo/` | the library: `Voodoo.lua`, `example.lua` (demo menu) and `README.md` (full docs) |
| everything else | one file per script, dropped straight into the repo root |

## Load the library

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Voodoo/Voodoo.lua"))()
```

## Run the demo menu

The demo pulls the library from the URL above and builds every element once:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Voodoo/example.lua"))()
```
