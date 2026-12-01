# Game Hub — Catn-style GitHub QA loader

This package uses a Catn-style **GitHub bootstrap/distribution layout** for a controlled QA sandbox in the Roblox experience you specified. It is **not a full clone of Catn Hub** and does not include its unrelated game-cheat or auto-farming modules. The client loader downloads the Game Hub QA interface and theme; the interface communicates only with the dedicated `ReplicatedStorage.GameHubTest.Command` RemoteEvent created by the server QA script.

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

## 1) Upload to GitHub

Repository: `https://github.com/chickenuggies84-byte/game-hub`

Extract this ZIP and upload the **contents** of the extracted folder directly into the repository root. Do not upload an extra enclosing folder. Keep `config`, `dist`, and `studio` as root-level folders. The repository must be Public for unauthenticated Raw URL reads. Do not put passwords, API tokens, or other secrets in the repository.

## 2) PlaceId already configured

The package is preconfigured for the PlaceId you supplied: `85738654635245`. Both `config/config.json` and the server allowlist use that PlaceId. The code checks `game.PlaceId`, not the experience/universe ID (`game.GameId`).

No manually-entered Roblox UserId is required:

- In Studio, players in the Studio test session can use the QA panel.
- In a published private/reserved server for a user-owned experience, only the experience creator is authorized automatically.
- For a group-owned experience, a group owner with rank 255 is authorized automatically.

The server also checks the PlaceId and requires a private/reserved server outside Studio.

## 3) Install the server backend once

In Roblox Studio, create a normal **Script** under `ServerScriptService` and paste the complete contents of `studio/GameHubTestServer.server.lua` into it. Enable **Game Settings → Security → Allow HTTP Requests**. Publish the experience after installing the script.

The backend creates a separate `Workspace.GameHubTestWorld` sandbox. It does not modify your real inventory, currency, eggs, or progression, and it does not call your actual Knit services. It exposes only a fixed list of QA actions and rate-limits requests.

## 4) Catn-style loader URL

After uploading the files to the repository root, the loader URL is:

`https://raw.githubusercontent.com/chickenuggies84-byte/game-hub/main/loader.lua`

The bootstrap pattern (for a compatible executor environment) is:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/chickenuggies84-byte/game-hub/main/loader.lua"))()
```

This is not supported by the normal Roblox client. It requires an executor-provided `game:HttpGet` and `loadstring` environment. The standard Roblox mobile app cannot execute this loader. You can, however, edit and commit `config/config.json` from your phone while an authorized QA session is running.

## 5) Remote configuration from your phone

The server reads this JSON file every `pollSeconds` (10–120 seconds; default 15). Supported settings:

- `settings.maxCollectDistance`: 4–40 studs
- `settings.actionCooldown`: 0.25–10 seconds
- `settings.hatchSeconds`: 1–120 seconds

To dispatch a fixed QA action, assign a new command ID each time:

```json
"command": {
  "id": "qa-0001",
  "targetUserId": 0,
  "action": "CollectFake",
  "expiresAt": 0
}
```

Replace `expiresAt: 0` with the current Unix timestamp in seconds plus up to 600 seconds when you actually dispatch a command; zero is an intentionally inactive placeholder. `targetUserId: 0` means the server selects the first currently authorized player. A positive `targetUserId` targets that specific player, who must still pass server authorization. Supported actions: `Reset`, `Status`, `CollectValid`, `CollectFar`, `CollectFake`, `CollectSpam`, `PlaceValid`, `PlaceOutside`, `HatchEarly`, `Hatch`, `HatchDuplicate`. Set `action` to `NONE` and clear the ID after a test. The server accepts only these named actions; it never evaluates Lua downloaded from GitHub.

## 6) What this version tests (and does not test)

It tests a separate QA sandbox for server-side distance, item ID, duplicate, placement-boundary, hatch timing, and rate-limit validation. It is not wired into your actual Knit `EggSpawnService`, `EggPlacementService`, `DataService`, or hatch service. A PASS in this sandbox is not proof that the production services are protected. Integrating the checks into your actual service handlers requires reviewing those server scripts.

## Security notes

- Use only in your own experience and private/reserved test servers.
- Keep the repository public only because the loader/config are fetched by Raw URL; the repository contains no secrets.
- GitHub configuration is public and readable by everyone. The server still enforces PlaceId, owner authorization, private-server restrictions, request limits, and a fixed action list.
- The GitHub config can change test settings and dispatch predefined QA actions; it cannot deploy or execute arbitrary Lua in the server.
