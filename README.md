# Voodoo

A complete, self-contained Roblox interface library in one file. Dark glass
styling, a roomy sidebar with icon side tabs and an accent rail, floating
dropdowns, HSV colour picker, keybind manager, notifications, dialogs,
configurations, a built-in settings tab, a one-call set of standard tabs and a
bootstrap loader with its own progress card, hardcoded inside the library so
every script that starts Voodoo gets it first. No external UI dependency, no
`loadstring` chain, no Drawing API — every pixel is an `Instance.new`. The whole
window can be grabbed by any of its chrome, double-clicked to fill the screen,
and it tilts slightly while carried. A startup splash with drifting accent
clouds, an orbit around the mark, live load captions and a percentage hands off
to a window that drops into place while its sidebar, header and tabs assemble
one after another. Tab pages crossfade and their cards cascade, buttons sweep a
band of light on hover, popups spring, accordions fold, notifications slide in
and collapse their gap when they leave, all from one motion table that you can
slow down or switch off in a single call.

```
Voodoo/Voodoo.lua      the library (one file; carries its loader, returns Library)
Voodoo/example.lua     a demo hub that uses every element except Image
Loader/loader.lua      progress card, retries, mirror, then the library and menu
Loader/bootstrap.lua   the one paste that fetches and runs the loader
README.md              this file
```

The library and the demo share `Voodoo/`. The loader has its own `Loader/`
folder, so the two halves change on their own: a library update does not touch
the loader, and a loader fix does not touch the library. Nothing reads a folder
name from disk, so a working copy that keeps `scripts/` and `loader/` publishes
to the same URLs.

## Load

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Voodoo/Voodoo.lua"))()
local Library = getgenv().Voodoo   -- the loader sets this before the menu starts
```

The loader runs first, whatever you paste. `Voodoo/Voodoo.lua` holds
`Loader/loader.lua` inside it, hardcoded, and runs it before it builds
anything: the loader shows the progress card, downloads the library again and
starts it. No script can skip the loader, and nothing downloads the loader
itself, so every way into Voodoo has one entry point, one progress card and one
set of retries. The loader marks the copy it downloads, so that copy builds the
library instead of starting a second loader; a hop counter stops the two files
from bouncing into each other.

Run the loader directly if you want, or use the one-paste bootstrap:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Loader/loader.lua"))()
```

