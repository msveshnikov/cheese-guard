extends Node
## Autoload "Ads": fullscreen AdMob ads on Android through the BallsAds plugin (addons/balls_ads, the AAR from
## the Balls project). Used only on request: after the cheese is eaten the player may watch an ad to get a
## fresh wedge and go on (show_for_reward). No-op elsewhere.
## Cheese Guard has its own AdMob app "Cheese Guard" (ca-app-pub-1351673544337847~3089053835). Its app id is
## patched into the AndroidManifest.xml inside addons/balls_ads/bin/BallsAds-release.aar (plain XML in the
## zip); re-patch it if the AAR is ever copied again from Balls.

const UNIT := "ca-app-pub-1351673544337847/8149808824"   # Cheese Guard's interstitial unit "Revive interstitial"
const REWARD_WAIT := 8.0   # how long show_for_reward waits for an ad to load before giving the reward anyway

var _ads: Object
var _reward_cb := Callable()


func _ready() -> void:
	if OS.get_name() != "Android" or not Engine.has_singleton("BallsAds"):
		return
	if Game.flag("autotest"):
		return
	_ads = Engine.get_singleton("BallsAds")
	_ads.connect("ad_closed", _on_closed)
	_ads.connect("ad_failed", _on_failed)
	_ads.init(UNIT)


## True where ads exist (the Android build). Elsewhere the revive is limited instead.
func available() -> bool:
	return _ads != null


## Shows a fullscreen ad the player asked for, then calls `cb` when it is closed. Without ads, or when none
## loads within REWARD_WAIT seconds, `cb` is called anyway: the player never loses the reward to a missing ad.
func show_for_reward(cb: Callable) -> void:
	if _reward_cb.is_valid():
		return
	if _ads == null:
		cb.call()
		return
	_reward_cb = cb
	if not _ads.isReady():
		_ads.show()   # starts loading one
		var t := 0.0
		while t < REWARD_WAIT and not _ads.isReady():
			await get_tree().create_timer(0.25, true, false, true).timeout
			t += 0.25
	if _ads.isReady():
		Sfx.duck(true)
		if _ads.show():
			return   # _on_closed / _on_failed gives the reward
		Sfx.duck(false)
	_give_reward()


func is_busy() -> bool:
	return _reward_cb.is_valid()


func _give_reward() -> void:
	var cb := _reward_cb
	_reward_cb = Callable()
	if cb.is_valid():
		cb.call()


func _on_closed() -> void:
	Sfx.duck(false)
	_give_reward()


func _on_failed(_msg: String) -> void:
	Sfx.duck(false)
	_give_reward()
