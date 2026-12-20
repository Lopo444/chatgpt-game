# Waiting reinforcements in Quick Battle

With `--quick-active-admission`, the reserve drawer shows a **Cancel
waiting order** control only while an uncommitted purchase is pending.
The status distinguishes a countdown from waiting for free placement or
waiting for command points. Cancellation clears the order, timer, and
wait state without spending or refunding points. Committed arrivals
cannot be cancelled. Ordinary Quick and campaign flows stay unchanged.

The test uses the actual drawer button and verifies visibility, cancellation
at capacity, unchanged points, and a subsequent whole-unit and whole-squad
arrival. Use `tests/quick_active_admission_test.gd` in Godot 4.4.1, with
and without the flag. This is not permission to change the battlefield cap.