`Loader/bootstrap.lua` holds that line plus retries and a readable error, so
you can paste it once and keep it:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Loader/bootstrap.lua"))()
```

The hosted copy lives in the `Voodoo/` and `Loader/` folders of
[VoodoRobloxStuff](https://github.com/WiZClientDev/VoodoRobloxStuff).
`example.lua` loads its URL directly, so the demo needs no other hosting.

`Voodoo/` and `Loader/` in the repository are a snapshot of the copy you edit.
The maintainer's working copy (the folder holding `scripts/`, `loader/` and
`publish.sh`) publishes with `./publish.sh /path/to/VoodoRobloxStuff`: it copies
the five files into `Voodoo/` and `Loader/`, removes the files the old layout
left in `Voodoo/`, writes the script itself to the clone's root, refuses when a
copy does not hash-match the workspace or when the clone is not on the branch
being published, and only then pushes. The script is tooling, not part of the
library. `./embed-loader.sh` is tooling too: it copies `loader/loader.lua` into
the library, and `--check` writes nothing and only reports whether the copy is
current. It lists the commits a push will carry (a branch that does not exist
yet is reported instead), and with `VOODOO_STRICT=1` it
refuses when one of them does not touch `Voodoo/`, `Loader/` or `publish.sh`. It exits 0
only when `origin/main` matches the local HEAD; a push that landed but could not
be read back is reported and exits non-zero. raw.githubusercontent.com caches
for about five minutes, so a new push can briefly serve the previous version.

The library is also exposed as `getgenv().Voodoo` (and `_G.Voodoo`) after it
loads, so a second script can reuse the same instance; `example.lua` reuses an
already-loaded Voodoo, and starts the loader when there is none.

Set `getgenv().VoodooSkipLoader = true` before you run the file to build the
library with no loader: useful in Studio, and for a script that wants the library
table straight back from `loadstring(...)()`. With no `game:HttpGet` (plain
Studio) the file also builds straight away and reports the loader as skipped.

## Window

```lua
local Window = Library:Window({
    Title = "VOODOO",
    Subtitle = "v1.12.0",
    Icon = "rbxassetid://0",          -- optional
    Theme = "Voodoo",                  -- see Library.ThemeOrder
    Accent = Color3.fromRGB(139, 92, 246),
    Size = UDim2.fromOffset(800, 540),  -- also the default
    ToggleKey = Enum.KeyCode.RightShift,
    SettingsTab = true,                -- build the ready-made settings tab
    Tabs = true,                       -- build Main, Combat, Visuals, Movement, Misc
    Splash = true,                     -- startup intro (default: on)
    MinSize = Vector2.new(600, 420),
    MaxSize = Vector2.new(1620, 1120),
    User = { Name = "you", Tag = "premium" },
})
```

The positional form `Library:Window("Title", "Subtitle")` works too. `Size` is
kept inside `MinSize`/`MaxSize`, and both bounds are folded into the screen on
small viewports; an inverted pair is put back in order rather than rejected.

| Method | Description |
| --- | --- |
| `Window:Tab(options)` / `:CreateTab` / `:AddTab` | add one tab |
| `Window:DefaultTabs(names)` / `:AddDefaultTabs` | build the standard tabs, return them by name |
| `Window:SelectTab(tab)` | switch tabs by object, index or title |
| `Window:SetVisible(bool)` / `:Toggle()` | show or hide |
| `Window:Minimize(bool)` | collapse to the title bar |
| `Window:ToggleMaximize()` / `:Maximize(bool)` | fill the screen, then restore |
| `Window:SetTitle(title, subtitle)` | update the header/sidebar text |
| `Window:SetSize(width, height)` | resize from code, clamped to MinSize/MaxSize; stored while collapsed or maximized |
| `Window:SetPosition(x, y)` | move by centre offset, kept on screen; stored while maximized |
| `Window:Center()` | put the window back in the middle |
| `Window:Dock(edge, margin)` | dock to Left, Right, Top, Bottom, a corner or Center |
| `Window:Pulse()` | bounce the window and flash its accent border |
| `Window:ReplayEntrance()` | play the window's drop, sidebar slide and tab stagger again |
| `Window:NextTab(direction)` / `:PreviousTab()` | cycle the visible tabs, wrapping at the ends |
| `Window:SetAccent(color)` / `:SetTheme(name)` | change the palette |
| `Window:Search(text)` | programmatic search |
| `Window:SettingsTab()` | build the settings tab on demand |
| `Window:Notify(options)` / `:Dialog(options)` | shortcuts to the library API |
| `Window:SaveConfig(name)` / `:LoadConfig(name)` | shortcuts |
| `Window:Destroy()` | close this window |

## Startup intro

The first window opens behind a small intro badge: a light dim over the game,
two drifting accent clouds, a V-mark with a turning orbit and spark, the
`VoodooLibrary` wordmark,
`By Nubbihax` underneath, live `Loading modules` captions, a percentage, an
elapsed clock and a progress bar that fills before the menu grows in underneath
it. The logo tile flips upright as it springs in, a sheen crosses the name, a
band of light travels along the fill, each caption fades in as it changes, and
the skip hint breathes. A click or any key skips the whole sequence. It plays
once per load (with animations off it holds as a static complete card instead
of animating) and never eats notifications — anything sent while it is up is
built when it leaves, subject to the usual five-card cap.

```lua
Library:PlaySplash()                        -- replay splash + window entrance
Library:SetSplash(false)                    -- turn it off for this load
Library:SetSplashText("MyHub", "By me")     -- change the wordmark and byline
Library.Splash.Duration = 1.8               -- seconds before it starts leaving
Library.Splash.Scale = 0.78                 -- badge size, 1 = full 360x264 card
Library.Splash.Steps = { "Fetching", "Building", "Ready" }  -- captions
```

The intro is a badge, not a wall: the dim stops at 38% cover, so the game and
the menu stay readable behind it. It clears itself on time; a watchdog closes
it even if the timer is lost, so it cannot leave a dark screen behind.

`PlaySplash` replays the intro card and then the assembly of every visible
window, so it is a full startup replay. `Window:ReplayEntrance()` does the
window part alone. The last entry in `Steps` shows only when the bar is full,
and any number of entries works.

Pass `Splash = false` on a single window to skip it there. Click anywhere or
press any key to skip immediately. The built-in settings tab has a **Startup
Intro** switch and a **Replay Intro** button.

## Loader

`Loader/loader.lua` is the bootstrap script, in its own folder. `Voodoo.lua`
carries a copy of it between two markers and runs that copy before the library
builds, and `example.lua` starts the loader when no library is loaded yet, so
the loader always runs first. It fetches `Voodoo.lua` with a cache-busting
query, retries each download with a second host (jsDelivr) as a mirror, checks
that the answer is Lua and not an error page, then starts the library and a
menu. While it works it shows a small pill in the bottom centre: a ring with
an orbiting dot and the letter V, the name, the build, a percentage, one stage
caption and a progress bar with a moving sheen. It has no backdrop, so the game
is never covered in black. When the library's own window is on screen the pill
fades away into the menu. A failed attempt grows the pill and shows a
**Retry (R)** button with the URL it tried. The pill scales with the viewport,
so it stays readable on a small screen.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Loader/loader.lua"))()
```

