class_name GameExit
extends RefCounted
## Leaving the game for good: the window closes on a PC, the app on a phone, and in a browser the tab. A browser lets a page close only a tab that a script opened, so when closing is
## refused the tab goes to a blank page instead (the game is gone either way).
##
##   GameExit.quit(get_tree())

# WEB_CLOSE: the script a browser runs to close the tab, and to show a blank page if that is refused (the two %s / %d are BLANK_PAGE and BLANK_DELAY_MS).
# BLANK_PAGE: that page. BLANK_DELAY_MS: how long the browser gets to close the tab first.
const BLANK_PAGE := "about:blank"
const BLANK_DELAY_MS := 200
const WEB_CLOSE := "window.close(); setTimeout(function () { window.location.replace('%s'); }, %d);"


## Leave the game.
static func quit(tree: SceneTree) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(WEB_CLOSE % [BLANK_PAGE, BLANK_DELAY_MS])
		return
	tree.quit()
