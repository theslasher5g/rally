class_name Accessibility
extends RefCounted
## Colour-blind friendly palettes (Okabe-Ito based) for gameplay-critical colours:
## drift spark levels, nitro bar, minimap markers. Modes come from Settings
## (gameplay/colorblind_mode): off, protanopia, deuteranopia, tritanopia.
## Every colour pair also differs in lightness, so levels stay readable in greyscale.

const MODES: Array[String] = ["off", "protanopia", "deuteranopia", "tritanopia"]

const SKY := Color(0.34, 0.71, 0.91)
const BLUE := Color(0.0, 0.45, 0.70)
const ORANGE := Color(0.90, 0.62, 0.0)
const VERMILLION := Color(0.84, 0.37, 0.0)
const YELLOW := Color(0.94, 0.89, 0.26)
const PURPLE := Color(0.80, 0.47, 0.65)
const TEAL := Color(0.0, 0.62, 0.55)
const PINK := Color(1.0, 0.78, 0.84)

## Drift spark levels 0..3 (0 = none).
const DRIFT_DEFAULT: Array[Color] = [Color.WHITE, Color(0.2, 0.5, 1.0), Color(1.0, 0.6, 0.1), Color(0.7, 0.2, 1.0)]
const DRIFT_RED_GREEN: Array[Color] = [Color.WHITE, SKY, YELLOW, PURPLE]
const DRIFT_BLUE_YELLOW: Array[Color] = [Color.WHITE, TEAL, VERMILLION, PINK]

## Distinct AI marker colours for the minimap (cycled by kart id).
const RACERS_DEFAULT: Array[Color] = []
const RACERS_RED_GREEN: Array[Color] = [SKY, ORANGE, PURPLE, BLUE, Color(0.75, 0.75, 0.75), VERMILLION, TEAL]
const RACERS_BLUE_YELLOW: Array[Color] = [TEAL, VERMILLION, PINK, Color(0.75, 0.75, 0.75), Color(0.55, 0.15, 0.2), Color(0.1, 0.3, 0.3)]


static func mode() -> String:
	var m: Variant = Settings.get_value("gameplay", "colorblind_mode")
	return str(m) if MODES.has(str(m)) else "off"


static func is_active() -> bool:
	return mode() != "off"


static func drift_color(level: int) -> Color:
	var table := DRIFT_DEFAULT
	match mode():
		"protanopia", "deuteranopia":
			table = DRIFT_RED_GREEN
		"tritanopia":
			table = DRIFT_BLUE_YELLOW
	return table[clampi(level, 0, table.size() - 1)]


## Nitro bar colour (charging vs. burning).
static func nitro_color(burning: bool) -> Color:
	match mode():
		"protanopia", "deuteranopia":
			return ORANGE if burning else BLUE
		"tritanopia":
			return VERMILLION if burning else TEAL
	return Color(1.0, 0.6, 0.1) if burning else Color(0.2, 0.6, 1.0)


## Minimap marker colour of the local player.
static func player_marker() -> Color:
	return VERMILLION.lightened(0.25) if mode() == "tritanopia" else Color(1.0, 0.9, 0.1)


## Minimap marker colour of another racer.
static func racer_color(kart_id: int) -> Color:
	var table: Array[Color] = []
	match mode():
		"protanopia", "deuteranopia":
			table = RACERS_RED_GREEN
		"tritanopia":
			table = RACERS_BLUE_YELLOW
	if table.is_empty():
		return Color.from_hsv(float(kart_id) * 0.13, 0.7, 1.0)
	return table[absi(kart_id) % table.size()]