`Loader/bootstrap.lua` is that line plus retries and an error notice, so one
paste never dies with a bare error:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Loader/bootstrap.lua"))()
```

The library carries this file, so a script cannot start Voodoo without it. The
copy inside `Voodoo.lua` sits between `--@@VOODOO_LOADER_BEGIN` and
`--@@VOODOO_LOADER_END`. Edit `loader/loader.lua`, then run `./embed-loader.sh`
to copy it in: `./embed-loader.sh --check` writes nothing and fails when the
copy is old, and `./publish.sh` runs that check before it copies or pushes.

A script that wants the library table straight back can still set
`getgenv().VoodooSkipLoader = true`, and plain Studio with no `game:HttpGet`
builds the library directly, because the loader cannot fetch anything there.

Settings sit at the top of the loader:

```lua
local Config = {
    Version = "1.6.0",        -- loader build, shown on the card
    Base = ".../Voodoo",      -- folder with Voodoo.lua and the menu
    Mirror = "...",           -- second host for the retries
    Library = "/Voodoo.lua",
    Menu = "/example.lua",    -- false loads the library only
    Required = "1.12.0",      -- build the menu expects
    Card = true,              -- false skips the card entirely
    Scale = true,             -- fit the card to the viewport
    Retries = 3,
    MinimumShow = 0.9,        -- keep a fast load on screen this long
    GuiWait = 5,              -- seconds to wait for the menu window
    OnReady = nil,            -- function(Library) before the menu starts
}
```

Press **R** to retry a failed download and **Escape** to drop the card. A failed
download names the URL it tried, so a wrong path shows in the card, not only in
the console.

The pill stays on screen until the library's window exists and its intro has
left, then it fades away into that window; `GuiWait` caps the wait, so a menu
that draws nothing still loses the pill. The menu is started with
`getgenv().Voodoo` already set, so it
reuses the library the loader downloaded instead of fetching it again. The
loader also publishes `getgenv().VoodooLoader` (`Version`, `Required`, `State`,
`Library`, `Error`, `Started`, `Finished`), so another script can see what
happened.

## Loading card

For your own slow work after the menu is up — fetching a module, building a list,
waiting for an asset — the library draws a small blocking card:

```lua
local card = Library:Loading({ Title = "Fetching data" })
card:Step("Downloading", 0.35)
card:Step("Parsing", 0.7)
card:SetProgress(0.9, "Almost done")
card:Close(function() print("card gone") end)
```

| Member | Meaning |
| --- | --- |
| `Card:Step(text, progress)` | set the caption, the bar, or both |
| `Card:SetProgress(value, text)` | 0 to 1; the percentage follows |
| `Card:SetText(text)` / `:SetTitle(text)` / `:SetHint(text)` | change one line |
| `Card:GetProgress()` / `:IsOpen()` / `:GetElapsed()` | read the state |
| `Card:Close(callback)` | fade out, then run the callback |
| `Card:Destroy()` | remove it at once, no fade |

Options: `Title`, `Text`, `Progress`, `Hint`, and `Cancel` — a function bound to
Escape that runs before the card closes. A live clock counts the seconds the
card has been open. Only one card is live at a time: a
second `Library:Loading` replaces the first. `Library:Unload()` removes the card
too.

## Adding tabs

A tab is one page in the sidebar. Make the tabs first, then add sections and
elements to them. These lines give a menu that already looks like a normal hub:

```lua
local Window = Library:Window({ Title = "MY HUB", Tabs = true })
local Tabs = Window:DefaultTabs()      -- Main, Combat, Visuals, Movement, Misc
local Combat = Tabs.Combat             -- every tab is readable by its name

