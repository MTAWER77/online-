shader_type spatial;
// Glossy supermarket floor: cream / slate checker tiles, dark grout, a dashed yellow guide line
// down the middle and soft pools of cold light under every ceiling tube.

uniform float light_period = 5.0;
uniform float scroll = 0.0;   // how far the aisle has "run" past the cart (wraps at 90 m)
uniform float tile_size = 0.9;
uniform vec4 tile_a : source_color = vec4(0.82, 0.80, 0.74, 1.0);
uniform vec4 tile_b : source_color = vec4(0.16, 0.20, 0.26, 1.0);
uniform vec4 line_color : source_color = vec4(1.0, 0.9, 0.23, 1.0);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float z = wpos.z - scroll;
	vec2 uv = vec2(wpos.x, z) / tile_size;
	vec2 g = floor(uv);
	float chk = mod(g.x + g.y, 2.0);
	vec3 col = mix(tile_a.rgb, tile_b.rgb, chk);
	vec2 f = fract(uv);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	col *= mix(0.3, 1.0, smoothstep(0.0, 0.03, edge));

	float dashed = step(abs(wpos.x), 0.06) * step(fract(z / 1.2), 0.55);
	col = mix(col, line_color.rgb, dashed);

	float d = abs(mod(z + light_period * 0.5, light_period) - light_period * 0.5);
	float pool = exp(-d * d / 1.6) * (exp(-pow(abs(wpos.x) - 1.4, 2.0) / 1.2));

	ALBEDO = col;
	ROUGHNESS = 0.14;
	SPECULAR = 0.9;
	EMISSION = vec3(0.7, 0.9, 1.0) * pool * 0.16;
}
