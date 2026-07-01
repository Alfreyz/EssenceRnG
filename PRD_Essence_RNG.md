# Essence RNG — Product Requirements Document (PRD)

> **For:** Claude Code (connected to GitHub + Roblox Studio MCP, Rojo project)
> **Author/Owner:** Alfrey (solo dev — final decision maker)
> **Status:** v1 build spec. Build in the staged order in §11. Do not build ahead of the current stage.
> **Golden rule:** the **server is authoritative for every roll, grant, fusion, and purchase.** The client only displays. If a value can be changed by the client, an exploiter will change it.

---

## 1. Game identity (this section governs everything)

**Essence RNG** is a PC-first, third-person, mostly-idle RNG **collection** game. The player stands in a small cosmic hub and **Channels** to roll for **Essences** — glowing, particle-based collectibles across an open-ended rarity ladder. The game sells **collection depth, fusion discovery, traits, and (later) trading** — *not* visual fidelity and *not* a currency grind. Visuals are a *gate* (the reveal must feel good), not the product.

**One-line pitch:** *Roll for living light, fuse what you find to discover the impossible, and climb forever.*

**What we sell (priority order):** 1) the *collection* (Index completion), 2) *fusion discovery* (our moat), 3) *traits* (equip decisions), 4) *trading* (social, ship last), 5) the *flex* (worn auras + server-wide rare announcements).

**Non-goals (explicitly out):** coins/cash economy; pay-to-roll (rolling is always free, cooldown-gated); custom 3D character modeling; custom animation; combat.

### Visual identity

![Palette and rarity ladder](mockups/01_palette.png)

- **Theme:** cosmic void. Near-black navy backgrounds always — the glow only reads on dark. Never light/white UI panels.
- **Brand accents:** electric **violet** (`#8b5cf6` / bright `#a982ff`) = brand + primary actions; **cyan** (`#37e0e8`) = channeling energy + Transcendent tier.
- **Rarity color is the information layer.** Every essence, cell border, banner, and particle is tinted by rarity. Standard ladder: Common grey `#9aa3b2` → Uncommon green `#3ddc84` → Rare blue `#3da5ff` → Epic purple `#b15cff` → Legendary gold `#ffb83d` → Mythic red `#ff4d6d` → Transcendent cyan `#37e0e8` **+ animated/rainbow in-engine**. Tiers above Transcendent escalate with motion/glow, not new flat hues.
- **Luck Shards** currency = light blue `#7fd4ff` everywhere. Luck numbers = cyan. Sell/danger = red.
- **Free polish is part of identity:** Bloom (intensity 0.5–1.5) on all neon, ColorCorrection contrast +0.1–0.2, a skybox + Atmosphere. Set this lighting rig up **before** detailing geometry.

---

## 2. Core loop

`CHANNEL → REVEAL → INDEX (collect) → EQUIP (aura + trait) → FUSE (discover) → DISMANTLE dupes → LUCK LEVEL → ASCEND → repeat, luckier`

- Runs **AFK** via Auto-Roll (gamepass) on the channel cooldown.
- **Active play is strictly better** (fuse, dismantle, chase timed events, trade), which pulls idle players back without paywalling the idle loop.

---

## 3. Essences — the core entity

An essence **type** is defined in data. A player **owns** a type with a `count`. Three jobs:

1. **Worn aura** — a layered ParticleEmitter/Beam/PointLight effect locked to the avatar. **No mesh.** Only one equipped at a time (slot expandable later).
2. **Trait** — an **additive** luck value (or roll-speed/effect). Equipping is a real choice.
3. **Fusion ingredient** — consumed at the Fusion Station to discover new types.

### 3.1 Duplicate handling (DECIDED)
Rolling a type you already own **does not create a new inventory row.** It **increments `count`** on the existing Index entry. The Index is **one slot per type** (see mockup §6). Duplicates are the fuel for the Luck Shard economy:

- **Dismantle** spare copies (count > 1, never your last/equipped copy) → **Luck Shards**. Shard yield scales with rarity.
- This is the entire purpose of the AFK flood of commons: 400 rolled commons = shards, not 400 rows.

### 3.2 Essence data schema (ModuleScript, server-side source of truth)
```lua
EssenceDef = {
  id = "tide_wisp",
  displayName = "Tide Wisp",
  rarity = "Rare",              -- indexes into RarityLadder
  baseOdds = 50,                -- 1 in N at base luck
  trait = { luck = 50 },        -- additive
  tags = { "water" },           -- for fusion tag-merge
  fusionDepth = 0,              -- base = 0
  shardValue = 25,              -- dismantle yield
  aura = { coreColor = Color3, emitters = {...} }, -- particle recipe (data-driven)
}
```

