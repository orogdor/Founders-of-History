extends SceneTree
## Vulkan reads every use of a uniform's name from the material, even where a function has a local variable
## of the same name. OpenGL does not, so such a shader looks right there and fails (white surfaces) or
## takes the wrong value on Vulkan. This finds the clashes without a graphics card.
## godot --headless --path . -s tests/shader_names.gd
const TYPES:="(?:float|int|uint|bool|[biu]?vec[234]|mat[234])"
var failures:=0
var checked:=0

func _init() -> void:
	# The check itself must see a clash, also behind a comma and in an included file.
	assert(clashes("uniform int grain;\nvec3 f(vec2 p){vec2 a=p*2.0, grain=a;return vec3(grain,0.0);}")==["grain"])
	if clashes("uniform int grain;\nfloat f(float grain){float b=max(grain,1.0), c=b;return c;}")!=[] or clashes("uniform int grain;\nvoid f(){for(int i=0;i<2;i++){float x=1.0, grain=2.0;}}")!=["grain"]:
		failures+=1;printerr("FAIL the check does not work")
	scan("res://")
	print("SHADER_NAMES ",checked," shaders, failures=",failures)
	quit(int(failures>0 or checked<20))

func scan(folder: String) -> void:
	for name in DirAccess.get_directories_at(folder):
		if not name.begins_with(".") and name!="build":scan(folder.path_join(name))
	for name in DirAccess.get_files_at(folder):
		if name.get_extension()!="gdshader":continue
		checked+=1;var path:=folder.path_join(name)
		for clash in clashes(expand(path,{})):
			failures+=1;printerr("FAIL ",path,": the local variable \"",clash,"\" has the name of a uniform")

func expand(path: String,seen: Dictionary) -> String:
	if seen.has(path):return ""
	seen[path]=true;var out:=""
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if line.strip_edges().begins_with("#include"):
			var file:=line.get_slice("\"",1);out+=expand(file if file.begins_with("res://") else path.get_base_dir().path_join(file),seen)+"\n"
		else:out+=line+"\n"
	return out

func clashes(code: String) -> Array:
	code=RegEx.create_from_string("/\\*[\\s\\S]*?\\*/|//[^\\n]*").sub(code," ",true)
	var uniforms:={}
	for found in RegEx.create_from_string("\\buniform\\s+(?:(?:lowp|mediump|highp)\\s+)?\\w+\\s+(\\w+)").search_all(code):uniforms[found.get_string(1)]=true
	var out: Array=[];var declared:=RegEx.create_from_string("\\b"+TYPES+"\\s+(?=\\w+\\s*(?:=|;|,|\\[))")
	for found in declared.search_all(code):
		if depth(code,found.get_start())==0:continue
		# every name of "float a = f(x, y), b;"
		var at:=found.get_end();var level:=0;var name:=true;var word:=""
		while at<code.length():
			var c:=code[at]
			if c in "([{":level+=1
			elif c in ")]}":
				level-=1
				if level<0:break
			if level==0 and c==";":break
			if level==0 and c==",":name=true;word=""
			elif name:
				if c.is_valid_identifier() or (word!="" and c.is_valid_int()):word+=c
				elif word!="":
					name=false
					if uniforms.has(word) and word not in out:out.append(word)
			at+=1
		if name and uniforms.has(word) and word not in out:out.append(word)
	return out

## Inside a function body; its parameters are safe.
func depth(code: String,to: int) -> int:
	return code.count("{",0,to)-code.count("}",0,to) if to>0 else 0
