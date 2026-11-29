class_name ArcadeLink
extends RefCounted
## "Back to Arcade": only when the web build runs framed inside Nic's Arcade. The arcade's wrapper
## page accepts the message below from https://nbwillcox.github.io and closes the game.

const BUTTON_TEXT: String = "BACK TO ARCADE"
const ORIGIN: String = "https://nbwillcox.github.io"
const EMBEDDED_JS: String = "(function(){try{return window.parent!==window?1:0;}catch(e){return 0;}})()"

static var _embedded: int = -1


## True only in the web build, inside a frame. Everywhere else (desktop, editor, direct page) false.
static func embedded() -> bool:
	if _embedded < 0:
		_embedded = 1 if OS.has_feature("web") and int(JavaScriptBridge.eval(EMBEDDED_JS)) == 1 else 0
	return _embedded == 1


## Asks the arcade to close the game. Does not quit the engine.
static func exit() -> void:
	if embedded():
		JavaScriptBridge.eval("window.parent.postMessage({type:'arcade:exit'},'%s')" % ORIGIN)
