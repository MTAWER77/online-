shader_type spatial;
// Flat-shaded "low-poly" material with a soft warm rim: every triangle gets one flat normal,
// so smooth primitives read as faceted, hand-modelled forms. Colour = `albedo`.

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
uniform float glow : hint_range(0.0, 1.0) = 0.0;
uniform float rim : hint_range(0.0, 1.0) = 0.3;

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	// Always face the camera (view-space position points away from the camera).
	if (dot(n, VERTEX) > 0.0) {
		n = -n;
	}
	NORMAL = n;
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness;
	SPECULAR = 0.3;
	RIM = rim;
	RIM_TINT = 0.55;
	EMISSION = albedo.rgb * glow;
}
