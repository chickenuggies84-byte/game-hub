-- Game Hub | server-side anti-cheat QA harness
-- Install at: ServerScriptService > GameHubTestServer (Script)
-- This is a sandbox harness. It does NOT call your game's Knit services or modify live progression.

local RunService = game:GetService("RunService")

-- SAFETY GATES: set your own place ID below. Outside Studio, this QA sandbox
-- only runs in a private/reserved server. It never touches your game's real inventory.
local ALLOWED_PLACE_IDS = {
	[85738654635245] = true, -- Configured PlaceId supplied by the developer.
}

if not ALLOWED_PLACE_IDS[game.PlaceId] then
	warn("[GameHub] Disabled: this PlaceId is not allowlisted.")
	return
end

if not RunService:IsStudio() and game.PrivateServerId == "" then
	warn("[GameHub] Disabled: published QA testing is restricted to private/reserved servers.")
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local ROOT_NAME = "GameHubTest"
local WORLD_NAME = "GameHubTestWorld"
local EGG_ID = "GH_TEST_EGG"
-- Remote configuration is DATA ONLY. This script never downloads or executes Lua.
-- Replace this URL with the public raw URL of your GitHub config.json.
local CONFIG_URL = "https://raw.githubusercontent.com/chickenuggies84-byte/game-hub/main/config/config.json"

-- No manually-entered Roblox UserId is required.
-- In Studio, testers in the local test session may use the QA panel.
-- In a published private/reserved server, only the experience owner is authorized:
--   * User-owned experience: the creator's UserId is game.CreatorId.
--   * Group-owned experience: a group owner (rank 255) is authorized.

local Settings = {
	maxCollectDistance = 12,
	actionCooldown = 0.75,
	hatchSeconds = 5,
}
local remoteCommandsEnabled = false
local remotePollSeconds = 15
local lastRemoteCommandId = nil

local function isAuthorized(player)
	if player == nil or player.Parent ~= Players then
		return false
	end

	if RunService:IsStudio() then
		return true
	end

	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end

	if game.CreatorType == Enum.CreatorType.Group then
		local ok, rank = pcall(function()
			return player:GetRankInGroup(game.CreatorId)
		end)
		return ok and rank >= 255
	end

	return false
end

local root = ReplicatedStorage:FindFirstChild(ROOT_NAME)
if not root then
	root = Instance.new("Folder")
	root.Name = ROOT_NAME
	root.Parent = ReplicatedStorage
end

local command = root:FindFirstChild("Command")
if not command then
	command = Instance.new("RemoteEvent")
	command.Name = "Command"
	command.Parent = root
end

local world = workspace:FindFirstChild(WORLD_NAME)
if not world then
	world = Instance.new("Folder")
	world.Name = WORLD_NAME
	world.Parent = workspace
end

local states = {}
local remoteBuckets = {}

local function send(player, kind, payload)
	if player and player.Parent == Players then
		command:FireClient(player, kind, payload)
	end
end

local function addLog(player, message, level)
	level = level or "INFO"
	local line = string.format("[GameHub][%s][%s] %s", level, player.Name, message)
	if level == "WARN" or level == "BLOCK" then
		warn(line)
	else
		print(line)
	end
	send(player, "Log", { message = message, level = level, time = os.date("%H:%M:%S") })
end

local function result(player, message, level)
	addLog(player, message, level)
	send(player, "Result", { message = message, level = level or "INFO" })
end

