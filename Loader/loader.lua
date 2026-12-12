--[[
	═══════════════════════════════════════════════════════════════════════════
		V O O D O O   L O A D E R
	═══════════════════════════════════════════════════════════════════════════

	`Loader/loader.lua` — one paste to start Voodoo. It fetches Voodoo.lua with
	retries, shows a small progress card while it works, checks the build, then
	starts the library and a menu script.

	This file is also hardcoded inside Voodoo.lua: scripts/Voodoo.lua carries a
	copy of it between its two loader markers, so every script that starts the
	library gets this loader first. Edit this file, then run ./embed-loader.sh to
	copy it in; publish.sh refuses to publish while the copy is old.

	Run it directly:

		loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Loader/loader.lua"))()

	Or run `Loader/bootstrap.lua`, which holds that same line and turns a failed
	download of the loader itself into a readable message.

	Settings sit in Config below:

		Base         folder with Voodoo.lua and the menu
		Mirror       second host used for every retry
		Library      library file inside Base
		Menu         menu file inside Base (false = library only)
		Required     build this loader and the menu expect
		Retries      download attempts per file before the card shows the error
		Card         false = no progress card, load straight away
		MinimumShow  hold a fast load on screen this long
		OnReady      optional function(Library) run before the menu starts

	The card is a small pill in the bottom centre with no screen dimmer, so the
	game stays visible while the library loads. It fades away only after the
	library has drawn its own window: the card fades into the open menu instead
	of leaving a black screen behind.

	Every download uses a cache-busting query, so a fresh push is not served
	from a stale CDN copy.
	═══════════════════════════════════════════════════════════════════════════
]]

local Config = {
	Version = "1.6.0",
	Base = "https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Voodoo",
	Mirror = "https://cdn.jsdelivr.net/gh/WiZClientDev/VoodoRobloxStuff@main/Voodoo",
	Library = "/Voodoo.lua",
	Menu = "/example.lua",
	Required = "1.12.0",
	Title = "Voodoo",
	Subtitle = "loader",
	Accent = Color3.fromRGB(139, 92, 246),
	Danger = Color3.fromRGB(232, 96, 96),
	Surface = Color3.fromRGB(16, 16, 20),
	Outline = Color3.fromRGB(48, 48, 58),
	Text = Color3.fromRGB(236, 236, 244),
	Muted = Color3.fromRGB(150, 150, 164),
	Dim = Color3.fromRGB(110, 110, 124),
	Card = true,
	Scale = true,
	Retries = 3,
	RetryDelay = 0.7,
	MinimumShow = 0.9,
	-- Seconds to wait for the library's window before the card fades anyway.
	GuiWait = 5,
	OnReady = nil,
}

-- ── small helpers ──────────────────────────────────────────────────────────

local function service(name)
	local ok, value = pcall(function()
		return game:GetService(name)
	end)
	if ok then
		return value
	end
	return nil
end

local TweenService = service("TweenService")
local RunService = service("RunService")
local UserInputService = service("UserInputService")
local Players = service("Players")

local function clamp(value, low, high)
	if value < low then
		return low
	end
	if value > high then
		return high
	end
	return value
end

local function sleep(seconds)
	if task and task.wait then
		task.wait(seconds)
	elseif wait then
		wait(seconds)
	end
end

local function tween(instance, properties, seconds, style)
	if not instance then
		return nil
	end
	if not TweenService then
		for property, value in pairs(properties) do
			pcall(function()
				instance[property] = value
			end)
		end
		return nil
	end
	local ok, created = pcall(function()
		return TweenService:Create(instance, TweenInfo.new(seconds or 0.2, style or Enum.EasingStyle.Quad), properties)
	end)
	if ok and created then
		pcall(function()
			created:Play()
		end)
		return created
	end
	return nil
end

local function make(className, properties, parent)
	local ok, instance = pcall(Instance.new, className)
	if not ok or not instance then
		return nil
	end
	if properties then
		for property, value in pairs(properties) do
			if property ~= "Parent" then
				pcall(function()
					instance[property] = value
				end)
			end
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

local function shortened(value, limit)
	local text = tostring(value or "")
	if #text > limit then
		return text:sub(1, limit - 3) .. "..."
	end
	return text
