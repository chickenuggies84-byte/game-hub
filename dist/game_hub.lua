-- Game Hub | responsive authorized QA panel
-- Loaded by loader.lua in a compatible executor environment.
-- It only calls the dedicated GameHubTest QA RemoteEvent; it does not inspect or invoke
-- arbitrary game remotes or modify the actual game's inventory/progression.

return function(config, suppliedColors)
	config = config or {}
	local allowlisted = false
	for _, placeId in ipairs(config.allowedPlaceIds or {}) do
		if tonumber(placeId) == game.PlaceId then
			allowlisted = true
			break
		end
	end
	if not allowlisted then
		warn("[GameHub] This PlaceId is not listed in config/config.json.")
		return
	end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local testFolder = ReplicatedStorage:WaitForChild("GameHubTest", 30)
if not testFolder then
	warn("[GameHub] QA backend not found. Install studio/GameHubTestServer.server.lua in ServerScriptService and publish your test place.")
	return
end
local command = testFolder:WaitForChild("Command", 10)
if not command then
	warn("[GameHub] QA Command RemoteEvent is missing.")
	return
end

local COLORS = suppliedColors or {
	background = Color3.fromRGB(17, 19, 25),
	panel = Color3.fromRGB(25, 28, 37),
	panel2 = Color3.fromRGB(33, 37, 48),
	button = Color3.fromRGB(43, 49, 64),
	buttonHover = Color3.fromRGB(56, 64, 83),
	accent = Color3.fromRGB(112, 153, 255),
	text = Color3.fromRGB(240, 243, 250),
	muted = Color3.fromRGB(160, 169, 187),
	green = Color3.fromRGB(105, 220, 150),
	yellow = Color3.fromRGB(255, 203, 105),
	red = Color3.fromRGB(255, 120, 120),
}

local old = playerGui:FindFirstChild("GameHubQA")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "GameHubQA"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 50
gui.Parent = playerGui

local function corner(parent, radius)
	local item = Instance.new("UICorner")
	item.CornerRadius = UDim.new(0, radius or 10)
	item.Parent = parent
	return item
end

local function stroke(parent, color, transparency)
	local item = Instance.new("UIStroke")
	item.Color = color or COLORS.accent
	item.Transparency = transparency or 0.65
	item.Thickness = 1
	item.Parent = parent
	return item
end

local function label(parent, text, size, color, font, xAlign)
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Text = text
	item.TextColor3 = color or COLORS.text
	item.TextSize = size or 14
	item.Font = font or Enum.Font.Gotham
	item.TextXAlignment = xAlign or Enum.TextXAlignment.Left
	item.TextYAlignment = Enum.TextYAlignment.Center
	item.Parent = parent
	return item
end

local main = Instance.new("Frame")
main.Name = "Main"
main.AnchorPoint = Vector2.new(0.5, 0.5)
main.Position = UDim2.fromScale(0.5, 0.5)
main.Size = UDim2.fromOffset(500, 560)
main.BackgroundColor3 = COLORS.background
main.BorderSizePixel = 0
main.Parent = gui
corner(main, 14)
stroke(main, COLORS.accent, 0.45)

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 52)
header.BackgroundColor3 = COLORS.panel
header.BorderSizePixel = 0
header.Parent = main
corner(header, 14)

local title = label(header, "GAME HUB", 17, COLORS.text, Enum.Font.GothamBold)
title.Position = UDim2.fromOffset(16, 5)
title.Size = UDim2.new(1, -125, 0, 23)
local subtitle = label(header, "AUTHORIZED QA SANDBOX", 9, COLORS.muted, Enum.Font.GothamBold)
subtitle.Position = UDim2.fromOffset(17, 28)
subtitle.Size = UDim2.new(1, -125, 0, 14)

local minimize = Instance.new("TextButton")
minimize.Name = "Minimize"
minimize.Size = UDim2.fromOffset(34, 30)
minimize.Position = UDim2.new(1, -44, 0, 11)
minimize.BackgroundColor3 = COLORS.button
minimize.Text = "–"
minimize.TextColor3 = COLORS.text
minimize.TextSize = 22
minimize.Font = Enum.Font.GothamBold
minimize.AutoButtonColor = true
minimize.Parent = header
corner(minimize, 8)

