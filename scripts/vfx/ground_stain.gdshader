shader_type canvas_item;
// Mancha sem contorno de uma área no chão (scripts/vfx/ground_stain.gd): cor
// transparente com veios, que se desfaz em pontos na borda irregular. A cor
// vem do self_modulate, e a luz do lugar vale para ela. Pixels inteiros, como o resto da arte.

uniform float radius = 60.0;
uniform int form = 0;        // 0 círculo, 1 leque, 2 faixa, 3 onda de choque
uniform vec2 dir = vec2(1.0, 0.0);
uniform float side = 0.0;    // leque: meia abertura em radianos; faixa: meia largura em px
uniform float squash = 1.0;  // achata na vertical
uniform float seed = 0.0;
uniform float wobble = 0.2;  // quanto a borda varia
uniform float waves = 0.04;  // tamanho dessas ondas
uniform float spikes = 0.0;  // pontas para fora
varying vec2 local;

float hash(vec2 p) {
	return fract(sin(dot(p + seed, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

// De -1 a 1.
float rough(vec2 p) {
	return (noise(p) * 0.57 + noise(p * 2.0 + 17.0) * 0.29 + noise(p * 4.0 + 41.0) * 0.14) * 2.0 - 1.0;
}

// Veio fino: perto de onde o ruído troca de sinal, com a mesma grossura em toda parte (quem chama o interrompe).
bool vein(vec2 p) {
	p = p * 0.055 + 90.0;
	float here = noise(p) + noise(p * 2.0) * 0.5 - 0.75;
	float e = 0.055;
	float right = noise(p + vec2(e, 0.0)) + noise((p + vec2(e, 0.0)) * 2.0) * 0.5 - 0.75;
	float down = noise(p + vec2(0.0, e)) + noise((p + vec2(0.0, e)) * 2.0) * 0.5 - 0.75;
	return abs(here) < 0.65 * length(vec2(right - here, down - here));
}

float bayer(vec2 p) {
	ivec2 c = ivec2(mod(p, 4.0));
	int m[16] = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 };
	return (float(m[c.y * 4 + c.x]) + 0.5) / 16.0;
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = floor(local) + 0.5;
	float grain = bayer(floor(local));
	p.y /= squash;
	// 0 no centro, 1 onde a área acaba de verdade.
	float d = length(p) / radius;
	if (form == 1) {
		float off = acos(clamp(dot(normalize(p), dir), -1.0, 1.0));
		d = max(d, 1.0 + (off - side) * length(p) / 22.0);
	} else if (form == 2) {
		float along = dot(p, dir);
		float across = abs(dot(p, vec2(-dir.y, dir.x)));
		d = max(1.0 + (across - side * mix(0.5, 1.0, clamp(along / radius, 0.0, 1.0))) / 18.0, 1.0 + max(along - radius, -along) / 18.0);
	}
	float turn = atan(p.y, p.x);
	float spike = abs(sin(turn * 9.0 + seed + rough(p * waves * 0.6) * 2.5));
	float room = 1.02 + wobble * rough(p * waves) + spikes * (0.62 - pow(spike, 0.6)) - d;
	float a = 0.0;
	if (form == 3) {
		// Densa perto da borda, falhada, e some para dentro.
		float band = clamp(1.0 - abs(room - 0.07) / 0.13, 0.0, 1.0) * clamp(0.75 + rough(p * waves * 1.7) * 1.4, 0.0, 1.0);
		a = grain < band ? 0.95 : (room > 0.0 ? 0.22 : 0.0);
	} else if (grain < room * 5.0) {
		a = mix(0.3, 0.5, clamp(room * 1.6, 0.0, 1.0));
		if (grain < room * 3.0 && noise(p * 0.08 + 7.0) > 0.42 && vein(p)) {
			a = 0.95;
		}
	}
	COLOR.a *= a;
}