local Aim = Combat:Section({ Title = "Aim" })
Aim:Toggle({ Title = "Aimbot", Default = false, Callback = print })
```

### Standard tabs

`Tabs = true` on the window builds the tabs listed in `Library.DefaultTabs`.
`Window:DefaultTabs(names)` does the same after the window exists, and it
returns them: an array in sidebar order plus one key per title (`Tabs.Combat`,
`Tabs.Movement`, and the lower-case `Tabs.combat`). It is safe to call it twice:
a title that the window already has is returned, not added again. The settings
tab is always the last row, whichever of the two is made first.

| Tab | Icon | What it is for |
| --- | --- | --- |
| Main | `star` | welcome text, buttons, first page |
| Combat | `combat` | aim, trigger |
| Visuals | `eye` | ESP, colours, world |
| Movement | `run` | speed, jump, teleport |
| Misc | `misc` | configs, overlays, about |

Change the set before you make a window:

```lua
Library.DefaultTabs = { "Main", "Combat", "Visuals", "Movement", "Misc", "Player" }
Library.DefaultTabIcons.Player = "players"   -- icon for a title of your own
```

`Tabs = { "Combat", "Player" }` in the window options builds only those two, in
that order. The settings tab is separate: it comes from `SettingsTab = true`.

### Tabs of your own

```lua
local Rank = Window:Tab({
    Title = "Rank",
    Desc = "Shown under the header while this tab is open",
    Icon = "star",              -- a name from Library.Icons, or "rbxassetid://0"
    Height = 44,                -- optional row height
    Locked = false,             -- true: the row cannot be clicked
    Visible = true,             -- false: built, but not in the sidebar
    Selected = false,           -- true: open this tab now
})
```

`Window:Tab("Main")` and `Window:Tab("Main", "star")` are the positional forms;
`:CreateTab` and `:AddTab` are aliases. A new tab shows the “Nothing here yet”
card with a hint, and that card goes away as soon as the tab holds one element.

### Filling a tab

* `Tab:Section({ Title = "..." })` makes a card. Every element made on the tab
  after it lands in that card; `Tab:Toggle(...)` before any section makes an
  unnamed card automatically.
* `Tab:Tabbox({ Title = "..." })` returns a tabbox; `Tabbox:Tab("Name")` returns
  a page that takes every element method.
* `Section` and tabbox pages take the same element methods as a tab.
* Every alias exists: `:AddToggle`, `:CreateToggle`, `:Groupbox`, `:TextBox`, ...
* Tabs are side tabs: an icon tile, a label that slides on hover, a pressed-in
  squish and one accent rail that glides between rows. `Height` on a tab is
  honoured and the rail follows it.

| Call | Meaning |
| --- | --- |
| `Window:Tab(options)` / `:CreateTab` / `:AddTab` | add one tab |
| `Window:DefaultTabs(names)` / `:AddDefaultTabs` | build the standard tabs, return them by name |
| `Window:SelectTab(tab, index or title)` | open a tab |
| `Window:NextTab(direction)` / `:PreviousTab()` | step through the visible tabs |
| `Library.DefaultTabs` | the list of standard tab titles |
| `Library.DefaultTabIcons` | title to icon name |
| `Library.Icons` | every glyph name an icon can use |

The first tab a script makes takes the opening selection from the settings tab,
so the menu opens on your page, not on Settings.

### Copy this

A full script to start from, for a person or an AI. It makes the usual tabs,
fills one, and adds one tab of its own:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodooRobloxStuff/main/Voodoo/Voodoo.lua"))()
local Library = getgenv().Voodoo

local Window = Library:Window({ Title = "MY HUB", Subtitle = "1.0", Tabs = true })
local Tabs = Window:DefaultTabs()

local Aim = Tabs.Combat:Section({ Title = "Aim" })
Aim:Toggle({ Title = "Aimbot", Default = false, Callback = function(on) print(on) end })
Aim:Slider({ Title = "FOV", Min = 10, Max = 400, Default = 120, Step = 1 })

local Rank = Window:Tab({ Title = "Rank", Icon = "star" })
Rank:Label("Add your own content here.")
```

