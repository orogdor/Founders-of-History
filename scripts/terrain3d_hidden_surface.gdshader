shader_type spatial;

// River, bank and ocean surfaces keep their existing mesh instance and material.
void vertex() {
	POSITION = vec4(0.0, 0.0, 1.0, 1.0);
}
