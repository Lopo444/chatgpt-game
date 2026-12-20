# Core settlement generation v7

New normal generated battles now grow one of four regional settlement
patterns: crossroads commons, paired hamlets, lane village, or market
blocks. The new pass retains the original through-road graph and adds
local residential links only at existing junctions; on the smallest maps
it keeps the old road footprint. Cluster centers, lane orientation, and lot
sizes use separate per-battle randomness; normal replays do not need flags.

A candidate village keeps naturally clear shared greens away from roads
and water, checks house footprints and approach setbacks against those
greens, and uses the region's existing grass on every green. Core plots
get first claim, then suitable older farm frontage fills the remaining
land. The actual building-placement clearance and terrain grade checks
remain authoritative. The crop family, grass family, oldest road edges,
and strategic relationships are unchanged. Geographic imports continue
to bypass the procedural planner.

The existing snapshot district-version field pins the prior algorithm.
V0-v6 saves, and exact old building diagnostics, do not gain new streets
or move their saved lots. V7 is understood by both snapshot validators.

The regular test suite covers all four patterns across five seeds, exact
v7 replay of road, lot, common and vertex positions, historical v6, crops,
commons, road connectivity, and infantry/vehicle routes. In the four
larger cases, accepted site counts rose 30 to 32, 88 to 103, 120 to 140,
and 31 to 33. The smallest field retained its three existing lots.