# Rift Stalker — Build Progress & QA Log (v4 Polish)

- **Date**: 2026-12-25 (CST)
- **Target Concept**: `refs/concepts/creatures/rift_stalker_concept_v1.jpg`
- **Game Export**: `game/assets/creatures/rift_stalker/rift_stalker.glb` (9.50 MB, **11,755 tris**)
- **Review Sheet**: `game/assets/creatures/rift_stalker/renders/rift_stalker_review_sheet.png`

## Pipeline & Polish History
1. **Clean Input & HF Probe**: Removed smoke wisps/floor shadows from concept art. Probed HF ZeroGPU Spaces (Hunyuan3D-2, Hunyuan3D-2.1, TripoSG, SF3D) — all ZeroGPU quota exhausted / SF3D upstream error -> built natively in Blender 5.3.1.
2. **v1–v3 Base Sculpt**: Built seamless voxel-remeshed anatomical body, 6 digitigrade legs, dorsal chitin, segmented whip-tail, and 35-bone rig.
3. **v4 Polish Pass (Addressing Lead & Will's Feedback)**:
   - **Curved Armored Skull**: Replaced boxy plates with a long, smooth, backswept xenomorph-style curved dome with a medial vertical ridge seam, recessed eyeless orbital slits, darker crimson-charcoal maw interior, and 34 dense irregular interlocking needle fangs.
   - **Spiked Varied Chitin Carapace**: Replaced uniform dorsal tiles with varied-size, jagged, spiked overlapping chitin plates wrapping down over the shoulders and neck, with crisp beveled ash-slate edge wear and fine scale micro-bump.
   - **Reworked 6 Predator Legs**: Sculpted sinewy upper leg muscles, defined knobby elbow/knee/hock/wrist joints, slimmer tendon-like lower shafts with visible Achilles/flexor tendons, and clear digitigrade bend across all 3 pairs.
   - **Body & Ribs**: Deepened 8 visible ribcage arches per flank and latissimus/shoulder muscle separation.
   - **Dark Matte Albedo & Focused Rift Cracks**: Darkened hide and near-black obsidian chitin (matte roughness min `0.48`, mean `~0.68`), focused crisp branching violet-teal reality cracks along skull brow/cheek seams, spine crevices, joints, and tail base (`Emission Strength = 0.95 <= 1.0`).
4. **Rig & Animations**: 35-bone 6-leg skeleton (`Root`, `Pelvis`, `Spine_01/02`, `Chest`, `Neck_01/02`, `Head`, `Jaw`, `Tail_01..06`, 3 leg pairs `FL/FR`, `ML/MR`, `BL/BR`) with looping `Idle` and 6-leg tripod-gait `Prowl`.
5. **Adreno / Godot 4.8 Rules**: `tangents=True`, `doubleSided=False`, no Draco/Meshopt, roughness ≥ 0.48, emission ≤ 1.0, normal map imported with `compress/mode=2` and `compress/normal_map=1`. Headless Godot 4.8 import succeeded cleanly.

## Honest Weaknesses (for Future Pass)
- Deep flank ribs are visible in 3/4 and side views, though slightly subdued under the broad shoulder-wrap carapace in dark lighting.
- `Idle` and `Prowl` are procedural skeletal loops without foot-IK ground pinning; good for initial integration, worth an animation polish pass later.
- Procedural rift cracks are well-focused on crevices/joints/skull, though hand-painted masks could place pinpoint glow even more tightly inside specific skull and spine fissures.
