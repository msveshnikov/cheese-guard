@tool
extends EditorPlugin
## Adds the BallsAds Android plugin (AAR + Google Mobile Ads SDK) to gradle Android exports.

var _exp: AdsExport


func _enter_tree() -> void:
	_exp = AdsExport.new()
	add_export_plugin(_exp)


func _exit_tree() -> void:
	remove_export_plugin(_exp)
	_exp = null


class AdsExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "BallsAds"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["balls_ads/bin/BallsAds-release.aar"])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["com.google.android.gms:play-services-ads:23.6.0",
			"com.google.android.ump:user-messaging-platform:3.0.0"])
