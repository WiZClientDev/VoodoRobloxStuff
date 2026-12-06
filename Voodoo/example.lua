--[[
	Voodoo — example menu
	─────────────────────
	This is a complete demo hub: every element the library ships with is used
	here once, plus a few working callbacks so you can see the API in context.

	Run this with an executor inside any game: it needs game:HttpGet, which
	plain Studio does not allow. It downloads the library from the URL below
	(the VoodoRobloxStuff repo), so nothing else has to be hosted or pasted.
]]

-- Hosted copies: Voodoo/ in the VoodoRobloxStuff repo.
local BASE = "https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Voodoo"
local URL = BASE .. "/Voodoo.lua"       -- the library
local SELF_URL = BASE .. "/example.lua" -- this menu, for the Rejoin button

-- Executors provide getgenv(); plain Studio does not, so fall back to _G.
local env = (getgenv and getgenv()) or _G

-- The library build this menu is written against. A cached copy only counts if
-- it is exactly this version: an older one lacks the current API and would fail
-- halfway through the build, so it is replaced by the download instead.
local REQUIRED = "1.1.1"

local Library = env.Voodoo
if Library and Library.Version ~= REQUIRED then
	Library = nil
end

-- The library is what normally draws toasts, so a failed download has to report
-- itself with plain instances: name the URL and reason in the console, and show
-- a short in-game notice so an executor user is not left with nothing.
local function reportLoadFailure(reason)
	warn("[Voodoo] could not load the library from " .. URL)
	warn("[Voodoo] reason: " .. tostring(reason))
	pcall(function()
		local gui = Instance.new("ScreenGui")
		gui.Name = "VoodooLoadError"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromOffset(460, 110)
		label.Position = UDim2.new(0.5, -230, 0, 24)
		label.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
		label.BackgroundTransparency = 0.05
		label.BorderSizePixel = 0
		label.TextColor3 = Color3.fromRGB(235, 235, 245)
		label.Font = Enum.Font.Gotham
		label.TextSize = 14
		label.TextWrapped = true
		label.Text = "Voodoo could not load.\n" .. tostring(reason) .. "\nOpen the raw URL in a browser, then run this again."
		label.Parent = gui
		gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
		task.delay(12, function()
			pcall(function()
				gui:Destroy()
			end)
		end)
	end)
end

if not Library then
	local ok, result = pcall(function()
		local source = game:HttpGet(URL)
		local chunk = loadstring(source)
		if not chunk then
			error("the downloaded file did not compile", 0)
		end
		return chunk()
	end)
	if ok and type(result) == "table" then
		Library = result
	else
		reportLoadFailure(result)
		return
	end
end

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer

-- ── window ─────────────────────────────────────────────────────────────────
local Window = Library:Window({
	Title = "VOODOO",
	Subtitle = "example menu · " .. Library.Version,
	Theme = "Voodoo",
	Accent = Color3.fromRGB(139, 92, 246),
	Size = UDim2.fromOffset(640, 460),
	ToggleKey = Enum.KeyCode.RightShift,
	SettingsTab = true,
	User = {
		Name = LocalPlayer and (LocalPlayer.DisplayName or LocalPlayer.Name) or "player",
		Tag = "demo",
	},
})

-- ── helpers ────────────────────────────────────────────────────────────────
local function getHumanoid()
	local character = LocalPlayer and LocalPlayer.Character
	return character and character:FindFirstChildOfClass("Humanoid") or nil
end

local function notify(title, content, kind)
	Library:Notify({ Title = title, Content = content, Type = kind or "Info", Duration = 3 })
end

local function applyToHumanoid(property, value)
	local humanoid = getHumanoid()
	if humanoid then
		pcall(function()
			humanoid[property] = value
		end)
	end
end

-- Tiny working examples so the toggles do something visible.
game:GetService("UserInputService").JumpRequest:Connect(function()
	if env.VoodooDemoInfiniteJump then
		local humanoid = getHumanoid()
		if humanoid then
			pcall(function()
				humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
			end)
		end
	end
end)

-- ── main tab ───────────────────────────────────────────────────────────────
local Main = Window:Tab({ Title = "Main", Icon = "star" })

