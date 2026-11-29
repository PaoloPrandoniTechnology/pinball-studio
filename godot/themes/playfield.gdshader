shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Piano di gioco: sfumatura e isolati disegnati dal codice, più i motivi scelti nel tavolo.
uniform vec2 size = vec2(5.4, 10.8);
uniform vec2 origin = vec2(-2.7, -5.4);
uniform vec3 primary : source_color;
uniform vec3 secondary : source_color;
uniform vec3 accent : source_color;
uniform vec3 floor_a : source_color;
uniform vec3 floor_b : source_color;

// motivi: forma = (tipo 0 ragnatela / 1 raggiera / 2 anello, x, z, raggio); valore = (numero, passo)
uniform int motif_count = 0;
uniform vec4 motif_shape[12];
uniform vec4 motif_value[12];
uniform vec4 motif_color[12] : source_color;

uniform sampler2D image : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float image_opacity = 0.0;
uniform vec2 image_scale = vec2(1.0);
uniform float blocks = 1.0;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scratches : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec2 pos;

void vertex() {
	pos = VERTEX.xz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float line_aa(float d, float width) {
	float aa = fwidth(d);
	return 1.0 - smoothstep(width - aa, width + aa, d);
}

// ragnatela: raggi e anelli incurvati tra un raggio e l'altro
float web(vec2 p, vec2 centre, float radius, float spokes, float gap) {
	vec2 d = p - centre;
	float r = length(d);
	float sector = atan(d.y, d.x) / TAU * spokes;
	float f = fract(sector);
	float spoke = line_aa(min(f, 1.0 - f) / spokes * TAU * r, 0.008);
	float sag = 1.0 - 0.16 * sin(f * PI);
	float ring = line_aa(abs(fract(r / sag / gap) - 0.5) * gap, 0.006);
	return max(spoke, ring) * smoothstep(radius, radius * 0.55, r) * step(r, radius);
}

void fragment() {
	vec2 uv = (pos - origin) / size;
	vec3 base = mix(floor_a, floor_b, smoothstep(0.35, 0.95, uv.y));
	float vignette = smoothstep(1.0, 0.2, length((uv - 0.5) * vec2(1.5, 1.1)));
	base *= 0.45 + 0.75 * vignette;
	// isolati visti dall'alto, con finestre
	vec2 cell = floor(pos * 2.2);
	vec2 inside = fract(pos * 2.2);
	float block = step(0.08, inside.x) * step(inside.x, 0.92) * step(0.08, inside.y) * step(inside.y, 0.92);
	base *= mix(1.0, 0.75 + 0.5 * hash(cell), block * 0.6 * blocks);
	vec2 win = fract(pos * 13.0);
	float lit = step(0.86, hash(floor(pos * 13.0))) * step(0.3, win.x) * step(win.x, 0.7) * step(0.3, win.y) * step(win.y, 0.7) * block;
	lit *= smoothstep(0.75, 0.2, uv.y) * blocks;
	if (image_opacity > 0.0) {
		vec4 picture = texture(image, (uv - 0.5) * image_scale + 0.5);
		float cover = picture.a * image_opacity;
		base = mix(base, picture.rgb, cover);
		lit *= 1.0 - cover;
	}

	vec3 glow = vec3(0.0);
	for (int i = 0; i < motif_count; i++) {
		int kind = int(motif_shape[i].x + 0.5);
		vec2 centre = motif_shape[i].yz;
		float radius = motif_shape[i].w;
		vec3 tint = motif_color[i].rgb;
		float r = length(pos - centre);
		if (kind == 0) {
			base = mix(base, tint, web(pos, centre, radius, motif_value[i].x, motif_value[i].y) * 0.2);
		} else if (kind == 1) {
			vec2 d = pos - centre;
			float rays = step(0.5, fract(atan(d.y, d.x) / TAU * motif_value[i].x)) * smoothstep(radius, radius * 0.15, r);
			base = mix(base, tint * 0.55, rays * 0.35);
		} else {
			float halo = line_aa(abs(r - radius), 0.025);
			base = mix(base, tint, halo * 0.8);
			glow += tint * halo * 0.2;
		}
	}

	// venature del legno sotto la stampa
	float wood = dot(texture(grain, pos.yx * 0.22).rgb, vec3(0.3333));
	base *= 0.82 + wood * 0.6;
	ALBEDO = base;
	NORMAL_MAP = texture(grain_normal, pos.yx * 0.22).rgb;
	NORMAL_MAP_DEPTH = 0.12;
	// vernice lucida con i graffi dell'uso
	CLEARCOAT = 0.9;
	CLEARCOAT_ROUGHNESS = 0.04 + texture(scratches, pos * 0.3).r * 0.14;
	EMISSION = base * 0.1 + accent * lit * 0.35 + glow;
	ROUGHNESS = 0.28;
	METALLIC = 0.15;
	SPECULAR = 0.6;
}
