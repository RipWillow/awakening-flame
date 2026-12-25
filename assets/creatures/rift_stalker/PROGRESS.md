# Rift Stalker — Build Progress & QA Log

- **Date**: 2026-12-25 (CST)
- **Target Concept**: `refs/concepts/creatures/rift_stalker_concept_v1.jpg`
- **Game Export**: `game/assets/creatures/rift_stalker/rift_stalker.glb` (8.47 MB)
- **Review Sheet**: `game/assets/creatures/rift_stalker/renders/rift_stalker_review_sheet.png`

## Method
1. Cleaned `rift_stalker_concept_v1.jpg` to remove smoke wisps and studio shadows (`hero_assets/rift_stalker/clean_input_rift_stalker.png`).
2. Probed Hugging Face ZeroGPU Spaces (`tencent/Hunyuan3D-2`, `tencent/Hunyuan3D-2.1`, `VAST-AI/TripoSG`, `stabilityai/stable-fast-3d`). All ZeroGPU Spaces had exhausted daily quota and SF3D errored upstream.
3. Built the creature directly in Blender 5.3.1 using an anatomical multi-stage sculpt pipeline (NOT stacked primitives):
   - v1: Metaball base -> identified beaded thin limbs; scrapped limb metaballs.
   - v2: Continuous anatomical lofted `bmesh` muscle volumes (deep barrel chest, gaunt tucked waist with sculpted rib arches, muscular hindquarters, elongated eyeless skull, solid open lower jaw, 6 separate digitigrade legs with 4-toed paws, whip-tail core) + Voxel Remesh (`0.013 m`) + organic sinew displacement.
   - v3: Raised overlapping jagged dorsal/skull/lateral chitin carapace plates and segmented tail rings so armor stands proud of the hide, widened jaw snarl, lengthened recurved fangs and hooked black talons.
   - Finalization: Decimated body to ~4.5k tris while keeping crisp chitin/talons/teeth (~6.1k tris) for **10,674 tris** total, Smart UV unwrapped, baked 2048×2048 Cycles High-to-Low Albedo, Tangent Normal, Roughness, AO (packed into ORM), and violet-teal Emissive reality-crack maps, graded to match concept dark charcoal/obsidian values, and thinned emissive veins.
4. Rigged with a 35-bone 6-leg armature (`Root`, `Pelvis`, `Spine_01/02`, `Chest`, `Neck_01/02`, `Head`, `Jaw`, `Tail_01..06`, and 3 leg pairs `FL/FR`, `ML/MR`, `BL/BR`) with looping `Idle` and 6-leg tripod-gait `Prowl` animations.
5. Verified Adreno/GLES3 rules: `tangents=True`, `doubleSided=False`, no Draco/Meshopt, roughness min `0.48` / mean `0.67`, emission strength `0.98 <= 1.0`, single draw-call PBR material.
6. Imported cleanly with Godot 4.8 headless.

## Honest Weaknesses (for Future Polish Pass)
- Ribcage flutes on the gaunt flanks are subtle in dark lighting; a deeper hand-sculpted rib relief pass could push the starved-predator read even further.
- Middle leg pair uses a 3-bone chain with straighter stance than the concept's slightly crouched mid-limb bend.
- Top-view camera still clips the very tip of the nose slightly in the review sheet, though all 6 legs, dorsal carapace, and tail are clearly visible.
- Violet-teal rift cracks are procedurally Voronoi-driven rather than hand-painted strictly inside plate seams, so a few thin veins cross flat plate surfaces.
- `Prowl` and `Idle` are clean procedural loops (no foot-IK locking yet); fine for initial in-game testing, worth an animation polish pass later.
