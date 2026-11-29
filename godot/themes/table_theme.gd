class_name TableTheme
extends RefCounted
## Titolo, colori e testi di un tavolo: tutto ciò che ne definisce il soggetto.

const DEFAULT_COLORS := {
	"primary": "#e3101f", "secondary": "#1457ff", "accent": "#ffc53d", "rail": "#c9d4e6", "floor_a": "#0b1550",
	"floor_b": "#4a1066", "sky": "#05071a", "horizon": "#2a1450", "window": "#ffd27a", "ink": "#05060f",
}
const DEFAULT_TEXTS := {
	"lancio": "Tieni premuto SPAZIO (o A) e rilascia per lanciare",
	"multiball": "MULTIBALL! Tieni in gioco le palline",
	"tilt": "TILT! Aspetta la prossima pallina",
	"fine": "Partita finita",
	"libero": "Fai più punti che puoi",
	"wizard": "MULTIBALL FINALE!",
	"magnet": "PRESA!",
	"ramp": "RAMPA!",
	"bank": "BANCO COMPLETO",
	"mission_done": "MISSIONE COMPIUTA",
}

var data: Dictionary = {}


static func of(table: Dictionary) -> TableTheme:
	var theme := TableTheme.new()
	var source: Variant = table.get("theme")
	if source is Dictionary:
		theme.data = source
	return theme


## Accetta un nome del tema ("primary") oppure un colore "#rrggbb".
func color(key: String) -> Color:
	var colors: Dictionary = data.get("colors", {})
	var fallback := Color.from_string(DEFAULT_COLORS.get(key, "#c9d4e6"), Color.WHITE)
	if key.begins_with("#"):
		return Color.from_string(key, fallback)
	return Color.from_string(str(colors.get(key, "")), fallback)


func glow_material(key: String) -> StandardMaterial3D:
	return Shapes.material(color(key), 0.2, 0.3, 1.2)


func text(key: String) -> String:
	return str(data.get("texts", {}).get(key, DEFAULT_TEXTS.get(key, key)))


func material_style(key: String) -> String:
	return str(data.get("materials", {}).get(key, ""))


func title() -> String:
	return str(data.get("title", "FLIPPER"))


func subtitle() -> String:
	return str(data.get("subtitle", ""))


func playfield_material(rect: Rect2, art: Dictionary, images := {}) -> Material:
	var material := ShaderMaterial.new()
	material.shader = load("res://themes/playfield.gdshader")
	material.set_shader_parameter("size", rect.size)
	material.set_shader_parameter("origin", rect.position)
	material.set_shader_parameter("grain", load("res://assets/Wood097/color.jpg"))
	material.set_shader_parameter("grain_normal", load("res://assets/Wood097/normalgl.jpg"))
	material.set_shader_parameter("scratches", load("res://assets/Metal009/roughness.jpg"))
	for key in ["primary", "secondary", "accent", "floor_a", "floor_b"]:
		material.set_shader_parameter(key, color(key))
	var shapes := PackedVector4Array()
	var values := PackedVector4Array()
	var tints := PackedColorArray()
	for m: Dictionary in art.get("motifs", []).slice(0, 12):
		var kind := maxi(0, ["web", "rays", "ring"].find(m.get("type")))
		shapes.append(Vector4(kind, m.get("x", 0.0), m.get("z", 0.0), m.get("radius", 1.0)))
		values.append(Vector4(m.get("count", 16.0), m.get("gap", 0.4), 0.0, 0.0))
		tints.append(color(m.get("color", "accent")))
	material.set_shader_parameter("motif_count", shapes.size())
	material.set_shader_parameter("blocks", 1.0 if art.get("blocks", true) else 0.0)
	# immagine dell'utente: riempie il piano senza deformarsi
	var picture: Texture2D = ImageCodec.texture(images.playfield) if images.has("playfield") else null
	material.set_shader_parameter("image_opacity", float(art.get("image_opacity", 1.0)) if picture != null else 0.0)
	if picture != null:
		var ratio := (rect.size.x / rect.size.y) / (float(picture.get_width()) / picture.get_height())
		material.set_shader_parameter("image", picture)
		material.set_shader_parameter("image_scale", Vector2(minf(1.0, ratio), minf(1.0, 1.0 / ratio)))
	shapes.resize(12)
	values.resize(12)
	tints.resize(12)
	material.set_shader_parameter("motif_shape", shapes)
	material.set_shader_parameter("motif_value", values)
	material.set_shader_parameter("motif_color", tints)
	return material