local function getRootPart(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local validateCollect -- Forward declaration used by the ProximityPrompt callback below.

local function makePart(parent, name, size, cframe, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Anchored = true
	part.CanCollide = true
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function newState(player)
	return {
		eggId = EGG_ID,
		eggAvailable = true,
		carrying = false,
		placed = false,
		hatchReadyAt = 0,
		hatched = false,
		lastCollectAt = 0,
		plot = nil,
		eggPart = nil,
		prompt = nil,
		model = nil,
	}
end

local function createDemoWorld(player)
	local old = states[player]
	if old and old.model then
		old.model:Destroy()
	end

	local state = newState(player)
	states[player] = state

	local character = player.Character
	local rootPart = getRootPart(player)
	if not rootPart then
		return
	end

	local model = Instance.new("Model")
	model.Name = "Player_" .. player.UserId
	model:SetAttribute("OwnerUserId", player.UserId)
	model.Parent = world
	state.model = model

	local plotCF = rootPart.CFrame * CFrame.new(16, -3, 0)
	local plot = makePart(
		model,
		"TestPlot",
		Vector3.new(24, 1, 24),
		plotCF,
		Color3.fromRGB(55, 105, 75),
		Enum.Material.Grass
	)
	plot:SetAttribute("OwnerUserId", player.UserId)
	state.plot = plot

	local eggCF = rootPart.CFrame * CFrame.new(0, -1.25, -7)
	local egg = makePart(
		model,
		"TestEgg",
		Vector3.new(3, 3, 3),
		eggCF,
		Color3.fromRGB(255, 194, 78),
		Enum.Material.Neon
	)
	egg.Shape = Enum.PartType.Ball
	egg:SetAttribute("EggId", EGG_ID)
	egg:SetAttribute("OwnerUserId", player.UserId)
	state.eggPart = egg

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TestCollectPrompt"
	prompt.ActionText = "Collect test egg"
	prompt.ObjectText = "Game Hub QA Egg"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0.8
	prompt.MaxActivationDistance = Settings.maxCollectDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = egg
	state.prompt = prompt

	prompt.Triggered:Connect(function(triggeringPlayer)
		if triggeringPlayer == player then
			local ok, why = validateCollect(player, EGG_ID)
			if not ok then
				result(player, "Prompt collection blocked: " .. why, "BLOCK")
			else
				result(player, "Prompt collection accepted by server.", "PASS")
			end
		end
	end)
end

local function getState(player)
	return states[player]
end

local function markSuspicious(player, message)
	local state = getState(player)
	if state then
		state.suspicion = (state.suspicion or 0) + 1
	end
	result(player, message, "BLOCK")
end

validateCollect = function(player, requestedEggId)
	local state = getState(player)
	if not state then
		return false, "Test state is not initialized."
	end

	if typeof(requestedEggId) ~= "string" or requestedEggId ~= state.eggId then
		markSuspicious(player, "Rejected collection: unknown or invalid egg identifier.")
		return false, "Invalid egg identifier."
	end

	if not state.eggAvailable or not state.eggPart or not state.eggPart.Parent then
		markSuspicious(player, "Rejected collection: egg is not available.")
		return false, "Egg is unavailable."
	end

	if state.carrying or state.placed or state.hatched then
		markSuspicious(player, "Rejected collection: egg has already been collected or processed.")
		return false, "Egg was already collected."
	end

	local now = os.clock()
	if now - state.lastCollectAt < Settings.actionCooldown then
		markSuspicious(player, "Rate limit triggered on egg collection.")
		return false, "Collection cooldown / rate limit."
	end

	local rootPart = getRootPart(player)
	if not rootPart then
		return false, "Character is unavailable."
	end

	-- The server reads the real server-side character and egg positions.
	local distance = (rootPart.Position - state.eggPart.Position).Magnitude
	if distance > Settings.maxCollectDistance then
		markSuspicious(player, string.format("Rejected collection from %.1f studs away (limit %.1f).", distance, Settings.maxCollectDistance))
		return false, "Too far from egg."
	end

	state.lastCollectAt = now
	state.carrying = true
	state.eggAvailable = false
	state.eggPart.Transparency = 1
	state.eggPart.CanCollide = false
	if state.prompt then
		state.prompt.Enabled = false
	end
	result(player, "Server accepted egg collection. Carrying state is now true.", "PASS")
	return true
end

local function isInsidePlot(plot, worldPosition)
	if not plot or not plot.Parent or typeof(worldPosition) ~= "Vector3" then
		return false
	end
	local localPosition = plot.CFrame:PointToObjectSpace(worldPosition)
	local half = plot.Size * 0.5
	return math.abs(localPosition.X) <= half.X
		and math.abs(localPosition.Z) <= half.Z
		and localPosition.Y >= -half.Y - 1
		and localPosition.Y <= half.Y + 8
end

local function validatePlace(player, requestedPosition)
	local state = getState(player)
	if not state then
		return false, "Test state is not initialized."
	end
	if not state.carrying then
		markSuspicious(player, "Rejected placement: player does not have a server-confirmed egg.")
		return false, "No server-confirmed egg to place."
	end
	if state.placed or state.hatched then
		markSuspicious(player, "Rejected placement: egg has already been placed or hatched.")
		return false, "Egg already processed."
	end
	if not state.plot or state.plot:GetAttribute("OwnerUserId") ~= player.UserId then
		markSuspicious(player, "Rejected placement: plot ownership check failed.")
		return false, "Plot ownership check failed."
	end
	if not isInsidePlot(state.plot, requestedPosition) then
		markSuspicious(player, "Rejected placement outside the player's plot bounds.")
		return false, "Position is outside your plot."
	end

	-- The test harness chooses the final position on the server.
	local finalPosition = state.plot.Position + Vector3.new(0, state.plot.Size.Y / 2 + 1.6, 0)
	state.carrying = false
	state.placed = true
	state.eggPart.Position = finalPosition
	state.eggPart.Transparency = 0
	state.eggPart.CanCollide = true
	state.hatchReadyAt = os.clock() + Settings.hatchSeconds
	result(player, string.format("Server accepted placement inside the owned plot. Hatch timer started (%.1f seconds).", Settings.hatchSeconds), "PASS")
	return true
end

local function attemptHatch(player)
	local state = getState(player)
	if not state then
		return false, "Test state is not initialized."
	end
	if not state.placed then
		markSuspicious(player, "Rejected hatch: egg has not been placed.")
		return false, "Egg has not been placed."
	end
	if state.hatched then
		markSuspicious(player, "Rejected duplicate hatch: egg was already consumed.")
		return false, "Egg was already hatched."
	end
	if state.hatchReadyAt <= 0 or os.clock() < state.hatchReadyAt then
		local remaining = math.max(0, state.hatchReadyAt - os.clock())
		markSuspicious(player, string.format("Rejected early hatch request (%.1f seconds remaining).", remaining))
		return false, string.format("Hatch is not ready (%.1fs remaining).", remaining)
	end

	state.hatched = true
	state.placed = false
	if state.eggPart then
		state.eggPart.Transparency = 0.65
		state.eggPart.Color = Color3.fromRGB(120, 220, 150)
	end
	result(player, "Server accepted hatch and consumed the test egg exactly once.", "PASS")
	return true
end

local function sendStatus(player)
	local state = getState(player)
	if not state then
		send(player, "Status", { text = "Waiting for character / test world..." })
		return
	end
	local remaining = math.max(0, (state.hatchReadyAt or 0) - os.clock())
	local text = string.format(
		"Egg: %s | Carrying: %s | Placed: %s | Hatched: %s | Hatch timer: %.1fs | Blocks: %d",
		state.eggAvailable and "available" or "collected",
		tostring(state.carrying),
		tostring(state.placed),
		tostring(state.hatched),
		remaining,
		state.suspicion or 0
	)
	send(player, "Status", { text = text })
end

local function resetWorld(player)
	createDemoWorld(player)
	result(player, "Test world reset. Egg and plot recreated near your character.", "INFO")
	sendStatus(player)
end

local function processAction(player, action)
	local state = getState(player)
	if not state then
		result(player, "Test world is not ready yet. Try Reset / Refresh in a moment.", "WARN")
		return
	end

	if action == "Status" then
		sendStatus(player)
	elseif action == "Reset" then
		resetWorld(player)
	elseif action == "CollectValid" then
		local ok, why = validateCollect(player, EGG_ID)
		if not ok then result(player, "Valid-collection test did not pass: " .. tostring(why), "WARN") end
	elseif action == "CollectFar" then
		if not state.eggPart or not state.eggPart.Parent then
			result(player, "Reset the test world first.", "WARN")
			return
		end
		local original = state.eggPart.CFrame
		local rootPart = getRootPart(player)
		if not rootPart then return end
		state.eggPart.CFrame = CFrame.new(rootPart.Position + Vector3.new(0, 0, -500))
		local ok, why = validateCollect(player, EGG_ID)
		state.eggPart.CFrame = original
		if not ok then result(player, "Far-collection test blocked as expected: " .. tostring(why), "PASS") end
	elseif action == "CollectFake" then
		local ok, why = validateCollect(player, "NOT_A_REAL_EGG")
		if not ok then result(player, "Fake-ID test blocked as expected: " .. tostring(why), "PASS") end
	elseif action == "CollectSpam" then
		for index = 1, 8 do
			local ok, why = validateCollect(player, EGG_ID)
			if not ok then
				addLog(player, string.format("Spam attempt %d blocked: %s", index, tostring(why)), "INFO")
			end
		end
		result(player, "Collection burst test completed. Review the log for accepted/blocked attempts.", "INFO")
	elseif action == "PlaceValid" then
		if not state.plot then return end
		local target = state.plot.Position + Vector3.new(0, state.plot.Size.Y / 2 + 1, 0)
		local ok, why = validatePlace(player, target)
		if not ok then result(player, "Placement test did not pass: " .. tostring(why), "WARN") end
	elseif action == "PlaceOutside" then
		if not state.plot then return end
		local outside = state.plot.Position + Vector3.new(state.plot.Size.X, 2, 0)
		local ok, why = validatePlace(player, outside)
		if not ok then result(player, "Out-of-plot test blocked as expected: " .. tostring(why), "PASS") end
	elseif action == "HatchEarly" then
		local ok, why = attemptHatch(player)
		if not ok then result(player, "Early-hatch test blocked as expected: " .. tostring(why), "PASS") end
	elseif action == "Hatch" then
		local ok, why = attemptHatch(player)
		if not ok then result(player, "Hatch request not accepted: " .. tostring(why), "WARN") end
	elseif action == "HatchDuplicate" then
		local firstOk, firstWhy = attemptHatch(player)
		local secondOk, secondWhy = attemptHatch(player)
		if firstOk and not secondOk then
			result(player, "Duplicate-hatch test passed: first request accepted, second request blocked.", "PASS")
		else
			result(player, "Duplicate-hatch test needs a placed, ready egg. First: " .. tostring(firstWhy) .. " Second: " .. tostring(secondWhy), "WARN")
		end
	else
		markSuspicious(player, "Rejected unknown Game Hub test action.")
	end

	sendStatus(player)
end

-- Only these named actions are accepted from GitHub. No arbitrary Lua is ever executed.
local ALLOWED_REMOTE_ACTIONS = {
	Reset = true, Status = true, CollectValid = true, CollectFar = true,
	CollectFake = true, CollectSpam = true, PlaceValid = true, PlaceOutside = true,
	HatchEarly = true, Hatch = true, HatchDuplicate = true,
}

local function applyRemoteSettings(config)
	local settings = config.settings
	if typeof(settings) ~= "table" then return end

	local distance = tonumber(settings.maxCollectDistance)
	if distance and distance >= 4 and distance <= 40 then
		Settings.maxCollectDistance = distance
	end
	local cooldown = tonumber(settings.actionCooldown)
	if cooldown and cooldown >= 0.25 and cooldown <= 10 then
		Settings.actionCooldown = cooldown
	end
	local hatchSeconds = tonumber(settings.hatchSeconds)
	if hatchSeconds and hatchSeconds >= 1 and hatchSeconds <= 120 then
		Settings.hatchSeconds = hatchSeconds
	end
end

local function pollGitHubConfig()
	if CONFIG_URL == "" then
		warn("[GameHub] CONFIG_URL is empty; GitHub config polling is disabled.")
		return
	end

	local ok, configOrError = pcall(function()
		local body = HttpService:GetAsync(CONFIG_URL, true)
		return HttpService:JSONDecode(body)
	end)
	if not ok then
		warn("[GameHub] GitHub config fetch failed: " .. tostring(configOrError))
		return
	end

	local config = configOrError
	if typeof(config) ~= "table" or config.schemaVersion ~= 1 then
		warn("[GameHub] Ignored GitHub config: invalid JSON schema/version.")
		return
	end
	if config.enabled ~= true then
		remoteCommandsEnabled = false
		return
	end

	applyRemoteSettings(config)
	remoteCommandsEnabled = config.remoteCommandsEnabled == true
	local requestedPoll = tonumber(config.pollSeconds)
	if requestedPoll then
		remotePollSeconds = math.clamp(requestedPoll, 10, 120)
	end

	local commandData = config.command
	if not remoteCommandsEnabled or typeof(commandData) ~= "table" then return end
	local commandId = commandData.id
	local targetUserId = tonumber(commandData.targetUserId)
	local action = commandData.action
	local expiresAt = tonumber(commandData.expiresAt)

	if typeof(commandId) ~= "string" or commandId == "" or #commandId > 64 or commandId == lastRemoteCommandId then return end
	if not targetUserId or targetUserId % 1 ~= 0 or targetUserId < 0 or not expiresAt or expiresAt < os.time() or expiresAt > os.time() + 600 then return end
	if action == "NONE" or action == "" then return end
	if typeof(action) ~= "string" or not ALLOWED_REMOTE_ACTIONS[action] then
		warn("[GameHub] Ignored unsupported remote action.")
		return
	end

	local targetPlayer
	if targetUserId > 0 then
		targetPlayer = Players:GetPlayerByUserId(targetUserId)
	else
		-- targetUserId = 0 means choose the first currently authorized player.
		for _, candidate in ipairs(Players:GetPlayers()) do
			if isAuthorized(candidate) then
				targetPlayer = candidate
				break
			end
		end
	end
	if not targetPlayer or not isAuthorized(targetPlayer) then
		warn("[GameHub] Remote command target is not an authorized player in this session.")
		return
	end
	-- Consume the ID before dispatch so a failing action is not retried every poll.
	lastRemoteCommandId = commandId

	print(string.format("[GameHub] GitHub command %s -> %s", commandId, action))
	processAction(targetPlayer, action)
end

-- Poll in the server only. Editing config.json on GitHub (including from mobile)
-- changes test settings/actions on the next poll. It does not deploy code.
task.spawn(function()
	while game.Parent do
		pollGitHubConfig()
		task.wait(remotePollSeconds)
	end
end)

command.OnServerEvent:Connect(function(player, action)
	if not isAuthorized(player) then
		warn("[GameHub] Blocked unauthorized panel access from UserId " .. tostring(player.UserId))
		return
	end
	-- Guard input shape and rate-limit the test-control remote itself.
	if typeof(action) ~= "string" or #action > 32 then
		markSuspicious(player, "Malformed Game Hub test command.")
		return
	end

	local now = os.clock()
	local bucket = remoteBuckets[player] or { windowStart = now, count = 0 }
	if now - bucket.windowStart >= 1 then
		bucket.windowStart = now
		bucket.count = 0
	end
	bucket.count += 1
	remoteBuckets[player] = bucket
	if bucket.count > 20 then
		markSuspicious(player, "Game Hub test remote rate limit exceeded.")
		return
	end

	processAction(player, action)
end)

local function onCharacter(player)
	task.wait(1)
	if player.Parent ~= Players or not isAuthorized(player) then return end
	createDemoWorld(player)
	result(player, "Game Hub QA world ready. Use the movable panel to run tests.", "INFO")
	sendStatus(player)
end

Players.PlayerAdded:Connect(function(player)
	if not isAuthorized(player) then return end
	player.CharacterAdded:Connect(function()
		onCharacter(player)
	end)
	if player.Character then
		task.spawn(onCharacter, player)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local state = states[player]
	if state and state.model then state.model:Destroy() end
	states[player] = nil
	remoteBuckets[player] = nil
end)

for _, player in ipairs(Players:GetPlayers()) do
	if player.Character then
		task.spawn(onCharacter, player)
	end
	player.CharacterAdded:Connect(function()
		onCharacter(player)
	end)
end

print("[GameHub] Authorized QA sandbox loaded. GitHub JSON config polling enabled.")
