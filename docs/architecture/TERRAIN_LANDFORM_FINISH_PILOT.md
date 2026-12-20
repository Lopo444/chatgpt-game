# Generated landform finish pilot

Use `--terrain-landform-finish` on a version-5 coordinated generated
battlefield. From the actual terrain vertices this derives a 65-by-65
maximum RG8 mask for concave, sheltered soil and exposed rises. Brightness
and roughness variation lives within the existing meadow material. No
new grass type or crop soil is introduced. Tracks, water, crops, snow and
desert retain their existing material treatment.

The finishing layer uses one additional local ground texture lookup,
fades at overhead and distant views, and is not baked or bound in
Performance. Terrain triangles, collision, navigation, crops, terrain
atlas, and saves do not change. This is a presentation prototype, not an
alteration to heightfield formation.

Headless validation covered synthetic tilted planes, hollows and rises,
identical geometry/land-use/crop outputs for three on/off/Performance seed
comparisons, and six real procedural layout/route fixtures. Headless
results do not measure GPU rendering or prove visual quality.

The optional `tools/terrain_landform_render_review.gd` entry point uses
three fixed eye-level generated cameras and an ABBA order. It writes same
camera screenshots and median/p95 end-to-end frame durations. The
Windows launcher asks before opening the visible review window. Do not
promote the option to default without comparing the captures and cost.