extends RefCounted
## Small, resolution-independent enamel badges, rasterised once per design.
const COLORS := {"nature":"245446", "ancestors":"753f32", "oath":"334a6a", "stars":"4b3b64"}
const FIGURES := {
	"nature":'<path d="M24 70 Q12 34 80 20 Q86 78 31 76 L60 42Z"/><path d="M19 84L60 42" stroke="#ffe0a2" stroke-width="5"/>',
	"ancestors":'<path d="M44 76 Q9 60 39 29 Q33 47 42 46 Q53 35 47 16 Q68 27 62 45 L71 37 Q86 65 56 76 Q68 59 51 49 Q54 55 43 62 Q38 68 44 76Z"/><rect x="22" y="79" width="56" height="4"/>',
	"oath":'<path fill="none" stroke="#f8d694" stroke-width="5" d="M21 31 L50 18 79 31 74 59 Q69 74 50 83 Q31 74 26 59Z"/><path d="M50 30 L56 46 69 50 56 54 50 71 44 54 31 50 44 46Z"/>',
	"stars":'<path d="M65 72 A31 31 0 1 1 44 21 A28 28 0 0 0 65 72 M65 20 L70 36 83 40 70 44 65 59 61 44 48 40 61 36Z"/>',
	"faith":'<path d="M50 9 L59 32 78 22 68 41 91 50 68 59 78 78 59 68 50 91 41 68 22 78 32 59 9 50 32 41 22 22 41 32Z"/><circle cx="50" cy="50" r="13" fill="#394959"/><circle cx="50" cy="50" r="8" fill="#fff3ac"/>',
	"sacred_site":'<path d="M14 71L15 43 24 38 31 40 31 71 M69 71L69 40 76 38 85 43 86 71 M47 66L46 47 33 32 31 20 38 31 46 35 49 17 53 24 54 36 64 30 68 19 67 34 54 47 53 66Z"/><path fill="#f3a268" d="M50 51Q65 75 50 75 Q36 75 46 60 L48 65Z"/><path d="M21 77H79V82H21Z"/>',
	"shrine":'<path d="M11 45L33 32 50 14 67 32 89 45 M17 48H83V53H17 M24 53H31V72H24 M69 53H76V72H69 M19 72H81V76H19 M13 79H87V84H13Z"/><circle cx="50" cy="61" r="8" fill="#f39c5d"/>',
	"faith_school":'<path d="M17 44L34 34 34 27 50 17 66 27 66 34 83 44 M15 47H85V52H15 M22 53H29V75H22 M71 53H78V75H71 M18 76H82V81H18 M34 54L48 58V73L34 69 M66 54L52 58V73L66 69Z"/>'
}
static var cache := {}

static func icon(kind: String) -> Texture2D:
	if not cache.has(kind):
		var svg := '<svg width="192" height="192" viewBox="0 0 100 100" xmlns="http://www.w3.org/2000/svg"><defs><linearGradient id="g" x2="0" y2="1"><stop stop-color="#fff3b4"/><stop offset="1" stop-color="#ca904d"/></linearGradient></defs>'
		svg += '<circle cx="50" cy="50" r="48" fill="#%s" stroke="url(#g)" stroke-width="3"/>' % COLORS.get(kind,"193d47")
		svg += '<circle cx="50" cy="50" r="43" fill="none" stroke="#977342"/><g fill="url(#g)">%s</g></svg>' % FIGURES.get(kind,FIGURES.faith)
		var bitmap := Image.new()
		if bitmap.load_svg_from_string(svg) != OK: return null
		bitmap.generate_mipmaps()
		cache[kind] = ImageTexture.create_from_image(bitmap)
	return cache[kind]
