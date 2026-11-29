class_name ImageCodec
extends RefCounted
## Immagini dell'utente incluse nel file del tavolo (PNG o JPG in base64). Sono dati non fidati:
## le dimensioni si controllano dall'intestazione, prima di decodificare.

const SLOTS := ["playfield", "backbox"]
const MAX_SIDE := 4096
const IMPORT_SIDE := 2048
const MAX_BYTES := 4_000_000
const MAX_TEXT := 5_600_000  # base64 di MAX_BYTES
const MAX_SOURCE := 40_000_000

static var _cache := {}


## Larghezza e altezza dichiarate nel file; zero se non è un PNG o JPG leggibile.
static func dimensions(bytes: PackedByteArray) -> Vector2i:
	if bytes.size() > 24 and bytes.slice(0, 8) == PackedByteArray([137, 80, 78, 71, 13, 10, 26, 10]):
		return Vector2i(_big(bytes, 16, 4), _big(bytes, 20, 4))
	if bytes.size() > 4 and bytes[0] == 0xFF and bytes[1] == 0xD8:
		var i := 2
		while i + 9 < bytes.size():
			if bytes[i] != 0xFF:
				return Vector2i.ZERO
			var marker := bytes[i + 1]
			if marker == 0xFF:
				i += 1
				continue
			# i marcatori SOF contengono le dimensioni
			if marker >= 0xC0 and marker <= 0xCF and not marker in [0xC4, 0xC8, 0xCC]:
				return Vector2i(_big(bytes, i + 7, 2), _big(bytes, i + 5, 2))
			i += 2 + _big(bytes, i + 2, 2)
	return Vector2i.ZERO


static func _big(bytes: PackedByteArray, at: int, count: int) -> int:
	var value := 0
	for k in count:
		value = value * 256 + bytes[at + k]
	return value


static func _decode(bytes: PackedByteArray, limit: int) -> Image:
	var size := dimensions(bytes)
	if size.x < 1 or size.y < 1 or size.x > limit or size.y > limit:
		return null
	var image := Image.new()
	var error := image.load_png_from_buffer(bytes) if bytes[0] == 137 else image.load_jpg_from_buffer(bytes)
	return image if error == OK and not image.is_empty() else null


## Texture dal testo base64, o null se non valida. Il risultato resta in memoria.
static func texture(data: String) -> Texture2D:
	var key := "%d:%d" % [data.hash(), data.length()]
	if _cache.has(key):
		return _cache[key]
	var result: Texture2D = null
	if data.length() <= MAX_TEXT and data.length() % 4 == 0 and RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$").search(data) != null:
		var image := _decode(Marshalls.base64_to_raw(data), MAX_SIDE)
		if image != null:
			image.generate_mipmaps()
			result = ImageTexture.create_from_image(image)
	if _cache.size() > 24:
		_cache.clear()
	_cache[key] = result
	return result


## Legge un file scelto dall'utente, lo riduce e lo codifica: {ok, data, error}.
static func import_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "data": "", "error": "Impossibile aprire il file."}
	if file.get_length() > MAX_SOURCE:
		return {"ok": false, "data": "", "error": "Immagine troppo pesante (massimo 40 MB)."}
	var image := _decode(file.get_buffer(file.get_length()), 16384)
	if image == null:
		return {"ok": false, "data": "", "error": "Non è un'immagine PNG o JPG valida."}
	var side := IMPORT_SIDE
	while side >= 256:
		var copy := image.duplicate() as Image
		var longest := maxi(copy.get_width(), copy.get_height())
		if longest > side:
			copy.resize(maxi(1, copy.get_width() * side / longest), maxi(1, copy.get_height() * side / longest), Image.INTERPOLATE_LANCZOS)
		var bytes := copy.save_png_to_buffer() if copy.detect_alpha() != Image.ALPHA_NONE else copy.save_jpg_to_buffer(0.9)
		if bytes.size() <= MAX_BYTES:
			return {"ok": true, "data": Marshalls.raw_to_base64(bytes), "error": ""}
		side = side * 3 / 4
	return {"ok": false, "data": "", "error": "Non è stato possibile ridurre l'immagine."}