end

-- Try every download function an executor may expose, in the usual order.
local function httpGet(url)
	local methods = {}
	if game and game.HttpGet then
		table.insert(methods, function()
			return game:HttpGet(url, true)
		end)
	end
	if request then
		table.insert(methods, function()
			return request({ Url = url, Method = "GET" }).Body
		end)
	end
	if http_request then
		table.insert(methods, function()
			return http_request({ Url = url, Method = "GET" }).Body
		end)
	end
	if syn and syn.request then
		table.insert(methods, function()
			return syn.request({ Url = url, Method = "GET" }).Body
		end)
	end
	table.insert(methods, function()
		return game:HttpGet(url)
	end)

	local lastError
	for _, method in ipairs(methods) do
		local ok, body = pcall(method)
		if ok and type(body) == "string" and #body > 0 then
			return body
		end
		if not ok then
			lastError = body
		end
	end
	return nil, lastError or "no HTTP function answered"
end

local counter = 0
local function bust(url)
	counter = counter + 1
	return url .. "?cb=" .. tostring(os.time()) .. tostring(counter)
end

-- A CDN error page is valid HTTP, so the body has to be checked before it is
-- handed to loadstring. This catches the usual shapes: an HTML page, or a
-- short "404: Not Found" line from raw.githubusercontent.
local function looksLikeSource(body)
	if type(body) ~= "string" or #body < 64 then
		return false, "the answer was too short to be a script"
	end
	local head = body:match("^%s*(.-)%s*$")
	if head:sub(1, 1) == "<" then
		return false, "the server returned a web page, not a script"
	end
	if head:match("^%d%d%d:") then
		return false, "the server returned an HTTP status line: " .. head:sub(1, 40)
	end
	if not head:find("function", 1, true) and not head:find("return", 1, true) then
		return false, "the download did not look like Lua code"
	end
	return true
end

local function compile(source, label)
	local chunk, err = loadstring(source)
	if not chunk then
		return nil, label .. " did not compile: " .. tostring(err)
	end
	return chunk
end

local state = { running = false, card = nil }

local function environment()
	return (getgenv and getgenv()) or _G
end

local function setRecord(fields)
	local env = environment()
	if not env then
		return nil
	end
	local record = env.VoodooLoader
	if type(record) ~= "table" then
		record = {}
		env.VoodooLoader = record
	end
	record.Version = Config.Version
	record.Required = Config.Required
	for key, value in pairs(fields or {}) do
		record[key] = value
	end
	return record
end

-- ── progress card ──────────────────────────────────────────────────────────
-- A small pill: ring, name, percentage, one caption and a bar. It sits in the
-- bottom centre with no backdrop, so the game is never covered in black and the
-- card can fade into the menu window that opens under it.

local Card = {}
Card.__index = Card

local CARD_WIDTH = 214
local CARD_HEIGHT = 52
local CARD_HEIGHT_FAIL = 84

