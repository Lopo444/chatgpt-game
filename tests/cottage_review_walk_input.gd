extends RefCounted
## Walking only; focus/ownership boundaries discard held or queued input.
var enabled := false
var focused := false
var possessed := false
var held := {}

func context(permit: bool, is_focused: bool, is_possessed: bool) -> void:
    if enabled!=permit or focused!=is_focused or possessed!=is_possessed:
        held.clear()
    enabled = permit
    focused = is_focused
    possessed = is_possessed

func accept_key(key: Key, down: bool, repeat := false) -> bool:
    if not enabled or not focused or not possessed or key not in [KEY_W,KEY_A,KEY_S,KEY_D]:
        return false
    if down and not repeat:
        held[key] = true
    elif not down:
        held.erase(key)
    return true

func axis() -> Vector2:
    if not enabled or not focused or not possessed:
        return Vector2.ZERO
    return Vector2(int(held.has(KEY_D))-int(held.has(KEY_A)),
        int(held.has(KEY_S))-int(held.has(KEY_W))).limit_length()
