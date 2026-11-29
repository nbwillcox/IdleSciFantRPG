class_name IconSources
extends RefCounted
## The SVG text of every UI icon (assets/ui/icons), keyed by file name. An exported build carries
## only the imported 32 px textures, and a phone draws icons larger than that, so the mobile
## layout redraws them from this text at a higher scale (Layout.sharp_icon).
## tests/test_layout.gd keeps every entry equal to its file: after adding or changing an icon,
## copy its text here.

const SVG: Dictionary[String, String] = {
	"arrow.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M4 12 H19"/><path d="M14 7 L19 12 L14 17"/></svg>',
	"ascend.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M12 2.5 L18.5 12 L12 21.5 L5.5 12 Z"/><path d="M12 7 V15.5"/><path d="M9.2 9.8 L12 7 L14.8 9.8"/></svg>',
	"auto_blitz.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M20 12 A8 8 0 1 1 17.66 6.34"/><path d="M17.7 1.9 V6.4 H13.2"/><path d="M13 7.8 L9.8 12.6 H12.4 L11.2 16.4 L14.4 11.6 H11.8 Z"/></svg>',
	"back.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M15 5 L8 12 L15 19"/></svg>',
	"blitz.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M15 2.5 L8 13 H13 L11.5 21.5 L19.5 10.5 H14.5 Z"/><path d="M2.5 8 H7"/><path d="M3.5 12.5 H6"/><path d="M2.5 17 H9"/></svg>',
	"check.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M4.5 12.5 L9.5 17.5 L19.5 6.5"/></svg>',
	"close.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M6.5 6.5 L17.5 17.5 M17.5 6.5 L6.5 17.5"/></svg>',
	"coin.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3 L19.8 7.5 V16.5 L12 21 L4.2 16.5 V7.5 Z"/><path d="M12 7.5 L15.9 9.75 V14.25 L12 16.5 L8.1 14.25 V9.75 Z"/></svg>',
	"gear.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M12 2.5 L19.5 5.5 V11.5 C19.5 16 16.3 19.6 12 21.5 C7.7 19.6 4.5 16 4.5 11.5 V5.5 Z"/><path d="M8.5 11.5 L12 8 L15.5 11.5"/><path d="M12 8 V16"/></svg>',
	"laurel.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M8.5 21 C4.8 18.6 3.5 14 4.6 6"/><path d="M15.5 21 C19.2 18.6 20.5 14 19.4 6"/><path d="M4.3 8.5 C2.6 7.9 2.2 6.3 2.6 5 C4 5.6 4.6 7 4.3 8.5 Z"/><path d="M3.9 12.5 C2.1 12.3 1.3 10.9 1.4 9.6 C2.9 9.9 3.9 11 3.9 12.5 Z"/><path d="M4.6 16.3 C2.9 16.6 1.8 15.6 1.4 14.3 C2.9 14.1 4.1 14.9 4.6 16.3 Z"/><path d="M6.6 19.3 C5.1 20.1 3.7 19.6 3 18.6 C4.3 17.8 5.8 18.1 6.6 19.3 Z"/><path d="M19.7 8.5 C21.4 7.9 21.8 6.3 21.4 5 C20 5.6 19.4 7 19.7 8.5 Z"/><path d="M20.1 12.5 C21.9 12.3 22.7 10.9 22.6 9.6 C21.1 9.9 20.1 11 20.1 12.5 Z"/><path d="M19.4 16.3 C21.1 16.6 22.2 15.6 22.6 14.3 C21.1 14.1 19.9 14.9 19.4 16.3 Z"/><path d="M17.4 19.3 C18.9 20.1 20.3 19.6 21 18.6 C19.7 17.8 18.2 18.1 17.4 19.3 Z"/></svg>',
	"layers.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3 L21 8 L12 13 L3 8 Z"/><path d="M3 12 L12 17 L21 12"/><path d="M3 16 L12 21 L21 16"/></svg>',
	"lock.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><rect x="5" y="10.5" width="14" height="10.5" rx="1.5"/><path d="M8 10.5 V7.5 A4 4 0 0 1 16 7.5 V10.5"/><path d="M12 14.5 V17"/></svg>',
	"long_watch.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M5.5 2.5 H18.5 M5.5 21.5 H18.5"/><path d="M7.5 2.5 V5.5 C7.5 8.5 10.5 10 12 12 C13.5 10 16.5 8.5 16.5 5.5 V2.5"/><path d="M7.5 21.5 V18.5 C7.5 15.5 10.5 14 12 12 C13.5 14 16.5 15.5 16.5 18.5 V21.5"/><path d="M9.3 19.8 L12 17.3 L14.7 19.8"/></svg>',
	"menu.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7 H20 M4 12 H20 M4 17 H20" opacity="0.9"/></svg>',
	"pause.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M9 6 L9 18 M15 6 L15 18"/></svg>',
	"records.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M4 20 H20"/><path d="M7 16 V11"/><path d="M12 16 V6"/><path d="M17 16 V9"/></svg>',
	"reset.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M20 12 A8 8 0 1 1 17.66 6.34"/><path d="M17.7 1.9 V6.4 H13.2"/></svg>',
	"rift_insight.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M2.5 12 C5.5 7 8.6 5.2 12 5.2 C15.4 5.2 18.5 7 21.5 12 C18.5 17 15.4 18.8 12 18.8 C8.6 18.8 5.5 17 2.5 12 Z"/><circle cx="12" cy="12" r="3.3"/><circle cx="12" cy="12" r="1" fill="#FFFFFF"/><path d="M12 1.2 V2.8 M12 21.2 V22.8 M5.2 3.6 L6.1 4.8 M18.8 3.6 L17.9 4.8"/></svg>',
	"rift_momentum.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M3.5 6.5 L8.5 12 L3.5 17.5"/><path d="M9.5 6.5 L14.5 12 L9.5 17.5"/><path d="M15.5 6.5 L20.5 12 L15.5 17.5"/></svg>',
	"rift_tithe.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><ellipse cx="12" cy="6.2" rx="7" ry="2.7"/><path d="M5 6.2 V10.2 C5 11.7 8.1 12.9 12 12.9 C15.9 12.9 19 11.7 19 10.2 V6.2"/><path d="M5 10.2 V14.2 C5 15.7 8.1 16.9 12 16.9 C15.9 16.9 19 15.7 19 14.2 V10.2"/><path d="M5 14.2 V18.2 C5 19.7 8.1 20.9 12 20.9 C15.9 20.9 19 19.7 19 18.2 V14.2"/></svg>',
	"settings.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="3.2"/><path d="M12 2.8 V5.2 M12 18.8 V21.2 M2.8 12 H5.2 M18.8 12 H21.2 M5.5 5.5 L7.2 7.2 M16.8 16.8 L18.5 18.5 M5.5 18.5 L7.2 16.8 M16.8 7.2 L18.5 5.5"/><circle cx="12" cy="12" r="6.8"/></svg>',
	"shard.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M15.5 1.8 L18.5 7 L14.5 17.5 L8.5 22.2 L5.5 16.5 L9.5 6.5 Z"/><path d="M15.5 1.8 L11.5 12 L8.5 22.2" opacity="0.55"/><path d="M9.5 6.5 L11.5 12 L18.5 7" opacity="0.55"/></svg>',
	"treasure_sense.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M12 2 L14.4 5.8 V18 L12 20.2 L9.6 18 V5.8 Z"/><path d="M12 2 V20.2" opacity="0.5"/><path d="M5.07 20.02 L2.87 11.81 L4.15 8.87 L6.73 10.77 L8.93 18.98 Z"/><path d="M18.93 20.02 L21.13 11.81 L19.85 8.87 L17.27 10.77 L15.07 18.98 Z"/><path d="M3 22.2 H21"/></svg>',
	"upgrades.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M6 13.5 L12 7.5 L18 13.5"/><path d="M6 19 L12 13 L18 19"/><path d="M5 4 H19" opacity="0.6"/></svg>',
	"veteran_drills.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M12 2.5 L19.5 5.5 V11.5 C19.5 16 16.3 19.6 12 21.5 C7.7 19.6 4.5 16 4.5 11.5 V5.5 Z"/><path d="M8.5 10.5 L12 8 L15.5 10.5"/><path d="M8.5 14 L12 11.5 L15.5 14"/><path d="M8.5 17.5 L12 15 L15.5 17.5" opacity="0.6"/></svg>',
}


static var _drawn: Dictionary[String, Texture2D] = {}


## The icon `file` drawn from its SVG text at `scale` (32 px times scale), for icons shown larger
## than their 32 px import (the Ascension chamber's perk tiles). Cached per file and scale.
static func texture(file: String, scale: float) -> Texture2D:
	var key := "%s@%.2f" % [file, scale]
	if not _drawn.has(key):
		var image := Image.new()
		var made: Texture2D = null
		if SVG.has(file) and image.load_svg_from_string(SVG[file], scale) == OK:
			made = ImageTexture.create_from_image(image)
		else:
			made = load("res://assets/ui/icons/" + file)
		_drawn[key] = made
	return _drawn[key]
