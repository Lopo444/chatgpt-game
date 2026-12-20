# Detailed first-person stride presentation

The opt-in `--fp-stride-presentation` flag filters measured horizontal
movement in the local detailed hands assembly. A lateral step and a
stop have a short bounded visual response. The extra pose fades out
as the view settles, is inert while paused, and is discarded when
returning to RTS. There is no camera change or movement, inventory,
aim-point or character-collision change. Existing simplified models
and third-person units remain untouched.

The isolated stride walkthrough uses the real detailed operator and
hands. The Windows launcher runs stock (A) or pilot (B) on the same seed,
and refuses to substitute a simple model. Local licensed models are not
part of this change or distributed with the branch.

`res://tests/first_person_stride_presentation_test.gd` verifies numerical
bounds, settling, aim-neutral pose, and pause behavior. Run both with
and without the flag on a local project that has the authorized operator,
motion and hands assets. The integration test enters via the real
first-person handoff and verifies the detailed view, camera and kit
invariance, and cleanup on returning to RTS. Actual visual comfort and
rendered cost still need the user-started A/B.