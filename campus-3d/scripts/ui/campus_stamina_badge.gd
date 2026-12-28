extends Control
## Original green circular stamina wheel. The center stays readable at HUD scale.

var value := 0
var maximum := 120
var pulse := 0.0
var last_value := -1

func _ready() -> void:
	custom_minimum_size = Vector2(84, 42)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update()

func _process(delta: float) -> void:
	pulse += delta
	Game.refresh_stamina()
	_update()
	queue_redraw()

func _update() -> void:
	var summary := Game.stamina_summary()
	value = int(summary.get("value", 0))
	maximum = maxi(1, int(summary.get("max", 120)))
	if value != last_value:
		last_value = value
		tooltip_text = "绿色体力　%d / %d\n每 5 分钟恢复 1 点，星轨试炼每次消耗 20 点。" % [value, maximum]

func _draw() -> void:
	var centre := Vector2(22, size.y * .5)
	var ratio := clampf(float(value) / float(maximum), 0.0, 1.0)
	draw_circle(centre, 18, Color("0d2630"))
	draw_arc(centre, 16, -PI / 2.0, TAU - PI / 2.0, 48, Color("1a4b4d"), 4.0)
	var green := Color("43e97b") if ratio > .2 else Color("f0c66e")
	if ratio <= 0.0:
		green = Color("db6b73")
	draw_arc(centre, 16, -PI / 2.0, -PI / 2.0 + TAU * ratio, 48, green, 4.0)
	var spark := 1.0 + .05 * sin(pulse * 3.0) if ratio > .8 else 1.0
	draw_circle(centre, 4.0 * spark, Color("caffdf"))
	draw_string(get_theme_default_font(), Vector2(45, 18), "体力", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("cfeee0"))
	draw_string(get_theme_default_font(), Vector2(45, 34), "%d / %d" % [value, maximum], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, green)
