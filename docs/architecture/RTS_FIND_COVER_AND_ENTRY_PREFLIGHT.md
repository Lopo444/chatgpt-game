# RTS Find Cover and furnished-estate entry preflight

## Player order
The compact RTS dock contains **Find Cover**. It gives selected, deployed
friendly infantry ordinary movement orders to distinct nearby destinations
provided by existing outdoor cover features. Garrisoned, seated, down or
directly controlled characters are not reassigned. The search uses the
existing navigation grid and placement checks. Unreachable destinations do
not clear the previous movement order. No unit cap, protection bonus, stance
change, or new weapon behavior is introduced.

Headless check:
```
godot --headless --path . --script res://tests/find_cover_order_test.gd
```

## Interior preflight, not an available order yet
A reusable capsule query checks endpoints and intermediate sweeps on an
already fitted floor route. It neither moves a unit nor grants a slot.
The doorway and shared exit path must stay clear; capacity is the number
of still-valid, reachable positions rather than a building unit limit.
The real-unit test reuses the generated estate, its original floor datum,
its actual paired leaves, live movement mask, and generated furnishings.
Closed leaves block center passage. Open leaves admit it. Furniture blocks
an invalid path. Four of four fixture candidates offered clear reversible
routes in the tested furnishing plan, before runtime ownership or traffic.

```
godot --headless --path . --script res://tests/structure_traversal_clearance_test.gd
godot --headless --path . --script res://tests/estate_rts_entry_preflight_test.gd -- --estate-review-fixture --live-estate-entry --estate-generated-furnishings --estate-furnished-glazing --estate-save-guard-test
```

Admission, route ownership, door queuing, and actual RTS-controlled indoor
movement are separate follow-on steps. Normal first-person and legacy
garrison behavior are unchanged.
