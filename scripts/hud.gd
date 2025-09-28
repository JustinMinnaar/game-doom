# res://scripts/hud.gd

extends CanvasLayer

var m_score: int = 0
@onready var m_score_label: Label = Label.new()
@onready var m_crosshair: Label = Label.new()
@onready var m_transient_label: Label = Label.new()

func _ready():
	# --- Score label ---
	m_score_label.text = "Score: 0"
	m_score_label.anchor_left = 0.5
	m_score_label.anchor_right = 0.5
	m_score_label.anchor_top = 0.0
	m_score_label.anchor_bottom = 0.0
	m_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m_score_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	m_score_label.position = Vector2(0, 20)
	add_child(m_score_label)

	# --- Crosshair ---
	m_crosshair.text = "+"
	m_crosshair.add_theme_font_size_override("font_size", 32)
	m_crosshair.anchor_left = 0.5
	m_crosshair.anchor_right = 0.5
	m_crosshair.anchor_top = 0.5
	m_crosshair.anchor_bottom = 0.5
	m_crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m_crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	m_crosshair.position = Vector2(0, 0)
	add_child(m_crosshair)

	# --- Transient message label (center top) ---
	m_transient_label.text = ""
	m_transient_label.add_theme_font_size_override("font_size", 20)
	m_transient_label.anchor_left = 0.5
	m_transient_label.anchor_right = 0.5
	m_transient_label.anchor_top = 0.0
	m_transient_label.anchor_bottom = 0.0
	m_transient_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m_transient_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	m_transient_label.position = Vector2(0, 60)
	m_transient_label.modulate = Color(1,1,1,0)
	add_child(m_transient_label)

func add_point():
	m_score += 1
	m_score_label.text = "Score: %d" % m_score


func show_transient_message(text: String, duration: float = 3.0) -> void:
	# Display a transient message centered near the top for `duration` seconds.
	m_transient_label.text = text
	# Tween alpha in, wait `duration` seconds, then fade out
	var tw = get_tree().create_tween()
	tw.tween_property(m_transient_label, "modulate:a", 1.0, 0.1).set_trans(Tween.TRANS_QUAD)

	# Wait asynchronously for the requested duration, then fade out
	await get_tree().create_timer(duration).timeout
	var tw2 = get_tree().create_tween()
	tw2.tween_property(m_transient_label, "modulate:a", 0.0, 0.5).set_trans(Tween.TRANS_QUAD)


# (no helper needed; fading is handled inline in show_transient_message)
