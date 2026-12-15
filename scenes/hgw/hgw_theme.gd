## HGWTheme — 冬木战棋 UI 主题「冬木夜战」
## 统一色板 + StyleBox/控件工厂。所有 HGW 界面从此处取样式，保证视觉一致。
## 设计基调：深夜蓝底 × 圣杯金 × 令咒红，参照空洞骑士式极简层级 + 泰拉瑞亚式信息悬浮。
class_name HGWTheme
extends RefCounted

# ── 基础色板 ──────────────────────────────────────────────────────────────────
const NIGHT := Color("#070a14")            # 夜空底
const NIGHT_HI := Color("#101a30")         # 夜空高光（地平线）
const PANEL := Color("#0d1020")            # 面板底
const PANEL_HI := Color("#1a2036")         # 面板亮底（hover/强调）
const PANEL_LINE := Color("#2a3050")       # 面板暗描边
const GOLD := Color("#c9a84c")             # 圣杯金（标准）
const GOLD_BRT := Color("#ffd666")         # 圣杯金（高亮）
const GOLD_DIM := Color("#7a6530")         # 圣杯金（暗）
const TEXT := Color("#e8e2d0")             # 正文（米白）
const TEXT_DIM := Color("#9a957f")         # 辅助文字
const TEXT_FAINT := Color("#6b675a")       # 更弱
const RED := Color("#e04850")              # 令咒红
const RED_DIM := Color("#8a2c34")
const GREEN := Color("#58c858")            # 生命
const MANA := Color("#58a8ff")             # 魔力蓝
const LEY := Color("#4fd8e8")              # 龙脉青
const IVORY := Color("#ede8d8")            # 教会象牙白

# ── 玩家色（8 人）────────────────────────────────────────────────────────────
const PLAYER_COLORS: Array[Color] = [
	Color("#5aa0ff"), Color("#e05050"), Color("#50c878"), Color("#ffd24a"),
	Color("#b070e8"), Color("#ff8a50"), Color("#40d0d0"), Color("#ff70b0"),
]

# ── 职阶色（五职）────────────────────────────────────────────────────────────
const CLASS_COLORS := {
	"Saber": Color("#4f8fe8"), "Caster": Color("#a06fe0"), "Assassin": Color("#7a8496"),
	"Berserker": Color("#d05050"), "Archer": Color("#4fa860"),
}
const CLASS_NAMES := {
	"Saber": "剑士", "Caster": "魔术师", "Assassin": "暗匿者",
	"Berserker": "狂战士", "Archer": "弓兵",
}

# ── 地形色（夜色降明度）──────────────────────────────────────────────────────
const T_PLAIN := Color("#2b3f31")
const T_ROAD := Color("#6b6252")
const T_ROAD_EDGE := Color("#8a7f6a")
const T_FOREST := Color("#1a2e1c")
const T_TREE := Color("#0d1f10")
const T_HIGHLAND := Color("#54492e")
const T_HIGHLAND_HI := Color("#6a5c3a")
const T_BUILDING := Color("#23232e")
const T_ROOF := Color("#17171f")
const T_WINDOW := Color("#ffc97a")
const T_RIVER := Color("#0a1228")
const T_RIVER_WAVE := Color("#1c2a4e")
const T_BRIDGE := Color("#8a7d5f")
const T_GRAIL := Color("#5a4d22")

# ── StyleBox 工厂 ────────────────────────────────────────────────────────────

## 标准面板：半透明夜底 + 金色细描边
static func panel(margin := 10.0, bg := PANEL, border := GOLD, bw := 1, radius := 8,
		bg_alpha := 0.94) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(bg.r, bg.g, bg.b, bg_alpha)
	s.border_color = Color(border.r, border.g, border.b, 0.45)
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin
	s.content_margin_top = margin * 0.8
	s.content_margin_right = margin
	s.content_margin_bottom = margin * 0.8
	s.shadow_color = Color(0, 0, 0, 0.4)
	s.shadow_size = 6
	return s

## 内嵌暗面板（日志底、卡片底）
static func inset(margin := 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#080b16", 0.85)
	s.border_color = Color(PANEL_LINE.r, PANEL_LINE.g, PANEL_LINE.b, 0.8)
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left = margin
	s.content_margin_top = margin * 0.7
	s.content_margin_right = margin
	s.content_margin_bottom = margin * 0.7
	return s

# ── 按钮工厂 ─────────────────────────────────────────────────────────────────

## 主题按钮：夜底金字，hover 金边发光
static func style_button(font_color := TEXT, accent := GOLD) -> Dictionary:
	var n := StyleBoxFlat.new()
	n.bg_color = Color("#161b30", 0.95)
	n.border_color = Color(accent.r, accent.g, accent.b, 0.35)
	n.set_border_width_all(1)
	n.set_corner_radius_all(6)
	n.content_margin_left = 14.0
	n.content_margin_right = 14.0
	n.content_margin_top = 7.0
	n.content_margin_bottom = 7.0
	var h := n.duplicate()
	h.bg_color = Color("#232a4a", 0.98)
	h.border_color = accent
	var p := n.duplicate()
	p.bg_color = Color("#101426", 0.98)
	var d := n.duplicate()
	d.bg_color = Color("#0e1120", 0.7)
	d.border_color = Color(accent.r, accent.g, accent.b, 0.15)
	return {"normal": n, "hover": h, "pressed": p, "disabled": d}

static func make_button(text: String, cb: Callable, accent := GOLD,
		font_color := TEXT, font_size := 13, min_h := 34.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", font_color)
	b.add_theme_color_override("font_hover_color", GOLD_BRT if accent == GOLD else font_color.lightened(0.2))
	b.add_theme_color_override("font_pressed_color", font_color.darkened(0.2))
	b.add_theme_color_override("font_disabled_color", TEXT_FAINT)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	b.add_theme_constant_override("outline_size", 1)
	var st := style_button(font_color, accent)
	b.add_theme_stylebox_override("normal", st["normal"])
	b.add_theme_stylebox_override("hover", st["hover"])
	b.add_theme_stylebox_override("pressed", st["pressed"])
	b.add_theme_stylebox_override("disabled", st["disabled"])
	b.add_theme_constant_override("focus_border_width", 0)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

# ── Label 工厂 ───────────────────────────────────────────────────────────────

static func make_label(text: String, size := 13, color := TEXT,
		outline := true, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
		l.add_theme_constant_override("outline_size", 2 if size >= 18 else 1)
	l.horizontal_alignment = align
	return l

## 带描边的悬浮文字（用于自绘 UI）
static func outlined() -> bool:
	return true
