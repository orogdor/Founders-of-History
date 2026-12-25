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
		"flax":return '<path d="M22 52L26 22 M32 52V16 M42 52L38 22 M28 52L21 28 M36 52L45 28" stroke="#a9b55a" stroke-width="3" fill="none"/><g fill="#7fa6e0"><circle cx="26" cy="20" r="5"/><circle cx="32" cy="13" r="5"/><circle cx="39" cy="20" r="5"/><circle cx="20" cy="27" r="4"/><circle cx="46" cy="27" r="4"/></g><path d="M23 42H41" stroke="#d9a04a" stroke-width="5"/>'
		"raw_wool":return '<path fill="#efe6d2" d="M18 44Q8 42 12 32Q8 22 20 20Q24 10 34 15Q46 10 49 22Q58 28 51 37Q52 48 40 47Q30 54 18 44Z"/><path d="M22 28Q26 24 30 28 M34 24Q38 20 42 25 M24 38Q29 34 33 39 M39 36Q43 32 47 36" fill="none" stroke="#b9a988" stroke-width="2.4"/>'
		"cloth_fiber":return '<path fill="#d8c48e" d="M20 14Q32 8 44 14L40 30Q52 44 46 52H18Q12 44 24 30Z"/><path d="M26 36L22 50 M32 35V51 M38 36L42 50 M27 15L29 27 M37 15L35 27" fill="none" stroke="#a98f55"/><path d="M24 30H40" stroke="#8d5a2f" stroke-width="5"/>'
		"silk":return '<path fill="#f3ead0" d="M12 29Q12 17 24 19Q36 21 34 33Q32 43 22 41Q12 39 12 29Z"/><path fill="#fff7e2" d="M30 40Q30 28 42 30Q54 32 52 42Q50 52 40 50Q30 48 30 40Z"/><path d="M15 27Q23 23 31 28 M14 33Q23 29 32 34 M33 38Q41 34 50 39 M33 44Q41 40 50 45" stroke="#c9b27a" fill="none"/>'
		"dyes":return '<path fill="#8d5a34" d="M8 34H25V48Q16 53 8 48Z M39 34H56V48Q48 53 39 48Z"/><path fill="#a86f3f" d="M22 24H42V43Q32 48 22 43Z"/><ellipse cx="16.500" cy="34" rx="8.500" ry="4" fill="#c2363f"/><ellipse cx="47.500" cy="34" rx="8.500" ry="4" fill="#e0a52e"/><ellipse cx="32" cy="24" rx="10" ry="4.500" fill="#3b5fc0"/>'
		"cloth_pigment":return '<path fill="#7c3fa0" d="M13 35Q22 17 32 16Q42 17 51 35Z"/><path fill="#9a6a41" d="M9 34H55Q53 50 32 52Q11 50 9 34Z"/><path d="M23 28Q28 21 35 22" stroke="#c79be0" stroke-width="3" fill="none"/>'
		"cutstone":return '<path fill="#a9a698" d="M10 36L30 30L54 36V48L32 55L10 48Z"/><path fill="#dcd8ca" d="M10 36L30 30L54 36L32 42Z"/><path fill="#b9b6a8" d="M19 20L34 14L47 20V30L33 35L19 30Z"/><path fill="#ece8da" d="M19 20L34 14L47 20L33 25Z"/><path d="M33 25V35 M32 42V55" stroke="#75726a"/>'
		"ore":return '<path fill="#6d5a50" d="M9 46L15 30L28 26L36 34L34 51L16 53Z"/><path fill="#83705f" d="M30 48L32 24L44 15L55 30L52 48L40 54Z"/><path d="M18 37L26 33 M20 45L28 41 M38 27L46 24 M40 38L48 34 M42 46L48 43" stroke="#d9803f" stroke-width="4" fill="none"/>'
		"carts":return '<path fill="#9a6531" d="M9 22H49L45 37H13Z"/><path d="M48 26L58 19 M12 29H47" stroke="#c9924e" stroke-width="3"/><circle cx="29" cy="43" r="10" fill="#4a2f1b" stroke="#d9a35a" stroke-width="4"/><path d="M29 34V52 M20 43H38" stroke="#d9a35a"/>'
		"saltpeter":return '<path fill="#e9edf0" d="M9 49L18 28L25 38L32 14L41 36L47 25L55 49Z"/><path d="M32 14L34 48 M18 28L22 48 M47 25L45 48" stroke="#9fb2c2" fill="none"/>'
		"gunpowder":return '<path fill="#7a4a26" d="M17 17Q32 10 47 17V46Q32 54 17 46Z"/><path d="M17 26Q32 32 47 26 M17 39Q32 45 47 39" stroke="#d8a24a" stroke-width="4" fill="none"/><ellipse cx="32" cy="17" rx="15" ry="5" fill="#2a2a31"/>'
		"perfume":return '<path fill="#d98bb5" d="M22 30Q22 24 28 24H36Q42 24 42 30L47 44Q47 53 38 53H26Q17 53 17 44Z"/><path fill="#f0d27a" d="M27 16H37V24H27Z"/><circle cx="32" cy="12" r="4" fill="#f0d27a"/><path d="M24 36Q28 31 34 32" stroke="#ffe9f4" fill="none" stroke-width="3"/>'
		"chocolate":return '<path fill="#5b3220" d="M13 20L42 11L53 42L24 51Z"/><path d="M23 17L33 48 M33 14L43 45 M17 30L46 21" stroke="#93593a" fill="none" stroke-width="3"/><path fill="#d8b24a" d="M20 40L49 31L53 42L24 51Z"/>'
		"rubber":return '<circle cx="32" cy="32" r="21" fill="#30313a"/><circle cx="32" cy="32" r="15" stroke="#6a6e7a" fill="none" stroke-width="3" stroke-dasharray="4 4"/><circle cx="32" cy="32" r="9" fill="#9aa0aa"/>'
		"vehicles":return '<path fill="#4c7d8f" d="M8 20H36V43H8Z"/><path fill="#c98b3d" d="M36 27H48L56 36V43H36Z"/><path fill="#d8ecf2" d="M39 30H46L51 36H39Z"/><circle cx="19" cy="44" r="6" fill="#26262e"/><circle cx="46" cy="44" r="6" fill="#26262e"/><circle cx="19" cy="44" r="2" fill="#d6b06a"/><circle cx="46" cy="44" r="2" fill="#d6b06a"/>'
		"electronics":return '<path d="M24 53V11 M32 53V11 M40 53V11 M53 24H11 M53 32H11 M53 40H11" stroke="#e6c15c" stroke-width="3"/><path fill="#2f6a52" d="M17 17H47V47H17Z"/><path fill="#1c2028" d="M25 25H39V39H25Z"/>'
	return ""