function Card.new()
	local gui = make("ScreenGui", {
		Name = "VoodooLoader",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 2147483647,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, (gethui and gethui()) or service("CoreGui") or Players)
	if not gui then
		return nil
	end

	local self = setmetatable({
		Gui = gui,
		Progress = 0,
		Closed = false,
		Failed = false,
		Opened = os.clock(),
	}, Card)

	-- A transparent holder keeps the layout full screen while the card itself
	-- stays small. Nothing here takes clicks, so the game is never blocked.
	self.Overlay = make("Frame", {
		Name = "Holder",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, gui)

	local card = make("CanvasGroup", {
		Name = "Card",
		BackgroundColor3 = Config.Surface,
		BackgroundTransparency = 0.04,
		GroupTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT),
	}, self.Overlay)
	self.Grouped = card ~= nil
	if not card then
		-- No CanvasGroup in this client: the card fades as a plain frame.
		card = make("Frame", {
			Name = "Card",
			BackgroundColor3 = Config.Surface,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -18),
			Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT),
		}, self.Overlay)
	end
	self.Card = card
	if card then
		make("UICorner", { CornerRadius = UDim.new(0, 10) }, card)
		self.Stroke = make("UIStroke", {
			Color = Config.Outline,
			Thickness = 1,
			Transparency = 0.2,
		}, card)
		local lift = make("Frame", {
			Name = "TopLine",
			BackgroundColor3 = Config.Accent,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 2),
		}, card)
		if lift then
			make("UICorner", { CornerRadius = UDim.new(0, 1) }, lift)
		end

		-- A small viewport scale keeps the pill readable on a phone screen and
		-- stops it from looking lost on a large monitor.
		if Config.Scale then
			local viewport = nil
			pcall(function()
				local camera = workspace.CurrentCamera
				viewport = camera and camera.ViewportSize or nil
			end)
			local target = 1
			if viewport and viewport.Y and viewport.Y > 0 then
				target = clamp(viewport.Y / 900, 0.85, 1.15)
			end
			self.Scale = make("UIScale", { Scale = target * 0.9 }, card)
		end
	end

	-- Ring: a rounded frame with an accent stroke, the letter inside, and one
	-- dot on its top edge. The dot rides the ring when the frame rotates.
	local ring = make("Frame", {
		Name = "Ring",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.fromOffset(32, 32),
	}, card)
	self.Ring = ring
	if ring then
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
		make("UIStroke", { Color = Config.Accent, Thickness = 1, Transparency = 0.55 }, ring)
		make("TextLabel", {
			Name = "Glyph",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			TextColor3 = Config.Accent,
			Text = "V",
		}, ring)
		local dot = make("Frame", {
			Name = "Dot",
			BackgroundColor3 = Config.Accent,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.fromOffset(5, 5),
		}, ring)
		self.Dot = dot
		if dot then
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
		end
	end

	self.Title = make("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(50, 8),
		Size = UDim2.new(1, -98, 0, 14),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = Config.Text,
		Text = Config.Title,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)

	self.Percent = make("TextLabel", {
		Name = "Percent",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(46, 14),
		Font = Enum.Font.Code,
		TextSize = 10,
		TextColor3 = Config.Accent,
		Text = "0%",
		TextXAlignment = Enum.TextXAlignment.Right,
	}, card)

	self.Status = make("TextLabel", {
		Name = "Status",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(50, 23),
		Size = UDim2.new(1, -62, 0, 13),
		Font = Enum.Font.Gotham,
		TextSize = 10,
		TextColor3 = Config.Muted,
		Text = "Starting",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, card)

	self.Track = make("Frame", {
		Name = "Track",
		BackgroundColor3 = Config.Outline,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(10, 44),
		Size = UDim2.new(1, -20, 0, 3),
	}, card)
	if self.Track then
		make("UICorner", { CornerRadius = UDim.new(0, 2) }, self.Track)
		self.Track.ClipsDescendants = true
	end

	self.Fill = make("Frame", {
		Name = "Fill",
		BackgroundColor3 = Config.Accent,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
	}, self.Track)
	if self.Fill then
		make("UICorner", { CornerRadius = UDim.new(0, 2) }, self.Fill)
		self.Fill.ClipsDescendants = true
		self.Sheen = make("Frame", {
			Name = "Sheen",
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.6,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(-0.4, 0, 0.5, 0),
			Size = UDim2.new(0, 18, 1, 7),
			Rotation = 20,
		}, self.Fill)
	end

	self.Retry = make("TextButton", {
		Name = "Retry",
		BackgroundColor3 = Config.Accent,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 56),
		Size = UDim2.fromOffset(62, 18),
		Font = Enum.Font.GothamMedium,
		TextSize = 10,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		Text = "Retry (R)",
		AutoButtonColor = false,
		Visible = false,
	}, card)
	if self.Retry then
		make("UICorner", { CornerRadius = UDim.new(0, 6) }, self.Retry)
		self.Retry.MouseButton1Click:Connect(function()
			if self.OnRetry then
				self.OnRetry()
			end
		end)
	end

	-- Entrance: the pill fades up while it grows the last few percent. No
	-- dimmer means the first frame is already the game, not a black screen.
	if card then
		if self.Grouped then
			tween(card, { GroupTransparency = 0 }, 0.22)
		else
			tween(card, { BackgroundTransparency = 0.04 }, 0.22)
		end
	end
	if self.Scale then
		tween(self.Scale, { Scale = clamp(self.Scale.Scale / 0.9, 0.85, 1.15) }, 0.28, Enum.EasingStyle.Back)
	end

	self:Spin()
	return self
