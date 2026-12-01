-- Game Hub bootstrap for an authorized QA session in your own Roblox experience.
-- Requires a compatible executor environment that provides game:HttpGet and loadstring.
-- The loaded GUI only talks to the dedicated GameHubTest RemoteEvent installed by you.

local BASE_URL = "https://raw.githubusercontent.com/chickenuggies84-byte/game-hub/main/"
local HttpService = game:GetService("HttpService")

local function fetch(path)
    local ok, body = pcall(function()
        return game:HttpGet(BASE_URL .. path)
    end)
    if not ok or type(body) ~= "string" or body == "" then
        error("[GameHub] Could not download " .. path .. ": " .. tostring(body))
    end
    return body
end

local function compile(source, name)
    if type(loadstring) ~= "function" then
        error("[GameHub] loadstring is not available in this execution environment.")
    end
    local chunk, compileError = loadstring(source, "@GameHub/" .. name)
    if not chunk then
        error("[GameHub] Failed to compile " .. name .. ": " .. tostring(compileError))
    end
    return chunk
end

local configSource = fetch("config/config.json")
local okConfig, config = pcall(function()
    return HttpService:JSONDecode(configSource)
end)
if not okConfig or type(config) ~= "table" then
    error("[GameHub] config/config.json is not valid JSON.")
end
if config.enabled ~= true then
    warn("[GameHub] Disabled by GitHub configuration.")
    return
end

local placeAllowed = false
for _, placeId in ipairs(config.allowedPlaceIds or {}) do
    if tonumber(placeId) == game.PlaceId then
        placeAllowed = true
        break
    end
end
if not placeAllowed then
    warn("[GameHub] This PlaceId is not allowlisted in config/config.json. Add your own place ID before running.")
    return
end

local theme = compile(fetch("dist/ui.lua"), "dist/ui.lua")()
local initialize = compile(fetch("dist/game_hub.lua"), "dist/game_hub.lua")()
if type(initialize) ~= "function" then
    error("[GameHub] dist/game_hub.lua did not return an initializer function.")
end

initialize(config, theme)
