# Phase 6A asset review

Reviewed December 17, 2026 on the secondary RTX 4070 machine. All 20 originals remain in C:\NEW MODELS. The private delivery folder C:\workspace\FieldDelivery6A includes inventory.csv with sample image dimensions, file counts, archive sizes and permission records. Archive inspection used directory listings, selected in-memory records and nested ZIP metadata. No bulk extraction. File names do not establish a license. No download entered the runtime or Git.

## Current detailed models

Blender 5.3 in background mode with automatic script execution disabled imported the existing private GLBs for inspection. Godot's existing local wrappers still supply scene scale and sockets. All 19 local GLB headers were enumerated. Base pack hashes, Phase 4 motions, both Phase 5 maps and the required building binaries passed verification. Asset registry validation also ran in the project checks.

| Asset | Geometry and materials | Engineering decision |
|---|---|---|
| Abrams | 171,806 triangles, 17 materials, hull 3.68 × 7.98 × 1.81 m, maps up to 1024² | Retain gun, turret, hull and two tread materials. Add removable side panels at close range. |
| Leopard | 180,560 triangles, 15 materials, hull 3.72 × 7.84 × 2.36 m, maps up to 1024² | Same shared controller with its own scene pivots, muzzle and tread rate. |
| Operator | 71,818 triangles, four materials, one skin and four embedded animations, maps up to 1024² | Keep the separate 24-clip Phase 4 library. Use the existing 0.69 m carbine and measured receiver center for accessory placement. |
| Other armor | Dragoon and BTR use their existing loadout profiles, seats and cargo | Keep the transport damage rules and repair budget. No new carrier geometry. |

Neither tank GLB exposes independent wheel, door or hatch nodes, skeletal animation or interior control points. Moving the existing merged parts independently would require isolating geometry, finding pivots and checking UV seams and hidden faces. The present work leaves these intact. The suspension response pitches the visual assembly together. No source re-export, collision edits or new private pack are needed.

## New candidates

| Original archive or group | Evidence and disposition |
|---|---|
| Abrams_Blend.rar and Abrams_OBJ.rar | Low BLEND plus eight texture images including metallic, normal and roughness. OBJ with approximately 15,587 triangulated faces, tower, hull, hull armor and individually named rollers. Strong candidate for a medium-distance rig once licensed. OBJ alone has no source animation or textures in its archive. |
| Bredley_Blend.rar and Bredley_OBJ.rar | Low BLEND and eight maps. Approximately 16,591 OBJ triangles with distinct roller groups. Candidate future tracked carrier. Verify origin, texture correspondence and scale before import. |
| military-tactical-suit-lowpolygameready.zip | Nested FBX with limb, skin and animation records, many maps including 4096² sample. Best new rig candidate. Requires permission, bone mapping, material reduction and movement testing. |
| realistic-soldier.zip | Nested Ukrainian_Soldier1 FBX contains limb, skin and animation labels. Sample 2048². Check rest pose and packed channels later. |
| black-squad-soldier-character.zip | FBX with eight PNGs, sample 1024². No detected limb, skin or animation labels. Avoid replacing the working operator. |
| tactical-soldier-model-textured.zip | 468,733 indexed triangles, no glTF skin or animations. Poor large-engagement fit even before licensing. |
| bolt_action_rifle_7_62_4k.blend.zip | BLEND, EXR, JPG and PNG with 4096² sample. Separate future weapon role. No drop-in match for the current carbine or pistol. |
| ammo_box, old_military_crate, wooden_military_crate | Three 4k.blend ZIPs with EXR/JPG sets. Potential supply clutter after permission and texture reduction. |
| modular_chainlink_fence, modular_factory_facade | Two 4k.blend ZIPs with 4096² PNG samples. Useful for future compounds after collision, alpha and instancing tests. |
| industrial_caged_sconce, power_box_01, steel_frame_shelves_01 | Three 4k.blend ZIPs with image sets. Reserve for a prop pass. |
| IndustrialPack2.rar | Nine FBXs and 42 PNGs, including a generator and mixer. No verified reuse terms. |
| freefactorypropssample_blender.zip | AssetsFactory v2.0 license in archive permits project use with distribution restrictions on extractable content. Fifteen workshop props. Keep out of source transfers. |
| north-atlantic-dock-realistic.zip | Cor-sys agreement in archive allows game use and modification with restrictions on standalone redistribution. Includes Mid/Low GLB and FBX pairs, Blender source and 270 PNGs. Barrel samples measure 472 and 178 triangles. Best ready-made environmental option for a future port scene. |

Only the final two entries above had clear bundled permission records in this review. Both were out of scope for military equipment. All other downloads remain excluded pending provenance. FBX record matches are preliminary indicators, not verified clip counts. A sampled texture size does not describe every map. Candidate quality was screened from metadata and geometry where available. No visual or compatibility certification is implied for unopened assets.