end

function Card:Spin()
	if not RunService or not RunService.RenderStepped then
		return
	end
	local started = os.clock()
	self.Connection = RunService.RenderStepped:Connect(function()
		if self.Closed then
			return
		end
		local wave = os.clock() - started
		if not self.Failed then
			if self.Ring then
				self.Ring.Rotation = (wave * 230) % 360
			end
			if self.Dot then
				self.Dot.BackgroundTransparency = 0.05 + math.sin(wave * 5) * 0.12
			end
			if self.Sheen then
				self.Sheen.Position = UDim2.new(-0.4 + ((wave * 0.55) % 1) * 1.8, 0, 0.5, 0)
			end
		end
	end)
end

function Card:SetStatus(text, progress)
	if self.Status then
		-- One line on the pill; the console keeps the full text.
		self.Status.Text = shortened(text, 44)
		-- A caption that fades in reads as a new step, not as a flicker.
		self.Status.TextTransparency = 0.4
		tween(self.Status, { TextTransparency = 0 }, 0.2)
	end
	if progress ~= nil then
		self:SetProgress(progress)
	end
	return self
end

function Card:SetHint(text)
	if self.Status then
		self.Status.Text = shortened(text, 44)
	end
	return self
end

function Card:SetProgress(value)
	value = clamp(tonumber(value) or 0, 0, 1)
	self.Progress = value
	if self.Percent and not self.Failed then
		self.Percent.Text = math.floor(value * 100 + 0.5) .. "%"
	end
	if self.Fill then
		tween(self.Fill, { Size = UDim2.fromScale(value, 1) }, 0.25)
	end
	return self
end

function Card:Fail(reason)
	self.Failed = true
	if self.Stroke then
		self.Stroke.Color = Config.Danger
		self.Stroke.Transparency = 0.1
	end
	if self.Card then
		tween(self.Card, { Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT_FAIL) }, 0.2)
	end
	if self.Track then
		self.Track.Visible = false
	end
	if self.Status then
		self.Status.Text = shortened(reason or "Unknown error", 120)
		self.Status.TextColor3 = Config.Danger
		self.Status.TextTransparency = 0
		self.Status.TextWrapped = true
		self.Status.TextTruncate = Enum.TextTruncate.None
		self.Status.Size = UDim2.new(1, -62, 0, 28)
	end
	if self.Retry then
		self.Retry.Visible = true
	end
	if self.Percent then
		self.Percent.Text = "!"
		self.Percent.TextColor3 = Config.Danger
	end
	if self.Ring then
		self.Ring.Rotation = 0
	end
	return self
end

function Card:Reset()
	self.Failed = false
	self.Opened = os.clock()
	if self.Stroke then
		self.Stroke.Color = Config.Outline
		self.Stroke.Transparency = 0.2
	end
	if self.Card then
		self.Card.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
	end
	if self.Track then
		self.Track.Visible = true
	end
	if self.Status then
		self.Status.TextColor3 = Config.Muted
		self.Status.TextWrapped = false
		self.Status.TextTruncate = Enum.TextTruncate.AtEnd
		self.Status.Size = UDim2.new(1, -62, 0, 13)
	end
	if self.Retry then
		self.Retry.Visible = false
	end
	if self.Percent then
		self.Percent.Text = "0%"
		self.Percent.TextColor3 = Config.Accent
	end
	return self
end

