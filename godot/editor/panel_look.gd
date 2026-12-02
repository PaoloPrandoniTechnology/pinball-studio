class_name PanelLook
extends RefCounted
## Scheda «Aspetto»: titolo, colori, materiali, sfondo, immagini, disegni sul piano e testi.

const COLOR_NAMES := [["primary", "Principale"], ["secondary", "Secondario"], ["accent", "Accento"], ["rail", "Linee metallo"],
	["ink", "Scuro"], ["floor_a", "Piano, in alto"], ["floor_b", "Piano, in basso"], ["window", "Finestre e luci"],
	["sky", "Cielo e pareti"], ["horizon", "Foschia"]]
const MOTIFS := [["web", "Ragnatela"], ["rays", "Raggiera"], ["ring", "Anello"]]
const MESSAGES := [["ramp", "Rampa completata"], ["bank", "Banco abbattuto"], ["magnet", "Presa dal magnete"],
	["mission_done", "Missione compiuta"], ["wizard", "Finale avviato"], ["multiball", "Suggerimento multiball"],
	["libero", "Suggerimento senza missioni"]]


static func build(p: EditorProperties) -> void:
	var model := p.model
	var theme := TableTheme.of(model.table)
	var data: Dictionary = theme.data
	var put := func(path: Array, value: Variant) -> void: model.set_path(path, value)

	p._group("Titolo")
	p._text("Titolo", theme.title(), func(v: String) -> void: put.call(["theme", "title"], v))
	p._text("Sottotitolo", theme.subtitle(), func(v: String) -> void: put.call(["theme", "subtitle"], v))
	var emblems := []
	for shape: String in Emblem.SHAPES:
		emblems.append([shape, shape.capitalize()])
	p._options("Emblema", str(data.get("emblem", "ragno")), emblems, func(v: String) -> void: put.call(["theme", "emblem"], v))

	p._group("Ambiente")
	p._options("Sfondo", str(data.get("background", "citta")), Scenery.BACKGROUNDS, func(v: String) -> void: put.call(["theme", "background"], v))
	p._options("Mobile", theme.material_style("cabinet") if theme.material_style("cabinet") != "" else "legno", Mats.CABINETS,
		func(v: String) -> void: put.call(["theme", "materials", "cabinet"], v))
	var rails := [["", "Originale"]]
	rails.append_array(Mats.RAILS)
	p._options("Guide", theme.material_style("rails"), rails, func(v: String) -> void: put.call(["theme", "materials", "rails"], v))

	p._group("Colori")
	for spec: Array in COLOR_NAMES:
		p._swatch(spec[1], theme.color(spec[0]), func(c: Color) -> void: put.call(["theme", "colors", spec[0]], "#" + c.to_html(false)))

	p._group("Immagini tue (PNG o JPG)")
	var images: Dictionary = model.table.get("images", {})
	for slot: Array in [["playfield", "Piano di gioco"], ["backbox", "Tabellone"]]:
		p._button("%s: %s…" % [slot[1], "cambia" if images.has(slot[0]) else "scegli"], func() -> void: p.image_wanted.emit(slot[0]))
		if images.has(slot[0]):
			p._button("Togli l'immagine: %s" % slot[1].to_lower(), func() -> void: put.call(["images", slot[0]], null))
	var art: Dictionary = model.table.get("art", {})
	if images.has("playfield"):
		p._number("Opacità sul piano", art.get("image_opacity", 1.0), 0.1, 1.0, 0.05, func(v: float) -> void: put.call(["art", "image_opacity"], v))
	p._note("Il piano viene riempito dall'immagine senza deformarla (proporzione ideale 1:2).")

	p._group("Disegni sul piano")
	p._check("Isolati con finestre", art.get("blocks", true), func(v: bool) -> void: put.call(["art", "blocks"], v))
	var motifs: Array = art.get("motifs", [])
	for i in motifs.size():
		_motif(p, motifs[i], i)
	for spec: Array in MOTIFS:
		p._button("+ %s" % spec[1], func() -> void: model.add_motif(spec[0]))
	p._note("Trascina i punti colorati sul tavolo per spostare i disegni.")

	p._group("Scritte di gioco")
	for spec: Array in MESSAGES:
		p._text(spec[1], theme.text(spec[0]), func(v: String) -> void: put.call(["theme", "texts", spec[0]], v if v != "" else null), 120)


static func _motif(p: EditorProperties, m: Dictionary, i: int) -> void:
	var set_value := func(key: String, value: Variant) -> void: p.model.set_path(["art", "motifs", i, key], value)
	var name: String = m.type
	for spec: Array in MOTIFS:
		if spec[0] == m.type:
			name = spec[1]
	p._title("%s %d" % [name, i + 1])
	p._number("X", m.x, -30.0, 30.0, 0.1, set_value.bind("x"), "mm")
	p._number("Z", m.z, -30.0, 30.0, 0.1, set_value.bind("z"), "mm")
	p._number("Raggio", m.radius, 0.2, 12.0, 0.1, set_value.bind("radius"), "mm")
	if m.type != "ring":
		p._number("Numero di raggi", m.get("count", 16), 3.0, 48.0, 1.0, set_value.bind("count"))
	if m.type == "web":
		p._number("Distanza anelli", m.get("gap", 0.35), 0.1, 1.5, 0.02, set_value.bind("gap"), "mm")
	var color: String = m.get("color", "accent")
	p._swatch("Colore", TableTheme.of(p.model.table).color(color), func(c: Color) -> void: set_value.call("color", "#" + c.to_html(false)))
	p._button("Elimina disegno", func() -> void: p.model.remove_motif(i))
