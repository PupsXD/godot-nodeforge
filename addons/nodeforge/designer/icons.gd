@tool
extends RefCounted
## Small, self-contained line icons. No imported assets or Editor-only theme required.
const PATHS := {
	"fps_look":"M2 12Q12 -3 22 12Q12 27 2 12ZM15 12a3 3 0 1 1-6 0 3 3 0 1 1 6 0",
	"fps_walk":"M6 20l6-17 6 17-6-4z",
	"movement":"M12 3v18M3 12h18M8 7l4-4 4 4M8 17l4 4 4-4M7 8l-4 4 4 4M17 8l4 4-4 4",
	"health":"M12 21L3.8 13C-2 6 7 0 12 6C17 0 26 6 20.2 13ZM9 12h6M12 9v6",
	"inventory":"M3 7l9-4 9 4v10l-9 4-9-4zM3 7l9 4 9-4M12 11v10M7.5 5l9 4v4",
	"stamina":"M14 2L5 14h6l-1 8 9-13h-6z",
	"dash":"M10 5l7 7-7 7M17 5l6 7-6 7M1 12h10M4 8h3M4 16h3",
	"shooting":"M20 12a8 8 0 1 1-16 0 8 8 0 1 1 16 0M12 2v5M12 17v5M2 12h5M17 12h5",
	"trap":"M12 3l10 17H2zM12 9v4M12 16v.2",
	"door":"M3 21h18M6 21V3h12v18M10 12h.2M12 3v18",
	"topdown":"M3 10l9-6 9 6-9 6zM3 14l9 6 9-6",
	"platformer":"M2 20h8M14 12h8M5 16Q6 2 17 6M13 2l4 4-5 2",
	"score":"M7 4h10v5a5 5 0 0 1-10 0zM7 6H3q0 6 5 6M17 6h4q0 6-5 6M12 14v6M7 20h10",
	"rule":"M3 10h4v4H3zM16 3h5v5h-5zM16 16h5v5h-5zM7 12h4V5.5h5M11 12v6.5h5",
	"up":"M5 15l7-7 7 7", "down":"M5 9l7 7 7-7", "close":"M6 6l12 12M6 18L18 6",
	"undo":"M8 4L3 9l5 5M3 9h12a5.5 5.5 0 0 1 0 11H9",
	"redo":"M16 4l5 5-5 5M21 9H9a5.5 5.5 0 0 0 0 11h6",
	"search":"M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0M15 15l6 6",
}
const TINT := {
	"health":"ff939f", "shooting":"ffb789", "trap":"ff939f", "stamina":"f7cc71",
	"inventory":"c5a5ff", "door":"c5a5ff", "score":"f7cc71", "rule":"6ee4c5",
}
static var _cache := {}

static func get_icon(key: String) -> Texture2D:
	if _cache.has(key):
		var cached = _cache[key].get_ref()
		if cached: return cached
	var small := key in ["up","down","close","undo","redo","search"]
	var svg := '<svg width="24" height="24" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><path d="%s" fill="none" stroke="#%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/></svg>' % [PATHS[key], TINT.get(key, "c1d0e7" if small else "77ceff"), "2.2" if small else "1.8"]
	var image := Image.new()
	if image.load_svg_from_string(svg, 0.67 if small else 1.0) != OK:
		return null
	var texture := ImageTexture.create_from_image(image)
	_cache[key] = weakref(texture)
	return texture
