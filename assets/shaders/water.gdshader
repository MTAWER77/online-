shader_type spatial;
// Rich teal low-poly sea: faceted triangles, shallow-to-deep gradient around the palm island,
// restrained foam, warm sun glints on the crests. Distance haze comes from the scene fog.

uniform vec3 shallow_col : source_color = vec3(0.22, 0.66, 0.62);
uniform vec3 mid_col : source_color = vec3(0.07, 0.47, 0.52);
uniform vec3 deep_col : source_color = vec3(0.03, 0.23, 0.33);
uniform vec3 foam_col : source_color = vec3(0.93, 0.97, 0.95);
// x, z, radius at sea level. (A negative radius switches an island off.)
uniform vec3 island_a = vec3(0.0, 0.0, -1000.0);
uniform vec3 island_b = vec3(-1.24, 4.68, 1.75);

varying vec3 wpos;
varying float wave;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(p.x * 0.35 + TIME * 0.9) * 0.5 + sin(p.z * 0.45 + TIME * 1.1) * 0.4 + sin((p.x + p.z) * 0.8 + TIME * 1.6) * 0.2;
	wave = w;
	wpos = p + vec3(0.0, w * 0.12, 0.0);
	VERTEX.y += w * 0.12;
}

float shore_dist(vec2 p, vec3 isl) {
	return length(p - isl.xy) - isl.z;
}

void fragment() {
	vec3 fn = normalize(cross(dFdx(wpos), dFdy(wpos)));
	if (fn.y < 0.0) {
		fn = -fn;
	}
	float facet = clamp(dot(fn, normalize(vec3(-0.3, 1.0, 0.4))), 0.0, 1.0);

	float d = min(shore_dist(wpos.xz, island_a), shore_dist(wpos.xz, island_b));
	vec3 c = mix(shallow_col, mid_col, smoothstep(0.3, 5.0, d));
	c = mix(c, deep_col, smoothstep(5.0, 40.0, d));
	c *= clamp(0.88 + (facet - 0.8) * 1.6, 0.75, 1.15);

	vec3 glint = vec3(1.0, 0.84, 0.58);
	c += glint * smoothstep(0.62, 0.95, wave) * 0.12;
	float sp = sin(wpos.x * 6.0 + TIME * 1.6) * sin(wpos.z * 7.0 - TIME * 1.3);
	c += glint * smoothstep(0.92, 1.0, sp) * 0.22;

	float edge = 0.26 + 0.05 * sin(TIME * 2.0 + d * 5.0);
	float foam = (1.0 - smoothstep(0.0, edge, d)) * step(0.0, d);
	float ring = (1.0 - smoothstep(0.0, 0.05, abs(d - (0.6 + 0.1 * sin(TIME * 1.4))))) * 0.35;
	c = mix(c, foam_col, clamp(foam * 0.8 + ring, 0.0, 1.0));

	ALBEDO = c;
	EMISSION = c * 0.04;
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
}
