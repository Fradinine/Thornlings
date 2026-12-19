shader_type spatial;

uniform vec4 surface_color : source_color;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	// Keep the fade in the opaque pass so the scout's vision grade sees both surfaces.
	vec2 pixel = floor(FRAGCOORD.xy);
	float threshold = fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
	if (threshold >= opacity) {
		discard;
	}
	ALBEDO = surface_color.rgb;
	ROUGHNESS = 0.95;
}
