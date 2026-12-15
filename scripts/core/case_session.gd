## Bir vakanın oynanış durumu. Sahneye ve arayüze bağımlı değildir; başsız (headless) testlerle denetlenir.
##
## Vaka verisi vakalar/*.json dosyasından okunan sözlüklerdir (Dictionary). Alan adları JSON ile aynıdır.
extends RefCounted

const Traits := preload("res://scripts/core/traits.gd")
const ActionResult := preload("res://scripts/core/action_result.gd")

enum Approach { NORMAL, GENTLE, HARSH }
enum Phase { NOT_STARTED, CHOOSE_SUSPECT, STEPS, SOLVED }

const PLAYER_SPEAKER := "Başkomiser"
const PROSECUTOR_SPEAKER := "Savcılık"
const BADGE_SPEAKER := "Rozet"

# Kart türleri
const KIND_EVIDENCE := "Kanit"
const KIND_STATEMENT := "Ifade"
const KIND_RECORD := "Kayit"
const KIND_PERSON := "Kisi"
const KIND_DEDUCTION := "Cikarim"

# Sorgu kuralları
const WRONG_PRESENT_HOURS := 0.5
const WRONG_PRESENT_TRUST := -1
const WRONG_PRESENT_TENSION := 2
const CLOSED_HOURS := 2.0
const FORCE_CLOSED_HOURS := 4.0
const REST_HOURS := 1.0

# Rozet puanı (başkomiserin meslekteki itibarı, 0–100). Oyun 60 ile başlar; vaka sonu yıldızları artırır.
const BADGE_START := 60
const BADGE_PER_STAR := 5
const FORCE_PENALTY := 15
const COMPLAINT_PENALTY := 20
const WRONG_ACCUSATION_PENALTY := 10
const CONFRONTATION_FAIL_PENALTY := 10

# Görev süreleri
const OFF_SKILL_TIME_FACTOR := 2.0
const LEADER_TIME_FACTOR := 0.75
const HARSH_FIELD_TIME_FACTOR := 0.5
const CAREFUL_TIME_FACTOR := 1.25

var data: Dictionary
var player_traits: Array = []
var hours := 0.0
var badge_at_start := BADGE_START
var badge := BADGE_START
## Vaka sonu yıldızı (çözülünce sabitlenir).
var final_stars := 0
var wrong_presentations := 0
var hints_used := 0
var force_used := 0
var confrontation_mistakes_total := 0
var confrontation_mistakes := 0
var confrontation_step := 0
var phase: Phase = Phase.NOT_STARTED

var _card_defs := {}
var _character_defs := {}
## karakter kimliği -> {trust, tension, closed_until, beaten, complained}
var _states := {}
var _cards: Array[String] = []
var _removed := {}
var _coerced := {}
var _done_topics := {}
var _done_records := {}
var _done_contradictions := {}
var _inspected := {}
## Süren ekip görevleri: {record, member, preview, done_at}
var _pending: Array[Dictionary] = []
var _finished := ActionResult.new()


func _init(case_data: Dictionary, traits: Array = [], start_badge: int = BADGE_START) -> void:
	data = case_data
	player_traits = traits.duplicate()
	badge = start_badge
	badge_at_start = start_badge
	for c in arr(data, "cards"):
		_card_defs[c.id] = c
	for c in arr(data, "characters"):
		_character_defs[c.id] = c
		_states[c.id] = {
			"trust": int(c.get("startTrust", 0)),
			"tension": int(c.get("startTension", 0)),
			"closed_until": -1.0,
			"beaten": false,
			"complained": false,
		}


## Sözlükteki dizi alanını döndürür; yoksa ya da null ise boş dizi.
static func arr(d, key: String) -> Array:
	if d == null:
		return []
	var v = d.get(key)
	return v if v is Array else []


static func s(d, key: String) -> String:
	if d == null:
		return ""
	var v = d.get(key)
	return v if v is String else ""


## Saat değerini Türkçe biçimde yazar: 2 -> "2", 2.5 -> "2,5".
static func fmt_hours(h: float) -> String:
	var r := snappedf(h, 0.1)
	if is_equal_approx(r, roundf(r)):
		return str(int(roundf(r)))
	return ("%.1f" % r).replace(".", ",")