local Welcome = Main:Section({ Title = "Welcome" })
Welcome:Paragraph({
	Title = "Voodoo " .. Library.Version,
	Content = "A complete interface library built only with Instance.new. Everything here is an element you can copy into your own script.",
})
Welcome:Label("Toggle the menu with Right Shift.")

Welcome:Button({
	Title = "Send a notification",
	Desc = "Top right corner",
	Callback = function()
		notify("Hello", "This is a notification.", "Success")
	end,
})

Welcome:Button({
	Title = "Open a dialog",
	Desc = "Modal with two buttons",
	Callback = function()
		Library:Dialog({
			Title = "Dialog demo",
			Content = "Dialogs accept any number of buttons and return the index of the one that was pressed.",
			Buttons = { "Nice", "Close" },
			Callback = function(index)
				if index == 1 then
					notify("Dialog", "You pressed Nice.", "Info")
				end
			end,
		})
	end,
})

Welcome:Divider()
Welcome:Space(4)
-- rbxassetid://0 intentionally renders nothing; replace it with your own asset.
Welcome:Image({ Image = "rbxassetid://0", Height = 84 })
Welcome:Space(4)

local Demo = Welcome:Tabbox({ Title = "Tabbox" })
local tabboxOne = Demo:Tab("First")
tabboxOne:Label("Tabboxes work like small tabs inside a section.")
tabboxOne:Toggle({ Title = "Example toggle", Default = true })

local tabboxTwo = Demo:Tab("Second")
tabboxTwo:Paragraph({ Title = "Nested content", Content = "Every container exposes the same element methods." })
tabboxTwo:Slider({ Title = "Example slider", Min = 0, Max = 10, Default = 4, Step = 1 })

Welcome:Progress({ Title = "Example progress", Value = 0.35, Text = "35%" })

-- ── combat tab ─────────────────────────────────────────────────────────────
local Combat = Window:Tab({ Title = "Combat", Icon = "combat" })

local Aim = Combat:Section({ Title = "Aim" })
Aim:Toggle({
	Title = "Aimbot",
	Desc = "Holds the camera on the closest target",
	Default = false,
	Keybind = Enum.KeyCode.E,
	KeybindMode = "Toggle",
	Callback = function(state)
		notify("Aimbot", state and "enabled" or "disabled", "Info")
	end,
})

Aim:Slider({
	Title = "Field of view",
	Desc = "Degrees from the crosshair",
	Min = 10,
	Max = 400,
	Default = 120,
	Step = 1,
	Suffix = "°",
	Callback = function(value)
		env.VoodooDemoAimFov = value
	end,
})

Aim:Dropdown({
	Title = "Aim part",
	Values = { "Head", "Torso", "Nearest" },
	Default = "Head",
	Callback = function(part)
		env.VoodooDemoAimPart = part
	end,
})

Aim:MultiDropdown({
	Title = "Hitboxes",
	Values = { "Head", "UpperTorso", "LowerTorso", "Arms", "Legs" },
	Default = { "Head" },
	Callback = function(parts)
		env.VoodooDemoHitboxes = parts
	end,
})

Aim:ColorPicker({
	Title = "Highlight colour",
	Default = Color3.fromRGB(255, 64, 64),
	Callback = function(color)
		env.VoodooDemoHighlight = color
	end,
})

local Trigger = Combat:Section({ Title = "Trigger" })
local triggerBot = Trigger:Toggle({ Title = "Triggerbot", Default = false })
if triggerBot then
	triggerBot:AddKeybind(Enum.KeyCode.V, "Hold")
end

Trigger:Keybind({
	Title = "Reload bind",
	Default = Enum.KeyCode.R,
	Mode = "Always",
	Callback = function()
		notify("Keybind", "Reload key pressed.", "Info")
	end,
})

Trigger:Slider({
	Title = "Reaction delay",
	Min = 0,
	Max = 250,
	Default = 60,
	Step = 5,
	Suffix = "ms",
})

Trigger:Input({
	Title = "Ignore list",
	Placeholder = "Name1, Name2",
	Default = "",
	Callback = function(text)
		env.VoodooDemoIgnore = text
	end,
})

