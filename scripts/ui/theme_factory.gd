class_name ThemeFactory
## Programmatic style helpers for glassmorphic cards, accent buttons, and status badges.

const COLOR_BG := Color("#0A0C12")
const COLOR_PANEL := Color("#141824")
const COLOR_PURPLE := Color("#A855F7")
const COLOR_CYAN := Color("#22D3EE")
const COLOR_SUCCESS := Color("#10B981")
const COLOR_WARNING := Color("#F59E0B")
const COLOR_ERROR := Color("#EF4444")
const COLOR_MUTED := Color("#94A3B8")


static func make_card_style(accent: Color = Color(0.2, 0.25, 0.38, 0.6)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.078, 0.094, 0.141, 0.92)
	sb.border_color = accent
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


static func make_play_button_style(bg: Color = Color("#7E22CE"), border: Color = Color("#22D3EE")) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(border.r, border.g, border.b, 0.35)
	sb.shadow_size = 10
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb
