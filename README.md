# Awakening of the Flame - Book I (M1 playable greybox)

Godot 4.8, **Compatibility renderer** (WebGL 2), single-threaded web export.
Design plan: ../DESIGN.md. Story source for Chapter 1: ../source/book1-full.txt.

## Run it

| What | Command (from this folder) |
|---|---|
| Open in the editor | `godot -e --path .` |
| Play on desktop | `godot --path .` |
| Re-import assets (headless) | `godot --headless --path . --import` |
| Automated smoke test (headless, ~1 min) | `godot --headless --path . -- --smoke` (exit code 0 = pass) |
| Web export | `godot --headless --path . --export-release "Web" export/web/index.html` |
| Try the web build locally | `cd export/web && python3 -m http.server 8000`, then open http://localhost:8000 |

The web build needs no special headers (threads are off), so GitHub Pages works as-is.
Download size right now: about 9.6 MB gzipped (engine wasm) + 0.25 MB (game pack).

The smoke test plays Chapter 1 from start to finish (stone circle, Wyrmling fight, branch pickup,
wet-branch puzzle, Sentinel fight, meeting Will and Elira), checks the chapter change, autosave,
party carry-over, a death and a respawn. It deletes save slot 1 when it finishes.

## Controls

| Action | Desktop | Phone (landscape) | Gamepad |
|---|---|---|---|
| Move | WASD / arrow keys | Left thumb: the MOVE ring bottom-left, or a floating stick anywhere on the left ~45% | Left stick |
| Camera | Mouse (click the game once to capture the pointer) | Drag on the right side | Right stick |
| Attack (3-hit combo, tap again to chain) | Left click / J | ATK | X |
| Jump (hold for a higher jump; coyote time + jump buffer) | Space | JUMP (left of ATK) | A |
| Fire-cast (bolt, builds Heat; overheating locks it briefly) | Q | FIRE | Y |
| Dodge (brief invulnerability, costs Stamina) | Shift / C | DODGE | B |
| Interact / revive a downed ally | F / E | USE | RB |
| Lock on / unlock (nearest enemy in view) | Tab / middle mouse | LOCK | R3 (click right stick) |
| Switch locked target | Mouse wheel / R | SWITCH, or a quick sideways flick on the right side while locked | Flick the right stick left/right |
| Advance dialogue | Click, F, Enter, Space | Tap anywhere | A / X |
| Pause (Resume / Save / Settings / Quit to title) | Esc / P | II (top centre) | Start |

Lock-on: the camera swings behind Gabriel to frame him and the target, he faces the target while strafing, melee
lunges to it and fire bolts aim at it. The lock drops when the target dies or is more than 30 m away, then picks the
next enemy within 16 m if there is one. An orange ring and arrow mark the locked target.

Settings (pause menu): look sensitivity (mouse, touch and right stick), invert look up/down, graphics High/Low
(Low turns off shadows and glow and renders 3D at 75%). Settings are stored separately from game saves (slot 8).

Touch test (headless, ~30 s): `godot --headless --path . -- --touchtest` injects real touch events: both sticks,
multi-touch move + look + ATK, JUMP, climbing the hidden-shard ledge, LOCK / SWITCH / flick and lock auto-drop.

Touch controls appear automatically on phones and tablets, or the first time the screen is touched.
Pressing a physical key switches back to desktop controls.

## What is in M1

- **Player controller** (`actors/player.gd`): camera-relative movement, 3-hit melee combo with a small lunge and soft
  auto-target, fire-cast projectile with aim assist toward the camera direction, dodge with i-frames, Stamina, Heat,
  interact prompts, slow HP regen out of combat. Death shows a message and respawns at the last checkpoint.
- **Camera** (`actors/camera_rig.gd`): yaw/pitch rig on a SpringArm3D that collides with world geometry. Mouse or touch-drag look,
  hit shake, and it turns toward whoever is speaking during dialogue.
- **Companions** (`actors/companion.gd`): follow in formation, choose targets, and fight by role. Will is the tank
  (melee, Aether Gauntlet stun every 3rd hit), Elira the caster (Bluefire bolts at range), Aeryn the healer (heals Gabriel
  under 60% HP, light bolts). At 0 HP they are downed rather than killed: revive them with USE, or they get up after 12 s.
  They bark short lines in combat.
- **Enemies** (`actors/enemies/`):
  - **Ley Wyrmling**: fast and skittish. It circles, flashes as it winds up, darts in to bite, then retreats. It scatters when hit.
  - **Voltstalker Sentinel**: tall construct that alternates between two phases. While SOLID it can be damaged, telegraphs an
    Arc Slam (AoE) when you are close, and charges an arc bolt when you are far. While PHASED it is translucent and immune
    (hits show "PHASED") and drifts around to flank. The lesson is to strike when it is solid.
- **HP / damage / HUD**: health, stamina and heat bars, party health bars, objective text, an objective beacon (orange light
  column), floating damage numbers, captions, toasts, chapter title cards, a death overlay and a pause menu.
- **Dialogue** (`autoload/dialogue_runner.gd` + `data/dialogue/*.json`): data-driven conversations. Each line
  has a speaker, a kind (say / thought / whisper / narration) and text, with an optional set_flag. Lines type out like a
  typewriter. Gameplay and enemies pause while a conversation is open. Usage: `await Dialogue.play("id")`.
- **Chapter loading** (`autoload/scene_router.gd` + `data/chapters.json`): fade, title card, scene change.
  Every chapter extends `chapters/chapter_base.gd`, which provides the environment, primitives, props, triggers,
  interactables, checkpoints, autosave, companions, enemies, encounters and the objective beacon.
- **Save / load** (`autoload/save_manager.gd`): JSON saves. On the web they go to `window.localStorage` through
  JavaScriptBridge; on desktop they fall back to `user://save_<slot>.json`. The game autosaves at checkpoints and at the
  end of a chapter, and you can save manually from the pause menu. The title screen has Continue, New Game and Chapter select.
- **Chapter 1, "Echoes in the Ash"** (`chapters/ch1/`), all dialogue from the manuscript:
  1. Wake in the Ashen Wilds: glowing-bark trees, two moons, six-legged critters, fog.
  2. Find the stream (relic memory).
  3. The dragon stone circle: four statues and the empty, cracked, scorched fifth pedestal with embers.
     The whisper says "The flame remembers." The pedestal can be examined.
  4. Ley lines glowing in the earth, then a **Ley Wyrmling pack** (an added encounter).
  5. The **Class Three ley surge**: Aeryn is caged in pulsing blue fields. The surge cycles between spike and lull.
     Take the waterlogged branch from the stream bank and ram it into the main crystal **during a lull**; doing it during
     a spike zaps you. The cage collapses and you get the full Aeryn conversation. She heals you and joins.
  6. The conduit path (pylons and live cables), with Aeryn's "power lines" talk.
  7. A **Voltstalker Sentinel and two Wyrmlings** (an added encounter).
  8. **Will and Elira** on the path, with the full section 3 conversation. Both join.
  9. Head for Kappa-9, which loads Chapter 2.
- **Chapter 2** is a **stub** that proves chapter loading and party carry-over. It is also a combat test range: the ley node
  spawns a wave, and the waystone returns to the title screen.

Dialogue lines tagged `"source": "bridge"` in `data/dialogue/ch1.json` are short connective lines written for the added
fights and the puzzle hints; the manuscript has no fights in Chapter 1. Everything else is manuscript text, with Gabriel's
inner monologue lightly adapted to first person.

## Swapping in the .glb characters

Each character's look lives in **`data/characters.json`**, and every Actor builds a **`CharacterVisual`** child
(`actors/character_visual.gd`). That child is the only swap point; no gameplay code changes.

1. Copy the exported model into the project, for example
   `/workspace/awakening-game/characters/gabriel/gabriel.glb` -> `game/assets/characters/gabriel/gabriel.glb`
   (keep textures next to it if they are external).
2. In `data/characters.json`, set `"model": "res://assets/characters/gabriel/gabriel.glb"` for that character.
3. Adjust if needed:
   - `"scale"`: the model should be about the `height` value in metres. Gameplay uses `height` and `radius`
     for the collision capsule.
   - `"yaw_offset"`: the game's forward is -Z. glTF characters usually face +Z, so the default is `180`. Use `0` if the
     model faces -Z.
   - `"anims"`: maps logical states to clip names, default `{"idle":"Idle","run":"Run","attack":"Attack","cast":"Attack","dodge":"Run","death":""}`.
     The first AnimationPlayer found inside the glb is used. Names match exactly first, then by case-insensitive suffix,
     so "Armature|Run" works. Missing clips are ignored.
4. Re-import (`godot --headless --path . --import`) and re-export.

If a model path is wrong, the game logs a warning and falls back to the placeholder, so it never breaks.
On placeholders the AnimationPlayer hook does nothing, and a small procedural weapon swing and run bob stand in.
Hit flash and the Sentinel's phase transparency currently only affect placeholders; for glb models they still need a
material or shader hook.

## Layout

```
project.godot / export_presets.cfg     Compatibility renderer, Web preset -> export/web/index.html
autoload/   GameState, SaveManager, Dialogue, UI, SceneRouter
actors/     actor, player, camera_rig, companion, character_visual (art swap point), combat, projectile
actors/enemies/  enemy_base, ley_wyrmling, voltstalker_sentinel
chapters/   chapter_base + ch1 (Echoes in the Ash) + ch2 (stub)
data/       characters.json, chapters.json, dialogue/*.json
shaders/    sky with twin moons and stars, ash ground with ley veins, glowing bark
ui/         dialogue box, touch controls
world/      interactable, critter
assets/kenney/nature/   CC0 Kenney Nature Kit props (License.txt inside)
tools/smoke_test.gd     headless playthrough test
```

## Known gaps (M1)

- **It has not been looked at on a real screen yet.** The box has no GPU, and running a render was off-limits while the
  character jobs use the CPU. Scripts, the full Chapter 1 flow and the web export are verified headless (smoke test passes,
  no script errors). Lighting, fog levels, prop scale, shader looks, touch layout and frame rate still need a first look in a
  desktop browser and on a phone. The three shaders are simple, but only a real GPU run proves they compile on WebGL 2.
- Characters are greybox placeholders: a capsule with a head, a facing band and an accent prop for heroes; primitive
  builds for the Wyrmling and the Sentinel. The art direction calls for realistic models, which drop in through
  `characters.json` as described above.
- Gabriel can fire-cast from the start for M1 testing. Per DESIGN.md, fire unlocks in Chapter 4; flip
  `abilities.fire` in `autoload/game_state.gd` when the story pass lands.
- Not built yet: heavy or charged attack, guard/parry, companion orders, the Control meter, weak-point "engineer
  sight", hit-stop, audio of any kind, settings beyond sensitivity / invert / graphics (button size, left-handed layout), difficulty, 3 save slots
  (slot 1 only), codex, and the prologue.
- Companions steer directly, with a stuck-nudge and teleport catch-up, rather than using a baked NavigationMesh. They can
  briefly snag on rocks.
- Chapter 1 terrain is still mostly flat: eight gentle walkable mounds (up to 0.9 m) add some height variation, plus
  optional jump spots off the path (logs, boulders and a stepped ledge west of the path near z -26 with a hidden Ember
  Shard). No real heightmap yet. Companions hop low obstacles and catch up if Gabriel climbs somewhere they can't reach.
- Jump has no animation clip yet: a squash/stretch plus a slowed run pose stands in until the models get a Jump clip.
- Enemies reset to their spawn points with full HP when the player respawns. An encounter in progress at save time
  restarts when the game is continued.
- Chapter 2 is a stub test range.
- Kenney props are stylized low-poly and are placeholders for the art pass.