static func kind_display_name(kind: String) -> String:
	match kind:
		KIND_EVIDENCE: return "Kanıt"
		KIND_STATEMENT: return "İfade"
		KIND_RECORD: return "Kayıt"
		KIND_PERSON: return "Kişi"
		KIND_DEDUCTION: return "Çıkarım"
	return kind


func player_has(trait_id: String) -> bool:
	return trait_id in player_traits


static func has_trait(c: Dictionary, trait_id: String) -> bool:
	return trait_id in arr(c, "traits")


static func has_skill(c: Dictionary, skill: String) -> bool:
	return skill in arr(c, "skills")


static func has_content(resp) -> bool:
	return resp is Dictionary and not arr(resp, "lines").is_empty()


# ---------- Kartlar ----------

func card_ids() -> Array[String]:
	return _cards


func cards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in _cards:
		out.append(get_card(id))
	return out


func has_card(id: String) -> bool:
	return id in _cards


func has_all(ids: Array) -> bool:
	for id in ids:
		if not has_card(id):
			return false
	return true


func has_any(ids: Array) -> bool:
	for id in ids:
		if has_card(id):
			return true
	return false


## Fiziksel baskıyla alınmış kart: savcılık bunu delil saymaz.
func is_coerced(card_id: String) -> bool:
	return _coerced.has(card_id)


func get_card(id: String) -> Dictionary:
	if not _card_defs.has(id):
		push_error("Vaka verisinde kart yok: " + id)
		return {}
	return _card_defs[id]


func get_character(id: String) -> Dictionary:
	if not _character_defs.has(id):
		push_error("Vaka verisinde karakter yok: " + id)
		return {}
	return _character_defs[id]


func get_state(character_id: String) -> Dictionary:
	return _states[character_id]


func speaker_name(character_id: String) -> String:
	if _character_defs.has(character_id):
		return _character_defs[character_id].name
	return PLAYER_SPEAKER


func _give_cards(ids: Array, r: ActionResult, coerced := false) -> void:
	for id in ids:
		var def := get_card(id)
		if def.is_empty() or has_card(id) or _removed.has(id):
			continue
		_cards.append(id)
		if coerced:
			_coerced[id] = true
		r.new_cards.append(def)


func _remove_cards(ids: Array) -> void:
	for id in ids:
		_cards.erase(id)
		_removed[id] = true


func _add_lines(r: ActionResult, speaker_id: String, lines: Array) -> void:
	var n := speaker_name(speaker_id)
	for l in lines:
		r.add(n, l)


func _pass_time(h: float) -> void:
	if h > 0.0:
		hours += h
	var due: Array[Dictionary] = []
	for p in _pending:
		if p.done_at <= hours + 0.001:
			due.append(p)
	due.sort_custom(func(a, b): return a.done_at < b.done_at)
	for p in due:
		_pending.erase(p)
		_complete_task(p)


func _lose_badge(amount: int) -> void:
	badge = maxi(0, badge - amount)


## Gün içindeki saat, "1. gün 06.30" biçiminde.
func clock_text() -> String:
	var t: float = float(data.get("startHour", 0.0)) + hours
	var day := int(t / 24.0) + 1
	var in_day := fmod(t, 24.0)
	var h := int(in_day)
	var m := int(roundf((in_day - h) * 60.0))
	if m == 60:
		h = (h + 1) % 24
		m = 0
	return "%d. gün %02d.%02d" % [day, h, m]


# ---------- Olay yeri ----------

func is_visible(obj: Dictionary) -> bool:
	var req := s(obj, "requiresTrait")
	return has_all(arr(obj, "requiresCards")) and (req == "" or player_has(req))


func is_inspected(object_id: String) -> bool:
	return _inspected.has(object_id)


## Gözlem özelliği varsa incelenmemiş ayrıntılar işaretlenir.
func shows_evidence_markers() -> bool:
	return player_has(Traits.SHARP_EYE)


func scene_object(id: String) -> Dictionary:
	for o in arr(data, "sceneObjects"):
		if o.id == id:
			return o
	push_error("Sahne nesnesi yok: " + id)
	return {}


