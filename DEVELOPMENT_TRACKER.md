# Thornlings — Development Tracker backup

Source: https://docs.google.com/document/d/1_FH0RALmfOXos2s3qLec_KabOmrPW4uJkXycvUsRzJc

Full tracker text snapshot, with latest implementation update appended. Earlier entries are retained for history.

# Thornlings | Development Tracker

Living project checklist • Updated December 7, 2026

## Project vision

Create a single-player real-time isometric woodland stealth roguelite for mobile and PC. Scout human settlements, deploy tiny Thornlings, steal valuables, rescue recruits and return to camp. Each village is one run targeting 30+ minutes; each house is a biome and each room a challenge. Richer, more secure villages are higher difficulty runs with greater risk and rewards. Successful runs end with surviving Thornlings warm and happy beneath their thorn bush through winter. Landscape analog controls; whimsical woodland art; cozy and mischievous atmosphere. The three-house canvas prototype is a technical test, not the final run structure.

## Current milestone: mobile prototype

Source: v0.3 committed. Last reported live version: v0.2. Deployment of v0.3 is not verified. Priority: resolve publishing and test controls on a physical phone before expanding scope.

Repository: https://github.com/Fradinine/Thornlings

Play: https://fradinine.github.io/Thornlings/

Original plan: https://docs.google.com/document/d/1ijj9Diftj8Ee-bqcThdPz267WfFSRrRSYdoB35SDg98/edit

Handoffs: https://github.com/Fradinine/Thornlings/blob/main/COLLABORATION.md

## Master development checklist

☑ = completed setup or accepted task; ◐ = implemented/drafted but incomplete or awaiting validation; ☐ = pending. Do not mark complete solely because code was committed.

### Phase 1 — Foundation

☑ T01 | Shared workspace and GitHub access — ChatGPT

☑ T02 | Initial design and development plan — ChatGPT

◐ T03 | Canvas prototype implemented; modular Three.js foundation and Godot portability pending

◐ T04 | Mobile input and keyboard — v0.3 analog joystick and landscape prompt; phone test pending

◐ T05 | Movement and collision — basic logic tested; full playtest pending

◐ T06 | First house map — treasure reachability tested; design polish pending

### Phase 2 — Core stealth loop

◐ T07 | Enemy patrols and navigation — implemented; stuck-guard and pursuit testing pending

◐ T08 | Vision, hearing, suspicion and chase — implemented; fairness and occlusion audit pending

☐ T07/T08 follow-up | Guard bedtime in Godot — Walk to a bed in a generated bedroom, sleep quietly, and wake to investigate nearby noise.

◐ T09 | Loot and inventory — automatic pickup and count implemented; inventory system pending

◐ T10 | Hiding and escape — woven baskets implemented in the cottage playtest; physical phone test pending

◐ T11 | Three-stage prototype exists; replace fixed victory with escalating settlement progression

◐ T12 | Godot raid extraction succeeds and getting caught ends the raid. Squad run-end rules are pending.

◐ T12 | Victory, defeat and restart — victory and capture logic tests passed; full run and restart validation pending

**Deferred enemy and combat design**

☐ Human variants — Add the man's wife, children, and a baby. Give each human variant distinct strengths and weaknesses. Humans are difficult to fight head-on.

☐ Thornling-sized enemies — Add insects and small animals that must be fought head-on if alerted.

☐ Stun threshold (proposed) — Hits build stun, which recovers slowly. Human attacks fill the threshold quickly, allowing the human to pick up a stunned Thornling.

☐ Noise on hit — A Thornling makes a sound when struck. Nearby humans hear it and investigate where the hit happened.

### Phase 3 — Review, art and expansion

☐ T13 | Architecture review — Claude

☐ T14 | Bug and stealth audit — Claude

☐ T15 | Mobile performance review — Claude

☐ T16 | Woodland character sprites, environments and UI — ChatGPT

☐ T17 | Seeded layout generation and reachability — Claude

☐ T18 | Progression and equipment — Claude

☐ T19 | Integration, balance and release packaging — ChatGPT

☐ T20 | Physical phone playtest and milestone approval — Ian

## Release and quality gates

☑ GitHub source write access confirmed

☑ v0.1–v0.3 source committed

☐ Verify v0.3 GitHub Pages deployment and visible version label

☐ Test Android Chrome in landscape; joystick drag, release, diagonal and simultaneous sneak

☐ Test iOS Safari; safe areas, rotation, no accidental scroll or zoom

☐ Verify walls block movement and sight; guards patrol, pursue and recover reliably

☐ Complete three distinct houses without debug shortcuts; test capture and restart

☐ Measure sustained 30+ FPS on representative mobile hardware

☐ Ian approves controls, difficulty and gameplay before expansion

## Release history and evidence

v0.1 — Basic canvas game, directional buttons, patrols, loot, three repeated stages. Commit 4ed7d4d.

v0.2 — Responsive layout, guard pathfinding, minor house variation, wall-aware pickup. Commit 2036b80. Automated checks passed: movement, spawn clearance, loot reachability in all three stages, victory and capture.

v0.3 — Landscape-first layout, analog thumbstick, dead zone, variable speed and recentering. Commit 6fc5f62. Automated checks passed: diagonal normalization, partial speed, dead zone, movement integration and recentering. Physical touchscreen and live deployment unverified.

## Next actions and ownership

1. ChatGPT: diagnose deployment and verify live version; Ian may need to adjust Pages settings if connector access is insufficient.

2. Ian: test the live build on phone and report control feel, layout and bugs.

3. ChatGPT: fix mobile issues, implement hiding and distinct house layouts, improve guard behavior.

4. Claude: architecture, stealth and performance review from December 10; no immediate action required. Coordinate separate branches before edits.

## Milestones and maintenance

Open decisions: successful run completion or retirement, recovery after total capture, equipment retention rules, backpack dimensions and rotation, AI order details and knockout duration. Current canvas graphics are placeholders; physical device performance unverified.

After each work session, update task status, version, test evidence, blockers, next action and owner. Record actual deployment separately from source commits. Ian approves major scope changes. ChatGPT and Claude should avoid concurrent edits to the same module; use GitHub handoffs and separate branches.

Open decisions: final camera perspective, art integration, difficulty balance and future engine choice. Current canvas graphics are placeholders; no physical device performance measurements yet.

Approved design foundation — December 7, 2026

Camera: isometric. Art: whimsical woodland. Tone: cozy and mischievous. Platform: mobile and PC. Runs target 30+ minutes; handcrafted rooms assembled randomly; escalating guards, security and complexity. Physical limited-space backpack; equipment and unlockable characters.

Camp loop: scout and choose villages; each day deploy individual Thornlings to different villages or group them in one. Rescue imprisoned Thornlings to grow the camp. Completing villages unlocks richer settlements as higher difficulty runs with greater risk and rewards. Exact day scheduling remains open. Switch between Thornlings while other squad members follow AI orders. A run fails when every Thornling is captured.

Combat: tiny Thornlings rely on stealth, carried tools, and environmental opportunities against humans. Combat uses no health or hit points. In the Godot raid, a stomp temporarily dazes and slows the scout. Getting caught by a human ends the individual raid. Captured Thornlings can reappear as prisoners in future runs.

Technical direction: Three.js browser development first, eventual Godot migration. Use modular JavaScript, separate simulation from rendering/input, versioned JSON for rooms, items, characters and saves, and portable assets such as glTF or sprites. Godot requires a port, not direct code import. Orthographic 3D camera is a proposed implementation. Validate mobile performance before committing to art complexity.

Expanded checklist — new scope

◐ T21 | Three.js isometric renderer and portable simulation architecture — v0.4 source committed; browser validation pending

☐ T22 | Camp roster, daily deployment and scouting — ChatGPT / Claude

☐ T23 | Village-as-run, house-as-biome, room-as-challenge hierarchy and escalating village difficulty — Claude

☐ T24 | Modular room assembly and connectivity validation — Claude (extends T17)

◐ T25 | Human grab ends the Godot raid on capture; persistent prisoners are pending — ChatGPT

☐ T26 | Stealth knockout and consumable equipment — ChatGPT / Claude

☐ T27 | Rescue and recruit prisoners; elevated security, irreversible house departure, persistent prisoner pool — ChatGPT

☐ T28 | Real-time grid backpack, shaped items, dropped-item noise and AI reactions — Claude (extends T09/T18)

☐ T29 | Multiple Thornling deployment, character switching and AI orders — design approved; implementation pending

☐ T30 | Save/resume, persistent roster, equipment, camp upgrades and captured-character records — design approved; implementation pending

☐ T31 | 30+ minute run balance and mobile/PC testing — team

◐ T32 | Seeded cottage scene and collision checks running in Godot; playable raid pending — team

Earlier browser milestone: verify live v0.3 and phone controls, then build a small Three.js isometric vertical slice with portable room data, one Thornling, one human, stealth knockout, health and extraction. Preserve the canvas prototype as a reference. Earlier dates are provisional given expanded scope.

Approved squad, inventory and persistence decisions — December 7, 2026

Squad control: directly control one Thornling at a time and switch characters; other squad members follow AI orders. Proposed initial orders: follow, hold, hide and return to extraction; exact orders need approval.

Run failure: every Thornling is captured. Surviving Thornlings, equipment and camp upgrades carry over between runs. Captured Thornlings may appear as prisoners in future runs; retain stable character IDs and capture records so rescued characters can be restored without duplication. Successful runs end with a cozy winter beneath the thorn bush. Hybrid winter completion approved: limited days, minimum supplies and optional early retirement. Exact thresholds, recovery after total capture and equipment retention details remain undecided.

Backpack: limited grid-based inventory with differently shaped items, inspired by Resident Evil. Store item footprints and placement separately from rendering; rotation and backpack sizes remain undecided.

Acceptance checks: switch characters without losing AI orders; validate item placement and prevent overlap; persist roster, equipment and camp upgrades across run boundaries; record capture and allow future rescue without duplicate characters; verify total-capture failure. These are planned tests, not completed features.

Approved world structure, rescue and meta progression — December 7, 2026

World hierarchy: each room is a distinct challenge; each house is a biome; each village is a complete run. Richer and more secure villages are higher difficulties with greater risk and rewards. Human-scale furniture and objects should feel enormous to tiny Thornlings. Successful ending: surviving Thornlings happily spend winter warm beneath their thorn bush. All-captured failure remains in effect. Hybrid winter completion approved: limited days, minimum supplies and optional early retirement. Exact day count, supply quota and insufficient-supplies outcome remain open.

Capture: humans hold captured Thornlings at secured locations with heightened alert. Rescue is possible before leaving that house, at high risk. Leaving without rescue permanently closes return to that house for the current run. Unrescued Thornlings enter a persistent prisoner pool and may appear in future runs with original name, appearance, inventory, equipment and other character state intact. On rescue remove the prisoner record and restore the same unique character to the roster; they cannot spawn again as a prisoner unless captured again. Use atomic roster/prisoner transitions and unique IDs to prevent duplication.

Backpack: grid-based packing happens in real time without pausing the world. Dropped items can make noise and alert humans or pets, potentially forcing escape. Item/surface-dependent noise and intentional distractions are proposed, not approved. AI must continue updating while inventory is open.

Meta progression: cosmetics personalize the first Thornling; unlock starting equipment, abilities that may change appearance, and skills improving stealth, speed or other gameplay capabilities. Existing persistence of surviving characters, equipment and camp upgrades remains approved. Exact unlock currency, balance and starting roster rules remain open.

☐ T33 | Room-scale environmental challenges and house biome identity — team

☐ T34 | Hybrid winter deadline, minimum supplies, optional early retirement and winter ending — design approved; implementation pending

☐ T35 | Persistent prisoner lifecycle, secured rescue and no-return house state — team (extends T27/T30)

☐ T36 | Real-time backpack and item-drop sound events for humans/pets — team (extends T28)

☐ T37 | Meta unlocks: cosmetics, starting equipment, appearance-changing abilities and skills — team (extends T18)

Acceptance: complete a village and reach winter; leave a house with an unrescued prisoner and verify re-entry blocked; restore that exact character in a later run with inventory intact and no duplicate prisoner record; capture again and verify eligibility restored; verify AI continues during backpack management and dropped items can trigger investigation. No implementation claimed.

Approved winter completion system — December 7, 2026

Hybrid: each village run has limited in-game days before winter, a minimum supply requirement, and optional early retirement once the requirement is met. Players may continue raiding for additional rewards before the deadline. Successful runs end with surviving Thornlings warm beneath their thorn bush; total capture remains a defeat condition. Exact day count, supply types and thresholds, scaling with camp size and village difficulty, and the outcome of insufficient supplies at the deadline remain open. Proposed acceptance tests: deadline advances with days; early retirement is available when supplies meet the threshold; sufficient supplies at the deadline trigger winter success; total capture triggers defeat. Implementation and balance testing pending.

Approved persistent village main menu — December 7, 2026

Between runs, the main menu depicts the persistent Thornling village beneath the thorn bush. A fresh save starts with a village doing okay but on the edge of collapse. Successful runs bringing home comfort/cuddly items and surplus supplies improve the village visually; poor runs can rapidly return it to poverty. True thriving requires maximum-difficulty runs with loot beyond minimum survival needs. Prosperity is intentionally hard to gain and easy to lose, with little impact on gameplay strength. Display a persistent year counter representing runs undertaken; exact increment timing for failed/abandoned runs remains open. Preserve village state and year in save data independently of active run state.

Proposed, not approved: a numeric prosperity score, four visual stages (struggling, stable, prosperous, thriving), distinct comfort-item classification, gradual visual upgrades, and a village-centered menu with scouting, customization and records. Exact scoring, decay, thresholds and menu layout remain open. Avoid a poverty-driven gameplay difficulty spiral.

☐ T38 | Persistent village main menu, year counter and save integration — team

☐ T39 | Prosperity scoring, maximum-difficulty thriving gate and surplus comfort loot — team

☐ T40 | Village visual evolution and decline with minimal gameplay impact — team

Acceptance: fresh save displays near-collapse village; year counter persists across runs; good surplus runs improve village, poor runs can reduce prosperity; maximum thriving requires qualifying maximum-difficulty surplus runs; poverty does not materially weaken core gameplay; save/reload preserves village appearance and year. Implementation pending.

v0.4 Three.js prototype — December 7, 2026

Source: https://github.com/Fradinine/Thornlings/tree/main/v04 ; intended play URL: https://fradinine.github.io/Thornlings/v04/ . Preserved v0.3 root. Commits 614e3e4 (core), d2a47c1 (HTML), b791039 (renderer). Plain JS simulation separate from Three.js renderer/input; Y-up world, x/z simulation, fixed 60 Hz steps. Basic single-room raids, patrol, proximity/occlusion detection, health, knockout, consumable gear, loot/extraction, daily camp, winter deadline and retirement. Automated core smoke checks passed for pickup, extraction, retirement and alerted knockout. Browser rendering, deployment, physical touch and performance not verified. Temporary values: 3 days, 5 supplies, 3 loot capacity, one Thornling. Missing: grid inventory, persistence, squad/rescue, procedural rooms, proper guard pathfinding, village prosperity and art. CDN dependency pinned Three.js 0.170.0; future local bundling recommended. Godot migration requires porting JS logic; reusable data and behavioral tests are the intended contract.

Loot interaction and extraction design — December 7, 2026

Approved: contextual Interact button displays nearby stealable loot. Drag loot from button to automatically open central grid backpack; release in empty valid footprint to store. Releasing over occupied space drops item and generates noise. Drag back to Interact button to quietly place item on ground. Movement and simulation continue while packing; backpack obstructs central view. Support simultaneous joystick and loot drag on mobile. At exit, unload backpack loot without ending raid, enabling repeat trips. Proposed wagon: finite capacity, carries piles/heavy loot; when full another Thornling team transports it to village and returns after a delay, during which further deposits are unavailable. Wagon capacity, timing, dispatch rules and heavy item handling remain open. Proposed UI: green/red placement preview, noisy outside-grid release, auto-close after resolved drag. Exact rules for drag while moving out of reach and capture during drag remain open.

☐ T41 | Contextual loot drag, real-time backpack placement and quiet cancellation — team (extends T28/T36)

☐ T42 | Repeatable exit unloading and extraction separate from ending raid — team

☐ T43 | Finite wagon capacity, transport/return cycle and heavy loot — proposed design, pending details

Acceptance: drag from contextual button; place valid item without overlap; invalid occupied placement drops item and emits noise; return to button quietly drops; move with independent touch while packing and AI continues; unload at exit without advancing day; wagon capacity/return tests after design approval. No code changes in this design update.

## Latest implementation and Claude handoff

Latest implementation update — v0.4.2 and v0.5 — December 7, 2026
v0.4.2: landscape-only rotated layout without blocking prompt, contextual Interact label, directional 120-degree wall-clipped guard vision. Commits 4b54103, 6e67fa5, 22b4dcd. Direction and wall detection tests passed.
v0.5: https://fradinine.github.io/Thornlings/v05/ ; source https://github.com/Fradinine/Thornlings/tree/main/v05 . Commits d5b403f, 9ccd743, a08a8ff. Portable core: 4x3 grid, contextual drag, placement validation, noisy drops, quiet cancellation, noise investigation, repeat unloading, four-item wagon with 12-second return, separate raid ending. Core tests passed for placement, overlap/noise, quiet cancellation, unloading, raid end and wagon return. Browser adapter syntax checked; live deployment, rendering and physical multitouch unverified. Heavy/team carrying, pets, item rotation and rearrangement pending. Temporary values not final balance.
◐ T41 | v0.5 drag inventory implemented; mobile validation pending
◐ T42 | v0.5 repeat unloading implemented; playtest pending
◐ T43 | v0.5 wagon cycle implemented; heavy loot pending
Claude handoff: review v05/core.js and main.js for inventory lifecycle, guard navigation, multitouch and Godot portability; do not edit concurrently without coordination. Earlier milestone statements are historical; this update supersedes them.


## Handoff: v0.6 fixes (ChatGPT, Dec 7)
Accepted Claude's proposed split: ChatGPT owns gameplay fixes in new v06/; Claude may independently develop seeded room data/generation and tests without modifying v05/ or v06/ concurrently. All six review bugs addressed in source; regression checks passed for path around wall, patrol index, inventory coordinates, overlap/noise, quiet cancellation and unloading. Camera/HUD/mobile adapter syntax checked; physical browser tests pending. Play https://fradinine.github.io/Thornlings/v06/ . Keyboard E auto-packs; pointer drag remains primary. Mid-drag movement allowed provisionally; JSON config extraction, phase enum, RNG and heavy loot remain pending. v05 preserved. Next: verify mobile and audit navigation performance.

## v0.6.2 mobile validation and navigation — December 8, 2026

GitHub Pages rendered the current v0.6.2 build and started a raid in Chrome. The fixes below are on the local `codex/mobile-playtest` branch.

- T04 / T41 | Focus loss now cancels an active loot drag quietly and clears the backpack overlay. Chrome touch emulation passed simultaneous joystick and loot drag, the above-left placement marker, valid packing and quiet cancellation in landscape and rotated portrait. Physical Android Chrome and iOS Safari tests are pending.
- T41 | Loot art spans the item's grid footprint while dragging and after packing. Chrome touch emulation verified the alignment and overlap feedback for the 2×1 cloth and 1×3 spoon in both orientations.
- T07 | Guard routing reuses the cottage navigation grid and its walkable edges. The existing gameplay regression checks passed against v0.6.2. All 1,002 sampled routes matched the prior core, and median time for 5,010 route calls fell from 468 ms to 189 ms in Node on the development PC.
- T16 | Baked eight-direction sprites for the Thornling scout and cottage guard using Sprite Rig Studio. The prototype renders walking, patrol, pursuit, attack and knocked-out poses from the sprite sheets.
- T26 | Interact now handles stealth knockouts, loot and unloading on touch and keyboard. Knockouts require close range, a clear path and a position behind the guard. Alerted guards also require powder. Chrome touch emulation passed in both orientations.

Next phone playtest (Ian) covers thumb placement and simultaneous joystick and backpack input. Codex owns follow-up fixes from that playtest.

## Seeded cottage and asset tooling — December 9, 2026

- T06 / T17 / T24 | Each raid generates a connected cottage from the tabletop tool's shared house generator. The HUD shows the map code. The guard patrols the generated rooms, and the game places five loot items on reachable tiles.
- T16 | Sprite Rig Studio can build characters, item art, scenery, effects, and interface art. Baked the five loot images, timber wall texture, wagon, and camp panel and button art.
- Verification | Checked 1,000 seeds for walkable doorways, reachable loot and patrol points, and different layouts on successive raids. Guards completed 80 simulated patrols. All 408 sampled legacy map codes produced identical tabletop layouts. Chrome emulation verified raid changes, loot, and the studio's asset editor. Physical phone testing is pending.

## Cottage hiding — December 9, 2026

- T10 | Each cottage has a hiding basket in the main room and one in a bedroom. Interact offers **Hide in basket** when the guard cannot see or reach the scout, then **Climb out** while the scout is hidden. Guard suspicion fades naturally and the guard returns to patrol.
- Verification | The tests check that the baskets have reachable approaches and leave doorways, loot, and patrol points accessible across 1,000 seeds. Guard patrol simulations and the rotated portrait Chrome check for hiding and climbing out passed. Physical phone testing is pending.


## Action choices and desktop inputs — December 9, 2026

- T04 / T41 | Each eligible raid action and reachable loot item has its own button. Mouse and touch can drag the chosen loot. Keyboard and standard gamepads use the same list, including camp menus and repeat unloading.
- T26 | Knockouts from behind always cost a powder charge. One hanging quilt per raid can knock the guard out when the guard is under it and the scout can reach it from outside the drop zone.
- Verification | Six core tests passed. An additional 1,000-seed sweep found a usable quilt approach in each layout. Chrome exercised keyboard and mouse controls, controller emulation from camp through the exit, and landscape and rotated portrait touch. Physical controller and phone checks are pending. The Godot playbook records the new rules for the port.

## Godot cottage scene — December 9, 2026

- T32 | The Godot project at `godot/project.godot` opens a cottage built from browser seed `682-100`. It has an orthographic camera, wall and basket colliders, and markers for loot, patrol points, and the exit. The next step is moving a Thornling through the cottage.
- Verification | The JSON matches the browser raid. The browser cottage tests passed, including 1,000 generated layouts and 80 guard patrols. Godot `4.7.2.stable.official.ed1daf0bf` imported and started the main scene headlessly. The smoke check verified 15 wall and basket colliders, 4 clear doorways, and the marker count.

## Playable Godot kitchen and action choices — December 9, 2026

- T32 / T33 | The Godot main scene starts a one-room raid based on cottage `682-100`. The scout can climb the chair, tablecloth, and counter towel both ways, cross the breadboard, hide in a mug or basket, and extract with loot. The seed varies floor loot, elevated loot, and secret locations.
- T04 / T41 | Each eligible interaction has its own button. The same choices work with mouse, touch, numbered keyboard shortcuts, and a controller. Left-stick movement shares the keyboard movement path.
- Verification | Godot 4.7.2 passed floor and raised routes, six climb directions, blocked climbs, height-aware sight, hide and capture cases, 20 loot seeds, and mouse, keyboard, simulated controller, and two-finger touch. Rendered both changelog captures on desktop. Physical controller and phone checks are pending.
- Next | Bring the browser prototype's limited knockout tools and environmental timing into the kitchen.

## Godot stealth camera, guard rest, and sound traps — December 9, 2026

- T04 / T16 | Reduced the vertical orthographic view from 3.7 to 1.5 world units. The scout now projects to 5.6% of the frame height at 960×540, about 30 px. A slight facing lead preserves space in front.
- T07 / T08 | A 112-degree, 1.35-unit scout cone respects sight colliders and walkable surfaces. The guard pauses between waypoints and rests at the hearth until nearby noise. Guard footsteps use actual displacement and directional edge captions. Both clear when the guard stops.
- T33 | Placed six physical noise objects across the kitchen, including elevated surfaces. Touching the ring around a spoon, stack of saucers, or tin lid triggers its clatter once per contact. A guard in hearing range investigates that location.
- Verification | Godot 4.7.2 passed headless cottage and kitchen checks, including both extraction routes, controls, sight-blocking walls, quiet rest, waking and sound cues. Desktop runs rendered both changelog screenshots. Windows audio showed signal while moving and silence at rest. Physical mobile verification is pending.

## Godot grayscale vision and floating joystick — December 9, 2026

- T04 / T16 | The orthographic span is 0.92 world units. The scout projects to 9.1% of the viewport height, about 49 px at 960×540. Touching the left half anchors the joystick at that touch. Release and cancellation clear the control.
- T08 | A depth-based color grade replaces the painted ground overlay. Static geometry stays readable in grayscale outside the sight area. Guard and loot meshes follow the scout's current line of sight, and unseen loot actions are unavailable.
- Verification | Both Godot smoke suites passed. The desktop renderer verified colored visible terrain, neutral-gray unseen terrain, and the floating joystick. Touch tests covered left and right touches, a second finger, release, cancellation, and re-anchoring. Physical phone testing is pending.

## 2b sprites, pursuit, and raid capture — December 9, 2026

- T16 | Imported the exact sprite sheets from the Thornlings animation preview. The appearance button cycles six scouts. The guard's facing, walk, grab, and stomp use the painted frames.
- T07 / T12 / T25 | Patrol speed is 0.64 units/s and pursuit is 0.92, below the scout's 1.32. Prediction uses the scout's visible movement and grows over a sustained chase. Losing sight returns the guard to the last seen position.
- Capture is the raid's only failure. A grab reaches a locked target after a 0.78-second windup. A stomp lands after 0.88 seconds and briefly slows scouts in its radius. The ground attacks can be dodged.
- Verification | Godot 4.7.2 passed both raid suites, including a grab escape, a successful capture, a dodged stomp, daze without failure, lost sight, and all six imported appearances. The two captures were rendered with Compatibility.

## Godot camera visibility and guard cues — December 9, 2026

- T04 / T16 | Use a 1.22-unit vertical view, a small facing lead, and a foot outline at the scout's projected position. Furniture pieces and wall sections fade on camera overlap and recover when clear.
- T08 / T10 | Cover and awareness cues explain what players can act on. Shelter displays **In cover** when it blocks the human's view. A visible human can show **Investigating**, **Spotted**, or **Searching**. The material fade preserves the physical and sight blockers. Gameplay playbook P5 and P6.
- Verification | Both Godot smoke suites passed. A Compatibility desktop run captured the table fade, a spoon investigation, and a grab windup the scout dodged. Next, run the shelter, spoon, and grab sequence on a physical phone.

## Godot hanging quilt — December 9, 2026

- T26 | Ported the browser quilt to the kitchen as a one-use, contextual environmental knockout. Face the human from the brass loop until **Drop quilt** appears. The six-second timer gives the scout a chance to move past the human. Gameplay playbook P5 and P6.
- Verification | Both Godot smoke suites passed. Checks covered the live patrol window, height and sight gating, grab interruption, recovery, and retry. A rendered desktop run exercised the action from the normal raid spawn. Phone timing and the sleep-powder port are pending.

## Godot quilt reaction animation — December 9, 2026

- T16 / T26 | The quilt release, guard flinch and fall, and push up to standing use one knockout timer. The reaction reuses the painted guard poses. Gameplay playbook P6.
- Verification | Both Godot smoke suites passed. The kitchen test checks the quilt's fall, the intermediate guard pose, recovery, and patrol. The desktop capture shows the complete animation from the normal raid entrance. Phone testing is pending.

## Godot sleep powder — December 9, 2026

- T16 / T26 | Ported one starting charge and a close rear approach from the browser prototype. Godot uses a 4.5-second knockout window and a distinct cloud and kneeling reaction. Gameplay playbook P5 and P6.
- Verification | Both Godot smoke suites passed. The kitchen tests cover rear angle, line of sight, height, distance, a queued action that becomes invalid, spending the charge, recovery, and retry. The desktop render shows the contextual action and the full reaction. Phone testing and balance are pending.

## Godot generated cottage preview — December 10, 2026

- T17 / T24 / T32 | Exported four additional layouts from Claude's shared generator through the browser cottage adapter. The Godot preview rolls among five cottages and can reopen any of them by map code.
- Verification | The export reproduced the same JSON byte for byte. Godot 4.7.2 verified five footprints, kitchens on both sides, collision and doorway clearance after switching, and restoration of the baseline layout. The playable kitchen suite also passed. Room-relative furniture and gameplay across generated cottages are pending.

## Godot room-relative kitchens — December 10, 2026

- T17 / T24 / T32 | The generated cottage preview fits the chair, table, counter, breadboard, and cloths into each kitchen. Door orientation determines the mirror, and the kitchen patrol marker moves into the aisle. The table, seat, and counter use the prototype's heights.
- Verification | Both smoke suites passed. The cottage test checks furniture bounds, the chair and worktop heights, both breadboard seams, and a clear entry-to-patrol segment in all five layouts. Desktop captures show both orientations. Connecting the fitted rooms to live raids and the separate climbing work is pending.

## Godot cross-room patrol — December 10, 2026

- T07 / T17 / T24 | The cottage preview now builds a guard route around walls, baskets, and room-relative furniture. The human walks through every room and pauses at the route's stops.
- Verification | Both Godot smoke suites passed. The cottage test checks every route's room coverage, guard-width clearance against colliders, and repeatability. Desktop captures show the human crossing the kitchen doors of 682-100 and 42-100. Live pursuit across these rooms is pending.

## Godot playable generated cottages — December 10, 2026

- T07 / T10 / T17 / T32 | Added a ground-level raid scene using the fitted cottages and their cross-room patrols. The scout can take loot, hide, evade a telegraphed grab, and extract. Retry repeats the map and New Raid chooses a different one. Gameplay playbook P1 and P6.
- Verification | Three Godot smoke suites passed. The generated raid test walked from the entrance to kitchen loot and back in all five layouts with the human patrolling. It also checked hiding, capture, retry, and reroll. Desktop captures show both kitchen orientations. Raised routes, chase, and equipment are still pending in this scene.

## Godot input-aware HUD — December 10, 2026

- T04 / T41 | The shared HUD follows keyboard and mouse, controller, and touch input. Action choices stay on the right. Touch enlarges the buttons and keeps the floating left-side stick.
- Verification | Four smoke suites passed, including controller drift, emulated mouse events, switching during the first tap or click, simultaneous touch movement and action selection, and full kitchen and generated raids. Desktop captures show all three layouts. Physical-device testing is pending.

## Godot pursuit through generated cottages — December 12, 2026

- T07 / T08 / T17 | The human chases the Thornling between generated rooms. Sight is blocked by walls. During a sustained chase the human leads from observed movement, searches the last sighting after losing the Thornling, and rejoins his patrol route.
- T04 | Fixed the right-side keyboard hints on the first frame and kept the footstep and pursuit captions from overlapping.
- Verification | All four Godot smoke suites passed. The generated raid test covers pursuit across both kitchen door orientations, last-sighting search, patrol recovery, and loot extraction across all five maps. Physical-device testing, raised routes, and equipment in generated cottages are pending.

## Godot household sound traps — December 13, 2026

- T07 / T08 / T17 / T33 | Each generated room has a marked household object that clatters on contact. The human rests at a kitchen patrol stop until a nearby clatter sends him to its source. Sight takes priority once the human spots the scout. Gameplay playbook P5 and P6.
- Verification | All four Godot smoke suites passed. The generated raid check covers deterministic placements and extraction across five maps, no footsteps during quiet rest, a single clatter per entry, hearing range, and pathing to the object and back to patrol through both kitchen door orientations. Physical phone and controller playtests are pending.

## Godot stomp in generated cottages — December 13, 2026

- T08 / T12 / T25 | Ported the kitchen stomp animation, fixed-target warning ring, impact sound, and brief slow to the generated cottage raid. A close grab still ends the raid. Gameplay playbook P5–P7.
- Verification | All four Godot smoke suites passed. The generated raid suite verifies windup, dodging, daze and movement speed, follow-up capture, Retry, and loot extraction on all five maps. Physical-device testing is pending.

## Godot sleep powder in generated cottages — December 13, 2026

- T08 / T16 / T26 | The generated raid starts with one charge. A close rear approach with a clear view reveals the contextual action. The human slumps, ignores clatters during the knockout, and recovers after 4.5 seconds. Gameplay playbook P5 and P6.
- Verification | All four Godot smoke suites passed. The generated raid test checks range, facing, wall and height restrictions, competing loot actions, a queued action that becomes invalid, attack cancellation, the cloud and slump, recovery, and Retry. Physical-device testing and balance are pending.

## Godot quilt in generated cottages — December 13, 2026

- T16 / T26 / T33 | The generated kitchen fits a one-use quilt above a patrol waypoint and a brass pull loop on nearby open floor. The human topples and recovers after six seconds. Sleep powder remains available. Gameplay playbook P5 and P6.
- Verification | All four Godot smoke suites passed. The generated raid suite validates placement and reachability for all five layouts and plays the drop, arrival, recovery, and Retry in both kitchen orientations. Physical-device testing and timing balance are pending.

## Godot loot sprites in generated cottages — December 13, 2026

- T09 / T16 / T28 | The generated raid now draws all five existing Sprite Rig loot assets in frames sized from their backpack footprints. Each visible pickup has its own label in the shared HUD.
- Verification | The baked PNGs matched the browser prototype's assets byte for byte. Godot imported the textures and passed all four smoke suites, including five cottage round trips, shape checks, sight-gated rendering and pickup, and Retry. The Godot backpack grid and physical-device readability are pending.

## Godot backpack in generated cottages — December 13, 2026

- T09 / T28 / T41 | Added the browser's 4×3 backpack with shape-based automatic placement and Sprite Rig images stretched to their occupied rectangles. Inspect it through the shared actions while the raid continues.
- Verification | All four Godot smoke suites passed. Tests check exact placement, duplicate prevention, an item that cannot fit, continued scout and guard movement, keyboard and controller actions, Retry, and extraction in all five cottages. The desktop capture also uses simulated touch. Manual placement, dropped-item noise, and physical-device testing are pending.

## Godot dropped loot in generated cottages — December 13, 2026

- T09 / T28 / T36 | The backpack highlights the selected object and offers a named drop action. Dropping releases its cells, brings the same sprite back at the scout, and uses the household clatter response. Gameplay playbook P5 and P6.
- Verification | All four Godot smoke suites passed. The generated test checks selection, the exact landing position, stale action handling, recollection, a human waking and investigating through a doorway, and Retry. Manual placement, sound balance, and physical-device testing are pending.

## Godot backpack rearrangement — December 13, 2026

- T09 / T28 / T41 | The shared action list can move packed loot into another valid slot. The backpack shows a preview without changing the stored position until confirmation. A move or cancellation stays quiet and the raid continues. Gameplay playbook P5 and P6.
- Verification | All four Godot smoke suites passed. Checks include overlap, grid bounds, stale confirmation, touch cancel, controller confirm, live movement, opening a column for the spoon, and Retry. Drag placement and physical-device testing are pending.

## Godot mouse and touch backpack rearrangement — December 14, 2026

- T09 / T28 / T41 | Packed loot can be dragged to another slot. The grid previews valid or blocked placement. The original slot is retained until a valid release, and a second touch can manage loot while the first moves the scout.
- Verification | All four Godot smoke suites passed. The test covers a blocked mouse drop, a valid mouse move, two-finger movement and placement, focus loss, and Retry. Dragging from world pickup actions and physical-device testing are pending.

## Godot direct pickup drag — December 14, 2026

- T09 / T28 / T36 / T41 | A loot button opens the backpack when dragged. Clicks and taps still auto-pack, and releasing over free cells packs into the previewed rectangle. An occupied release puts the item at the scout and uses the existing clatter response. The scout can move while a second finger drags.
- Verification | All four Godot smoke suites passed. The generated raid checks exact mouse and touch slots, auto-pack, a blocked release and clatter warning, quiet cancellation, and losing reach during a drag. Physical-device testing is pending.

## Godot repeat exit unloading — December 14, 2026

- T09 / T12 / T42 | **Unload pack** moves carried items into the raid's secured total, closes the cleared grid, and keeps the scout and human active. Return for more loot or choose **End raid** at the green exit after unloading. Retry and New Raid reset the deposit.
- Verification | All four Godot smoke suites passed. The generated raid test covers an unload and extraction in all five cottages, repeated deposits, distant and duplicate unloads, and secured items staying hidden on later trips. Physical-device testing is pending.

## Godot raised kitchen routes in generated cottages — December 14, 2026

- T32 / T33 | Each generated kitchen supports climbing the chair, tablecloth, and counter towel in both directions. The tabletop and counter connect across the breadboard. Floor attacks and traps stay within floor reach, and loot dropped on a raised surface stays there.
- Verification | All four Godot smoke suites passed. The generated raid test traverses the route across every layout, checks mirrored movement, verifies both breadboard seams and the counter edge, drops and recollects loot at counter height, and retries mid-climb. Physical-device testing and loot placement on the raised route are pending.

## Godot raised sugar in generated kitchens — December 14, 2026

- T09 / T16 / T32 / T33 | Moved the existing Sprite Rig sugar to one of three worktop positions from the kitchen prototype. The cottage seed selects its position. Use the raised route to take it, then unload it with the rest of the loot.
- Verification | All four Godot smoke suites passed. The generated raid suite checks same-height pickup in all five cottages, floor pickup rejection, Retry restoring the same spot, continued floor extraction, and an on-foot raised sugar trip back to the exit in 682-100. Physical-device testing is pending.

## Steam readiness — December 14, 2026

