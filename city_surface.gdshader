shader_type spatial;
render_mode unshaded, cull_back;

uniform vec4 base_color : source_color = vec4(0.3,0.34,0.38,1.0);
uniform sampler2D surface_map : repeat_enable, filter_linear_mipmap;
uniform float surface_kind = 0.0;
uniform float glow_strength = 0.0;
uniform vec4 haze_color : source_color = vec4(0.098,0.149,0.224,1.0);
varying vec3 city_pos;
varying vec3 city_normal;

void vertex() {
	city_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	city_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(city_normal);
	vec3 a = abs(n);
	// Each box face uses the same real-world texel density, including MultiMesh.
	vec2 uv = city_pos.xy;
	if (a.y > a.x && a.y > a.z) {
		uv = city_pos.xz;
	} else if (a.x > a.z) {
		uv = city_pos.zy;
	}
	float tex_scale = 0.55;
	if (surface_kind > 1.5 && surface_kind < 2.5) {
		tex_scale = 0.75;
	}
	vec3 texel = texture(surface_map, uv * tex_scale).rgb;
	float pattern = 0.78 + texel.r * 0.40;
	if (surface_kind > 0.5 && surface_kind < 1.5) {
		pattern = 0.73 + texel.g * 0.40;
	} else if (surface_kind > 1.5 && surface_kind < 2.5) {
		pattern = 0.62 + texel.b * 0.66;
	} else if (surface_kind > 2.5) {
		pattern = 0.98;
	}
	// Cheap fixed directional illumination; underside faces stay dark.
	vec3 light_dir = normalize(vec3(-0.48,0.84,0.36));
	float face_light = 0.55 + 0.60 * max(dot(n,light_dir),0.0);
	face_light *= mix(0.72,1.0,smoothstep(-0.9,0.1,n.y));
	float grime = mix(0.83,1.0,smoothstep(0.0,1.8,city_pos.y));
	if (surface_kind > 2.5) {
		grime = 1.0;
	}
	vec3 result = base_color.rgb * pattern * face_light * grime;
	result = mix(result,base_color.rgb * 1.13,glow_strength);
	// Distant contrast falls away without volumetric fog or shadow maps.
	float fog = smoothstep(23.0,150.0,length(VERTEX))*0.86;
	ALBEDO = mix(result,haze_color.rgb,fog);
}
