# Rally: reinforcement placement and status

Rally extends regular Quick Battle and campaign on the Wayfarer baseline. It adds no mode, map, assets, rules about real-world combat, save format, or unit cap.

Quick Battle checks current native collision as well as navigation before committing each complete wave. Accepted paid waves keep the original one-time purchase charge and retry only when the simulation advances. If only part of the group fits, no units arrive; the UI does not display a fictitious countdown. An instant purchase that could not fit did not spend anything and requires another click/key press. Existing route ownership stays intact.

Campaign support lists only formations controlled by the selected side. An order that stopped elsewhere does not count as arrived. The existing entry controls appear only if the selected wave is actually at this battle and eligible to enter. The drawer resets stale messages and retains details in tooltips instead of adding screen space.

The tests use real generated Quick Battle seeds 81213/81214 and native static blockers, one remaining slot for a six-unit batch, pause, reopen and repeated delivery prevention. The drawer tests use 960x540 and 1280x720 layouts and a serialized campaign record fixture. The separate ordinary campaign handoff/save/load test checks baseline campaign compatibility, not an end-to-end save of a pending support wave. No graphical screenshot or rendered FPS claim.