---

## 4. Rarity ladder (open-ended)

Ship Common → Transcendent at launch. **Every content update adds a higher tier** — this is the retention engine, and a new tier is just one new row + odds + color. Rarity is a shared ModuleScript driving **both** UI color and aura particle color (never hard-code a color twice).

| Tier | Color | Base odds |
|---|---|---|
| Common | `#9aa3b2` | 1 in 2 |
| Uncommon | `#3ddc84` | 1 in 8 |
| Rare | `#3da5ff` | 1 in 50 |
| Epic | `#b15cff` | 1 in 500 |
| Legendary | `#ffb83d` | 1 in 5,000 |
| Mythic | `#ff4d6d` | 1 in 100,000 |
| Transcendent | `#37e0e8` (animated) | 1 in 1,000,000+ |

**Pity (required):** server tracks rolls since last rare-or-above; guarantee an Uncommon+ every N rolls and shift weighting on a "x2 Luck every 10th roll" cadence. Unlucky streaks are the #1 churn cause — pity is not optional.

---

## 5. Luck model (DECIDED: additive)

```
totalLuck = essenceLuck + luckLevel + ascensionBonus
```

- **Additive on purpose** — legible and slow, so future features don't make it spiral. The only multiplier we may add later is a single global event/gamepass multiplier on top; do not make the base terms multiplicative.
- Higher `totalLuck` shifts the channel's weighted roll toward rarer tiers (define the exact weighting curve in a tunable ModuleScript — it is a **balance dial**, not a constant to hard-code).

### Luck Level
A grindable track. Spend **Luck Shards** (from dismantling dupes) to raise **Luck Level**. Luck Level is **capped by current Ascension rank** (R1→Lv10, R2→Lv20, R3→Lv30…). Nothing about Luck Level resets — ascension only **raises the ceiling** so you can keep climbing.

---

## 6. GUI screens

### 6.1 HUD (in-game)
![HUD](mockups/02_hud.png)

- **Channel button:** bottom-center, large, violet, `[Space]` hotkey. Shows cooldown bar + "x2 Luck in N rolls".
- **Auto-Roll toggle** beside it (`[R]`), gated by gamepass.
- **Top-left:** Total Luck with the **additive breakdown shown** (essence + level + ascension). This honesty is an identity choice.
- **Top-right:** Luck Shards counter + Ascension rank pill with "next milestone".
- **Left vertical nav** (PC hotkeys): Index `I`, Fusion `F`, Ascend `G`, Shop `P`, Trade `T`.
- **Right:** live "Recent Channels" feed (duplicates show `×N`, new types show `NEW!`).
- **PC-first:** hover tooltips on essences, hotkeys on everything, wider HUD. Use **Scale** sizing + `UIAspectRatioConstraint` so it degrades gracefully on mobile later.

### 6.2 Index / Collection
![Index](mockups/03_index.png)

- Grid, **one cell per type**, rarity-colored border. Count badge `×N`, `NEW` badge, undiscovered = `???` silhouette.
- Header: **`Discovered 42/80`** completion fraction (single biggest motivator), sort (rarity/type), filter tabs (All/Base/Fused/Favs), search.
- Click a cell → detail: aura preview, trait, how-to-obtain, fusion recipes it appears in, re-watch reveal.

### 6.3 Fusion Station
![Fusion](mockups/04_fusion.png)

### 6.4 Ascension
![Ascension](mockups/05_ascension.png)

### 6.5 Reveal cutscene
![Reveal](mockups/06_reveal.png)

- ScreenGui overlay + camera + `Emit()` particle bursts + sound, **gated by tier**: Common = instant blip; Rare = card; Legendary+ = full takeover + screen shake + sound sting; **1-in-1,000,000+ = server-wide announcement**.
- While auto-rolling AFK, **suppress full cutscenes below Rare** (otherwise a 3-hour idle session is 3 hours of flashing).

---

## 7. Fusion ruleset (DECIDED — prevents the recursion backfire)

Fusion is the differentiator **and** the biggest balance risk. Rules:

