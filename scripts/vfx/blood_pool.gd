extends RefCounted
## Poça em pixels nativos. Cada quadro revela mais da mancha sem esticar os pixels.
const ART := [
	"...........rr......................",
	"....r......d.....ddddd.......r.....",
	"..............ddrrrrrrdd....dd.....",
	"......dd..ddrrrbbbbbrrrrdd.........",
	".....rbbddrbbbbbrbbbbbbbrrrdd......",
	"......drrrbbrrrrrrrbbbbbbrrrd..rr..",
	"...ddrrbbbrrrddddrrrbbrrrrdd...d...",
	".rrrbbbbbrrddddddddrrrrrrd.........",
	"..ddrrbbrrrdddddddrrrbbrrrdd.......",
	".....ddrrbbrrrrrrrbbbbbbbbrrrdd....",
	".......drbbbhhbbbbbbrrrbbbrrdd.....",
	"...br...ddrrrbbbbrrrdd.drrd.....r..",
	"...d......ddrrrrrdd.....dd.........",
	".............ddd......br.....rr....",
	".......rr.............d......d.....",
	"........d.......r..................",
]
const INK := {"d": Color("421726"), "r": Color("701928"), "b": Color("9d2630"), "h": Color("c44339")}
const RADII := [4, 7, 10, 13, 15, 19]
static var _frames: Array[Texture2D] = []

static func frame(index: int) -> Texture2D:
	if _frames.is_empty():
		for radius: int in RADII:
			var img := Image.create(36, 16, false, Image.FORMAT_RGBA8)
			for y in ART.size():
				for x in ART[y].length():
					var pixel: String = ART[y][x]
					if pixel != "." and Vector2(x - 16, (y - 7) * 2).length_squared() <= radius * radius:
						img.set_pixel(x, y, INK[pixel])
			_frames.append(ImageTexture.create_from_image(img))
	return _frames[index]
