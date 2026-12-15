# Signal Catalog

| Signal | Producer | Consumer | Payload |
|---|---|---|---|
| `unit_destroyed` | TacticalUnit | Battle controller | unit reference |
| `battle_decided` | Objective manager | Battle controller | winner team ID |
| `country_selected` | Earth globe | Strategic controller | country ID/name |
| `geographic_point_selected` | Earth globe | Strategic controller | latitude/longitude |

New signals must be documented here and use stable payloads or contract objects.
