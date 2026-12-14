extends RefCounted
## Inject the host's initialized GodotSteam singleton after stats are available.

var _steam: Object


func _init(steam: Object = null) -> void:
	_steam = steam


func publish(id: String) -> bool:
	if DisplayServer.get_name() == "headless" or _steam == null or not _steam.loggedOn():
		return false
	return _steam.setAchievement(id) and _steam.storeStats()
