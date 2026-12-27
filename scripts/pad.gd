extends RefCounted
## Bir oyuncunun tuşları. Bu bilgisayardaki oyuncuda doğrudan klavye ve fare,
## internetten katılanlarda gelen paketlerdeki tuşlar.

const KEYS := ["interact", "primary", "secondary", "heal", "whistle", "reg_up", "reg_down", "brake_up", "brake_down",
		"drop", "pistol", "slot1", "slot2", "slot3", "slot4", "crouch"]

var remote := false
var ui := false               # karşı tarafta bir ekran açık
var _held := 0
var _queue := 0               # henüz işlenmemiş basışlar
var _now := 0


## Yalnız uzaktaki oyuncu için: her kare başında bir kez.
func begin() -> void:
	_now = _queue
	_queue = 0


func feed(held: int, taps: int) -> void:
	_held = held
	_queue |= taps


func pressed(action: String) -> bool:
	if not remote:
		return Input.is_action_pressed(action)
	var bit := 1 << KEYS.find(action)
	return (_held | _now) & bit != 0


func tapped(action: String) -> bool:
	if not remote:
		return Input.is_action_just_pressed(action)
	return _now & (1 << KEYS.find(action)) != 0


func axis(negative: String, positive: String) -> float:
	return float(pressed(positive)) - float(pressed(negative)) if remote else Input.get_axis(negative, positive)


## Fare oyunda mı (menüde değil)?
func captured() -> bool:
	return remote or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