local tabBar = Instance.new("Frame")
tabBar.Name = "Tabs"
tabBar.Position = UDim2.fromOffset(10, 60)
tabBar.Size = UDim2.new(1, -20, 0, 38)
tabBar.BackgroundTransparency = 1
tabBar.Parent = main

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
tabLayout.Padding = UDim.new(0, 5)
tabLayout.Parent = tabBar

local body = Instance.new("Frame")
body.Name = "Body"
body.Position = UDim2.fromOffset(10, 106)
body.Size = UDim2.new(1, -20, 1, -116)
body.BackgroundTransparency = 1
body.Parent = main

local pages = {}
local tabButtons = {}
local currentTab = "Home"
local logCounter = 0

local function addLog(message, level, timeText)
	local page = pages.Logs
	if not page then return end
	local list = page:FindFirstChild("LogList")
	if not list then return end
	logCounter += 1
	local item = Instance.new("TextLabel")
	item.Name = "Log_" .. logCounter
	item.BackgroundColor3 = COLORS.panel2
	item.BorderSizePixel = 0
	item.Size = UDim2.new(1, -8, 0, 42)
	item.AutomaticSize = Enum.AutomaticSize.Y
	item.TextWrapped = true
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.TextYAlignment = Enum.TextYAlignment.Center
	item.Font = Enum.Font.Gotham
	item.TextSize = 11
	item.TextColor3 = (level == "PASS" and COLORS.green) or ((level == "BLOCK" or level == "WARN") and COLORS.yellow) or COLORS.text
	item.Text = string.format("[%s] %s", timeText or os.date("%H:%M:%S"), message)
	item.Parent = list
	corner(item, 7)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 9)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.Parent = item
	local layout = list:FindFirstChildOfClass("UIListLayout")
	if layout then
		list.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 8)
		list.CanvasPosition = Vector2.new(0, math.max(0, layout.AbsoluteContentSize.Y))
	end
end

local function createPage(name)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = name
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = COLORS.accent
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Visible = false
	scroll.Parent = body
	local padding = Instance.new("UIPadding")
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 4)
	padding.Parent = scroll
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	pages[name] = scroll
	return scroll
end

local function addSection(parent, heading, description)
	local section = Instance.new("Frame")
	section.Name = heading:gsub("%W", "")
	section.Size = UDim2.new(1, -8, 0, 0)
	section.AutomaticSize = Enum.AutomaticSize.Y
	section.BackgroundColor3 = COLORS.panel
	section.BorderSizePixel = 0
	section.Parent = parent
	corner(section, 10)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = section
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 7)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = section
	local head = label(section, heading, 14, COLORS.text, Enum.Font.GothamBold)
	head.Size = UDim2.new(1, 0, 0, 21)
	if description then
		local desc = label(section, description, 10, COLORS.muted, Enum.Font.Gotham)
		desc.Size = UDim2.new(1, 0, 0, 30)
		desc.TextWrapped = true
		desc.TextYAlignment = Enum.TextYAlignment.Top
	end
	return section
end

local function addActionButton(parent, heading, description, action, color)
	local button = Instance.new("TextButton")
	button.Name = action
	button.Size = UDim2.new(1, 0, 0, 54)
	button.BackgroundColor3 = color or COLORS.button
	button.BorderSizePixel = 0
	button.Text = ""
	button.AutoButtonColor = true
	button.Parent = parent
	corner(button, 8)
	local top = label(button, heading, 12, COLORS.text, Enum.Font.GothamBold)
	top.Position = UDim2.fromOffset(10, 5)
	top.Size = UDim2.new(1, -20, 0, 19)
	local sub = label(button, description or "", 9, COLORS.muted, Enum.Font.Gotham)
	sub.Position = UDim2.fromOffset(10, 25)
	sub.Size = UDim2.new(1, -20, 0, 20)
	sub.TextWrapped = true
	button.Activated:Connect(function()
		command:FireServer(action)
	end)
	return button