-- ── visuals tab ────────────────────────────────────────────────────────────
local Visuals = Window:Tab({ Title = "Visuals", Icon = "eye" })

local Esp = Visuals:Section({ Title = "ESP" })
local espMaster = Esp:Toggle({ Title = "Enabled", Default = false })

Esp:Dropdown({
	Title = "Box style",
	Values = { "Corner", "Full", "None" },
	Default = "Corner",
	Search = false,
})

Esp:Slider({ Title = "Max distance", Min = 50, Max = 5000, Default = 1000, Step = 50 })
Esp:ColorPicker({ Title = "Box colour", Default = Color3.fromRGB(255, 255, 255) })
Esp:ColorPicker({ Title = "Name colour", Default = Color3.fromRGB(180, 180, 190) })
Esp:Toggle({ Title = "Health bars", Default = true })
Esp:Toggle({ Title = "Skeletons", Default = true })
Esp:Toggle({ Title = "Tracers", Default = false })

local World = Visuals:Section({ Title = "World" })
local originalBrightness = Lighting.Brightness
local fullbright = World:Toggle({
	Title = "Fullbright",
	Default = false,
	Callback = function(state)
		if state then
			originalBrightness = Lighting.Brightness
			Lighting.Brightness = 2
		else
			Lighting.Brightness = originalBrightness
		end
	end,
})
World:Slider({ Title = "Field of view", Min = 40, Max = 120, Default = 70, Step = 1 })

if espMaster then
	espMaster:AddKeybind(Enum.KeyCode.Q, "Toggle")
end
if fullbright then
	fullbright:AddKeybind(Enum.KeyCode.F, "Toggle")
end

local PlayersSection = Visuals:Section({ Title = "Players" })
local playerList = PlayersSection:PlayerList({
	Title = "In this server",
	Height = 180,
	Search = true,
	Callback = function(player)
		notify("Player", "Clicked " .. player.Name, "Info")
	end,
})
PlayersSection:Label("Right-click a player to copy their username.")

PlayersSection:Dropdown({
	Title = "Refresh source",
	Values = { "Players", "Team" },
	Default = "Players",
	Callback = function(value)
		if playerList then
			playerList:Refresh()
		end
	end,
})

-- ── movement tab ───────────────────────────────────────────────────────────
local Movement = Window:Tab({ Title = "Movement", Icon = "run" })

local Speed = Movement:Section({ Title = "Speed" })
Speed:Slider({
	Title = "Walk speed",
	Min = 16,
	Max = 200,
	Default = 16,
	Step = 1,
	Callback = function(value)
		applyToHumanoid("WalkSpeed", value)
	end,
})

Speed:Slider({
	Title = "Jump power",
	Min = 50,
	Max = 300,
	Default = 50,
	Step = 5,
	Callback = function(value)
		applyToHumanoid("JumpPower", value)
		applyToHumanoid("UseJumpPower", true)
	end,
})

Speed:Toggle({
	Title = "Infinite jump",
	Default = false,
	Callback = function(state)
		env.VoodooDemoInfiniteJump = state
	end,
})

Speed:Toggle({ Title = "Bunny hop", Default = false })
Speed:Toggle({ Title = "Noclip", Default = false, Desc = "Walk through walls" })

local Teleport = Movement:Section({ Title = "Teleport" })
local savedPosition = nil
Teleport:Button({
	Title = "Save position",
	Callback = function()
		local character = LocalPlayer and LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			savedPosition = root.CFrame
			notify("Teleport", "Position saved.", "Success")
		end
	end,
})
Teleport:Button({
	Title = "Return to saved position",
	Callback = function()
		local character = LocalPlayer and LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and savedPosition then
			root.CFrame = savedPosition
		else
			notify("Teleport", "No saved position yet.", "Warning")
		end
	end,
})
Teleport:Divider("Server")
Teleport:Button({
	Title = "Rejoin",
	Desc = "Queue this menu and reconnect",
	Callback = function()
		-- Queue the demo itself: it reloads the library and rebuilds every tab.
		-- Synapse exposes the same function as syn.queue_on_teleport.
		local queue = queue_on_teleport or (syn and syn.queue_on_teleport)
		if not queue then
			notify("Rejoin", "This executor cannot queue scripts, so the menu would not come back.", "Warning")
			return
		end
		if not pcall(queue, 'loadstring(game:HttpGet("' .. SELF_URL .. '"))()') then
			notify("Rejoin", "Could not queue the menu, so nothing was teleported.", "Warning")
			return
		end
		pcall(function()
			game:GetService("TeleportService"):Teleport(game.PlaceId, LocalPlayer)
		end)
	end,
})

