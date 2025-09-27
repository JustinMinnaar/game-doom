# res://scripts/hud.gd

extends CanvasLayer

var score: int = 0
@onready var score_label: Label = Label.new()
@onready var crosshair: Label = Label.new()

func _ready():
	# --- Score label ---
	score_label.text = "Score: 0"
	score_label.anchor_left = 0.5
	score_label.anchor_right = 0.5
	score_label.anchor_top = 0.0
	score_label.anchor_bottom = 0.0
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	score_label.position = Vector2(0, 20)
	add_child(score_label)

	# --- Crosshair ---
	crosshair.text = "+"
	crosshair.add_theme_font_size_override("font_size", 32)
	crosshair.anchor_left = 0.5
	crosshair.anchor_right = 0.5
	crosshair.anchor_top = 0.5
	crosshair.anchor_bottom = 0.5
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.position = Vector2(0, 0)
	add_child(crosshair)

func add_point():
	score += 1
	score_label.text = "Score: %d" % score
