# Campaign Earth

The main scene uses StrategicMapView in Earth mode on new games and loads. Drag to pan, scroll to zoom at the pointer, click to inspect. Selecting a configured country calls the existing select_country command, which changes the controlled economy. Other features only change presentation. Regional markers and the six-subdivision view remain available. The separate globe scene is a visual experiment.

## Reproducible data build

Natural Earth Admin 0 Countries with boundary lakes, 1:10 million, release v5.1.2, public domain. This is a map scale, not ten-meter precision. De facto borders and country-like entities follow the source and do not imply recognition.

- https://www.naturalearthdata.com/about/terms-of-use/
- https://www.naturalearthdata.com/downloads/10m-cultural-vectors/10m-admin-0-countries/

From repository root with Node 22 or newer, after Godot initialization:

```powershell
curl.exe -fsSL https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.2/geojson/ne_10m_admin_0_countries_lakes.geojson -o .godot/earth.json
node tools/build_earth.mjs .godot/earth.json
```

The builder verifies the source SHA-256. Ship assets/world/earth.json and earth.bin together. Include both non-resource file types in future export presets. The raw download is unnecessary at runtime. A full build needs over 1 GiB of temporary RAM. Tile codes are local to the build and must never enter saves.

## Runtime contract

North-up equirectangular WGS84 degrees, east positive, latitude second. Wrap longitude at 180 degrees. Six world widths double from 1024 to 32768. Each tile stores 256 square little-endian 16-bit IDs with a one-pixel border. A bounded 64-entry least-recently-used cache holds decoded bytes and RG8 textures. Missing spans mean water. Tile reads and inflation are synchronous. The shader uses a two-row palette for fill and outlines. WorldSimulation supplies campaign ownership and controller colors. No render tile is authoritative.

Point queries always use the finest grid, about 1.22 km per pixel at the equator. Five records missed by rasterization use original polygon tests. Tiny islands may be invisible. Lower zoom artwork can disagree with fine picking near borders. Use vector boundaries for future authoritative contested-territory decisions.

StrategicMapView.location is a selection snapshot. longitude, latitude and adm0 identify the inspected feature. region_id is empty outside the campaign. Optional territory_id identifies a supported Admin-1 polygon. set_campaign_location accepts a campaign point before adding the tactical scene to the tree. Its caller must verify control and membership before issuing orders. Coordinates and region identity are passed through without inventing measured climate or elevation. The generator still uses procedural terrain.

For future movement, store coordinates and stable IDs on GameState formations. GeographicProjection.distance_km supplies spherical distance estimates, not navigability, travel time or supply access. Test crossing the antimeridian. Never use the projected screen for movement costs.

## Validation

Run the foundation suite. For rendered capture and 100 pan/zoom frame intervals use Godot 4.4.1 with --path . --disable-vsync --script res://tests/earth_test.gd after the suite creates tools/reports. earth.png captures the actual main UI. Frame intervals include rendering submission, not GPU completion. Texture memory is engine-wide. The tile benchmark includes inflation and texture creation.

Higher resolution candidates are Copernicus DEM GLO-90 for regional relief and GLO-30 for selected battle areas, subject to the product license and attribution. Surface height includes buildings and vegetation. Sample coarser terrain for global presentation. Stream selected high-resolution windows with provenance. Keep independently licensed infrastructure layers separate.
