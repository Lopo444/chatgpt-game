# Direct handoff badge

The existing compact control badge now reports direct ownership for both infantry and vehicles. Active pointer capture displays the live controls; a paused session asks for Space to resume; a released pointer asks the player to refocus or wait. Ending a battle or returning to RTS hides the badge. First Battle briefing text stays in its existing infantry slot. No input, order, pause, camera, HUD panel or selection policy changes.

The normal Quick Battle direct-input regression enters both direct modes, exercises the existing focus path, and confirms that the same badge clears when returning to RTS. It uses Godot headless, not a native screen capture or OS-level focus manipulation.