- Verified a Windows x86-64 Godot release export that launches the generated cottage raid. The packaged data contains all five layouts and their art. All four Godot smoke suites passed.
- The pause menu now freezes the raid, resumes in place, and offers a confirmed quit to desktop. Simulated keyboard, controller, and touch passed, including live pause/resume and quit cancellation. The Windows executable relaunched and the exported game data completed the confirmed quit path.
- The desktop pause menu now switches between fullscreen and the previous windowed mode for the current session. All four smoke suites passed. The exported game data retained focus and pause through both display changes and restored a 1280×800 window.
- The Windows preview now saves the display mode in the player's user data and restores it on launch. All four Godot smoke suites passed. The exported data passed fullscreen and windowed relaunches from two folders and used the windowed default for an invalid preference.
- Controller confirmation now highlights a choice when focus is empty. The controller smoke run completed movement, pickup, backpack inspection, unloading, and extraction in 682-100 with the human active. It checks that the first A press after unloading highlights End raid and leaves the raid running. All four suites passed and the packaged raid repeated the controller route.
- The desktop preview saves the selected cottage code and scout asset ID and restores both before the first raid loads. The packaged checks used actual controller menu events, relaunched from a different directory, verified a fresh raid with the saved choices, and checked fallback for stale IDs. All four Godot smoke suites passed.
- The Windows build command creates a fresh folder with the x64 executable, PCK, and Godot engine and library notices. Verified the file set, standalone launch, all five maps from the pack, and all four source smoke suites. The command leaves older builds in place.
- Added the first in-progress raid checkpoint. At the green exit after unloading, Save and quit preserves the cottage, scout, secured loot, item positions, and spent tools. Relaunch starts the human's patrol afresh. Ending the raid, being caught, retrying, or choosing New raid clears that checkpoint.
- All four source smoke suites passed. The exported game passed cancel, save, relaunch from a second directory, extraction cleanup, and invalid-save fallback. Physical-device, Steam installation, and Steam Deck checks remain pending. See the [Windows build and Steam checklist](docs/steam-release.md).
- The Windows builder now opens the exported PCK from a staging folder and checks its launch scene, cottage fixtures, patrols, and loot textures before naming the final release folder. Verified all five layouts, Windows launch from a second directory, and rejection of an intentionally incomplete pack. All four source smoke suites passed.
- The playable desktop raid routes the title-bar close and Alt+F4 to its existing quit confirmation. A native Windows close message left the standalone game running. The packaged close path offered Save and quit after unloading, and the saved raid restored on the next launch. All four source smoke suites passed.
- If a controller used during the raid disconnects, the pause menu freezes play and offers an explicit Resume. All four source smoke suites passed. The Windows pack passed simulation of active and unused controller disconnects, reconnect, and keyboard fallback. The standalone EXE launched and all five packaged cottages loaded. Physical controllers and Steam Input still need testing.
- An active desktop raid now pauses when the game window loses focus or is minimized. Restoring the window keeps the raid paused until Resume. The Windows pack passed native focus transfer and minimize checks, all four source smoke suites passed, and the standalone EXE launched from a separate folder. Steam overlay behavior remains pending.
- The cottage backpack now offers controller shortcuts for opening, canceling a placement, and closing. The existing controller extraction test uses the shortcuts, and the Windows pack verified quiet cancellation, closure, and keyboard HUD fallback. All four Godot smoke suites passed, all five cottage fixtures loaded from the Windows pack, and the standalone EXE launched. Physical controllers and Steam Input still need testing.
- The Windows game now remembers the last windowed size on normal quit and when toggling fullscreen. The standalone EXE restored 1100×660, the package handled a fullscreen relaunch and older or invalid preferences, and an oversized window fit within the usable area. All five packaged cottages loaded and all four source smoke suites passed.
- The Windows executable and its window now use the existing goggled scout art. The build checks the product name and file description before finalizing the package. Verified both icons, the `0.0.0.0` preview version, the standalone launch, all five packaged cottages, and all four Godot smoke suites.
- Save and quit now offers retry and explicit quit without saving when the checkpoint write fails. The Windows package preserved a locked checkpoint byte for byte on quit and saved updated state on retry after unlocking. The standalone EXE launched, all five packaged cottages loaded, and all four Godot smoke suites passed.
- An unusable checkpoint now pauses the fresh raid and explains why it started. Four isolated Windows profiles covered no file, a valid checkpoint, malformed content, and an unsupported version. The original unusable files stayed intact. The standalone EXE launched, all five packaged cottages loaded, and all four Godot smoke suites passed.
- The controller's left stick now selects Pause and Quit options. Simulated Windows input verified one step per tilt and kept Cancel focused on entry with the stick held. The standalone EXE launched, all five cottages loaded, and all four source smoke suites passed.
- Retry and New raid now confirm before discarding an active checkpoint. Four isolated Windows profiles verified immediate retry when no save exists, cancellation, clearing on confirmation, and continuation when a real file lock blocks clearing. The standalone EXE launched, all five cottages loaded, and all four Godot smoke suites passed.
- The desktop viewport expands to the window's aspect ratio. The Windows package rendered the full 1280×800 frame and kept HUD buttons and Pause available when resized to 800×450. The standalone EXE launched, all five packaged cottages loaded, and all four source smoke suites passed. Steam Deck hardware is still pending.
- The Windows builder now runs the generated raid suite against the staged PCK before naming the final output folder. The packaged test covered loot, unloading, and extraction, including a controller route in 682-100. All five cottages loaded and all four source suites passed. A deliberate Godot error left a separate package in staging even though its test printed a success marker.
- The Windows playtest now shows Find something to steal at the start of a fresh cottage raid. Verified the search, return, unload, and banked-loot prompts in 682-100 and 42-100 at 1280×800. The packaged raid loop passed in all five cottages, and all four source smoke suites passed. Time to first pickup, empty returns, and time to first bank remain unmeasured with first-time players.
- End raid now pauses and explains a failed checkpoint clear. Windows tests in 682-100 and 42-100 preserved the locked file and secured loot, then completed extraction after unlocking. Both profiles relaunched into fresh raids. All five packaged cottages loaded and all four source smoke suites passed.
- Retry and New raid ask before discarding unsaved loot from a live raid. The Windows package verified carried loot in 682-100, secured loot in 42-100, immediate empty retry, and the existing saved-checkpoint flow. Cancel kept the items and focus. All five packaged raid checks and all four source suites passed.
- Resume now ignores movement held when the menu closes until the mapped controls return to neutral. The Windows package reproduced the old drift and verified the fix in 682-100 and 42-100, including a fresh tilt and keyboard movement. The standalone executable launched, and all source and packaged raid checks passed.
- F11 switches display modes during play and Pause. The Windows package ignored key repeat, retained pause focus, and restored the mode and a 1100×660 window across relaunches. The standalone executable passed a native F11 check, and the source and packaged raid suites passed.
- Pause now toggles the game mix and saves the choice in `user://audio.cfg`. The Windows package passed keyboard and simulated controller input, relaunch in both states, and a visual footstep cue while muted. All five packaged raids, all four source suites, and the standalone launch passed.
- Added `tools/test-windows-launch.ps1` to check the actual Windows executable in a temporary directory with spaces and an isolated player profile. The current package opened the cottage. A missing PCK and a runnable package with the wrong entry scene were rejected. All five packaged raids and all four source smoke suites passed.
- The Windows builder now runs the standalone executable check before moving its staging folder. A correct package was finalized after all five packaged raids and startup passed. A fixture replaced the PCK after the raid checks and reached the wrong scene. The build kept its staging folder and created no final output. All four source smoke suites passed.
- The headless Windows package checks now use a temporary app data directory. A baseline run wrote Godot’s startup log to the simulated player profile. The updated builder preserved the profile’s four config files and existing log, passed all five packaged raids and standalone startup, and restored its caller’s environment after an injected verifier failure. All four source smoke suites passed.
- Capture now explains a checkpoint clear failure. A confirmed quit retries the clear and warns before offering Quit anyway. Reproduced the old silent quit with a real Windows file lock in 682-100. Verified an ordinary capture, retry after unlock, fresh relaunch, and an explicit quit with the old checkpoint intact. All five packaged raids, all four source smoke suites, and standalone startup passed.
- Retry and New raid now offer to clear an unreadable checkpoint after confirmation. Cancel keeps the file and current loot. Rendered Windows checks used a malformed checkpoint, an unsupported version, and a real file lock in 42-100 and 682-100. The cleared profiles relaunched directly. Confirmed the valid-checkpoint capture path, all five packaged raids, all four source suites, and standalone startup.
- The keyboard now wraps through the visible Pause and confirmation buttons in the same order as the controller. Verified arrow keys, Tab, Shift+Tab, save failure choices, and focus restoration while resizing the Windows game between 800×450 and 1280×800. The standalone executable, all packaged raids, and all four source smoke suites passed.
- Windows now remembers maximized mode alongside fullscreen and the normal window size. Verified ordinary relaunch, exiting fullscreen after relaunch, Restore Down to 1060×630 and relaunch in that mode, and older or invalid preference values. The standalone launch, all five packaged raids, and all four source smoke suites passed.
- The adaptive HUD now records deliberate Pause input before resuming the raid. Verified controller, keyboard, click and touch switches at 1280×800 and 800×450 in the rendered Windows package. Confirmed stick drift leaves the prior mode active and disconnecting the controller used in Pause triggers the warning after Resume. All five packaged raids, all four source smoke suites, and standalone startup passed.
- Controller input now leaves the raid paused when the desktop window is unfocused or minimized. The Windows package reproduced background Resume in the old build, then verified a frozen raid, explicit foreground Resume, and stick release and retilt at 1280×800 and 800×450. All five packaged raids, all four source suites, and standalone startup passed. Steam overlay testing remains open.
- The quit confirmation now explains how to save at the green exit and gives outcome text after escape or capture. Checked an active raid, a saved checkpoint, the eligible exit, escape, capture, and cancellation in the rendered Windows game at 1280×800 and 800×450. All five packaged raids, all four source suites, and standalone startup passed.
- Controller disconnects now have a visible notice even when Pause or Quit is already open. Verified preservation of the quit warning and Cancel focus, keyboard resume, and no stale warning in the next pause at 1280×800 and 800×450. All five packaged raids, four source suites, and standalone startup passed.