end

local home = createPage("Home")
local homeInfo = addSection(home, "TEST ENVIRONMENT", "A local sandbox: the server creates a test egg and an owned test plot. No real inventory, currency, or progression is changed.")
local statusLabel = label(homeInfo, "Waiting for server status...", 10, COLORS.muted, Enum.Font.Gotham)
statusLabel.Size = UDim2.new(1, 0, 0, 55)
statusLabel.TextWrapped = true
statusLabel.TextYAlignment = Enum.TextYAlignment.Top
addActionButton(home, "Reset test world", "Recreate your test egg and plot near your character.", "Reset", COLORS.panel2)
addActionButton(home, "Refresh server status", "Fetch carrying, placement, hatch and block counters.", "Status", COLORS.panel2)
local homeNote = addSection(home, "HOW TO USE", "Egg test: collect the nearby glowing egg. Base test: place it, wait for the hatch timer, then hatch. Red/yellow log entries are rejected test requests. Green entries are accepted tests.")

local eggs = createPage("Eggs")
local eggSection = addSection(eggs, "EGG COLLECTION TESTS", "These buttons send controlled requests to the Studio server validator.")
addActionButton(eggSection, "Collect valid nearby egg", "Expected: accepted once when close enough.", "CollectValid", Color3.fromRGB(37, 83, 65))
addActionButton(eggSection, "Collect from too far away", "Expected: server rejects the request using server-side distance.", "CollectFar")
addActionButton(eggSection, "Submit fake egg ID", "Expected: server rejects an unknown identifier.", "CollectFake")
addActionButton(eggSection, "Spam collection (8 attempts)", "Expected: only the first valid request can succeed; repeats are blocked.", "CollectSpam")

local base = createPage("Base")
local baseSection = addSection(base, "PLACEMENT & HATCH TESTS", "Collect the test egg first. Place requests do not accept a client-chosen final position; the server chooses it.")
addActionButton(baseSection, "Place inside owned plot", "Expected: accepted if carrying the test egg.", "PlaceValid", Color3.fromRGB(37, 83, 65))
addActionButton(baseSection, "Try placing outside plot", "Expected: server rejects a position beyond plot bounds.", "PlaceOutside")
addActionButton(baseSection, "Try hatching immediately", "Expected: rejected if the egg is not placed or the timer is not ready.", "HatchEarly")
addActionButton(baseSection, "Hatch when ready", "Expected: accepted after the server's 5-second timer.", "Hatch", Color3.fromRGB(37, 83, 65))
addActionButton(baseSection, "Double hatch attempt", "Expected: first may pass if ready; second must be rejected as a duplicate.", "HatchDuplicate")

local logs = createPage("Logs")
local logSection = addSection(logs, "SERVER TEST LOG", "Messages are generated by the server harness and mirrored here for convenience.")
local clearButton = Instance.new("TextButton")
clearButton.Name = "ClearLogs"
clearButton.Size = UDim2.new(1, 0, 0, 34)
clearButton.BackgroundColor3 = COLORS.button
clearButton.BorderSizePixel = 0
clearButton.Text = "Clear local log view"
clearButton.TextColor3 = COLORS.text
clearButton.TextSize = 11
clearButton.Font = Enum.Font.GothamBold
clearButton.Parent = logSection
corner(clearButton, 8)
local logList = Instance.new("ScrollingFrame")
logList.Name = "LogList"
logList.Size = UDim2.new(1, 0, 0, 280)
logList.BackgroundColor3 = COLORS.background
logList.BorderSizePixel = 0
logList.ScrollBarThickness = 4
logList.AutomaticCanvasSize = Enum.AutomaticSize.Y
logList.CanvasSize = UDim2.new()
logList.Parent = logSection
corner(logList, 8)
local logLayout = Instance.new("UIListLayout")
logLayout.Padding = UDim.new(0, 5)
logLayout.SortOrder = Enum.SortOrder.LayoutOrder
logLayout.Parent = logList
local logPad = Instance.new("UIPadding")
logPad.PaddingTop = UDim.new(0, 5)
logPad.PaddingBottom = UDim.new(0, 5)
logPad.PaddingLeft = UDim.new(0, 5)
logPad.PaddingRight = UDim.new(0, 5)
logPad.Parent = logList
clearButton.Activated:Connect(function()
	for _, child in ipairs(logList:GetChildren()) do
		if child:IsA("TextLabel") then child:Destroy() end
	end
	logCounter = 0
end)

