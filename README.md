English | [Español](README.es.md)

# Survive the Meme

A multiplayer Roblox party game where players invent memes, invoke them into an arena, and survive hazards until one player is left. This repository contains the **Luau scripts only**: the game's source as exported from Roblox Studio, plus the art direction document.

> **Documentation repo.** The published content is my own gameplay code and design notes. Roblox place files (`.rbxm`), the mesh/texture assets, sound files and the third-party meme models are **not** included. Those belong to their creators or to Roblox's asset library.

![Hub plaza, a player standing in the plaza with the HUD](docs/screenshots/plaza.jpg)

## What it is

- **Genre:** round-based party / last-one-standing, with user-generated-style content (players write meme names and the game turns them into characters).
- **Loop:** intermission → writing phase (everyone types a meme name) → invocation (a player picks one) → spawn in the arena → hazards ramp up → results → next round.
- **Why this repo exists:** to show how I structure a Roblox server-authoritative game: config in one module, services on the server, thin clients, and a written art direction so the look stays consistent.

## Architecture

```mermaid
flowchart LR
  subgraph RS[ReplicatedStorage / SYM]
    CFG[Config]
    LIB[MemeLibrary + catalogs]
    UI[UI kit: theme + components + animator]
    EV[(Events: RemoteEvents)]
  end
  subgraph SSS[ServerScriptService / SYM]
    GM[GameManager: round state machine]
    MF[MemeFactory / ShelterFactory]
    DS[DamageService]
    PS[PlayerService]
    MM[MatchmakingService]
    BM[BossManager]
    PU[PowerUpManager]
    LB[LeaderboardService]
    MO[MonetizationService]
  end
  subgraph SP[StarterPlayerScripts]
    GC[GameClient]
    LT[LiveTypingClient]
    JC[JuiceClient]
    SC[SpectateClient]
  end
  CFG --> GM
  LIB --> GM
  GM --> MF
  GM --> DS
  GM --> PS
  GM --> MM
  GM --> BM
  GM --> PU
  GM --> LB
  EV <--> GM
  EV <--> GC
  EV <--> LT
  UI --> GC
  MO --> PS
```

### Layers

| Layer | Responsibility | Why |
|---|---|---|
| `Config` | Every timer, cap and balance number (intermission, writing time, hazard ramp, health). | One place to tune a live game without hunting through services. |
| `GameManager` | Owns the round state machine and is the only module that advances rounds. | A single authority prevents races between timers and player actions. |
| Services (`DamageService`, `PlayerService`, …) | Server-side logic. Clients never decide damage, scores or round results. | Server authority; exploiters can only request, never grant. |
| `Events` | `RemoteEvent`s for round state, submissions and feedback. | Explicit, small surface between client and server. |
| Clients | Input, HUD, typing preview, animation "juice", spectator camera. | Presentation only. |

## Design decisions

- **Server authority for everything that matters.** Submissions, invocations and damage are validated on the server; the client only sends intent.
- **Config as data.** Numeric tuning lives in `Config.luau` with a comment for the non-obvious ones (for example, `WritingTime` is sized for the mobile keyboard).
- **Hazard ramp instead of fixed waves.** `StartHazards` and `HazardRampSeconds` raise the count gradually up to `MaxHazards`, so rounds get tense without a scripted timeline.
- **Clear invulnerability on spawn** (`InvulnerabilityTime`) and a damage cooldown, so arena entry is fair.
- **Art direction written down first** (`ART.md`): blocky Roblox look, limited palette per zone, a 1-stud grid and fixed character/prop scales. This keeps procedurally placed content consistent.

## Repository layout

```
src/
  ReplicatedStorage/SYM/   shared config, catalogs, UI kit
  ServerScriptService/SYM/ server services and round logic
  StarterPlayer/StarterPlayerScripts/  client controllers
ART.md                     art direction and build rules
```

The scripts are a Studio export (no Rojo project file is included), so to run them you create the same folder hierarchy in Studio and place each script under the matching parent.

## Running it yourself

1. Create a new experience in Roblox Studio and enable the **Team Create / API** settings you need for your own publishing.
2. Recreate the folder structure above under `ReplicatedStorage`, `ServerScriptService` and `StarterPlayerScripts`.
3. Add your own meme models and sounds (not included) and update `MemeLibrary` / `AudioCatalog` accordingly.
4. Press **Play** with several test clients, or use Studio's multi-client test.

## Third-party content

- Meme names and characters referenced in `MemeLibrary` are third-party cultural references. Their 3D models and images are **not** in this repo.
- Roblox asset IDs in the catalogs point to assets uploaded to Roblox by their creators; the assets are not redistributed here.

## License

AGPL-3.0. See [LICENSE](LICENSE).