func inspect(obj: Dictionary) -> ActionResult:
	var r := ActionResult.new()
	r.success = true
	_inspected[obj.id] = true
	_add_lines(r, "", arr(obj, "inspectLines"))
	_give_cards(arr(obj, "givesCards"), r)
	return r


# ---------- Konuşma ----------

func can_talk(character_id: String) -> bool:
	return closed_reason(character_id) == ""


## Karakter konuşmuyorsa söylediği satır; konuşuyorsa boş metin.
func closed_reason(character_id: String) -> String:
	var def := get_character(character_id)
	if def.get("isTeam", false):
		return ""
	if get_state(character_id).closed_until > hours:
		var line := s(def, "closedLine")
		return line if line != "" else "..."
	return ""


func available_topics(character_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in arr(get_character(character_id), "topics"):
		if has_all(arr(t, "requiresCards")) and not has_any(arr(t, "hiddenIfCards")):
			out.append(t)
	return out


func is_topic_done(character_id: String, topic_id: String) -> bool:
	return _done_topics.has(character_id + "/" + topic_id)


static func has_approach_choice(t: Dictionary) -> bool:
	return has_content(t.get("gentle"))


func ask_topic(character_id: String, topic_id: String, approach: Approach = Approach.NORMAL) -> ActionResult:
	var ch := get_character(character_id)
	var topic := {}
	for t in arr(ch, "topics"):
		if t.id == topic_id:
			topic = t
	var r := ActionResult.new()
	if topic.is_empty():
		push_error("Konu yok: " + topic_id)
		return r

	var reason := closed_reason(character_id)
	if reason != "":
		r.add(ch.name, reason)
		return r

	if topic.get("isHint", false):
		_pass_time(float(topic.get("hours", 0.0)))
		hints_used += 1
		r.success = true
		r.add(ch.name, next_hint(character_id))
		return r

	var resp
	if has_approach_choice(topic):
		resp = topic.get("harsh") if approach == Approach.HARSH else topic.get("gentle")
	else:
		resp = topic.get("reply")
		approach = Approach.NORMAL

	_pass_time(float(topic.get("hours", 0.0)))
	var key := character_id + "/" + topic_id
	_apply_response(ch, resp, r, not _done_topics.has(key), approach)
	if r.success:
		_done_topics[key] = true
	return r


## Güven eşiği; konuşturma ustası bir puan avantajlıdır.
func _effective_min_trust(resp: Dictionary) -> int:
	var m := int(resp.get("minTrust", 0))
	if player_has(Traits.INTERROGATOR) and m > 0 and m < 50:
		return m - 1
	return m


func _apply_response(ch: Dictionary, resp, r: ActionResult, first_time: bool, approach: Approach, coerced := false) -> void:
	if not resp is Dictionary:
		return
	var st := get_state(ch.id)
	var trust_delta := int(resp.get("trustDelta", 0))
	var tension_delta := int(resp.get("tensionDelta", 0))

	if not ch.get("isTeam", false) and st.trust < _effective_min_trust(resp):
		_add_lines(r, ch.id, arr(resp, "failLines"))
		_change_stats(ch, trust_delta if trust_delta < 0 else 0, tension_delta, approach, r)
		return

	r.success = true
	_add_lines(r, ch.id, arr(resp, "lines"))
	if first_time:
		_change_stats(ch, trust_delta, tension_delta, approach, r)
	_remove_cards(arr(resp, "removesCards"))
	_give_cards(arr(resp, "givesCards"), r, coerced)


## Güven ve gerginlik değişimi; kişilik ve başkomiser özellikleri burada etkiler.
func _change_stats(ch: Dictionary, trust_delta: int, tension_delta: int, approach: Approach, r: ActionResult) -> void:
	if ch.get("isTeam", false):
		return

	if approach != Approach.HARSH and trust_delta > 0:
		if approach == Approach.GENTLE and (has_trait(ch, Traits.ARROGANT) or has_trait(ch, Traits.CUNNING) or has_trait(ch, Traits.CALM)):
			trust_delta = 0  # kibirli, kurnaz, soğukkanlı: yumuşaklık işlemez
		elif player_has(Traits.INTERROGATOR):
			trust_delta += 1
	if approach == Approach.HARSH and tension_delta > 0:
		if player_has(Traits.AUTHORITY):
			tension_delta = maxi(0, tension_delta - 1)  # otorite: korkağı da ürkütmez
		elif has_trait(ch, Traits.COWARD):
			tension_delta *= 2  # korkak: sertlikte çabuk kapanır
		if has_trait(ch, Traits.BRAVE) or has_trait(ch, Traits.ANGRY):
			tension_delta += 1  # cesur kapanır, sinirli patlar
	if has_trait(ch, Traits.CALM) and tension_delta > 0:
		tension_delta = (tension_delta + 1) / 2  # soğukkanlı

	var st := get_state(ch.id)
	st.trust = clampi(st.trust + trust_delta, 0, 10)
	st.tension = clampi(st.tension + tension_delta, 0, 10)
	var limit := int(ch.get("tensionLimit", 0))
	if limit > 0 and st.tension >= limit:
		_close(ch, CLOSED_HOURS, r)


func _close(ch: Dictionary, h: float, r: ActionResult) -> void:
	var st := get_state(ch.id)
	st.closed_until = hours + h
	st.tension = maxi(0, int(ch.get("tensionLimit", 0)) - 3)
	var line := s(ch, "closedLine")
	if line != "":
		r.add(ch.name, line)


## Karakterin dosyadaki ifade kartları (çelişki yakalamak için seçilebilir).
func statements_of(character_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in cards():
		if c.kind == KIND_STATEMENT and s(c, "ownerId") == character_id:
			out.append(c)
	return out


## Bir ifadeye karşı dosyadan bir kart gösterir.
func present_evidence(character_id: String, statement_card_id: String, evidence_card_id: String) -> ActionResult:
	var ch := get_character(character_id)
	var r := ActionResult.new()
	var reason := closed_reason(character_id)
	if reason != "":
		r.add(ch.name, reason)
		return r
	if not has_card(statement_card_id) or not has_card(evidence_card_id):
		push_error("Dosyada olmayan kart gösterilemez.")
		return r

	for c in arr(data, "contradictions"):
		if c.characterId == character_id and c.statementCardId == statement_card_id \
				and c.evidenceCardId == evidence_card_id and not _done_contradictions.has(c.id):
			if not has_all(arr(c, "requiresCards")):
				_add_lines(r, character_id, arr(c, "incompleteLines"))
				return r
			_done_contradictions[c.id] = true
			_apply_response(ch, c.get("response"), r, true, Approach.NORMAL)
			r.success = true
			return r

	wrong_presentations += 1
	_pass_time(WRONG_PRESENT_HOURS)
	r.add(ch.name, "Bunun söylediğimle ne ilgisi var? Boşa vakit harcıyorsunuz." if ch.get("isSuspect", false)
			else "Anlamadım... Bunun benimle ne ilgisi var?")
	_change_stats(ch, WRONG_PRESENT_TRUST, WRONG_PRESENT_TENSION, Approach.NORMAL, r)
	return r


func is_contradiction_done(id: String) -> bool:
	return _done_contradictions.has(id)


## Sorguda fiziksel baskı. Her zaman rozet düşürür. Korkak biri bildiğini söyleyebilir ama ifade
## "zorla alınmış" sayılır ve yüzleşmede geçmez. Korkak olmayanlar hemen savcılığa şikâyet eder;
## korkaklar ise vaka kapandıktan sonra.
func use_force(character_id: String) -> ActionResult:
	var ch := get_character(character_id)
	var r := ActionResult.new()
	if ch.get("isTeam", false):
		push_error("Ekip üyesine baskı uygulanamaz.")
		return r
	var st := get_state(character_id)
	var reason := closed_reason(character_id)
	if reason != "":
		r.add(ch.name, reason)
		return r

	force_used += 1
	st.beaten = true
	_pass_time(0.5)
	_lose_badge(FORCE_PENALTY)
	r.add(PLAYER_SPEAKER, "Sorgu odasının kapısını kapattınız. Birkaç dakika sonra " + ch.name + " başını kaldıramıyordu.")
	r.add(BADGE_SPEAKER, "Fiziksel baskı uyguladınız. Rozet puanı -%d." % FORCE_PENALTY)

	var coward := has_trait(ch, Traits.COWARD)
	var force = ch.get("force")
	if coward and has_content(force):
		_add_lines(r, ch.id, arr(force, "lines"))
		_remove_cards(arr(force, "removesCards"))
		_give_cards(arr(force, "givesCards"), r, true)
		if not r.new_cards.is_empty():
			r.add(PLAYER_SPEAKER, "Bu ifade zorla alındı. Savcılık bunu delil saymaz; başka yoldan doğrulamam gerek.")
		r.success = not r.new_cards.is_empty()
	elif has_trait(ch, Traits.BRAVE) or has_trait(ch, Traits.ARROGANT) or has_trait(ch, Traits.CUNNING) or has_trait(ch, Traits.CALM):
		r.add(ch.name, "Vurun bakalım. Bir şey öğrenemeyeceksiniz. Ama bunun hesabını vereceksiniz.")
	else:
		r.add(ch.name, "Ben... Ben bildiğimi söyledim zaten!")

	st.trust = 0
	_close(ch, FORCE_CLOSED_HOURS, r)
	if not coward:
		_complain(ch, r)
	return r


func _complain(ch: Dictionary, r: ActionResult) -> void:
	var st := get_state(ch.id)
	if st.complained:
		return
	st.complained = true
	_lose_badge(COMPLAINT_PENALTY)
	r.add(PROSECUTOR_SPEAKER, ch.name + " savcılığa ifade verdi: sorguda darp edildiğini söylüyor. Hakkınızda soruşturma açıldı. Rozet puanı -%d." % COMPLAINT_PENALTY)


func rest() -> ActionResult:
	_pass_time(REST_HOURS)
	var r := ActionResult.new()
	r.success = true
	r.add(PLAYER_SPEAKER, "Bir çay içip notlarımı toparladım. (1 saat geçti)")
	return r


# ---------- Ekip, görevler ve ipuçları ----------

func team() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in arr(data, "characters"):
		if c.get("isTeam", false):
			out.append(c)
	return out


func next_hint(speaker_id: String) -> String:
	var fallback := ""
	for h in arr(data, "hints"):
		if not has_card(s(h, "ifMissingCard")) and has_all(arr(h, "requiresCards")):
			if h.speakerId == speaker_id:
				return h.text
			if fallback == "":
				fallback = h.text
	if fallback != "":
		return fallback
	return "Bence elimizde yeterince şey var, Başkomiserim. Şüpheliyi karşımıza alma zamanı."


func available_records() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for x in arr(data, "records"):
		if not _done_records.has(x.id) and has_all(arr(x, "requiresCards")):
			out.append(x)
	return out


func get_record(id: String) -> Dictionary:
	for x in arr(data, "records"):
		if x.id == id:
			return x
	push_error("Kayıt yok: " + id)
	return {}


## Görevi bu komisere verirsem ne olur? {hours, expert, scares_witness}
func preview(rec: Dictionary, member: Dictionary) -> Dictionary:
	var skill := s(rec, "skill")
	var expert := skill == "" or has_skill(member, skill)
	var h: float = float(rec.get("hours", 0.0)) * (1.0 if expert else OFF_SKILL_TIME_FACTOR)
	if has_trait(member, Traits.HARSH) and skill == Traits.SKILL_FIELD:
		h *= HARSH_FIELD_TIME_FACTOR
	if has_trait(member, Traits.CAREFUL):
		h *= CAREFUL_TIME_FACTOR  # dikkatli: yavaş ama eksiksiz
	if player_has(Traits.LEADER):
		h *= LEADER_TIME_FACTOR
	var scares := false
	var witness := s(rec, "witnessId")
	if witness != "" and has_trait(member, Traits.HARSH):
		scares = has_trait(get_character(witness), Traits.COWARD)
	return {"hours": roundf(h * 2.0) / 2.0, "expert": expert, "scares_witness": scares}


func _pending_of(member_id: String):
	for p in _pending:
		if p.member.id == member_id:
			return p
	return null


## Komiser şu an bir görevde mi? Görevdeyken ona yeni görev verilemez.
func is_busy(member_id: String) -> bool:
	return _pending_of(member_id) != null


## Komiserin görevinin bitmesine kalan oyun saati (boşsa 0).
func busy_hours_left(member_id: String) -> float:
	var p = _pending_of(member_id)
	return 0.0 if p == null else maxf(0.0, p.done_at - hours)


## Komiserin üzerindeki görevin adı (boşsa boş metin).
func busy_task_title(member_id: String) -> String:
	var p = _pending_of(member_id)
	return "" if p == null else p.record.title


func has_pending_tasks() -> bool:
	return not _pending.is_empty()


## Görevi bir komisere verir. Komiser görev süresince meşguldür; sonuç, oyun saati
## o süreyi geçince gelir (take_finished_tasks ile alınır).
func assign_task(record_id: String, assignee_id: String) -> ActionResult:
	var rec := get_record(record_id)
	var member := get_character(assignee_id)
	var r := ActionResult.new()
	if rec.is_empty() or not member.get("isTeam", false):
		push_error("Görev yalnızca ekipten birine verilebilir.")
		return r
	if is_busy(member.id):
		r.add(member.name, "Başkomiserim, elimdeki iş bitmeden yetişemem. (" + busy_task_title(member.id) + ")")
		return r
	if _done_records.has(rec.id) or not has_all(arr(rec, "requiresCards")):
		return r

	var pv := preview(rec, member)
	_done_records[rec.id] = true
	_pending.append({"record": rec, "member": member, "preview": pv, "done_at": hours + pv.hours})
	r.add(member.name, "Emredersiniz, hemen başlıyorum. Yaklaşık " + fmt_hours(pv.hours) + " saat sürer.")
	r.success = true
	return r


func _complete_task(t: Dictionary) -> void:
	var rec: Dictionary = t.record
	var member: Dictionary = t.member
	var r := _finished
	r.add("Görev tamamlandı", member.name + ": " + rec.title)
	_add_lines(r, member.id, arr(rec, "lines"))
	_give_cards(arr(rec, "givesCards"), r)
	if t.preview.expert:
		_add_lines(r, member.id, arr(rec, "bonusLines"))
		_give_cards(arr(rec, "bonusCards"), r)
	elif s(member, "offSkillLine") != "":
		r.add(member.name, member.offSkillLine)
	var witness := s(rec, "witnessId")
	if witness != "" and has_trait(member, Traits.PERSUASIVE):
		var ws := get_state(witness)
		ws.trust = mini(10, ws.trust + 1)  # ikna edici komiser tanığı yumuşatarak getirir
	if t.preview.scares_witness:
		var ws := get_state(witness)
		ws.trust = maxi(0, ws.trust - 2)
		ws.tension = mini(10, ws.tension + 3)
		if s(member, "scaredWitnessLine") != "":
			r.add(member.name, member.scaredWitnessLine)
	r.success = true


## Zaman ilerledikçe biten görevlerin sonuçlarını verir ve kuyruğu boşaltır.
func take_finished_tasks() -> ActionResult:
	var r := _finished
	_finished = ActionResult.new()
	return r


## İlk biten göreve kadar bekler (görev yoksa 1 saat mola).
func wait_for_next_task() -> ActionResult:
	if _pending.is_empty():
		return rest()
	var until: float = INF
	for p in _pending:
		until = minf(until, p.done_at)
	var r := ActionResult.new()
	r.success = true
	var h := maxf(0.0, until - hours)
	r.add(PLAYER_SPEAKER, "Ekibin dönmesini bekledim. (" + fmt_hours(h) + " saat geçti)")
	_pass_time(h)
	return r


# ---------- Yüzleşme ----------

func can_start_confrontation() -> bool:
	var conf = data.get("confrontation")
	return conf is Dictionary and phase != Phase.SOLVED and has_all(arr(conf, "requiresCards"))


func suspects() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in arr(data, "characters"):
		if c.get("isSuspect", false):
			out.append(c)
	return out


func current_step() -> Dictionary:
	if phase != Phase.STEPS:
		return {}
	return data.confrontation.steps[confrontation_step]


func start_confrontation() -> ActionResult:
	var r := ActionResult.new()
	if not can_start_confrontation():
		push_error("Yüzleşme için henüz yeterli kanıt yok.")
		return r
	phase = Phase.CHOOSE_SUSPECT
	confrontation_step = 0
	confrontation_mistakes = 0
	r.success = true
	r.add(PLAYER_SPEAKER, data.confrontation.introLine)
	return r


func accuse(character_id: String) -> ActionResult:
	var r := ActionResult.new()
	if phase != Phase.CHOOSE_SUSPECT:
		push_error("Şüpheli seçme aşamasında değil.")
		return r
	var conf: Dictionary = data.confrontation
	if character_id == conf.suspectId:
		r.success = true
		phase = Phase.STEPS
		r.add(get_character(conf.suspectId).name, conf.steps[0].objection)
		return r
	r.add(speaker_name(character_id), conf.wrongSuspectLine)
	_lose_badge(WRONG_ACCUSATION_PENALTY)
	r.add(BADGE_SPEAKER, "Yanlış kişiyi suçladınız. Rozet puanı -%d." % WRONG_ACCUSATION_PENALTY)
	_mistake(r)
	return r


func present_in_confrontation(card_id: String) -> ActionResult:
	var r := ActionResult.new()
	if phase != Phase.STEPS or not has_card(card_id):
		push_error("Yüzleşme aşamasında değil ya da kart dosyada yok.")
		return r
	var conf: Dictionary = data.confrontation
	var step: Dictionary = conf.steps[confrontation_step]
	var suspect := get_character(conf.suspectId)

	if is_coerced(card_id):
		r.add(suspect.name, "Dayakla alınmış ifade mi? Avukatım buna bayılacak.")
		r.add(PROSECUTOR_SPEAKER, "Zorla alınan ifade delil sayılmaz.")
		_mistake(r)
		return r

	if card_id in arr(step, "acceptedCards"):
		r.success = true
		r.add(PLAYER_SPEAKER, step.successLine)
		confrontation_step += 1
		if confrontation_step >= conf.steps.size():
			_solve(r)
		else:
			r.add(suspect.name, conf.steps[confrontation_step].objection)
		return r

	r.add(suspect.name, step.wrongLine)
	_mistake(r)
	return r


func _solve(r: ActionResult) -> void:
	phase = Phase.SOLVED
	_add_lines(r, "", arr(data, "epilogue"))
	# Korkaklar şikâyeti sonradan, vaka kapanınca yapar.
	for c in arr(data, "characters"):
		if not c.get("isTeam", false) and get_state(c.id).beaten:
			_complain(c, r)
	final_stars = stars()
	var reward := final_stars * BADGE_PER_STAR
	badge = mini(100, badge + reward)
	r.add(BADGE_SPEAKER, "Vaka kapandı: %d yıldız. Rozet puanı +%d." % [final_stars, reward])


## Sezgi: bu ifade bir çelişkiyle çürütülebiliyorsa (yani yalan ya da eksikse) şüphe işareti gösterilir.
func looks_suspicious(statement_card_id: String) -> bool:
	if not player_has(Traits.INTUITION):
		return false
	for c in arr(data, "contradictions"):
		if c.statementCardId == statement_card_id:
			return true
	return false


func _mistake(r: ActionResult) -> void:
	var conf: Dictionary = data.confrontation
	confrontation_mistakes += 1
	confrontation_mistakes_total += 1
	if confrontation_mistakes >= int(conf.maxMistakes):
		phase = Phase.NOT_STARTED
		confrontation_step = 0
		confrontation_mistakes = 0
		_pass_time(float(conf.get("failHours", 0.0)))
		_lose_badge(CONFRONTATION_FAIL_PENALTY)
		r.add(PLAYER_SPEAKER, conf.failLine)


func cancel_confrontation() -> void:
	if phase == Phase.SOLVED:
		return
	phase = Phase.NOT_STARTED
	confrontation_step = 0
	confrontation_mistakes = 0


# ---------- Değerlendirme ----------

## Vaka sonu yıldızı (1–3). Rozet puanı, yanlış kanıtlar ve ipucu kullanımı düşürür.
func stars() -> int:
	if phase == Phase.SOLVED and final_stars > 0:
		return final_stars
	var b := 3
	if badge < badge_at_start:
		b -= 1
	if badge < badge_at_start - 30:
		b -= 1
	if wrong_presentations > 3 or hints_used > 3:
		b -= 1
	return maxi(1, b)


## Çözüm için şart olmayan gizli ayrıntılardan bulunanların sayısı.
func secrets_found() -> int:
	var n := 0
	for id in arr(data, "secretCards"):
		if has_card(id):
			n += 1
	return n


## Vaka verisindeki kimliklerin tutarlılığını denetler; hataları döndürür.
static func validate(d: Dictionary) -> PackedStringArray:
	var errors: PackedStringArray = []
	var card_ids := {}
	for c in arr(d, "cards"):
		if card_ids.has(c.id):
			errors.append("Tekrarlanan kart: " + c.id)
		card_ids[c.id] = true
	var char_ids := {}
	for c in arr(d, "characters"):
		char_ids[c.id] = true

	var check_cards := func(where: String, ids: Array) -> void:
		for id in ids:
			if not card_ids.has(id):
				errors.append(where + ": bilinmeyen kart " + str(id))
	var check_resp := func(where: String, resp) -> void:
		if resp is Dictionary:
			check_cards.call(where, arr(resp, "givesCards"))
			check_cards.call(where, arr(resp, "removesCards"))
	var check_char := func(where: String, id: String) -> void:
		if id != "" and not char_ids.has(id):
			errors.append(where + ": bilinmeyen karakter " + id)

	check_cards.call("gizli ayrıntılar", arr(d, "secretCards"))
	for c in arr(d, "cards"):
		check_char.call("kart " + c.id, s(c, "ownerId"))
	for ch in arr(d, "characters"):
		check_resp.call(ch.id + "/baskı", ch.get("force"))
		for t in arr(ch, "topics"):
			var w: String = ch.id + "/" + t.id
			check_cards.call(w, arr(t, "requiresCards"))
			check_cards.call(w, arr(t, "hiddenIfCards"))
			check_resp.call(w, t.get("reply"))
			check_resp.call(w, t.get("gentle"))
			check_resp.call(w, t.get("harsh"))
	for o in arr(d, "sceneObjects"):
		check_cards.call("nesne " + o.id, arr(o, "givesCards"))
		check_cards.call("nesne " + o.id, arr(o, "requiresCards"))
		check_char.call("nesne " + o.id, s(o, "characterId"))
	for x in arr(d, "records"):
		check_cards.call("kayıt " + x.id, arr(x, "requiresCards"))
		check_cards.call("kayıt " + x.id, arr(x, "givesCards"))
		check_cards.call("kayıt " + x.id, arr(x, "bonusCards"))
		check_char.call("kayıt " + x.id, s(x, "witnessId"))
	for c in arr(d, "contradictions"):
		check_char.call("çelişki " + c.id, s(c, "characterId"))
		check_cards.call("çelişki " + c.id, [s(c, "statementCardId"), s(c, "evidenceCardId")])
		check_cards.call("çelişki " + c.id, arr(c, "requiresCards"))
		check_resp.call("çelişki " + c.id, c.get("response"))
	for h in arr(d, "hints"):
		check_char.call("ipucu", s(h, "speakerId"))
		check_cards.call("ipucu", [s(h, "ifMissingCard")])
		check_cards.call("ipucu", arr(h, "requiresCards"))
	var conf = d.get("confrontation")
	if conf is Dictionary:
		check_char.call("yüzleşme", s(conf, "suspectId"))
		check_cards.call("yüzleşme", arr(conf, "requiresCards"))
		for st in arr(conf, "steps"):
			check_cards.call("yüzleşme " + s(st, "question"), arr(st, "acceptedCards"))
	return errors


## Vaka dosyasını okur. Hata olursa boş sözlük döner.
static func load_case(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Vaka dosyası açılamadı: " + path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if not parsed is Dictionary:
		push_error("Vaka dosyası geçerli JSON değil: " + path)
		return {}
	return parsed
