extends RefCounted
## كل أرقام اللعبة بمكان واحد: الفرق، المباني، الغطاء، الاقتصاد، والصعوبة.

static var difficulty := 1
static var mode := "skirmish"

const SQUADS := [
	{"id": "rifle", "mag": 6, "name": "رماة", "cost": 100, "men": 4, "hp": 100.0, "reach": 26.0, "acc": 0.6, "dmg": 20.0, "sup": 6.0, "cd": Vector2(0.8, 1.4), "speed": 3.6, "nade": true, "needs": "", "mun": 0, "vehicle": false},
	{"id": "mg", "mag": 30, "name": "رشاش", "cost": 130, "men": 3, "hp": 100.0, "reach": 32.0, "acc": 0.45, "dmg": 11.0, "sup": 9.0, "cd": Vector2(0.22, 0.4), "speed": 3.0, "nade": false, "needs": "barracks", "mun": 0, "vehicle": false},
	{"id": "assault", "mag": 7, "name": "اقتحام", "cost": 120, "men": 5, "hp": 110.0, "reach": 18.0, "acc": 0.75, "dmg": 22.0, "sup": 4.0, "cd": Vector2(0.55, 0.95), "speed": 4.0, "nade": true, "needs": "barracks", "mun": 0, "vehicle": false},
	{"id": "rpg", "mag": 6, "name": "آر بي جي", "cost": 120, "men": 3, "hp": 90.0, "reach": 24.0, "acc": 0.6, "dmg": 18.0, "sup": 5.0, "cd": Vector2(0.9, 1.5), "speed": 3.4, "nade": false, "needs": "barracks", "mun": 30, "vehicle": false,
		"at": {"reach": 26.0, "acc": 0.65, "dmg": 240.0, "cd": Vector2(4.0, 5.0)}},
	{"id": "humvee", "name": "جيب", "cost": 180, "men": 1, "hp": 650.0, "reach": 30.0, "acc": 0.5, "dmg": 12.0, "sup": 10.0, "cd": Vector2(0.2, 0.35), "speed": 7.0, "nade": false, "needs": "barracks", "mun": 40, "vehicle": true,
		"armor": {"bullet": 0.35, "blast": 1.0}},
	{"id": "tank", "name": "دبابة", "cost": 280, "men": 1, "hp": 1600.0, "reach": 26.0, "acc": 0.45, "dmg": 10.0, "sup": 9.0, "cd": Vector2(0.25, 0.4), "speed": 4.5, "nade": false, "needs": "factory", "mun": 90, "vehicle": true,
		"armor": {"bullet": 0.05, "blast": 0.3},
		"at": {"reach": 34.0, "acc": 0.7, "dmg": 260.0, "cd": Vector2(4.0, 5.0), "vs_inf": true, "splash": 3.2, "splash_dmg": 85.0}},
	{"id": "sniper", "mag": 5, "name": "قناص", "cost": 140, "men": 2, "hp": 85.0, "reach": 46.0, "acc": 0.85, "dmg": 75.0, "sup": 8.0, "cd": Vector2(2.8, 3.8), "speed": 3.3, "nade": false, "needs": "barracks", "mun": 20, "vehicle": false},
]

const BUILD := {
	"barracks": {"name": "ثكنة", "mp": 150, "mun": 0, "hp": 700.0, "size": Vector3(5, 3, 4)},
	"turret": {"name": "رشاش ثابت", "mp": 80, "mun": 40, "hp": 350.0, "size": Vector3(1.8, 1.4, 1.8)},
	"factory": {"name": "معمل آليات", "mp": 200, "mun": 50, "hp": 1000.0, "size": Vector3(6, 3.5, 5), "needs": "barracks"},
	"sandbag": {"name": "ساتر", "mp": 25, "mun": 0, "hp": 200.0, "size": Vector3(4, 0.9, 0.6)},
}
const HQ := {"name": "المقر", "hp": 3000.0, "size": Vector3(8, 4, 6)}
const TURRET_W := {"reach": 30.0, "acc": 0.5, "dmg": 12.0, "sup": 10.0, "cd": Vector2(0.25, 0.45)}
const NADE := {"mun": 25, "cd": 20.0, "reach": 18.0, "radius": 4.5, "dmg": 130.0}
## مضاعف فرصة الإصابة لما الجندي ورا الغطاء
const COVER := {"heavy": 0.3, "light": 0.6, "house": 0.3}

## صمود الجدران والبنايات قدام الانفجارات (الرصاص ما يهدمها)
const PROP_HP := {"heavy": 300.0, "light": 80.0, "house": 1200.0}

const TICKETS := 500.0
## وقت تبديل المخزن (ثانية)
const RELOAD := 2.6
## تعشيق صاروخ آر بي جي جديد (ثانية): الجندي يطلّع الصاروخ من ظهره ويركّبه
const RPG_RELOAD := 6.5
## تبديل السلاح (بندقية ↔ آر بي جي)
const SWAP := 0.9
const MAX_SQUADS := 6
const PROD_TIME := 7.0
const REINFORCE := 20
const SIGHT := 34.0
const CAP_R := 7.0

const DIFF := [
	{"name": "سهل", "income": 0.75, "think": 1.6},
	{"name": "متوسط", "income": 1.0, "think": 1.0},
	{"name": "صعب", "income": 1.3, "think": 0.7},
]
