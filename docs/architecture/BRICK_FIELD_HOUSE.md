# Portable estate brick field house

The existing standalone `field_house` and ordinary temperate `small_building` prefabs share this art. The facade and roof take cues from restrained rural estate cottages without reproducing a specific building: two-storey brick construction, simple slate, recessed painted sashes, stone sills, shallow supported door hoods and a flashed brick chimney. The gables physically fill the dark opening below the old roof. The existing generic collider means the doors remain visibly closed.

Only the GLB references in the two prefabs change. Entrance, opening and cover marker offsets, reference scale, visual bounds, original foundation, collision, garrison behaviour and procedural decisions are unchanged. The authored mesh intentionally does not use the old `Masonry` mesh name, so private scan overrides do not replace the authored portable atlas. Existing facade damage preserves that atlas through its normal shared shader path.

- Editable source: `assets/source/blender/buildings/bld_brick_field_house_v01.blend`.
- Runtime asset: `assets/models/buildings/bld_brick_field_house_v01.glb`.
- Rebuild: `blender -b --factory-startup --threads 2 --python-exit-code 1 --python tools/build_brick_field_house.py -- <repo> <preview-dir> final`. Use `baseline` or `candidate` for review without editing assets.
- Verify: import headlessly, then use `godot --headless --path . --script res://tests/brick_field_house_test.gd`. It verifies dimensions, both sets of original sockets, real recess/gable geometry, mipmaps and actual generated fixtures. Matched review images are CPU Blender previews, not live Godot captures.

The checked-in 512px source swatches are reduced diffuse artwork from [Mixed Brick Wall](https://polyhaven.com/a/mixed_brick_wall) by Dimitrios Savva and [Grey Roof Tiles 02](https://polyhaven.com/a/grey_roof_tiles_02) by Rob Tuytel, both Poly Haven [CC0](https://creativecommons.org/publicdomain/zero/1.0/). The complete authored mesh has 2,280 triangles versus 1,896 in the old fixture, with one shared opaque material and one packed mipmapped 1024px atlas. No downloads, private asset directories, or source maps are needed to load the game.
