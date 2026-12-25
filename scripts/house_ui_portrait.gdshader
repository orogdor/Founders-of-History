shader_type canvas_item;
// The disc is cut out of the control, not out of the picture: a picture that is wider than
// high shows only its middle and would otherwise keep straight sides.
uniform vec2 size = vec2(1.0);
varying vec2 at;
void vertex() {
 at = VERTEX / size;
}
void fragment() {
 float edge = 1.0 - smoothstep(0.485, 0.5, length(at - vec2(0.5)));
 float bottom = 1.0 - smoothstep(0.81, 0.83, at.y);
 COLOR = texture(TEXTURE, UV);
 COLOR.a *= edge * bottom;
}
