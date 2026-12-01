# Game Hub — GitHub QA Loader

This is a Catn-style **distribution layout** for an authorized QA sandbox in your own Roblox experience. It is not Catn Hub and does not copy its game automation. The client bootstrap downloads the Game Hub GUI and theme from this repository; the GUI talks only to the dedicated `ReplicatedStorage.GameHubTest.Command` RemoteEvent created by the server QA script.

## Repository layout

```text
game-hub/
├── loader.lua
├── config/
│   └── config.json
├── dist/
│   ├── game_hub.lua
│   └── ui.lua
└── studio/
    └── GameHubTestServer.server.lua
```

## 1) Upload to your repository

Your repository is:

`https://github.com/chickenuggies84-byte/game-hub`

Extract this ZIP and upload the **contents of the extracted `game-hub` folder** to the repository root, preserving the `config`, `dist`, and `studio` folders. The repository must be Public for unauthenticated Raw URL reads. Do not put passwords or tokens in `config.json`.

## 2) Configure IDs before running

Find your Roblox **PlaceId** (the number in your experience's URL) and **UserId** (the number in your Roblox profile URL).

Edit `config/config.json` and replace the `0` in `allowedPlaceIds` with your own PlaceId. Example:

```json
"allowedPlaceIds": [1234567890]
```

Then open `studio/GameHubTestServer.server.lua` and replace both placeholders:

```lua
local ALLOWED_PLACE_IDS = {
    [1234567890] = true,
}

local AUTHORIZED_USER_IDS = {
    [987654321] = true,
}
```

Use your own real IDs. The placeholders intentionally deny access until configured.

## 3) Install the server backend once

In Roblox Studio, create a normal **Script** under `ServerScriptService` and paste the complete contents of `studio/GameHubTestServer.server.lua` into it. Enable **Game Settings → Security → Allow HTTP Requests**. Publish the experience after configuring the IDs.

The backend is restricted to the configured PlaceId, authorized UserIds, and either Studio or a private/reserved server. It creates a separate `Workspace.GameHubTestWorld` sandbox and never changes your game's real inventory, currency, eggs, or progression. It exposes only a fixed list of QA actions and rate-limits requests.

## 4) Start the GUI with the loader URL

The loader URL is:

`https://raw.githubusercontent.com/chickenuggies84-byte/game-hub/main/loader.lua`

In a compatible executor environment, the bootstrap pattern is:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/chickenuggies84-byte/game-hub/main/loader.lua"))()
```

This is **not supported by the normal Roblox client**. It requires an executor-provided `game:HttpGet` and `loadstring` environment. The GUI will not load in the ordinary mobile Roblox app. You can still edit and commit `config/config.json` from your phone while an authorized QA session is running elsewhere.

## 5) Remote configuration from your phone

The server reads this JSON file every `pollSeconds` (10–120 seconds; default 15). Supported settings:

- `settings.maxCollectDistance`: 4–40 studs
- `settings.actionCooldown`: 0.25–10 seconds
- `settings.hatchSeconds`: 1–120 seconds

To dispatch a fixed QA action, use a new command ID each time:

```json
"command": {
  "id": "qa-0001",
  "targetUserId": 987654321,
  "action": "CollectFake",
  "expiresAt": 1790000000
}
```

`expiresAt` must be a Unix timestamp in seconds, in the future and no more than 10 minutes ahead. Supported actions: `Reset`, `Status`, `CollectValid`, `CollectFar`, `CollectFake`, `CollectSpam`, `PlaceValid`, `PlaceOutside`, `HatchEarly`, `Hatch`, `HatchDuplicate`. Set `action` to `NONE` and clear the ID after a test. The server accepts only these named actions; it never evaluates Lua downloaded from GitHub.

## 6) What this version tests (and what it does not)

It tests a **separate QA sandbox** for server-side distance, item ID, duplicate, placement-boundary, hatch timing, and rate-limit validation. It is not yet wired into your actual Knit `EggSpawnService`, `EggPlacementService`, `DataService`, or hatch service. Do not treat a PASS in this sandbox as proof that your production services are protected. That integration requires inspecting your actual server service scripts and adding equivalent checks to those real server handlers.

## Safety notes

- Use only in your own experience and a private/reserved test server.
- Keep the repository public only because the loader/config are fetched by Raw URL. The repo contains no secrets.
- A public JSON config is readable by everyone. The server still enforces the local UserId/PlaceId allowlists and a fixed action list.
- Do not add arbitrary Lua execution, arbitrary remote names, or secrets to the configuration.
