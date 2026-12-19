# Campaign Earth

The main scene uses StrategicMapView in Earth mode on new games and loads. Drag to pan, scroll to zoom at the pointer, click to inspect. Selecting a configured country calls the existing select_country command, which changes the controlled economy. Other features only change presentation. The player-facing selector now changes overlays on this projection. Older map-mode methods remain for compatibility. The separate globe scene is a visual experiment.

## Strategic command interface

Before a campaign, search the playable list by name or country code, or click land on the political map. The preview reads the scenario definitions. Begin campaign passes the chosen country to GameManager.start_new_game. Continue and Load game use the existing save slots. The scenario supports the United States, United Kingdom and France. Other countries are geographic previews.

During play, Country opens the controlled nation's report. Its region buttons move the camera to an interior point verified against the atlas and subdivision index. Click land, a city or an output label to inspect a region. Expand or collapse report sections with their headers. Economy and Forces always manage the controlled country. Selecting another playable country on the live map still switches control.

Use Tab or the floating lower-left dock to switch overlays without moving the camera. World resets the view. Gold rings mark campaign capitals. Names are culled around markers at world scale. Zoom in for more city names, administrative boundaries and road cells. The 30 city points come from major_cities.json. There are no surveyed urban footprints, comprehensive capital designations, regional population totals or government profiles in these sources.

Economy counts plants. Resources aggregates recorded iron ore, coal, oil and food output in goods per simulation hour across six reporting regions. Rates start at zero until the simulation ticks. The pins represent regions and convey neither deposit sizes nor facility locations. The report reads live plant output, allocated workers, occupation and formation positions. Regions without economic records retain geographic inspection.

Run tests/command_ui_test.gd with Godot 4.4.1 for the picker, campaign, marker and save round trip. A graphical run also writes five command_*.png views and reduced previews to tools/reports.

### Compact UI and visual iteration

The country button opens the national report. The lower-left dock folds with its arrow or active layer button. Hover for layer legends. The menu opens the existing pause screen, with shortcuts under Settings → Controls. Change Strategic UI scale in either settings screen. The default is 85%, with 75%, 100%, 115% and 125% also available. Narrow layouts retain tooltips as captions collapse.

- Edit src/ui/command_style.gd for the Godot Theme, palette, type sizes, spacing, icon paths, command dimensions and scale presets. The nav and card helpers use the CommandButton and CommandCard variations.
- Edit src/ui/command_bar.gd for command grouping and responsive captions, and src/ui/map_dock.gd for layer controls and legends. MainUI binds actions to the campaign.
- MainUI.set_ui_scale stores display/strategic_scale in user://display.cfg. The session menu shares this setting. MainUI scales controls separately from Earth and caps larger management windows to fit the display. The map keeps its canvas, projection and input transform.
- Run res://scenes/command_preview.tscn to preview both components and a sample card without a campaign or saved preferences. For the live layout test, run tests/command_ui_test.gd with -- --compact using an isolated user data directory. The graphical test writes command_compact.png under tools/reports.

## Phase 2H imagery

NASA Earth Observatory Blue Marble Next Generation, February 2004 with topography. Credit NASA. Local source world.topo.200402.3x21600x10800_geo.tif, geographic extent -180..180 and -90..90. NASA imagery use guidelines apply. Retain attribution, avoid endorsement and verify source-specific rights before distribution. No NASA marks are included. The supplied Natural Earth physical directory was inspected. No new DEM or duplicate physical dataset was imported.

Build with GDAL 3.13.3 from the checkout, supplying the local TIFF as input.

```powershell
gdal_translate -of JPEG -outsize 5400 2700 -r average -co QUALITY=90 --config GDAL_PAM_ENABLED NO $source assets/world/blue_marble.jpg
```

The 1.84 MB JPEG is a global color layer. The full TIFF is never loaded at runtime. Shader coordinates use the Earth camera and control size. High zoom exposes limited photographic detail. Political picking still uses the higher-resolution ID atlas. The road overlay reuses 120-cell route tiles in a separate 48-texture cache. These are simulation cells, not surveyed road centerlines. Economic labels use reporting-region bounds, not plant coordinates.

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

StrategicMapView.location is a selection snapshot. longitude, latitude and adm0 identify the inspected feature. region_id is empty outside the campaign. Optional territory_id identifies a Natural Earth Admin-1 polygon. set_campaign_location accepts a campaign point before adding the tactical scene to the tree. Its caller must verify control and membership before issuing orders. Coordinates and region identity are passed through without inventing measured climate or elevation. The generator still uses procedural terrain.

GameState formations store coordinates and stable geographic IDs. GeographicProjection.distance_km supplies spherical distance estimates, not navigability, travel time or supply access. Test crossing the antimeridian. Never use the projected screen for movement costs.

## Validation

Run the foundation suite. For rendered capture and 100 pan/zoom frame intervals use Godot 4.4.1 with --path . --disable-vsync --script res://tests/earth_test.gd after the suite creates tools/reports. earth.png captures the actual main UI. Frame intervals include rendering submission, not GPU completion. Texture memory is engine-wide. The tile benchmark includes inflation and texture creation.

Higher resolution candidates are Copernicus DEM GLO-90 for regional relief and GLO-30 for selected battle areas, subject to the product license and attribution. Surface height includes buildings and vegetation. Sample coarser terrain for global presentation. Stream selected high-resolution windows with provenance. Keep independently licensed infrastructure layers separate.

## Admin-1 and campaign operations

Natural Earth public-domain v5.1.2 Admin-1 states and provinces with lakes, 1:10 million. Rebuild with Node 22+ at repository root.

```powershell
curl.exe -fsSL https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.2/geojson/ne_10m_admin_1_states_provinces_lakes.geojson -o .godot/admin-lakes.json
node tools/build_admin.mjs .godot/admin-lakes.json
```

Include assets/world/admin.json and admin.bin together in exports. The builder preserves all polygon rings as little-endian float32 lon/lat pairs with uint32 counts. A 2-degree grid indexes polygon spans, independent of the political texture resolution. Queries respect holes and cache 96 recently decoded polygons. Earth displays outlines at 64 pixels per degree. The six existing campaign IDs use their ISO aliases, remaining IDs use adm1_code from this pinned release. Future data upgrades must migrate changed identifiers. Only six subdivisions currently track controller changes.

Formations cycles line, mobile, then clear. Click friendly land to deploy. Select a marker and right-click friendly land to order movement. Resume the clock for progress. The campaign still treats country selection as switching control. Each country has two finite template groups. Endpoints require matching Admin-1 parent and any explicit campaign controller. For current movement rules and save format 5 see ROUTING.md. The formation_location query returns an empty dictionary on unmapped water. The tactical location handoff does not transfer equipment or casualties.

Legacy save format 4 stores GameState.formations, including personnel, equipment, geographic origin and target, and strategic departure and arrival timestamps. Reference IDs are derived. The clock determines progress even without a visible map. Arrivals settle on the first fixed step at or after their timestamp. Loading formats 1 through 3 initializes reserves because legacy formation refs were placeholders without movement state. Keep a backup before overwriting old slots. Current templates and the pinned geography are dependencies of save validation.

tests/operations_test.gd runs the campaign interaction, migration, persistence, ownership and tactical handoff checks. A graphical run with --disable-vsync also samples 80 regional pan frames and saves tools/reports/operations.png.
