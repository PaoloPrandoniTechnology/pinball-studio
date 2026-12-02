class_name Style
extends RefCounted
## Stile dell'interfaccia: colori neutri, un solo accento blu, niente bagliori né ombre.

const BG := Color(0.105, 0.11, 0.12)
const PANEL := Color(0.15, 0.155, 0.17)
const LINE := Color(0.28, 0.29, 0.31)
const TEXT := Color(0.9, 0.91, 0.92)
const MUTED := Color(0.6, 0.62, 0.66)
const ACCENT := Color(0.22, 0.52, 0.92)
const WARN := Color(0.93, 0.68, 0.2)
const ERROR := Color(0.88, 0.3, 0.28)
## foglio e inchiostro del disegno tecnico
const PAPER := Color(0.965, 0.965, 0.955)
const INK := Color(0.13, 0.14, 0.16)
const FONT_SIZE := 14


static func box(fill: Color, border := LINE, margin := 6.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(margin)
	return s


## Riquadro dei pannelli.
static func panel() -> StyleBoxFlat:
	return box(PANEL, LINE, 10.0)


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	var looks := {"normal": box(PANEL.lightened(0.07)), "hover": box(PANEL.lightened(0.14)),
		"pressed": box(ACCENT.darkened(0.2), ACCENT), "disabled": box(PANEL, PANEL.lightened(0.06)),
		"focus": box(Color(0, 0, 0, 0), ACCENT)}
	for type: String in ["Button", "OptionButton", "MenuButton", "MenuBar"]:
		for state: String in looks:
			t.set_stylebox(state, type, looks[state])
	for type: String in ["Button", "OptionButton", "MenuButton", "MenuBar", "CheckButton", "CheckBox", "Label", "LineEdit", "PopupMenu",
			"FoldableContainer"]:
		t.set_color("font_color", type, TEXT)
	for type: String in ["Button", "OptionButton", "MenuButton", "MenuBar", "CheckButton", "CheckBox"]:
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, Color.WHITE)
		t.set_color("font_disabled_color", type, MUTED)
	t.set_stylebox("normal", "LineEdit", box(BG))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0), ACCENT))
	t.set_stylebox("panel", "PanelContainer", panel())
	t.set_stylebox("panel", "PopupMenu", box(PANEL, LINE, 4.0))
	t.set_stylebox("hover", "PopupMenu", box(ACCENT.darkened(0.2), ACCENT.darkened(0.2), 2.0))
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_color("font_separator_color", "PopupMenu", MUTED)
	# gruppi pieghevoli delle proprietà
	t.set_stylebox("panel", "FoldableContainer", box(BG, LINE, 6.0))
	for state: String in ["title_panel", "title_collapsed_panel"]:
		t.set_stylebox(state, "FoldableContainer", box(PANEL.lightened(0.05), LINE, 5.0))
	for state: String in ["title_hover_panel", "title_collapsed_hover_panel"]:
		t.set_stylebox(state, "FoldableContainer", box(PANEL.lightened(0.12), LINE, 5.0))
	t.set_color("hover_font_color", "FoldableContainer", Color.WHITE)
	t.set_color("collapsed_font_color", "FoldableContainer", MUTED)
	return t
