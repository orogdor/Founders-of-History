extends RefCounted

## The original pattern catalog uses Estonian display names. Keep the saved
## names readable while taking new English labels from the normal dictionary.
static func label(source: String) -> String:
	var translated:=TranslationServer.translate(source)
	if TranslationServer.get_locale().begins_with("et"):return translated
	return TranslationServer.translate(translated,&"wardrobe")
