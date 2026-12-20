# Field effect lifetime

Normal Quick and campaign battle views previously consumed pending visual
travel events from the render clock, even while their pooled impact sprites
and short-lived lights used the paused simulation clock. Thus rendering frames
could add new effects during pause, where they remained frozen until resume.

The battle's existing fixed-step presentation update now ages both sides of
the effect. Camera redraws do not change phase or queue admission. Pause and
RTS/first-person transitions cancel only view-sensitive momentary flashes and
their local light; persistent world cues retain their identity, remaining
lifetime and existing visibility policy. Leaving an active tactical view or
ending the battle clears pending and live presentation cues. Resume does not
repay paused wall time. The game still owns all event production, input,
resource use, damage and save state exactly as before.

Visible travel lines retain the previous endpoints, colors, width primitive
and cadence, but use one shared two-vertex non-indexed line mesh and three
shared paint styles per field. Updating the local transform is sufficient;
the old ImmediateMesh clear/begin/two vertices/end rendering-server work per
visible line per render frame is removed. No new texture or public external
asset and no change to the existing 96-event/effect caps. Headless resource
checks are not a GPU measurement.

Headless normal battle verification: `--headless --path . --script
res://tests/field_effect_lifecycle_test.gd`. It covers no/one/many render
frames, pause beyond an effect's lifetime, real RTS/first-person handoff,
paused handoff light cleanup, coincident and vertical segments, unobserved visual refusal, preserved
admission/instance IDs, exact transformed endpoints, one-step resume, expiry
and no replay. A separate handoff test and the existing contact/wake tests
guard unchanged entry and environmental behavior.
