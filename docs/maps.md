# PUBG Mobile map and world data

`src/shared/LevelData.luau` is the shared source for map descriptors, point of
interest markers, loot tables, vehicles, blue-zone timings, cosmetic labels,
and battle-royale world objects. The module intentionally stores data only;
world construction and simulation behavior belong in the renderer and
simulation modules described in the project architecture.

## Coordinate and scale rules

- Each map defines its approximate playable footprint in `SizeKm`.
- A point of interest uses `Position = { x, z }`, normalized from `0` to `1`.
  `(0, 0)` is the south-west corner and `(1, 1)` is the north-east corner.
- Convert a marker to world-space with `x * worldWidth` and `z * worldDepth`.
  Keep the map center at `(0.5, 0.5)`; the data does not encode Roblox studs.
- `Tier` is a coarse relative loot-density hint (`low`, `medium`, `high`), not
  a guaranteed item roll. `Tags` give the renderer and encounter logic useful
  landmark traits.
- Road and water route entries are stable route identifiers. They can be
  replaced with authored paths as detailed terrain is built.

## Included battlegrounds

| Map | Approx. footprint | Identity and notable drops |
| --- | --- | --- |
| Erangel | 8 × 8 km | Temperate island; Georgopol, School, Pochinki, and Sosnovka Military Base |
| Miramar | 8 × 8 km | Desert mesas; Los Leones, Pecado, Hacienda del Patrón, and Campo Militar |
| Sanhok | 4 × 4 km | Tropical jungle; Bootcamp, Paradise Resort, Ruins, and river crossings |
| Vikendi | 6 × 6 km | Snow island; Castle, Cosmodrome, Volnova, and Dino Park |
| Livik | 2 × 2 km | Compact mixed biome; Midstein, Blomster, Hot Springs, and Waterfall |

These are map-selection data and recognizable landmark layouts, not a claim
that terrain/building geometry has been authored at exact survey fidelity.
Additional locations can be added to a map's `PointsOfInterest` without
changing the shared shape.

## Loot, vehicles, and zones

`Loot.Categories` groups familiar weapon, ammunition, armor, medical,
attachment, and throwable names. A future roll should apply the relevant map
POI's tier multiplier to the base `RarityWeights`, then select a concrete item
from the matching category. Supply-crate contents are intentionally represented
as category hints, so exact crate inventories can be supplied by a game mode.

Vehicle entries include stable IDs, seat counts, terrain classes, health, and
relative speed values. `Maps`, when present, restricts a vehicle to those map
IDs. Values are gameplay tuning units and should be scaled by the simulation.

`Zone.Phases` list each circle's wait time, shrink time, and final radius as a
fraction of the map's half-width. `DamagePerSecond` is indexed by phase. Zone
center selection and the actual circle interpolation are simulation behavior,
not stored in this module.

## Object and cosmetic catalogs

`BattleRoyaleObjects` describes recognizable match objects and their gameplay
roles. `Cosmetics` provides generic outfit, headwear, backpack, and weapon
finish labels for presentation. These labels are catalog placeholders; they do
not include third-party textures or asset IDs.
