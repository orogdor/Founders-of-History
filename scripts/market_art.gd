extends RefCounted

# Small original trade tokens. Rasterize the vector paths only when the
# corresponding good first appears, then reuse the texture in all menus.
const Art=preload("res://scripts/ui_action_art.gd")
static var cache:Dictionary={}
const JARS:={"spiced_wine":"7a1838","wine":"9b2c57","mead":"c17826","milk":"e8ddbd","honey":"f5ad27","olive_oil":"9aaf36","cacao_drink":"814727","tea":"478859","coffee":"824528"}
const CLOTH:={"fine_garments":"3f5fa8","cloth":"d9ceaa","wool_cloth":"ac674a","cotton_cloth":"e5eded","silkcloth":"b63f65","wool":"ecc99f","cotton":"e8e1d6"}
const FRUIT:={"berries":"bc3853","grapes":"9458be","olives":"97ab39","dates":"ad5427","fruit":"de4a38","nuts":"c88645","pepper":"675454","vegetables":"d7882b","cocoa":"935331"}
const SPICE:={"sugar":"fff2dc","flour":"eacf9e","ginger":"e9ac5b","cloves":"7c342d","cinnamon":"bf582b","spices":"d25425","cane":"95b444"}

static func texture(key:String)->Texture2D:
	if cache.has(key):return cache[key]
	var art:=drawing(key)
	if art.is_empty():return Art.texture(Art.good(key))
	var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="88" height="88" viewBox="0 0 64 64">'
	svg+='<defs><radialGradient id="sky" cx="45%" cy="35%" r="65%"><stop stop-color="#44647a"/><stop offset="1" stop-color="#11182c"/></radialGradient><linearGradient id="gold" x1="0%" y1="0%" x2="30%" y2="100%"><stop stop-color="#ffebae"/><stop offset="0.5" stop-color="#b6752a"/><stop offset="1" stop-color="#f8d77f"/></linearGradient></defs>'
	svg+='<circle cx="32" cy="32" r="30" fill="url(#sky)" stroke="url(#gold)" stroke-width="2.8"/><ellipse cx="32" cy="49" rx="18" ry="4" fill="#121727"/><g stroke="#402525" stroke-width="2" stroke-linejoin="round" stroke-linecap="round">'
	svg+=art+'</g></svg>'
	var image:=Image.new()
	if image.load_svg_from_string(svg)!=OK:return Art.texture(Art.good(key))
	image.generate_mipmaps()
	cache[key]=ImageTexture.create_from_image(image)
	return cache[key]

