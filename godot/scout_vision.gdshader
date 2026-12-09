shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;

const int LAST_SAMPLE = 28;
uniform float sight_distances[29];
uniform vec3 scout_origin;
uniform vec2 scout_heading = vec2(1.0, 0.0);
uniform float half_angle = 0.977384;
uniform float sight_range = 1.35;
uniform bool eyes_open = true;
uniform bool scout_visible = true;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec3 scene = texture(scene_color, SCREEN_UV).rgb;
	float depth = texture(scene_depth, SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
	#else
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	#endif
	vec4 world = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 relative = world.xyz / world.w - scout_origin;
	vec2 offset = relative.xz;
	float distance_to_scout = length(offset);
	float luminance = dot(scene, vec3(0.2126, 0.7152, 0.0722));
	float falloff = mix(0.72, 0.41, smoothstep(0.06, sight_range, distance_to_scout));
	vec3 unseen = vec3(luminance * falloff);

	float visibility = 0.0;
	if (eyes_open && depth > 0.00001) {
		float cross_product = scout_heading.x * offset.y - scout_heading.y * offset.x;
		float forward = dot(scout_heading, offset);
		float angle = atan(cross_product, forward + 0.000001);
		float index = clamp((angle + half_angle) / (2.0 * half_angle), 0.0, 1.0) * float(LAST_SAMPLE);
		int lower = int(floor(index));
		int upper = min(lower + 1, LAST_SAMPLE);
		float reach = mix(sight_distances[lower], sight_distances[upper], fract(index));
		float angle_fade = 1.0 - smoothstep(half_angle - 0.17, half_angle, abs(angle));
		float depth_fade = 1.0 - smoothstep(max(0.0, reach - 0.13), reach + 0.006, distance_to_scout);
		visibility = angle_fade * depth_fade;
	}
	if (scout_visible && depth > 0.00001 && relative.y >= -0.008 && relative.y <= 0.13) {
		// Keep the tiny scout readable where its own body crosses the sight boundary.
		float scout_color = 1.0 - smoothstep(0.047, 0.083, distance_to_scout);
		visibility = max(visibility, scout_color);
	}
	ALBEDO = mix(unseen, scene, visibility);
}
