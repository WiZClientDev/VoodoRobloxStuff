--[[
	═══════════════════════════════════════════════════════════════════════════
		V O O D O O   B O O T S T R A P
	═══════════════════════════════════════════════════════════════════════════

	One paste that starts the loader, which then starts Voodoo. This file has no
	dependencies: if the loader download fails, it reports the URL and the reason
	instead of dying with a bare error.

	Run it:

		loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Loader/bootstrap.lua"))()

	The same thing without this file, if you prefer the shortest line:

		loadstring(game:HttpGet("https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Loader/loader.lua"))()

	Point Config at your own copy to use a fork.
	═══════════════════════════════════════════════════════════════════════════
]]

local Config = {
	Base = "https://raw.githubusercontent.com/WiZClientDev/VoodoRobloxStuff/main/Loader/loader.lua",
	Mirror = "https://cdn.jsdelivr.net/gh/WiZClientDev/VoodoRobloxStuff@main/Loader/loader.lua",
	Retries = 3,
	RetryDelay = 0.6,
}

local function sleep(seconds)
	if task and task.wait then
		task.wait(seconds)
	elseif wait then
		wait(seconds)
	end
end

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

-- A CDN error page is valid HTTP, so check the body before loadstring sees it.
local function looksLikeSource(body)
	if type(body) ~= "string" or #body < 64 then
		return false, "the answer was too short to be a script"
	end
	local head = body:match("^%s*(.-)%s*$")
	if head:sub(1, 1) == "<" then
		return false, "the server returned a web page, not a script"
	end
	if head:match("^%d%d%d:") then
		return false, "the server returned an HTTP status line"
	end
	return true
end

-- A short notice for the case where no loader card can be drawn at all.
local function report(reason)
	warn("[Voodoo bootstrap] " .. tostring(reason))
	pcall(function()
		local gui = Instance.new("ScreenGui")
		gui.Name = "VoodooBootstrapError"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromOffset(440, 96)
		label.Position = UDim2.new(0.5, -220, 0, 20)
		label.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
		label.BackgroundTransparency = 0.05
		label.BorderSizePixel = 0
		label.TextColor3 = Color3.fromRGB(235, 235, 245)
		label.Font = Enum.Font.Gotham
		label.TextSize = 13
		label.TextWrapped = true
		label.Text = "Voodoo loader did not start.\n" .. tostring(reason) .. "\nOpen the raw URL in a browser, then run this again."
		label.Parent = gui
		gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
		task.delay(12, function()
			pcall(function()
				gui:Destroy()
			end)
		end)
	end)
end

local function start()
	if not (game and game.HttpGet) and not request and not http_request then
		return nil, "this executor has no HTTP function, so the loader cannot be downloaded"
	end
	local attempts = math.max(1, tonumber(Config.Retries) or 1)
	local lastError, lastUrl
	for attempt = 1, attempts do
		local base = Config.Base
		if attempt % 2 == 0 and Config.Mirror and Config.Mirror ~= "" then
			base = Config.Mirror
		end
		lastUrl = base
		local body, err = httpGet(base .. "?cb=" .. tostring(os.time()) .. tostring(attempt))
		if body then
			local ok, reason = looksLikeSource(body)
			if ok then
				local chunk, compileError = loadstring(body)
				if not chunk then
					lastError = "the loader did not compile: " .. tostring(compileError)
				else
					local ran, result = pcall(chunk)
					if ran then
						return true
					end
					-- The loader draws its own error card, so this is a last resort.
					return nil, "the loader stopped: " .. tostring(result)
				end
			else
				lastError = reason
			end
		else
			lastError = err
		end
		if attempt < attempts then
			sleep(Config.RetryDelay)
		end
	end
	return nil, "could not download the loader (" .. tostring(lastUrl) .. "): " .. tostring(lastError)
end

local ok, err = start()
if not ok then
	report(err)
end
