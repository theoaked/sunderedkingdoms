shader_type canvas_item;
render_mode unshaded;
// Clarão dos momentos grandes: clareia o que já está na tela, na cor da luz.
// Um retângulo só para todas as luzes (scripts/vfx/moment_light.gd).

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec3 spots[16];  // x, y (px do mundo, a partir do canto da tela), raio
uniform vec4 inks[16];   // cor, força
uniform int count = 0;
varying vec2 spot;

float bayer(vec2 p) {
	ivec2 c = ivec2(mod(p, 4.0));
	int m[16] = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 };
	return (float(m[c.y * 4 + c.x]) + 0.5) / 16.0;
}

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec2 p = floor(spot);
	float grain = bayer(p);
	vec3 light = vec3(0.0);
	for (int i = 0; i < count; i++) {
		float d = length((p - spots[i].xy) * vec2(1.0, 1.2)) / spots[i].z;
		float f = clamp(1.0 - d, 0.0, 1.0);
		// Degraus com pontilhado: a borda da luz fica em pixels, como a arte.
		light += inks[i].rgb * inks[i].a * floor(f * 6.0 + grain) / 6.0;
	}
	vec3 base = texture(screen, SCREEN_UV).rgb;
	light *= 1.0 - 0.6 * smoothstep(0.45, 0.9, dot(base, vec3(0.3, 0.5, 0.2)));
	vec3 lit = base * (1.0 + light * 1.5) + light * 0.09;
	// Piso claro (neve) pega a cor da luz em vez de estourar em branco.
	lit /= max(1.0, max(lit.r, max(lit.g, lit.b)));
	COLOR = vec4(lit, 1.0);
}
