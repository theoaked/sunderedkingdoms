shader_type canvas_item;
render_mode unshaded;
// Marca no chão em pixels do mundo (scripts/vfx/ground_mark.gd). Cada célula vem
// com o índice do piso em COLOR.r, e o piso escolhe as quatro cores.

uniform vec4 palette[36];  // por piso: terra, fundo, borda clara, amassado
uniform float radius = 60.0;
uniform float seed = 0.0;
uniform float age = 0.0;
uniform float fade = 0.0;
uniform vec4 stain = vec4(0.0);  // o que tinge a terra, e quanto
uniform vec3 heat_ink = vec3(1.0, 0.62, 0.2);
uniform float heat_on = 0.0;     // 1 = brasa nas rachaduras
uniform float heat_time = 5.0;
uniform float cracks = 9.0;
uniform vec4 debris = vec4(0.0);
varying vec2 local;
varying flat int ground;

float hash(vec2 p) {
	return fract(sin(dot(p + seed, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

float bayer(vec2 p) {
	ivec2 c = ivec2(mod(p, 4.0));
	int m[16] = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 };
	return (float(m[c.y * 4 + c.x]) + 0.5) / 16.0;
}

bool cracked(vec2 p) {
	float dist = length(p);
	float turn = atan(p.y, p.x);
	for (float i = 0.0; i < cracks; i++) {
		float reach = radius * (0.55 + 0.5 * hash(vec2(i, 3.0)));
		if (dist > reach) {
			continue;
		}
		float way = TAU * (i + hash(vec2(i, 9.0)) * 0.7) / cracks + (noise(vec2(dist * 0.11, i * 7.0)) - 0.5) * 0.7;
		float off = abs(mod(turn - way + PI, TAU) - PI) * dist;
		if (off < mix(2.4, 0.5, dist / reach)) {
			return true;
		}
	}
	return false;
}

void vertex() {
	local = VERTEX;
	ground = int(COLOR.r * 16.0 + 0.5);
}

void fragment() {
	vec2 p = floor(local) + 0.5;
	p.y *= 1.12;
	float grain = bayer(floor(local));
	float d = length(p) / radius + (noise(p * 0.085) - 0.5) * 0.34;
	vec4 soil = palette[ground * 4];
	vec4 deep = palette[ground * 4 + 1];
	vec4 edge = palette[ground * 4 + 2];
	// Estilhaço (gelo) também cobre o fundo da cova.
	deep.rgb = mix(deep.rgb, stain.rgb, stain.a * step(1.5, stain.r + stain.g) * 0.75);
	vec4 flat_ink = palette[ground * 4 + 3];
	soil = vec4(mix(soil.rgb, stain.rgb, stain.a), max(soil.a, stain.a));
	vec4 ink = vec4(0.0);
	// Fora da cova: capim ou poeira deitados para longe do centro.
	float blade = noise(vec2(atan(p.y, p.x) * radius * 0.3, length(p) * 0.06));
	if (d > 0.62 && d < 1.1 && blade > 0.42 && grain < (1.1 - d) * 2.6) {
		ink = flat_ink;
	}
	if (grain < (0.74 - d) * 6.0) {
		ink = soil;
		if (noise(p * 0.3) > 0.66) {
			ink = mix(soil, edge, 0.4);
		}
	}
	if (grain < (0.36 - d) * 5.0) {
		ink = vec4(mix(soil.rgb, deep.rgb, 0.7), max(soil.a, deep.a * 0.8));
	}
	// Borda erguida: luz embaixo, sombra em cima.
	if (d > 0.66 && d < 0.76 && noise(p * 0.2 + 5.0) > 0.4) {
		float side = p.y / length(p);
		if (grain < abs(side) * 0.9) {
			ink = side > 0.0 ? mix(soil, edge, 0.75) : mix(soil, deep, 0.6);
		}
	}
	if (cracked(p + vec2(0.0, -1.2)) && d < 1.0) {
		ink = mix(soil, edge, 0.6);
		ink.a = 1.0;
	}
	if (cracked(p)) {
		ink = deep;
		float heat = heat_on * clamp(1.15 - age / heat_time - d * 0.5, 0.0, 1.0);
		if (heat > 0.0 && noise(p * 0.2 + age * 0.8) < heat + 0.15) {
			ink = vec4(mix(heat_ink * vec3(0.62, 0.2, 0.25), heat_ink, heat * noise(p * 0.4 + age)), 1.0);
		}
	}
	// Torrões e lascas espalhados.
	vec2 lump = floor(local / 3.0);
	float h = hash(lump);
	if (h > 0.955 && d > 0.45 && d < 1.25) {
		ink = fract(h * 91.0) > 0.5 ? vec4(soil.rgb, 1.0) : vec4(edge.rgb, 1.0);
	}
	vec2 shard = floor(local / vec2(4.0, 3.0));
	h = hash(shard + 40.0);
	if (debris.a > 0.0 && h > 0.965 && d > 0.2 && d < 1.2) {
		ink = vec4(debris.rgb * (fract(h * 77.0) > 0.5 ? 1.0 : 0.6), 1.0);
	}
	// Some em pontilhado, sem ficar translúcida.
	if (grain < fade) {
		ink.a = 0.0;
	}
	COLOR = ink;
}
