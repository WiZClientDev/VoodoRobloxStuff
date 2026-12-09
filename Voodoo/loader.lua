--[[
	═══════════════════════════════════════════════════════════════════════════
		V O O D O O   L O A D E R
	═══════════════════════════════════════════════════════════════════════════

	One short script to run. It fetches Voodoo.lua with retries, shows a small
	progress card while it works, checks the build, and then starts the library
	and a menu script. Nothing here is required to use the library — you can
	still load Voodoo.lua directly — but this wrapper gives a slow or blocked
	download a visible progress card, a mirror and a Retry button.

	Run it with an executor:

		loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Voodoo/loader.lua"))()

	Change the table below to point the loader at your own copy:

		Base      folder that holds Voodoo.lua and the menu
		Menu      menu file inside that folder (false = load the library only)
		Required  build the menu expects, shown when the download differs
		Card      false = no progress card, load straight away
		Retries   download attempts per file before the card shows an error

	The loader always uses a cache-busting query, so a fresh push is not
	served from a stale CDN copy.
	═══════════════════════════════════════════════════════════════════════════
]]

local Config = {
	Base = "https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Voodoo",
	Mirror = "https://cdn.jsdelivr.net/gh/WiZClientDev/VoodoRobloxStuff@main/Voodoo",
	Library = "/Voodoo.lua",
	Menu = "/example.lua",
	Required = "1.7.0",
	Title = "Voodoo",
	Subtitle = "loader",
	Accent = Color3.fromRGB(139, 92, 246),
	Card = true,
	Retries = 3,
	RetryDelay = 0.7,
	MinimumShow = 1.1,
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

local function sleep(seconds)
	if task and task.wait then
		task.wait(seconds)
	elseif wait then
		wait(seconds)
	end
end

local function tween(instance, properties, seconds)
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
		return TweenService:Create(instance, TweenInfo.new(seconds or 0.2, Enum.EasingStyle.Quad), properties)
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

local function fetchFile(path, label, onProgress)
	local bases = { Config.Base }
	if Config.Mirror and Config.Mirror ~= "" then
		table.insert(bases, Config.Mirror)
	end
	local attempts = math.max(1, tonumber(Config.Retries) or 1)
	local lastError
	for attempt = 1, attempts do
		local base = bases[((attempt - 1) % #bases) + 1]
		local url = bust(base .. path)
		if onProgress then
			onProgress(label, (attempt - 1) / attempts)
		end
		local body, err = httpGet(url)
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
	return nil, "could not download " .. label .. ": " .. tostring(lastError)
end

local function compile(source, label)
	local chunk, err = loadstring(source)
	if not chunk then
		return nil, label .. " did not compile: " .. tostring(err)
	end
	return chunk
end

-- ── progress card ──────────────────────────────────────────────────────────

local Card = {}
Card.__index = Card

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

	local self = setmetatable({ Gui = gui, Progress = 0, Closed = false }, Card)

	self.Overlay = make("TextButton", {
		Name = "Overlay",
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		AutoButtonColor = false,
		Modal = true,
	}, gui)

	local card = make("Frame", {
		Name = "Card",
		BackgroundColor3 = Color3.fromRGB(16, 16, 20),
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(352, 138),
	}, self.Overlay)
	self.Card = card
	if card then
		make("UICorner", { CornerRadius = UDim.new(0, 12) }, card)
		make("UIStroke", {
			Color = Color3.fromRGB(48, 48, 58),
			Thickness = 1,
			Transparency = 0.25,
		}, card)
		local lift = make("Frame", {
			Name = "TopLine",
			BackgroundColor3 = Config.Accent,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 2),
		}, card)
		if lift then
			make("UICorner", { CornerRadius = UDim.new(0, 2) }, lift)
		end
	end

	-- Ring: a rounded frame with an accent stroke and one dot on its top edge.
	-- The dot rides the ring when the frame rotates.
	local ring = make("Frame", {
		Name = "Ring",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(20, 20),
		Size = UDim2.fromOffset(30, 30),
	}, card)
	self.Ring = ring
	if ring then
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
		make("UIStroke", { Color = Config.Accent, Thickness = 2, Transparency = 0.55 }, ring)
		local dot = make("Frame", {
			Name = "Dot",
			BackgroundColor3 = Config.Accent,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.fromOffset(6, 6),
		}, ring)
		self.Dot = dot
		if dot then
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
		end
	end

	self.Title = make("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(62, 18),
		Size = UDim2.new(1, -112, 0, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = Color3.fromRGB(236, 236, 244),
		Text = Config.Title,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)

	self.Percent = make("TextLabel", {
		Name = "Percent",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 20),
		Size = UDim2.fromOffset(48, 14),
		Font = Enum.Font.Code,
		TextSize = 11,
		TextColor3 = Config.Accent,
		Text = "0%",
		TextXAlignment = Enum.TextXAlignment.Right,
	}, card)

	self.Status = make("TextLabel", {
		Name = "Status",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(62, 40),
		Size = UDim2.new(1, -112, 0, 28),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = Color3.fromRGB(150, 150, 164),
		Text = "Starting",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
	}, card)

	self.Track = make("Frame", {
		Name = "Track",
		BackgroundColor3 = Color3.fromRGB(42, 42, 52),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(20, 82),
		Size = UDim2.new(1, -40, 0, 4),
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
			Size = UDim2.new(0, 26, 1, 8),
			Rotation = 20,
		}, self.Fill)
	end

	self.Hint = make("TextLabel", {
		Name = "Hint",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(20, 98),
		Size = UDim2.new(1, -40, 0, 14),
		Font = Enum.Font.Gotham,
		TextSize = 10,
		TextColor3 = Color3.fromRGB(110, 110, 124),
		Text = Config.Subtitle,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)

	self.Retry = make("TextButton", {
		Name = "Retry",
		BackgroundColor3 = Config.Accent,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 94),
		Size = UDim2.fromOffset(74, 22),
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		Text = "Retry",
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

	-- A cached download can finish in 40 ms; hold the card for a moment so a
	-- fast load does not flash a card nobody can read.
	self.Opened = os.clock()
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
		if self.Ring then
			self.Ring.Rotation = (wave * 230) % 360
		end
		if self.Dot then
			self.Dot.BackgroundTransparency = 0.05 + math.sin(wave * 5) * 0.12
		end
		if self.Sheen then
			self.Sheen.Position = UDim2.new(-0.4 + ((wave * 0.55) % 1) * 1.8, 0, 0.5, 0)
		end
	end)
end

function Card:SetStatus(text, progress)
	if self.Status then
		self.Status.Text = tostring(text or "")
	end
	if progress ~= nil then
		self:SetProgress(progress)
	end
	return self
end

function Card:SetProgress(value)
	value = math.max(0, math.min(1, tonumber(value) or 0))
	self.Progress = value
	if self.Percent then
		self.Percent.Text = math.floor(value * 100 + 0.5) .. "%"
	end
	if self.Fill then
		tween(self.Fill, { Size = UDim2.fromScale(value, 1) }, 0.25)
	end
	return self
end

function Card:Fail(reason)
	self.Failed = true
	if self.Hint then
		self.Hint.Text = "Download failed"
	end
	if self.Status then
		self.Status.Text = tostring(reason or "Unknown error"):sub(1, 180)
		self.Status.TextColor3 = Color3.fromRGB(232, 96, 96)
	end
	if self.Retry then
		self.Retry.Visible = true
	end
	if self.Percent then
		self.Percent.Text = "!"
		self.Percent.TextColor3 = Color3.fromRGB(232, 96, 96)
	end
	if self.Ring then
		self.Ring.Rotation = 0
	end
	return self
end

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
	if not self.Overlay then
		dispose()
		return
	end
	tween(self.Overlay, { BackgroundTransparency = 1 }, 0.2)
	if self.Card then
		tween(self.Card, { BackgroundTransparency = 1 }, 0.2)
	end
	sleep(0.22)
	dispose()
end

-- ── run ────────────────────────────────────────────────────────────────────

local running = false
local card
local run

local function fail(reason)
	warn("[Voodoo loader] " .. tostring(reason))
	if card and card.Gui then
		card:Fail(reason)
		card.OnRetry = function()
			card:Close(function()
				card = nil
				run()
			end)
		end
	else
		-- No card to draw in: at least put the reason in the console, and in a
		-- toast when the library happens to be loaded already.
		local env = (getgenv and getgenv()) or _G
		if env and env.Voodoo and env.Voodoo.Notify then
			pcall(env.Voodoo.Notify, env.Voodoo, {
				Title = "Voodoo loader",
				Content = tostring(reason),
				Type = "Error",
				Duration = 8,
			})
		end
	end
end

function run()
	if running then
		return
	end
	running = true

	if Config.Card and not card then
		card = Card.new()
	end
	local function status(text, progress)
		if card then
			card:SetStatus(text, progress)
		end
	end

	status("Fetching the library", 0.08)
	local source, err = fetchFile(Config.Library, "the library", function(_, fraction)
		status("Fetching the library", 0.08 + fraction * 0.4)
	end)
	if not source then
		running = false
		fail(err)
		return
	end

	status("Checking the download", 0.55)
	local chunk, compileError = compile(source, "the library")
	if not chunk then
		running = false
		fail(compileError)
		return
	end

	status("Starting the library", 0.65)
	local ok, Library = pcall(chunk)
	if not ok or type(Library) ~= "table" then
		running = false
		fail("the library did not start: " .. tostring(Library))
		return
	end
	if Config.Required and Library.Version ~= Config.Required then
		warn("[Voodoo loader] downloaded " .. tostring(Library.Version) .. ", the menu expects " .. tostring(Config.Required))
		status("Loaded v" .. tostring(Library.Version) .. " (menu expects " .. tostring(Config.Required) .. ")", 0.75)
	else
		status("Loaded v" .. tostring(Library.Version), 0.75)
	end

	-- The menu reuses this exact table: it checks getgenv().Voodoo first, so
	-- the library is not downloaded a second time.
	local env = (getgenv and getgenv()) or _G
	if env then
		env.Voodoo = Library
	end

	if Config.Menu then
		status("Fetching the menu", 0.82)
		local menuSource, menuError = fetchFile(Config.Menu, "the menu")
		if not menuSource then
			running = false
			fail(menuError)
			return
		end
		local menuChunk, menuCompileError = compile(menuSource, "the menu")
		if not menuChunk then
			running = false
			fail(menuCompileError)
			return
		end
		status("Opening the menu", 0.94)
		if card then
			card:SetProgress(1)
		end
		if card then
			card:Close(function()
				card = nil
			end)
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
	else
		if card then
			card:SetProgress(1)
			card:Close(function()
				card = nil
			end)
		end
	end

	running = false
end

if UserInputService then
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if card and card.Retry and card.Retry.Visible and input.KeyCode == Enum.KeyCode.R then
			if card.OnRetry then
				card.OnRetry()
			end
		end
	end)
end

run()
