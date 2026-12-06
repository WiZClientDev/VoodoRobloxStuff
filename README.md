# VoodoRobloxStuff

The Voodoo interface library for Roblox lives in its own folder, with a demo
menu that builds every element it ships with.

## Layout

| Path | Contents |
| --- | --- |
| `Voodoo/` | the library: `Voodoo.lua`, `example.lua` (demo menu) and `README.md` (full docs) |

Anything added at the repo root later is a loose script, one file per script, so
the library and the one-offs never mix.

## Load the library

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Voodoo/Voodoo.lua"))()
```

## Run the demo menu

The demo pulls the library from the URL above and builds every element once:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Voodoo/example.lua"))()
```

The full API, theming, config and motion documentation is in
[`Voodoo/README.md`](Voodoo/README.md).
