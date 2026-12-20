# Campaign view focus does not own clock or direct control

The Return to Earth button and strategic Intercept return are view changes. The campaign clock remains at the state selected before changing views. A field refreshes its paused state from the manager, without broadcasting a global resume. The existing Space control remains the explicit toggle. Other fields continue background processing when the campaign was already running.

Opening a different field still runs normal leave/focus cleanup. Re-entering the already foreground, authorized field is a no-op: it no longer drops the possessed actor via an artificial hide/show cycle. The existing ownership check applies before that shortcut. No campaign save field, battle state schema, generation, or replay rules change.

The ordinary campaign handoff fixture pulses the existing Return to Earth button and strategic Intercept handler, verifies both pause states and an unchanged tactical simulation timestamp, reselects a detailed infantry actor for direct control, requests the same view again, then verifies Space explicitly resumes. The regression failed on d04adc0 with an unexpected resume, and passes with the focus fix.