## Elements

Value elements (toggle, slider, dropdown, input, keybind, colour picker, progress)
return an object with `:Set(value, silent)`, `:Get()` and `.Value`. Layout and
feedback elements have their own helpers instead. Every element has:

| Member | Meaning |
| --- | --- |
| `:Destroy()` | remove the row and its registrations |
| `:SetVisible(bool)` / `:IsVisible()` | hide or show the row without losing its value |
| `.Flag` | flag used by configs and `Library:Get` (nil when opted out) |
| `.RowFrame` | the frame that holds the row |

Flags are generated from the title when you do not pass one (`"Walk Speed"` →
`walk_speed`); generated flags are unique. Pass `Flag = "my_flag"` to control it
(reusing an explicit flag overwrites the previous owner), or
`Flag = false` to opt out.

### Factories by name

Every element is also a factory on the library table, so a script can build one
from a name it holds in a variable, or list what this build has before it tries:

```lua
Library:ListElements()      -- "Button, ColorPicker, Divider, Dropdown, ..."
print(#Library.ElementNames)          -- how many factories
local factory = Library:Element("Slider")   -- the function itself
Library:CreateElement(Combat, "Slider", { Title = "FOV", Min = 10, Max = 400 })
```

`Library:CreateElement(container, name, options)` takes the same container as
`Container:Slider(...)`: a tab, a section or a tabbox page. An unknown name
warns and returns nil instead of stopping the script.

| Factory | Makes |
| --- | --- |
| `Section` | a titled card; every later element on the tab lands in it |
| `Tabbox` | a row of pages inside one card |
| `Label` | one small muted line |
| `Paragraph` | a title with a wrapped body under it |
| `Button` | a clickable row, with `Style` = Default / Accent / Danger / Ghost |
| `Toggle` | a switch with an optional docked keybind |
| `Slider` | a drag track with a typeable value box |
| `Dropdown` | one value from a list, in a floating popup |
| `MultiDropdown` | many values from a list |
| `Input` | a typing field (`Numeric`, `Live`, `MaxLength`) |
| `Keybind` | one key or mouse button, in Toggle / Hold / Always |
| `ColorPicker` | colour and alpha, HSV square, hex box, presets |
| `PlayerList` | every player, with avatar and health |
| `Progress` | a labelled bar you drive with `:Set` |
| `Image` | a picture from an asset id |
| `Divider` | a labelled rule between rows |
| `Space` | a gap |

Every factory also answers to an alias, and every alias to `Add…` and `Create…`:

