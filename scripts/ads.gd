extends Node
## Autoload "Ads": rewarded AdMob ads on Android through the BallsAds plugin (addons/balls_ads, source in
## android_plugin/). Used only on request: after the cheese is eaten the player may watch an ad to get a
## fresh wedge and go on (show_for_reward). No-op elsewhere.
## The plugin asks for GDPR consent first (Google UMP, the message "Cheese Guard GDPR" in AdMob); the player can
## change the choice later with the "Ad privacy" button in the menu (privacy_required / show_privacy).
## AdMob app "Cheese Guard": ca-app-pub-1351673544337847~3089053835 (in android_plugin's AndroidManifest.xml).

signal privacy_changed   # privacy_required() may have changed

const UNIT := "ca-app-pub-1351673544337847/5835058132"   # Cheese Guard's rewarded unit "Revive rewarded"
const REWARD_WAIT := 8.0   # how long show_for_reward waits for an ad to load before giving the reward anyway

var _ads: Object
var _reward_cb := Callable()
var _cancel_cb := Callable()


func _ready() -> void:
	if OS.get_name() != "Android" or not Engine.has_singleton("BallsAds"):
		return
	if Game.flag("autotest"):
		return
	_ads = Engine.get_singleton("BallsAds")
	_ads.connect("ad_closed", _on_closed)
	_ads.connect("ad_failed", _on_failed)
	_ads.connect("consent_updated", func(): privacy_changed.emit())
	# the consent form has 10 s to load: not while the kitchen is still being built
	await get_tree().create_timer(2.0, true, false, true).timeout
	_ads.init(UNIT)


## True where ads exist (the Android build). Elsewhere the revive is limited instead.
func available() -> bool:
	return _ads != null


## True where the player must be able to change the ad consent (EEA, UK, Switzerland).
func privacy_required() -> bool:
	return _ads != null and _ads.isPrivacyOptionsRequired()


func show_privacy() -> void:
	if _ads != null:
		_ads.showPrivacyOptions()


## Shows a rewarded ad the player asked for, then calls `cb` if it was watched, or `cancel` if it was closed
## early. Without ads, or when none loads within REWARD_WAIT seconds, `cb` is called anyway: the player never
## loses the reward to a missing ad.
func show_for_reward(cb: Callable, cancel := Callable()) -> void:
	if _reward_cb.is_valid():
		return
	if _ads == null:
		cb.call()
		return
	_reward_cb = cb
	_cancel_cb = cancel
	if not _ads.isReady():
		_ads.loadAd()
		var t := 0.0
		while t < REWARD_WAIT and not _ads.isReady():
			await get_tree().create_timer(0.25, true, false, true).timeout
			t += 0.25
	if _ads.isReady():
		Sfx.duck(true)
		if _ads.show():
			return   # _on_closed / _on_failed ends it
		Sfx.duck(false)
	_finish(true)


func is_busy() -> bool:
	return _reward_cb.is_valid()


func _finish(rewarded: bool) -> void:
	var cb := _reward_cb if rewarded else _cancel_cb
	_reward_cb = Callable()
	_cancel_cb = Callable()
	if cb.is_valid():
		cb.call()


func _on_closed(earned: bool) -> void:
	Sfx.duck(false)
	_finish(earned)


func _on_failed(_msg: String) -> void:
	Sfx.duck(false)
	_finish(true)
