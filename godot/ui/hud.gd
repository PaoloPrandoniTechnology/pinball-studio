class_name Hud
extends Control
## Punteggio, pallina, missioni, suggerimenti e avvisi durante la partita.

var theme_data: TableTheme
var _score: Label
var _info: Label
var _missions: Label
var _hint: Label
var _banner: Label
var _status: Label
var _charge: ProgressBar
var _combo: ProgressBar
var _hint_panel: PanelContainer
var _banner_tween: Tween


static func panel_style(border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.015, 0.02, 0.07, 0.86)
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(12)
	s.set_content_margin_all(14)
	s.shadow_color = Color(border, 0.35)
	s.shadow_size = 10
	return s


static func text(size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", Scenery.font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.01, 0.01, 0.04))
	l.add_theme_constant_override("outline_size", maxi(4, size / 6))
	return l


func _panel(anchor: Control.LayoutPreset, border: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", panel_style(border))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(anchor, Control.PRESET_MODE_MINSIZE, 18)
	if anchor == PRESET_TOP_RIGHT or anchor == PRESET_BOTTOM_RIGHT:
		panel.grow_horizontal = GROW_DIRECTION_BEGIN
	if anchor == PRESET_BOTTOM_RIGHT:
		panel.grow_vertical = GROW_DIRECTION_BEGIN
	var box := VBoxContainer.new()
	panel.add_child(box)
	return box


func setup(p_theme: TableTheme) -> void:
	theme_data = p_theme
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var left := _panel(PRESET_TOP_LEFT, theme_data.color("primary"))
	left.custom_minimum_size.x = 250
	_score = text(52, theme_data.color("accent"))
	left.add_child(_score)
	_info = text(22)
	left.add_child(_info)
	_combo = _bar(theme_data.color("primary"))
	left.add_child(_combo)
	var right := _panel(PRESET_TOP_RIGHT, theme_data.color("secondary"))
	right.custom_minimum_size.x = 250
	_missions = text(20)
	right.add_child(_missions)
	_status = text(24, Color(0.4, 1.0, 0.65))
	right.add_child(_status)
	var launch := _panel(PRESET_BOTTOM_RIGHT, theme_data.color("accent"))
	launch.add_child(text(16))
	(launch.get_child(0) as Label).text = "LANCIO"
	_charge = _bar(theme_data.color("accent"))
	_charge.custom_minimum_size = Vector2(160, 18)
	launch.add_child(_charge)

	_hint_panel = PanelContainer.new()
	_hint_panel.add_theme_stylebox_override("panel", panel_style(theme_data.color("accent")))
	add_child(_hint_panel)
	_hint_panel.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_hint_panel.grow_vertical = GROW_DIRECTION_BEGIN
	_hint_panel.offset_left = 18
	_hint_panel.offset_bottom = -18
	_hint = text(22)
	_hint.custom_minimum_size.x = 250
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_panel.add_child(_hint)

	_banner = text(70, theme_data.color("accent"))
	add_child(_banner)
	_banner.set_anchors_preset(PRESET_HCENTER_WIDE)
	_banner.offset_top = -60
	_banner.offset_bottom = 40
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.modulate.a = 0.0
	for child in find_children("*", "Control", true, false):
		(child as Control).mouse_filter = MOUSE_FILTER_IGNORE


func _bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.custom_minimum_size.y = 10
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(5)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, 0.1)
	back.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	return bar


func banner(message: String, color: Color, seconds := 1.4) -> void:
	_banner.text = message
	_banner.add_theme_color_override("font_color", color)
	if _banner_tween != null:
		_banner_tween.kill()
	_banner.modulate.a = 1.0
	_banner_tween = create_tween().set_ignore_time_scale()
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.4).set_delay(seconds)


static func thousands(value: int) -> String:
	var s := str(value)
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


func update(game: Game) -> void:
	var r := game.rules
	_score.text = thousands(r.score)
	_info.text = "Pallina %d di %d\nCombo x%d   Bonus x%d" % [r.ball, r.balls_per_game, r.multiplier, r.lane_bonus]
	_combo.value = r.combo_time / Rules.COMBO_SECONDS
	var lines := PackedStringArray()
	for m: Dictionary in game.missions.items:
		var done: int = game.missions.done[m.id]
		lines.append("%s %s  %d/%d" % ["■" if done >= m.total else "▶", m.name, done, m.total])
	if not lines.is_empty() and not game.missions.finale.is_empty():
		lines.append("%s %s" % ["▶" if game.missions.ready_for_wizard() else "…", game.missions.finale.get("name", "Finale")])
	_missions.text = "MISSIONI\n" + "\n".join(lines) if not lines.is_empty() else ""
	_missions.visible = not lines.is_empty()
	var status := PackedStringArray()
	if r.multiball:
		status.append("● MULTIBALL")
	if r.save_time > 0.0:
		status.append("● BALL SAVE %d" % ceili(r.save_time))
	if r.tilted:
		status.append("● TILT")
	_status.text = "\n".join(status)
	_status.visible = not status.is_empty()
	_charge.value = game.charge
	_hint.text = game.hint()
	_hint_panel.visible = not r.over and (game.mode.hints or game.waiting_ball() != null)
