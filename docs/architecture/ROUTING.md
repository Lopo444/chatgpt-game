# Campaign routing and supply

## Play and authority

Choose Formations on Earth, deploy on friendly land, then right-click a destination. Shift-right-click halts the selected moving formation at its current position if the vector lookup confirms friendly land. Issue a new order after stopping. Resume time to move. Movement is domestic only. A control change invalidating the remaining route triggers a stop attempt.

GameManager validates orders and queries WorldSimulation. GameState owns formations. Position and stock queries interpolate the scheduled path in strategic seconds. A fixed step settles arrivals. Map presentation draws remaining waypoints and displays remaining minutes, supply and readiness. An idle group recovers automatically, with faster stock recovery in road cells. Low readiness slows the next trip. Orders exceeding current resources fail. This is aggregate game balance, without an economic debit or a depot network.

GameManager.contact_started emits a candidate on entry into a 12 km game radius for different owners. Candidates have no automatic gameplay consequence. contacts() checks pairs after each processed clock batch. It does not resolve hostility, test continuous intersections or create battles. Reload resets event deduplication. The test uses synthetic opponents because the current campaign has no invasion rules.

## Data build

Use the existing lake-clipped Admin-1 archive and Natural Earth 1:10m v5.1.2 public-domain layers. Terms at https://www.naturalearthdata.com/about/terms-of-use/. No runtime network or npm dependencies. From project root with Node 22+ after Godot initialization:

```powershell
foreach ($layer in 'roads','rivers_lake_centerlines','geography_regions_elevation_points') {
    curl.exe -fsSL "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.2/geojson/ne_10m_$layer.geojson" -o ".godot/$layer.json"
}
node tools/build_routes.mjs
```

The builder checks SHA-256 inputs. Include assets/world/routes.bin and routes.json in exports. A 0.05-degree grid uses a 13-bit region index and road, river and summit flags. Empty cells are blocked. Road cells lower travel cost, river cells raise cost less when a road coincides, and sampled summits above or equal to 3000 m block cells without roads. Crossings are inferred. Narrow straits and land strips may disappear. Summit points do not model ranges or slopes. Refine these rules with a DEM and transport graph before adding international access.

LandRoutes inflates at most 64 cached 120-square tiles. AStarGrid2D uses progressively larger rectangular windows capped at 550000 cells, no diagonal corner cutting, and latitude-adjusted horizontal distance. A long detour outside the search budget can fail. Distances for timing are spherical. No path cache or background worker. Profile large windows before raising limits.

## Save format 5

Each route entry stores longitude, latitude, cumulative seconds and cumulative supply spent. Idle stock uses a rest timestamp. No screen coordinates or texture IDs are persisted. Version 4 active orders are replanned at load from an approximate interpolated point when friendly, otherwise their origin. Invalid routes remain stationary. Arrival times may change. Versions 1 to 3 still initialize reserves. Back up older saves before overwriting.

## Regression and profiling

Run pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath <executable>. See tools/reports/routes_test.log for regional routing, concurrent orders, save/load and arrival-loop measurements. The 1000-record test measures arrival checks only. Run tests/operations_test.gd with a graphical Godot build and --disable-vsync for rendered regional pan timings.
