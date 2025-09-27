# res://scripts/hud.gd

extends CanvasLayer

var m_score: int = 0
@onready var m_score_label: Label = Label.new()
@onready var m_crosshair: Label = Label.new()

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

func add_point():
	m_score += 1
	m_score_label.text = "Score: %d" % m_score
