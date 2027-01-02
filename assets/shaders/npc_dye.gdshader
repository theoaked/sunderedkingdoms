shader_type canvas_item;

// Paleta da peça em sRGB. A cor de vértice inclui os flashes de dano.
uniform vec3 dye;
uniform float reference;
uniform bool skin;
uniform int crest = -1;
uniform vec3 accent;
uniform bool staff;
varying vec4 modulation;

void vertex() {
	modulation = COLOR;
}

bool emblem(ivec2 p) {
	// Linhas de cinco pixels, da esquerda para a direita.
	ivec3 a[5] = {ivec3(5,14,30), ivec3(21,31,14), ivec3(4,14,4),
	              ivec3(4,10,21), ivec3(21,14,4)};
	ivec2 b[5] = {ivec2(20,16), ivec2(14,27), ivec2(21,14),
	              ivec2(10,4), ivec2(14,21)};
	int line = p.y < 3 ? a[crest][p.y] : b[crest][p.y-3];
	return (line & (16 >> p.x)) != 0;
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	float lum = dot(src.rgb, vec3(.35,.50,.15));
	if (lum >= 32.0/255.0 && (!skin || src.r > src.g)) {
		src.rgb = min(vec3(1.0), dye * lum / reference);
	}
	// A mão reutiliza o quadro frontal em repouso, inclusive no perfil oeste.
	ivec2 pixel = ivec2(UV / TEXTURE_PIXEL_SIZE) - ivec2(0,128);
	ivec2 p = pixel - ivec2(37,30);
	if (crest >= 0 && crest < 5 && all(greaterThanEqual(p,ivec2(0))) && all(lessThan(p,ivec2(5)))) {
		if (emblem(p)) {
			src.rgb = accent;
		}
	}
	if (staff && pixel.y < 20 && pixel.x < 32 && lum > .22) {
		src.rgb = accent;
	}
	COLOR = src * modulation;
}
