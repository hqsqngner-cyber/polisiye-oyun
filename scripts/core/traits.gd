## Kişilik ve yetenek özellikleri. Vakadan bağımsızdır; bütün bölümlerde aynı kurallar geçerlidir.
extends RefCounted

# ---- Başkomiserin (oyuncunun) seçebileceği özellikler ----
const INTERROGATOR := "konusturma"
const SHARP_EYE := "gozlem"
const INTUITION := "sezgi"
const LEADER := "liderlik"
const AUTHORITY := "otorite"

const PLAYER_TRAIT_COUNT := 2

const PLAYER_TRAITS := [
	{"id": INTERROGATOR, "name": "Konuşturma",
		"description": "Güven daha hızlı artar, saklanan bilgi daha kolay açılır, korkak tanıklar daha çabuk konuşur."},
	{"id": AUTHORITY, "name": "Otorite",
		"description": "Sert tavırda karşınızdaki daha geç kapanır; korkaklar bile kopmaz."},
	{"id": SHARP_EYE, "name": "Gözlem",
		"description": "Olay yerinde gizli ayrıntıları gösteren işaretler belirir; başkalarının göremediği izleri bulursunuz."},
	{"id": INTUITION, "name": "Sezgi",
		"description": "Yalan olabilecek ifadelerin yanında küçük bir şüphe işareti çıkar."},
	{"id": LEADER, "name": "Liderlik",
		"description": "Komiserleriniz görevleri daha hızlı bitirir."},
]

# ---- Komiserlerin kişilikleri ----
const HARSH := "sert"
const CAREFUL := "dikkatli"
const PERSUASIVE := "ikna_edici"
const ANALYTIC := "analitik"

# ---- Komiserlerin uzmanlıkları (görevlerin gerektirdiği beceri) ----
const SKILL_TECH := "teknik"     # kamera, telefon, plaka
const SKILL_FIELD := "saha"      # tanık bulma, belediye, mahalle
const SKILL_FORENSIC := "adli"   # otopsi, laboratuvar

# ---- Sorgulanan kişilerin kişilikleri ----
const COWARD := "korkak"
const BRAVE := "cesur"
const CUNNING := "kurnaz"
const ARROGANT := "kibirli"
const ANGRY := "sinirli"
const CALM := "sogukkanli"

const NAMES := {
	HARSH: "Sert", CAREFUL: "Dikkatli", PERSUASIVE: "İkna edici", ANALYTIC: "Analitik",
	SKILL_TECH: "Teknik takip", SKILL_FIELD: "Saha ve tanık", SKILL_FORENSIC: "Adli tıp ve laboratuvar",
	COWARD: "Korkak", BRAVE: "Cesur", CUNNING: "Kurnaz", ARROGANT: "Kibirli", ANGRY: "Sinirli", CALM: "Soğukkanlı",
}


static func display_name(id: String) -> String:
	for t in PLAYER_TRAITS:
		if t.id == id:
			return t.name
	return NAMES.get(id, id)


static func display_names(ids: Array) -> String:
	var out: PackedStringArray = []
	for id in ids:
		out.append(display_name(id))
	return ", ".join(out)
