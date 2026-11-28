class_name IconSources
extends RefCounted
## The SVG text of every UI icon (assets/ui/icons), keyed by file name. An exported build carries
## only the imported 32 px textures, and a phone draws icons larger than that, so the mobile
## layout redraws them from this text at a higher scale (Layout.sharp_icon).
## tests/test_layout.gd keeps every entry equal to its file: after adding or changing an icon,
## copy its text here.

const SVG: Dictionary[String, String] = {
	"ascend.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M12 2.5 L18.5 12 L12 21.5 L5.5 12 Z"/><path d="M12 7 V15.5"/><path d="M9.2 9.8 L12 7 L14.8 9.8"/></svg>',
	"auto_blitz.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M20 12 A8 8 0 1 1 17.66 6.34"/><path d="M17.7 1.9 V6.4 H13.2"/><path d="M13 7.8 L9.8 12.6 H12.4 L11.2 16.4 L14.4 11.6 H11.8 Z"/></svg>',
	"back.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M15 5 L8 12 L15 19"/></svg>',
	"blitz.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M15 2.5 L8 13 H13 L11.5 21.5 L19.5 10.5 H14.5 Z"/><path d="M2.5 8 H7"/><path d="M3.5 12.5 H6"/><path d="M2.5 17 H9"/></svg>',
	"close.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M6.5 6.5 L17.5 17.5 M17.5 6.5 L6.5 17.5"/></svg>',
	"coin.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3 L19.8 7.5 V16.5 L12 21 L4.2 16.5 V7.5 Z"/><path d="M12 7.5 L15.9 9.75 V14.25 L12 16.5 L8.1 14.25 V9.75 Z"/></svg>',
	"gear.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M12 2.5 L19.5 5.5 V11.5 C19.5 16 16.3 19.6 12 21.5 C7.7 19.6 4.5 16 4.5 11.5 V5.5 Z"/><path d="M8.5 11.5 L12 8 L15.5 11.5"/><path d="M12 8 V16"/></svg>',
	"menu.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7 H20 M4 12 H20 M4 17 H20" opacity="0.9"/></svg>',
	"pause.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M9 6 L9 18 M15 6 L15 18"/></svg>',
	"records.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M4 20 H20"/><path d="M7 16 V11"/><path d="M12 16 V6"/><path d="M17 16 V9"/></svg>',
	"settings.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="3.2"/><path d="M12 2.8 V5.2 M12 18.8 V21.2 M2.8 12 H5.2 M18.8 12 H21.2 M5.5 5.5 L7.2 7.2 M16.8 16.8 L18.5 18.5 M5.5 18.5 L7.2 16.8 M16.8 7.2 L18.5 5.5"/><circle cx="12" cy="12" r="6.8"/></svg>',
	"upgrades.svg": '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M6 13.5 L12 7.5 L18 13.5"/><path d="M6 19 L12 13 L18 19"/><path d="M5 4 H19" opacity="0.6"/></svg>',
}