static func drawing(key:String)->String:
	if JARS.has(key):
		var bottle:='<path fill="#ac6039" d="M37 18 Q59 16 50 32 Q47 36 40 36 L39 30 Q51 28 45 23 L37 23Z"/>'
		bottle+='<path fill="#%s" d="M24 13H38V23Q55 30 40 50H23Q7 30 24 23Z"/>'%JARS[key]
		bottle+='<path fill="#efb565" d="M21 12H41V18H21Z M17 30Q31 34 46 30L45 37Q31 40 17 37Z"/>'
		bottle+='<path d="M24 27Q17 33 24 44" fill="none" stroke="#fff1bc" stroke-width="3"/>'
		return bottle+'<path d="M31 31L36 35L31 39L26 35Z" fill="#%s"/>'%JARS[key]
	if CLOTH.has(key):
		return '<path fill="#%s" d="M10 26L35 11L54 21V42L31 54L10 43Z M10 26L31 36L54 21 M10 35L31 45L54 32 M31 36V54"/><path stroke="#ffdda0" d="M20 20L41 29V47 M25 17L46 26V43" fill="none"/>'%CLOTH[key]
	if FRUIT.has(key):
		var cluster:='<path fill="#7bab41" d="M34 22Q14 24 14 10Q32 8 34 22 M33 22Q36 9 50 13Q47 27 33 22"/><path d="M32 22L37 9" stroke="#dfa253" stroke-width="3"/>'
		var points:Array=[[21,25],[33,24],[44,26],[26,36],[38,36],[32,46]] if key in ["grapes","berries","pepper"] else [[22,34],[39,30],[34,42]]
		var size:=7 if points.size()>3 else 10
		for point:Array in points:
			var ry:=size+2 if key in ["dates","olives","nuts","cocoa"] else size
			cluster+='<ellipse cx="%d" cy="%d" rx="%d" ry="%d" fill="#%s"/><circle cx="%d" cy="%d" r="2" fill="#ffebaa" stroke="none"/>'%[point[0],point[1],size,ry,FRUIT[key],point[0]-3,point[1]-3]
		return cluster
	if SPICE.has(key):
		return '<path fill="#b48153" d="M18 15Q30 8 46 15L39 23Q59 40 43 51H21Q4 40 25 23Z"/><path fill="#%s" d="M14 37Q32 15 50 37L43 50Q32 55 21 50Z"/><path d="M21 22L43 22 M22 39L28 36 M32 43L40 40" fill="none" stroke="#ffdc8c" stroke-width="3"/>'%SPICE[key]
	match key:
		"fine_weapon":return '<path fill="#c9d3dc" d="M44 8L52 12L30 38L25 33Z"/><path stroke="#fff6d0" d="M46 12L29 32" fill="none"/><path fill="#e2a83c" d="M18 34L31 47L28 50L15 37Z"/><path fill="#6b3b22" d="M22 44L14 52L11 49L19 41Z"/><circle cx="12" cy="52" r="3" fill="#e2a83c"/>'
		"fine_armour":return '<path fill="#9fb0bf" d="M18 14Q32 20 46 14L52 22L47 30V50Q32 56 17 50V30L12 22Z"/><path fill="#e2a83c" d="M28 18H36V50H28Z"/><path d="M20 30Q32 35 44 30 M20 40Q32 45 44 40" fill="none" stroke="#5d6c79"/>'
		"travel_cloak":return '<path fill="#3f6b4a" d="M24 12H40L46 22L52 50Q32 56 12 50L18 22Z"/><path fill="#e2a83c" d="M28 15A4 4 0 1 0 36 15A4 4 0 1 0 28 15"/><path d="M24 24L20 48 M40 24L44 48 M32 22V52" fill="none" stroke="#2a4a33"/>'
		"painted_pottery":return '<path fill="#c96a3a" d="M24 12H40V18Q54 26 46 44Q40 52 32 52Q24 52 18 44Q10 26 24 18Z"/><path d="M16 30Q32 36 48 30" fill="none" stroke="#f3e2b8" stroke-width="4"/><path d="M20 39Q24 35 28 39Q32 43 36 39Q40 35 44 39" fill="none" stroke="#284f8f" stroke-width="3"/>'
		"bananas":return '<path fill="#eca429" d="M42 14Q41 38 11 32Q28 60 49 19Z"/><path fill="#f3d54b" d="M46 15Q43 48 13 40Q47 66 52 16Z"/><path stroke="#fff2a1" d="M32 46Q43 44 47 28" fill="none"/>'
		"cheese":return '<path fill="#f6ce5e" d="M10 31L39 13Q51 17 54 28L53 44L10 50Z M10 31L54 28"/><circle fill="#bd7931" cx="28" cy="39" r="4"/><circle fill="#bd7931" cx="43" cy="35" r="3"/>'
		"fish":return '<path fill="#83bbcb" d="M9 33Q26 10 43 29L54 19V45L43 37Q26 55 9 33Z"/><path d="M24 25Q29 33 24 41 M36 27L31 32L36 36" fill="none" stroke="#427282"/><circle cx="17" cy="32" r="2" fill="#241725"/>'
		"meat":return '<path d="M30 33L14 49" stroke="#ffe8b7" stroke-width="8"/><path fill="#b04a31" d="M18 35Q16 27 31 16Q48 5 53 24Q56 42 27 44Z"/><path d="M27 29Q30 22 40 20" fill="none" stroke="#ffbd79" stroke-width="4"/>'
		"tanned_hide","raw_hide":return '<path fill="#b4713d" d="M23 10L32 14L41 10L52 22L44 28L44 37L51 44L41 54L30 49L22 54L11 44L20 37L20 27L12 21Z"/><path stroke="#e9b875" d="M27 20Q23 34 27 43" fill="none"/>'
		"amber","gems","jewelry":return '<path fill="#%s" d="M10 26L22 13H43L54 26L32 52Z M10 26H54 M32 52L22 26L32 13L43 26Z"/><path d="M17 25L24 17" stroke="#fff8b6" stroke-width="4"/>'%("f19a2b" if key=="amber" else "56d8bc")
	return ""