local function selectTab(name)
	currentTab = name
	for pageName, page in pairs(pages) do
		page.Visible = pageName == name
	end
	for tabName, button in pairs(tabButtons) do
		button.BackgroundColor3 = tabName == name and COLORS.accent or COLORS.button
		button.TextColor3 = tabName == name and Color3.fromRGB(15, 20, 32) or COLORS.text
	end
end

for _, tabName in ipairs({ "Home", "Eggs", "Base", "Logs" }) do
	local button = Instance.new("TextButton")
	button.Name = tabName .. "Tab"
	button.Size = UDim2.new(0.25, -4, 1, 0)
	button.BackgroundColor3 = COLORS.button
	button.BorderSizePixel = 0
	button.Text = tabName
	button.TextColor3 = COLORS.text
	button.TextSize = 11
	button.Font = Enum.Font.GothamBold
	button.Parent = tabBar
	corner(button, 8)
	button.Activated:Connect(function() selectTab(tabName) end)
	tabButtons[tabName] = button
end
selectTab("Home")

-- Responsive sizing: uses viewport dimensions so the panel fits phones and desktop windows.
local fullSize = UDim2.fromOffset(500, 560)
local minimized = false
local function applyViewport()
	local camera = workspace.CurrentCamera
	if not camera then return end
	local viewport = camera.ViewportSize
	local width = math.max(270, math.min(560, viewport.X - 24))
	local height = math.max(330, math.min(650, viewport.Y - 36))
	fullSize = UDim2.fromOffset(width, height)
	if not minimized then
		main.Size = fullSize
		main.Position = UDim2.new(0.5, 0, 0.5, 0)
	else
		main.Size = UDim2.fromOffset(width, 52)
	end
end
applyViewport()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyViewport)
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(applyViewport)

minimize.Activated:Connect(function()
	minimized = not minimized
	tabBar.Visible = not minimized
	body.Visible = not minimized
	minimize.Text = minimized and "+" or "–"
	local target = minimized and UDim2.fromOffset(main.AbsoluteSize.X, 52) or fullSize
	TweenService:Create(main, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = target }):Play()
end)

-- Drag with mouse or touch by holding the title/header area.
do
	local dragging = false
	local dragInput
	local dragStart
	local startPosition

	header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPosition = main.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	header.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			main.Position = UDim2.new(
				startPosition.X.Scale,
				startPosition.X.Offset + delta.X,
				startPosition.Y.Scale,
				startPosition.Y.Offset + delta.Y
			)
		end
	end)
end

command.OnClientEvent:Connect(function(kind, payload)
	if typeof(payload) ~= "table" then return end
	if kind == "Log" then
		addLog(payload.message or "(empty log)", payload.level, payload.time)
	elseif kind == "Result" then
		-- Result messages are also logged server-side; mirror them to the Home status line.
		if statusLabel then
			statusLabel.Text = payload.message or ""
			statusLabel.TextColor3 = (payload.level == "PASS" and COLORS.green) or ((payload.level == "BLOCK" or payload.level == "WARN") and COLORS.yellow) or COLORS.muted
		end
	elseif kind == "Status" then
		if statusLabel then
			statusLabel.Text = payload.text or "No status returned."
			statusLabel.TextColor3 = COLORS.muted
		end
	end
end)

addLog("Panel loaded. Server harness handshake requested.", "INFO")
command:FireServer("Status")

end -- returned Game Hub initializer
