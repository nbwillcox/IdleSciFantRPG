class_name GalleryLink
extends RefCounted
## The art gallery page (ARCHITECTURE.md section 18) opens in a new browser tab or window. The
## web build opens the copy deployed beside it (gallery/), so a local server shows its own
## gallery; desktop builds open the live site.

const PAGES_URL: String = "https://nbwillcox.github.io/IdleSciFantRPG/gallery/"
const WEB_PATH: String = "gallery/"
const BUTTON_TEXT: String = "ART GALLERY"
const BUTTON_TIP: String = "Every sprite, plate, and icon in the game. Opens in your browser."


static func url() -> String:
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("new URL('%s', window.location.href).href" % WEB_PATH))
	return PAGES_URL


static func open() -> void:
	OS.shell_open(url())