-- Fade the pill away. The caller uses this only after the library's window is
-- on screen, so the card dissolves into the open menu.
function Card:Close(callback)
	if self.Closed then
		if callback then
			callback()
		end
		return
	end
	self.Closed = true
	if self.Connection then
		pcall(function()
			self.Connection:Disconnect()
		end)
		self.Connection = nil
	end
	local gui = self.Gui
	local card = self.Card
	local function dispose()
		if gui then
			pcall(function()
				gui:Destroy()
			end)
		end
		if callback then
			callback()
		end
	end
	local held = self.Opened and (os.clock() - self.Opened) or 1
	if held < Config.MinimumShow then
		sleep(Config.MinimumShow - held)
	end
	if not card then
		dispose()
		return
	end
	if self.Grouped then
		tween(card, { GroupTransparency = 1 }, 0.3)
	else
		tween(card, { BackgroundTransparency = 1 }, 0.3)
	end
	if self.Scale then
		tween(self.Scale, { Scale = clamp(self.Scale.Scale * 0.92, 0.5, 1.15) }, 0.3)
	end
	tween(card, { Position = UDim2.new(0.5, 0, 1, -10) }, 0.3)
	sleep(0.32)
	dispose()
end

-- ── run ────────────────────────────────────────────────────────────────────

local run

local function fail(reason)
	reason = tostring(reason or "unknown error")
	warn("[Voodoo loader] " .. reason)
	setRecord({ State = "failed", Error = reason })
	local card = state.card
	if card then
		card:Fail(reason)
		card.OnRetry = function()
			card:Reset()
			run()
		end
	else
		local env = environment()
		if env and env.Voodoo and env.Voodoo.Notify then
			pcall(env.Voodoo.Notify, env.Voodoo, {
				Title = "Voodoo loader",
				Content = shortened(reason, 160),
				Type = "Error",
				Duration = 8,
			})
		end
	end
end

-- The card waits here until the library has a window on screen. The intro dim
-- is skipped too, so the pill never fades into a half-built menu.
local function findLibraryGui()
	local parents = {}
	if gethui then
		local ok, hidden = pcall(gethui)
		if ok and hidden then
			table.insert(parents, hidden)
		end
	end
	local core = service("CoreGui")
	if core then
		table.insert(parents, core)
	end
	local player = Players and Players.LocalPlayer
	if player then
		local ok, playerGui = pcall(function()
			return player:FindFirstChildOfClass("PlayerGui") or player:FindFirstChild("PlayerGui")
		end)
		if ok and playerGui then
			table.insert(parents, playerGui)
		end
	end
	for _, parent in ipairs(parents) do
		local ok, list = pcall(function()
			return parent:GetChildren()
		end)
		if ok and list then
			for _, child in ipairs(list) do
				local okName, name = pcall(function()
					return child.Name
				end)
				local okClass, class = pcall(function()
					return child.ClassName
				end)
				if okName and okClass and class == "ScreenGui" and name == "Voodoo" then
					return child
				end
			end
		end
	end
	return nil
end

local function waitForWindow(Library, seconds)
	local deadline = os.clock() + (tonumber(seconds) or Config.GuiWait or 5)
	repeat
		local gui = nil
		if Library and Library.GetGui then
			local ok, root = pcall(Library.GetGui, Library)
			gui = ok and root or nil
		end
		if not gui then
			gui = findLibraryGui()
		end
		local splash = Library and Library.Splash
		local introUp = splash and splash.Active or false
		if gui and gui.Parent and not introUp then
			return gui
		end
		sleep(0.05)
	until os.clock() >= deadline
	return nil
end