-- ── misc tab ───────────────────────────────────────────────────────────────
local Misc = Window:Tab({ Title = "Misc", Icon = "misc" })

local Interface = Misc:Section({ Title = "Interface" })
Interface:Dropdown({
	Title = "Theme",
	Values = Library.ThemeOrder,
	Default = Library:GetThemeName(),
	Callback = function(name)
		Library:SetTheme(name)
	end,
})
Interface:ColorPicker({
	Title = "Accent",
	Default = Library:GetAccent(),
	Alpha = false,
	Callback = function(color)
		Library:SetAccent(color)
	end,
})
Interface:Slider({
	Title = "UI scale",
	Min = 0.7,
	Max = 1.5,
	Default = 1,
	Step = 0.05,
	Format = function(value)
		return string.format("%d%%", math.floor(value * 100 + 0.5))
	end,
	Callback = function(value)
		Library:SetScale(value)
	end,
})
-- These mirror the library's own Settings tab on purpose: both drive the same
-- state, and the quick-access copy keeps every control type in one demo tab.
Interface:Toggle({
	Title = "Animations",
	Desc = "Windows, tabs, popups and toasts move instead of snapping",
	Default = Library:GetAnimations(),
	Callback = function(state)
		Library:SetAnimations(state)
	end,
})
Interface:Slider({
	Title = "Animation speed",
	Min = 0.25,
	Max = 3,
	Default = Library:GetAnimationSpeed(),
	Step = 0.05,
	Format = function(value)
		return string.format("%d%%", math.floor(value * 100 + 0.5))
	end,
	Callback = function(value)
		Library:SetAnimationSpeed(value)
	end,
})
Interface:Toggle({
	Title = "Watermark",
	Default = false,
	Callback = function(state)
		Library:SetWatermark(state)
	end,
})
Interface:Toggle({
	Title = "Keybind list",
	Default = false,
	Callback = function(state)
		Library:SetKeybindList(state)
	end,
})
Interface:Toggle({
	Title = "Background blur",
	Default = false,
	Callback = function(state)
		Library:SetBlur(state)
	end,
})

local Configs = Misc:Section({ Title = "Configs" })
local configName = Configs:Input({ Title = "Config name", Default = "default" })
Configs:Button({
	Title = "Save",
	Callback = function()
		local name = configName and configName:Get() or "default"
		if Library:SaveConfig(name) then
			notify("Config", "Saved " .. name, "Success")
		else
			notify("Config", "Could not save " .. name, "Error")
		end
	end,
})
Configs:Button({
	Title = "Load",
	Callback = function()
		local name = configName and configName:Get() or "default"
		local ok = Library:LoadConfig(name)
		if not ok then
			notify("Config", "No config named " .. name, "Warning")
		end
	end,
})
Configs:Button({
	Title = "Delete",
	Callback = function()
		local name = configName and configName:Get() or "default"
		Library:DeleteConfig(name)
		notify("Config", "Deleted " .. name, "Warning")
	end,
})

local About = Misc:Section({ Title = "About" })
About:Label("Elements: " .. #Library.Registry)
About:Button({
	Title = "Copy debug info",
	Callback = function()
		local info = table.concat({
			"Voodoo " .. Library.Version,
			"theme: " .. Library:GetThemeName(),
			"scale: " .. tostring(Library:GetScale()),
			"elements: " .. tostring(#Library.Registry),
		}, "\n")
		Library:Copy(info, "Debug info copied")
	end,
})

notify("Voodoo", "Example menu loaded.", "Success")
