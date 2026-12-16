# Campaign engagements

## Play

Deploy a group on friendly land, give it a destination and let the strategic clock advance at least one minute. Keep the marker selected and press Intercept. A nearby opposing deployed group takes precedence. With domestic-only access, the normal prototype scenario commits the first available opposing reserve at the selected formation's position. This is an opt-in scenario, not an invasion or diplomacy rule.

The selected formation controls blue. Use left-click or drag to select, right-click for orders, G for attack-move and H for stance. Return to Earth leaves physics running and gives idle units objective orders. Rejoin battle restores manual control and resumes the clock. Pause on Earth freezes both clocks. Strategic speed does not accelerate tactical physics. Save on Earth. Load returns to Earth paused.

## State and outcomes

GameManager owns the lifecycle of one CampaignField hosting res://scenes/tactical/rts_demo.tscn in an isolated SubViewport. The viewport stops rendering while hidden. Its tactical scene continues to tick without a second battle simulator. GameState holds the engagement identity, participants, location, seed, roster and serialized field snapshot. The snapshot is refreshed before manager saves. Raw GameState serialization alone does not capture live field progress.

A counter groups up to five rifle squads or two vehicles. Both participants are locked against new orders. The reserve is committed without changing its deployment location. Campaign restart and reinforcement shortcuts are disabled. Elimination or objective ticket loss ends play. At 180 tactical seconds the higher ticket total wins, with a draw on equality. A destroyed counter removes its recorded equipment. Personnel losses use its share of equipment counts as a provisional approximation. Supply and readiness decrease. A decisive result changes military control only when an authoritative territory record exists. Political ownership stays unchanged. The last summary persists after settlement.

Save format 6 adds engagement and last_engagement. Prior saves load without a live battle. Snapshot data includes positions, paths, targets, HP, cooldowns, suppression, stances, random states, objectives, tickets and command points. Camera, selection, transient physics, path reservations and AI scheduling are not reproduced exactly.

## Verification

Run the foundation suite. For a full unattended battle after a mid-battle reload, run the configured local Godot executable with:

```
--headless --fixed-fps 60 --path . --script res://tests/engagement_test.gd --quit-after 11500 -- --autoplay
```

The standard suite forces a controlled elimination to verify reconciliation and territorial control. Optional autoplay uses normal tactical decisions. A graphical test captures tools/reports/battle.png.
