shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Matte Miniature Clay Shader v0.2 (supports UV tiling, handmade thumbprint bump, hit-flash, warm rim)
uniform vec4 albedo_color : source_color = vec4(0.35, 0.42, 0.30, 1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float clay_roughness : hint_range(0.45, 1.0) = 0.88;
uniform float bump_scale : hint_range(1.0, 60.0) = 20.0;
uniform float bump_strength : hint_range(0.0, 0.35) = 0.08;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(0.96, 0.90, 0.78, 1.0);
uniform float rim_power : hint_range(1.0, 6.0) = 3.2;
uniform float rim_amount : hint_range(0.0, 0.6) = 0.14;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float clay_noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i + vec3(0.0, 0.0, 0.0)), hash(i + vec3(1.0, 0.0, 0.0)), f.x),
		    mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x),
		    mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
		f.z
	);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV * uv_scale);
	float n = clay_noise(VERTEX * bump_scale);
	float grain = (n - 0.5) * bump_strength;

	vec3 base = tex.rgb * albedo_color.rgb;
	base *= (1.0 + grain * 0.55);
	base = mix(base, vec3(1.0, 0.96, 0.88), flash_amount);

	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), rim_power);
	ALBEDO = base;
	ROUGHNESS = clamp(clay_roughness + grain * 0.3, 0.62, 1.0);
	METALLIC = 0.0;
	RIM = 0.24;
	RIM_TINT = 0.35;
	EMISSION = rim_color.rgb * fresnel * rim_amount + vec3(0.95, 0.88, 0.72) * flash_amount * 1.4;
}