| Alias | Factory |
| --- | --- |
| `Groupbox`, `Group` | `Section` |
| `TextBox`, `Textbox`, `Text`, `TextInput`, `InputBox` | `Input` |
| `Number`, `NumberInput` | `Input` (pass `Numeric = true` for digits only) |
| `KeyPicker` | `Keybind` |
| `Colorpicker` | `ColorPicker` |
| `MultiSelect` | `MultiDropdown` |

`Library.ElementAliases` holds that table, so a script can check a name before
it uses it.

### Toggle

```lua
local aimbot = Combat:Toggle({
    Title = "Aimbot",
    Desc = "Holds the camera on the closest target",
    Default = false,
    Keybind = Enum.KeyCode.E,        -- optional docked keybind
    KeybindMode = "Toggle",
    Callback = function(state) end,
})
aimbot:Toggle()
aimbot:AddKeybind(Enum.KeyCode.Q, "Hold")
```

### Slider

```lua
Combat:Slider({
    Title = "FOV",
    Min = 10, Max = 400, Default = 120, Step = 1,
    Suffix = "°",                     -- shown in the value box
    Decimals = 0,                     -- or leave it derived from Step
    Format = function(value) return value .. "°" end,  -- optional
    Callback = function(value) end,
})
```
Click the value box to type an exact number; drag the track or the knob
otherwise: `:Set(n)`, `:Get()`, `:SetMinMax(min, max)`, `:SetStep(step)`. Hold
**Shift** while dragging for tenth-of-a-step precision and **Ctrl** for
multi-step jumps; the precise value survives the release.

### Dropdown / MultiDropdown

```lua
Combat:Dropdown({
    Title = "Aim part",
    Values = { "Head", "Torso", "Nearest" },   -- array or { Label = value } map
    Default = "Head",
    Search = true,                    -- only shown automatically above 7 options
    Callback = function(value) end,
})

Combat:MultiDropdown({
    Title = "Hitboxes",
    Values = { "Head", "Torso", "Arms" },
    Default = { "Head" },
    Callback = function(values) end,  -- a fresh array of selected values
})
```
Methods: `:Set(value)`, `:Get()`, `:Refresh(newValues)`, `:Open()`, `:Close()`,
`:IsOpen()`, `:SelectAll()`, `:Clear()`. Multi dropdowns also get Select All /
Clear buttons inside the popup.

### Input

```lua
Misc:Input({
    Title = "Webhook",
    Placeholder = "https://...",
    Default = "",
    Numeric = false,
    Live = false,           -- true calls the callback on every keystroke
    MaxLength = 200,
    Callback = function(text) end,
})
```
Methods: `:Set(text)`, `:Get()`, `:SetPlaceholder(text)`, `:Focus()`, `:Clear()`.

### Keybind

```lua
Combat:Keybind({
    Title = "Aim key",
    Default = Enum.KeyCode.E,
    Mode = "Toggle",        -- Toggle | Hold | Always
    Callback = function(state) end,
})
```

* **Toggle** flips a state on each press.
* **Hold** calls back `true` while held, `false` on release.
* **Always** calls back `true` on press only (one-shot).

Click the key box, then press a key or mouse button. Escape clears the bind.
Methods: `:SetKey`, `:GetKey`, `:SetMode`, `:GetMode`, `:SetState`, `:GetState`,
`:IsActive`, `:Fire`.

Toggles create synced keybinds with `Toggle:AddKeybind(key, mode)`.

### Colour picker

```lua
Visuals:ColorPicker({
    Title = "Box colour",
    Default = Color3.fromRGB(255, 255, 255),
    Alpha = true,
    DefaultAlpha = 1,
    Callback = function(color, alpha) end,
})
```
The popup has an HSV square, hue bar, alpha bar, hex input, copy button and
sixteen presets. Methods: `:Set(color, alpha)`, `:Get()`, `:GetAlpha()`,
`:SetColor(color)`, `:Open()`, `:Close()`.