1. **Two inputs → one output.**
2. **Depth cap = 2.** Base essence = `fusionDepth 0`. Fuse two → result `depth 1`. Fuse again → `depth 2 = FINAL` and **can no longer be used as a fusion input.** This is the rule that stops infinite recursion and runaway luck/Index explosion. The cap is a single constant — raise it later only if balance holds.
3. **Inputs are consumed.** Require `count ≥ 2` to fuse a type, **or** never consume the equipped copy. Never let a player burn their only/last copy by accident — confirm dialog.
4. **Result rarity = `rarityFloor` = at least the rarer parent.** Tags merge. **Result luck = `capped(sum of parent luck)`** — a hard cap is mandatory or fusion trivializes the game.
5. **Hybrid generation:** tag-merge produces breadth (endless combos auto-fill the Index); a curated **RecipeBook** overrides special pairs into **named** essences (e.g. `water + fire = Steamveil`).
6. **Named discovery →** fires an **achievement**, writes a new Index slot, and (if rare enough) a server-wide announce.

```lua
function Fuse(a, b)
  assert(a.fusionDepth < 2 and b.fusionDepth < 2, "depth cap")
  local named = RecipeBook[key(a.id,b.id)]
  return named or {
    tags        = mergeTags(a.tags, b.tags),
    rarity      = higher(a.rarity, b.rarity),
    luck        = math.min(LUCK_FUSE_CAP, a.trait.luck + b.trait.luck),
    fusionDepth = math.max(a.fusionDepth, b.fusionDepth) + 1,
  }
end
```

---

## 8. Ascension ruleset (DECIDED — replaces "rebirth")

- **Nothing resets.** Pure forward climb. (This removes the scariest UX moment in the genre and is a selling point — say so in the UI.)
- Each **Ascension Rank** is gated by a **collection milestone** (e.g. R3 = first Mythic; R4 = 60% Index discovered).
- Each rank grants a **permanent additive luck bonus** *and* **raises the Luck-Level cap**.
- Server validates the milestone before granting. Show progress bar to next rank.

---

## 9. Monetization (wire after retention proves out — Stage 3+)

- **Gamepasses:** Auto-Roll, 2× Luck (permanent, additive bonus), Quick Channel (skip animation), +Inventory/Index QoL, VIP (cosmetic aura + chat tag + small luck).
- **Dev products (recurring revenue):** Luck Potions (timed), Shard packs, Instant dismantle-all, event boosts.
- **Later:** Season Pass; rewarded video ads for free-player shards.
- **Rules:** never paywall the core channel. All purchases **server-validated** via `MarketplaceService`. Keep all passes native (no cross-game sales).

---

## 10. Technical architecture (Rojo + server-authoritative)

### 10.1 Suggested Rojo structure
```
src/
  ServerScriptService/
    Services/
      PlayerDataService.lua     -- ProfileService wrapper, load/save/session-lock
      RollService.lua           -- server rolls; consumes luck; pity; grants
      InventoryService.lua      -- owned types + counts; equip; dismantle
      FusionService.lua         -- validates + executes fusion ruleset
      AscensionService.lua      -- milestone checks; permanent grants
      MonetizationService.lua   -- gamepass/product validation
      RemoteGuard.lua           -- rate-limit + sanitize middleware (ALL remotes)
  ReplicatedStorage/
    Shared/
      RarityLadder.lua          -- single source: colors + odds (UI + particles)
      EssenceDefs.lua           -- all essence type defs
      RecipeBook.lua            -- curated named fusions
      Config.lua                -- ALL balance dials (caps, curves, costs)
    Remotes/                    -- RemoteEvents/Functions
  StarterPlayer/StarterPlayerScripts/
    UI/                         -- HUD, Index, Fusion, Ascension, Shop, Reveal
    Controllers/                -- input (hotkeys), camera, aura rendering
  Workspace/
    Hub/                        -- greybox plaza + stations (hand-placed in Studio)
```
**Service dependency order** (mirrors prior project): `PlayerDataService → InventoryService → RollService → FusionService → AscensionService → MonetizationService`.

### 10.2 Persistence (non-negotiable)
- Use **ProfileService** (session locking, autosave, retries). Save on `PlayerRemoving` + `BindToClose`. Version the schema. Split the Index into its own key if it grows past safe value size. **Data loss = the #1 reputation killer; treat persistence bugs as P0.**