-- One file: try Base, then the mirror on the next attempt, and report which
-- URL failed so a wrong path is visible in the card.
local function fetch(path, label, from, span)
	local bases = { Config.Base }
	if Config.Mirror and Config.Mirror ~= "" then
		table.insert(bases, Config.Mirror)
	end
	local attempts = math.max(1, tonumber(Config.Retries) or 1)
	local lastError, lastUrl
	for attempt = 1, attempts do
		local base = bases[((attempt - 1) % #bases) + 1]
		lastUrl = base .. path
		local card = state.card
		if card then
			local caption = "Fetching " .. label
			if attempt > 1 then
				caption = caption .. " · try " .. attempt .. " of " .. attempts
			end
			card:SetStatus(caption, (from or 0.1) + (span or 0.3) * ((attempt - 1) / attempts))
		end
		local body, err = httpGet(bust(lastUrl))
		if body then
			local ok, reason = looksLikeSource(body)
			if ok then
				return body
			end
			lastError = reason
		else
			lastError = err
		end
		if attempt < attempts then
			sleep(Config.RetryDelay)
		end
	end
	return nil, "could not download " .. label .. " (" .. tostring(lastUrl) .. "): " .. tostring(lastError)
end

function run()
	if state.running then
		return
	end
	state.running = true
	setRecord({ State = "loading", Started = os.time() })

	if Config.Card and not state.card then
		state.card = Card.new()
	end
	local card = state.card
	local function status(text, progress)
		if card then
			card:SetStatus(text, progress)
		end
	end

	status("Preparing", 0.04)
	print("[Voodoo loader] v" .. Config.Version .. " starting")

	local source, err = fetch(Config.Library, "the library", 0.06, 0.42)
	if not source then
		state.running = false
		fail(err)
		return
	end

	status("Checking the download", 0.55)
	local chunk, compileError = compile(source, "the library")
	if not chunk then
		state.running = false
		fail(compileError)
		return
	end

	status("Starting the library", 0.66)
	-- Mark this download so the library builds instead of starting this loader
	-- again. The library clears the mark as soon as it reads it.
	local env = environment()
	if env then
		env.VoodooFromLoader = true
	end
	local ok, Library = pcall(chunk)
	if env then
		env.VoodooFromLoader = nil
	end
	if not ok then
		state.running = false
		fail("the library stopped while it started: " .. tostring(Library))
		return
	end
	if type(Library) ~= "table" then
		state.running = false
		fail("the library returned " .. type(Library) .. " instead of a library table")
		return
	end
	if Config.Required and Library.Version ~= Config.Required then
		warn("[Voodoo loader] downloaded " .. tostring(Library.Version) .. ", the menu expects " .. tostring(Config.Required))
		status("Loaded v" .. tostring(Library.Version) .. " · menu expects " .. tostring(Config.Required), 0.74)
	else
		status("Loaded v" .. tostring(Library.Version), 0.74)
	end
	print("[Voodoo loader] library " .. tostring(Library.Version) .. " loaded")

	-- The menu reuses this exact table: it checks getgenv().Voodoo first, so
	-- the library is not downloaded a second time.
	if env then
		env.Voodoo = Library
	end

	if type(Config.OnReady) == "function" then
		local readyOk, readyError = pcall(Config.OnReady, Library)
		if not readyOk then
			warn("[Voodoo loader] OnReady stopped: " .. tostring(readyError))
		end
	end

	setRecord({ State = "ready", Library = tostring(Library.Version), Finished = os.time() })

	if Config.Menu then
		status("Fetching the menu", 0.78)
		local menuSource, menuError = fetch(Config.Menu, "the menu", 0.8, 0.14)
		if not menuSource then
			state.running = false
			fail(menuError)
			return
		end
		local menuChunk, menuCompileError = compile(menuSource, "the menu")
		if not menuChunk then
			state.running = false
			fail(menuCompileError)
			return
		end
		status("Opening the menu", 0.97)
		if card then
			card:SetProgress(1)
		end
		local menuOk, menuErr = pcall(menuChunk)
		if not menuOk then
			warn("[Voodoo loader] the menu stopped: " .. tostring(menuErr))
			if Library.Notify then
				pcall(Library.Notify, Library, {
					Title = "Menu error",
					Content = tostring(menuErr):sub(1, 160),
					Type = "Error",
					Duration = 8,
				})
			end
		end
		-- The menu window is up now, so the card fades away into it.
		waitForWindow(Library, Config.GuiWait)
		status("Ready", 1)
		if card then
			card:Close(function()
				state.card = nil
			end)
		end
	else
		waitForWindow(Library, Config.GuiWait)
		status("Ready", 1)
		if card then
			card:Close(function()
				state.card = nil
			end)
		end
	end

	print("[Voodoo loader] done")
	state.running = false
end

if UserInputService and UserInputService.InputBegan then
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not state.card or not state.card.Failed then
			return
		end
		if input.KeyCode == Enum.KeyCode.R then
			if state.card.OnRetry then
				state.card.OnRetry()
			end
		elseif input.KeyCode == Enum.KeyCode.Escape then
			state.card:Close(function()
				state.card = nil
			end)
		end
	end)
end

run()