### Buttons, labels and the rest

```lua
Tab:Button({ Title = "Run", Desc = "optional", Icon = nil, Callback = fn })
Tab:Button({ Title = "Save", Style = "Accent", Icon = "save", Callback = fn })
Tab:Button({ Title = "Delete", Style = "Danger", Callback = fn })
Tab:Button({ Title = "Advanced", Style = "Ghost", Callback = fn })
Tab:Label("small muted text")
Tab:Paragraph({ Title = "About", Content = "A longer explanation." })
Tab:Divider("Section name")
Tab:Space(12)
Tab:Image({ Image = "rbxassetid://0", Height = 120 })
Tab:Progress({ Title = "Loading", Value = 0.4, Text = "40%" })
Tab:PlayerList({ Title = "Players", Height = 180, Search = true,
                 Callback = function(player) end })
```

`Style` picks a palette role: `Default` (surface), `Accent` (the primary action),
`Danger` (destructive) or `Ghost` (outline only). `Accent` and `Danger` carry a
lit top edge and follow a later accent change. An explicit `Color` still sets
the exact background and wins over the style.

`Progress:Set(value, label, silent)` also takes an optional label; a boolean in
the second position is treated as the silent flag.

The player list shows avatar, display name, username, team colour and a live
health bar; left click fires the callback, right click copies the username.
Methods: `:Refresh()`, `:GetPlayers()`, `:SetHeight(n)`.

## Library API

```lua
Library:Notify({ Title = "Hi", Content = "There", Type = "Success", Duration = 4 })
Library:Dialog({ Title = "Sure?", Content = "...", Buttons = { "Yes", "No" },
                 Callback = function(index) end })
Library:Confirm({ Title = "Sure?", Content = "...", Callback = fn })

Library:SetTheme("Midnight")        Library:GetTheme()
-- SetWatermark(true, "text") keeps that text across visibility toggles;
-- SetWatermark(true, false) returns to the built-in FPS/ping readout.
Library:AddTheme("Mine", colors)    Library:SetAccent(color)
Library:SetScale(1.1)               Library:GetScale()
Library:SetAnimations(true)         Library:GetAnimations()
Library:ToggleAnimations()          Library:SetAnimationSpeed(1)
Library:SetBlur(true)              Library:SetWatermark(true)
Library:SetKeybindList(true)       Library:ToggleKeybindList()
Library:PlaySplash(fn)             Library:SetSplash(true)
Library:SetSplashText("Hub", "By me")
Library:GetGui()                    -- the ScreenGui the library draws into
Library:Loading({ Title = "Work" })  -- blocking card; see Loading card

Library:Get("walk_speed")           Library:Set("walk_speed", 32)
Library:GetElement("walk_speed")    Library:GetElements()
Library:FindElements("aim")         Library:GetFlags()

Library.Elements                    Library.ElementNames
Library.ElementAliases              Library:ListElements()
Library:Element("Slider")           Library:CreateElement(section, "Toggle", opts)

Library:SaveConfig("pvp")           Library:LoadConfig("pvp")
Library:ListConfigs()               Library:DeleteConfig("pvp")
Library:EnableAutoSave("pvp", 30)   Library:SetConfigFolder("MyHub/configs")
Library:Copy(text, label)           Library:OnUnload(fn)   Library:Unload()
```

`Notify` types: `Info`, `Success`, `Warning`, `Error`. Notifications stack in the
top-right corner, pause their timer on hover and queue beyond five.

## Motion

Every transition in the library — the startup splash with its orbit, clouds and
load captions, the window drop-in, sidebar and tab stagger, show/hide, tab
indicator slides, page crossfades and card cascades, dropdown and colour popups,
dialogs, notifications and their closing gap, tooltips, section accordions,
toggle knobs, slider fills, button ripples and hover sheens, row label leans,
tab hover slides, the lift and tilt while the window is carried, the slider halo
and the search field's focus glow — runs through one shared table:

```lua
Library:SetAnimations(false)      -- instant: final values applied immediately
Library:SetAnimations(true)       -- back on (the default)
Library:ToggleAnimations()
Library:SetAnimationSpeed(1.5)    -- 1 is default, higher is faster (0.25–3)
Library:GetAnimationSpeed()
```

`Library.Motion` exposes the presets used internally (`Fast`, `Base`, `Slow`,
`Ease`, `Soft`, `Pop`) plus `To(instance, properties, seconds, style)`,
`Pop(instance, from, seconds)`, `Shine(instance, color)`,
`Cascade(container, from, step, seconds, maxItems)`, `Duration(seconds)` and
`After(seconds, fn)`, so your own code can move at the same rhythm. `To` takes unscaled seconds and
applies the multiplier itself; `Duration` returns the scaled length and `After`
schedules a callback on that same clock, which is how the library keeps
"restore the layout after the tween" steps in sync at any speed. With animations
off every helper writes its final value instead of tweening, so nothing can be
left half-finished.

The speed multiplier is visual only: a notification keeps its real `Duration`
and keeps pausing on hover even with animations off.

## Themes

`Voodoo`, `Midnight`, `Amethyst`, `Ocean`, `Rose`, `Forest`, `Blood`,
`Graphite`, `Mono`, `Light`.

`Library.Themes` holds each palette. A theme is a table of colours keyed
`Background`, `Sidebar`, `Panel`, `PanelAlt`, `Hover`, `Outline`, `Divider`,
`Text`, `Muted`, `Dim`, `Accent`, `Success`, `Warning`, `Danger`, `Shadow`,
`Overlay`, `InputBg`, `Selection`, `Scrollbar`, `ScrollbarThumb`.

## Configs

Elements with a flag are saved automatically. Custom elements can provide:

```lua
function element.SaveValue(self) return { ... } end
function element.LoadValue(self, value) end
```

Configs are JSON files in `Voodoo/configs/<name>.json` inside the executor
workspace (the folder is created on demand). Without file IO the library keeps
configs in memory so the buttons still work. The config also stores the theme,
accent, UI scale, animation on/off and speed, blur, watermark, keybind-list
state, window size and window position (re-clamped to the screen on load).

## Behaviour worth knowing

* Callbacks run in `pcall`; an error is printed and shown as a notification,
  never breaking the UI.
* `RightShift` toggles the window by default; clicking the ✖ closes it.
* The first tab you create takes the opening selection from the built-in
  Settings tab, so the menu opens on your page, not on Settings.
* The startup splash can be skipped with a click or any key, and replays from
  Settings → Interface → Replay Intro.
* Drag the title bar, logo, sidebar, user card or the empty part of the tab
  rail to move the window anywhere on screen; a small threshold means a click
  on a tab still selects it instead of nudging the window. Bring the window
  within a few pixels of an edge and it snaps flush. Double-click the title bar
  to fill the screen and double-click again to restore. Drag the ◢ corner to
  resize.
* Section headers fold their card with an accordion animation; click the ▾.
* The sidebar search filters every tab and flagged element; results jump to the
  element and flash it. **Ctrl+F** jumps into the field, **Escape** clears it.
* **Ctrl+Tab** cycles tabs and **Ctrl+Shift+Tab** goes back. The topmost visible
  window owns the shortcut, just like Ctrl+F.
* Hovering a row leans its label toward the control; hovering a button sends one
  narrow band of light across it.
* Missing executor functions (`gethui`, `protect_gui`, file IO, clipboard)
  degrade gracefully; the library still loads in plain Studio.
* `Library:Unload()` removes every GUI, connection, blur effect and global it
  created.

## Limits

* Element behaviour depends on the executor exposing `UserInputService`,
  `TweenService` and the standard services; these are available everywhere.
* The library does not ship game-specific logic (aimbots, ESP, farms). It is the
  interface layer; the callbacks are yours.
* Icons are optional. Pass an `rbxassetid://` URL for an image icon or one of the
  glyph names in `Library.Icons` for a text icon.