### 10.3 Anti-exploit (build in from Stage 1)
- **Server rolls everything.** Client requests a channel; server checks cooldown, computes luck, rolls, grants, replicates the result. Client never sends a result.
- **RemoteGuard** wraps every RemoteEvent: per-player token-bucket **rate limit** + **type/sanity check** (reject NaN/inf/oversized). This single layer stops ~95% of script-kiddie exploits.
- Trading (Stage 4) = idempotent, server-locked, in a sandboxed area; assume dupers will attack it.

### 10.4 Player data schema (ProfileService template)
```lua
ProfileTemplate = {
  version = 1,
  index = {},          -- [essenceId] = { count=int, firstSeen=os.time, fav=bool }
  equipped = nil,      -- essenceId
  luckLevel = 0,
  shards = 0,
  ascensionRank = 0,
  rollsSinceRare = 0,  -- pity counter (server-only)
  totalRolls = 0,
  achievements = {},
  gamepasses = {},     -- cached, re-validated on join
}
```

---

## 11. Build roadmap (STRICT — do not build ahead)

> Build incrementally; prove each stage with a Studio playtest before the next. This matches the owner's "foundations before features, test before scaling" preference.

**Stage 0 — Skeleton & data**
1. Rojo project + folder structure (§10.1). `RarityLadder`, `EssenceDefs` (start with ~12 base types), `Config` with all dials.
2. `PlayerDataService` + ProfileService load/save. **Test save/load before anything else.**

**Stage 1 — Core loop MVP**
3. `RollService`: server-authoritative weighted channel, cooldown, pity. `RemoteGuard` from the start.
4. `InventoryService`: own types, increment counts on dup, equip.
5. HUD: channel button, luck breakdown, shard counter, recent feed. Reveal popup (tiered).
6. Aura rendering controller (particle recipe → equipped avatar effect).
→ *Playtest: can roll, see reveals, collect into Index, persist across rejoin.*

**Stage 2 — Collection & shards**
7. Index screen (grid, completion fraction, silhouettes, detail panel).
8. Dismantle dupes → Luck Shards → Luck Level (capped by ascension).
→ *Playtest: the dup→shard→level loop feels rewarding.*

**Stage 3 — Depth & money**
9. Fusion Station + ruleset (§7) + RecipeBook + discovery achievements.
10. Ascension (§8) + additive-breakdown screen.
11. Monetization wiring (passes + products, server-validated). Auto-Roll.
→ *Playtest: fusion discovery is fun; ascension milestones pace well.*

**Stage 4 — Social & polish**
12. Trading (sandboxed, server-locked) — **last**, treat as exploit-target.
13. Onboarding: forced guided first channel + glowing arrow + 3-step objective list.
14. PC polish: hover tooltips, full hotkeys, `PreferredInput` mobile layout swap.

**Stage 5 — World polish (owner in Studio, Claude scripts support)**
15. Build hub greybox (§12), lighting rig first, then stations. Tune auras by eye. Thumbnail (generate/commission).

---

## 12. Hub world

![Hub floor plan](mockups/07_hub_floorplan.png)

- **~160×160 stud octagonal plaza**, crossable in ~10s. Central **Channeling Altar** (focal point). Spawn ~15–20 studs south, facing the altar.
- Stations ring the spawn: Ascension Monument (N, tall, aspirational), Fusion (NE), Index Hall (E), Shop (SE), Daily Chest + AFK grove (S), Luck/Dismantle (SW), Leaderboards (W), Trade Plaza portal (NW → separate area).
- **Buildability:** primitive parts + neon + free Creator Store low-poly props (hand-placed by owner). Hero props (altar, monument, fusion machine) may use Cube 3D text-to-mesh — but **persist generated meshes as real assets** (they vanish on reload otherwise). Mood comes from **skybox + Atmosphere + Bloom + ColorCorrection**, not geometry. Optional flourish: recolor the whole hub's atmosphere during a server-wide rare event (cheap, high-impact).

---

## 13. Open balance dials (tune with real data, do not hard-code as final)
- Channel cooldown; luck→odds weighting curve; pity N; shard yields per rarity; Luck Level cost curve & per-rank caps; `LUCK_FUSE_CAP`; ascension milestone thresholds & bonuses. **All live in `Config.lua`.**

---

## 14. Definition of done (v1 launch)
Core channel + reveal + Index + duplicates→shards→luck level + fusion (depth-capped) + ascension + auto-roll + persistence + anti-exploit + onboarding, in a lit hub, soft-launched small to measure D1 retention and like-ratio before any ad spend.
