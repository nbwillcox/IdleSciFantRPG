class_name PlatformServices
extends RefCounted
## The store platform's services, if any (ARCHITECTURE.md section 14, "Achievements"). No
## adapter is built into the game: there is no Steam integration, no platform achievements, and
## no cloud save. Achievements are local and live in the save. A build that links a platform
## SDK would register its PlatformAdapter here; until one does, the Settings screen says the
## service is not available on this platform, and nothing pretends otherwise.

const STEAM: String = "Steam"
const UNAVAILABLE: String = "%s: not available on this platform."
const AVAILABLE: String = "%s: on (%s)."
const LOCAL_TEXT: String = "Achievements are kept in your save on this device (see Records)."

static var adapter: PlatformAdapter = null


static func has_achievements() -> bool:
	return adapter != null and adapter.has_achievements()


static func has_cloud_saves() -> bool:
	return adapter != null and adapter.has_cloud_saves()


## Passes an earned achievement to the platform. Returns whether a platform took it.
static func unlock(id: StringName) -> bool:
	return has_achievements() and adapter.unlock(id)


## What the Settings screen says, one line each.
static func status_lines() -> PackedStringArray:
	var who := adapter.platform_name() if adapter != null and not adapter.platform_name().is_empty() else STEAM
	return PackedStringArray([LOCAL_TEXT,
		AVAILABLE % ["%s achievements" % who, who] if has_achievements() else UNAVAILABLE % ("%s achievements" % who),
		AVAILABLE % ["%s Cloud saves" % who, who] if has_cloud_saves() else UNAVAILABLE % ("%s Cloud saves" % who)])
