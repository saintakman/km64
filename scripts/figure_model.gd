class_name DKFigureModel
extends Resource
## Blender'da üretilen insan: dört ayrıntı düzeyi, tek doku, 11 eklem. tools/yolcular/ üretir, assets/yolcular/<ad>.res tutar.
## Aynı modelden kaç kişi olursa olsun ağ, doku ve malzeme bellekte bir tanedir; kabanın rengi kişiye göre değişir.

const FOLDER := "res://assets/yolcular/"
const MEN := ["isci", "dede", "madenci", "memur", "balikci", "demirci", "ogrenci", "sofor", "doktor", "coban"]
const WOMEN := ["genc_kadin", "nine", "ogretmen", "koylu", "hemsire", "makasci", "terzi", "dokumaci", "ebe"]
const CHILD := "cocuk"
const ROLES := {"soldier": ["asker"], "officer": ["asker"], "railwayman": ["isci", "sofor"], "clerk": ["memur"], "vendor": ["koylu", "nine", "ebe", "dokumaci"], "buffet": ["koylu", "ebe"], "worker": ["madenci", "isci", "balikci", "demirci", "sofor"], "sweeper": ["dede", "nine", "koylu", "isci", "dokumaci", "sofor"], "child": [CHILD], "hostess": ["genc_kadin", "terzi", "dokumaci"], "madam": ["ebe"],
	"miner": ["madenci"], "logger": ["isci", "coban", "demirci"], "hunter": ["coban", "balikci"], "mason": ["demirci", "isci"], "smith": ["demirci"], "fisher": ["balikci"], "nurse": ["hemsire"],
	"student": ["ogrenci"], "teacher": ["ogretmen"], "office": ["memur", "genc_kadin", "terzi"], "elder": ["dede", "nine", "coban"], "driver": ["sofor"], "seamstress": ["terzi", "dokumaci"], "doctor": ["doktor"], "mother": ["genc_kadin", "koylu", "dokumaci"]}
const PORTRAITS := preload("res://assets/yolcular/vesika.png")      ## tools/yolcular/vesika.gd çeker
const PORTRAIT := Vector2(64, 80)
## Kabanın rengiyle çarpılır; 1'den büyüğü açar
const DYES := [Color(1, 1, 1), Color(1.15, 0.92, 0.75), Color(0.78, 0.9, 1.1), Color(0.8, 0.8, 0.8), Color(1.2, 1.1, 0.9), Color(0.85, 1.02, 0.86)]

## Şapka ve atkının rengi; yalnızca gardakilere verilir, yolcu vesikalığıyla aynı kalır
const HAT_DYES := [Color(1, 1, 1), Color(0.75, 0.85, 1.1), Color(1.15, 1.0, 0.75), Color(0.72, 0.72, 0.74), Color(0.85, 1.05, 0.85)]

@export var levels: Array[ArrayMesh] = []
@export var joints := PackedVector3Array()     ## DKFigureMesh kemik sırasıyla, ayakta duruşta
@export var height := 1.0
@export var skin: Skin

static var _loaded := {}
static var _materials := {}


static func named(model: String) -> DKFigureModel:
	if not _loaded.has(model):
		_loaded[model] = load(FOLDER + model + ".res")
	return _loaded[model]


## Bütün kopyaların ortak malzemesi.
static func material(model: String) -> ShaderMaterial:
	if not _materials.has(model):
		var made := ShaderMaterial.new()
		made.shader = preload("res://shaders/yolcu.gdshader")
		made.set_shader_parameter("atlas", load(FOLDER + model + ".png"))
		made.set_shader_parameter("bumps", load(FOLDER + model + "_normal.png"))
		_materials[model] = made
	return _materials[model]


static func for_role(role: String, woman: bool, rng: RandomNumberGenerator) -> String:
	var choices: Array = ROLES.get(role, WOMEN if woman else MEN)
	return choices[rng.randi() % choices.size()]


static func portrait_of(model: String) -> Rect2:
	return Rect2(Vector2((MEN + WOMEN).find(model) * PORTRAIT.x, 0), PORTRAIT)


## Fotoğrafı tutmayan belge için aynı cinsten başka biri.
static func another(model: String) -> String:
	var same: Array = WOMEN if model in WOMEN else MEN
	return same[(same.find(model) + 2) % same.size()]
