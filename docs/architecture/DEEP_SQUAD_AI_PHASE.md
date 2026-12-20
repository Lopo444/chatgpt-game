# Deep squad AI phase

## What the reference research changed

English Steam reviews were sampled through Valve’s public [IUserReviewsService](https://partner.steamgames.com/doc/webapi/IUserReviewsService): up to 25 helpful positive and 25 helpful negative reviews per title, published in the prior 365 days. The result was 189 reviews (39 Regiments and 50 each for Steel Division 2, Company of Heroes 3, and WARNO). This is a deliberately ranked and sentiment-balanced sample, not a popularity estimate or proof of universal behavior.

| Observation | MERIDIAN engineering criterion |
| --- | --- |
| A [Regiments player](https://steamcommunity.com/profiles/76561198071090610/recommended/1109680/) liked less micromanagement; [another](https://steamcommunity.com/profiles/76561198024721672/recommended/1109680/) found some individual responses too vague. | Squad autonomy acts on its own, but failed routes, human orders, and successful existing movement are distinct. |
| A [Company of Heroes 3 player](https://steamcommunity.com/profiles/76561198034453741/recommended/1677280/) described having to supervise actions that they expected the unit to handle. | A failed automatic goal can retire and adopt a reachable substitute without another click. |
| A [Steel Division 2 player](https://steamcommunity.com/profiles/76561198049106193/recommended/919640/) valued pausing to issue commands; a [WARNO player](https://steamcommunity.com/profiles/76561198040961130/recommended/1611600/) praised readable controls. | Keep pause and player ownership exact rather than making autonomous logic run ahead. |

[Jeff Orkin’s game AI postmortem](https://gdcvault.com/play/1013459/Three-States-and-a-Plan) motivates keeping a small reasoned memory when a plan fails. MERIDIAN does not adopt the whole planner; it records only validated automatic goal failures. [David Silver’s Cooperative Pathfinding paper](https://cdn.aaai.org/ojs/18726/18726-52-22369-1-10-20210928.pdf) motivates bounded work and measuring arrival/retries, not just path length. MERIDIAN does not implement space-time A* here. It keeps the existing grid and proves disconnections only when safe.

## Architecture and safeguards

1. **Authority and provenance:** only a real failure on an actual autonomous squad goal becomes evidence. Verified failures retire the parked obsolete retry, not a successful active route, any authored movement, or an escort. A substitute is held briefly to avoid bouncing. The goal selector itself launches no A* queries.
2. **Connectivity and time:** unit and squad decision timers store remaining simulation time. Restoration applies authored map damage first, clears derived path proofs, then attaches saved evidence to the restored topology. True live topology changes can reconsider blocked goals; cost-only refreshes cannot create a connectivity proof.
3. **Bounded native work:** busy fields slice route decisions even on smaller maps with very large rosters. Each slice admits up to 12 fresh autonomous route searches and separately at most 8 recovery requests. Manual and escort requests are not throttled by those AI limits. Small component verification is bounded per revision and per slice. This controls query bursts, not total rendering performance.
4. **Independent review:** GPT-6.3 Astra Ultra via the local Codex CLI reviewed source and proposed validation of movement-grid identity, exhaustive small-grid proofs, provenance checks, and the ordering of topology restore. The team applied and ran its own Godot tests; the Astra review did not run the game.

## Evidence and limitations

- Regular generated Quick Battle on four terrain seeds, each rebuilt twice: per-seed decisions repeat exactly; accepted manual routes remain independent. Script: generated_ai_navigation_benchmark.
- A 300-actor planning stress case in the existing battle: 297 actors received routes, and peak fresh native A* queries fell from 15 to 12. The fixture runs decision slices but is not a rendered battle or a GPU measurement. Script: deep_ai_300_actor_stress.
- A sealed pocket generated one native search for 36 route requests, and reopening allowed a normal search again. Isolated 3×3 grid configurations and the exact flood boundary are also tested. Script: route_disconnection_memo_test.
- Two genuine obstructed-route failures change one squad’s assignment; verify no speculative path queries, stable reassignment, user-authored intent, and snapshot restore after damaged geometry. Script: core_squad_objective_failover_test.

The long-term group-flow work remains separate. In particular, this phase does not claim mathematically optimal group assignments, native 1080p frame rate, or that every 300-actor scenario has been played interactively.
