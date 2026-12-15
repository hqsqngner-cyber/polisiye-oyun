## Oyun kuralları testleri. Çalıştırma (proje kökünde):
##   godot --headless --path . --script res://tests/run_tests.gd
## Hepsi geçerse çıkış kodu 0, aksi hâlde 1.
extends SceneTree

const CaseSession := preload("res://scripts/core/case_session.gd")
const Traits := preload("res://scripts/core/traits.gd")
const CASE_DIR := "res://vakalar"
const CASE_PATH := "res://vakalar/bolum1_kapanis_saati.json"
const A := CaseSession.Approach

var failures := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("  HATA: " + msg)


func run(test_name: String, test: Callable) -> void:
	print("- " + test_name)
	var before := failures
	test.call()
	if failures == before:
		print("  tamam")


func load_case() -> Dictionary:
	return CaseSession.load_case(CASE_PATH)


func session(traits: Array = []) -> CaseSession:
	return CaseSession.new(load_case(), traits)


func obj(s: CaseSession, id: String) -> Dictionary:
	return s.scene_object(id)


## Görevi verir ve sonucu gelene kadar bekler.
func task(s: CaseSession, rec: String, member: String) -> void:
	check(s.assign_task(rec, member).success, "görev verilemedi: " + rec)
	s.wait_for_next_task()
	s.take_finished_tasks()


func has_record(s: CaseSession, id: String) -> bool:
	for r in s.available_records():
		if r.id == id:
			return true
	return false


func _init() -> void:
	var files := DirAccess.get_files_at(CASE_DIR)
	var json_files := Array(files).filter(func(f): return f.ends_with(".json"))
	check(json_files.size() > 0, "vaka dosyası bulunamadı")
	for f in json_files:
		run("Veri tutarlılığı: " + f, func():
			var d := CaseSession.load_case(CASE_DIR + "/" + f)
			check(not d.is_empty(), "vaka dosyası okunamadı")
			var errors := CaseSession.validate(d)
			for e in errors:
				print("  " + e)
			check(errors.is_empty(), "vaka verisinde %d hata" % errors.size()))

	run("Bölüm 1 baştan sona çözülebiliyor", func():
		var s := session([Traits.INTERROGATOR, Traits.LEADER])
		for id in ["kasa", "ayak_izi", "sozlesme", "telefon", "kurek", "anahtarlik", "eczane_kamerasi", "selim", "hulya", "emre"]:
			s.inspect(obj(s, id))
		check(s.has_card("kanit_kasa") and s.has_card("kisi_selim"), "inceleme kart vermedi")
		check(not s.is_visible(obj(s, "riza")), "Rıza baştan görünmemeli")
		check(not s.is_visible(obj(s, "kapi_kolu")), "kapı kolu gözlem olmadan görünmemeli")
		check(not s.can_start_confrontation(), "yüzleşme erken açıldı")

		s.ask_topic("emre", "anahtar", A.GENTLE)
		check(s.present_evidence("emre", "ifade_emre_anahtar", "kanit_anahtarlik").success, "Emre çelişkisi")
		check(not s.has_card("ifade_emre_anahtar") and s.has_card("ifade_emre_burak"), "Emre ifadesi değişmedi")

		s.ask_topic("selim", "gece")
		check(s.present_evidence("selim", "ifade_selim_ev", "kanit_telefon").success, "Selim telefon çelişkisi")

		# Kamera: uzman Leyla, otopsi: uzman Selin, aynı anda
		check(s.assign_task("kamera", "leyla").success, "kamera görevi")
		check(s.assign_task("otopsi", "selin").success, "otopsi görevi")
		check(s.is_busy("leyla") and s.is_busy("selin"), "komiserler meşgul olmalı")
		s.wait_for_next_task()
		var done := s.take_finished_tasks()
		check(s.has_card("kayit_kamera") and s.has_card("kayit_kamera_net"), "uzman kamera kaydı ve netleştirme gelmedi")
		check(done.lines.size() > 0 and not s.is_busy("leyla") and s.is_busy("selin"), "görev bitişi sırası")

		task(s, "plaka", "leyla")
		check(s.has_card("kayit_plaka"), "plaka gelmedi")
		s.wait_for_next_task()
		s.take_finished_tasks()
		check(s.has_card("kayit_otopsi") and s.has_card("kanit_boya"), "otopsi ve uzman ayrıntısı gelmedi")

		check(s.present_evidence("selim", "ifade_selim_evden", "kayit_plaka").success, "plaka çelişkisi")
		check(s.present_evidence("selim", "ifade_selim_girmedim", "kanit_boya").success, "boya çelişkisi")
		check(s.can_start_confrontation(), "yüzleşme açılmadı")

		s.ask_topic("selim", "ortaklik")
		check(s.present_evidence("selim", "ifade_selim_ortaklik", "kanit_sozlesme").success, "motiv çelişkisi")

		s.start_confrontation()
		check(not s.accuse("emre").success and s.badge == 50, "yanlış şüpheli rozet düşürmeli")
		check(s.accuse("selim").success, "doğru şüpheli")
		check(not s.present_in_confrontation("kanit_kasa").success, "yanlış kart kabul edildi")
		check(s.present_in_confrontation("kayit_otopsi").success, "nasıl")
		check(s.present_in_confrontation("kayit_plaka").success, "fırsat")
		check(s.present_in_confrontation("cikarim_motiv").success, "neden")
		check(s.phase == CaseSession.Phase.SOLVED, "vaka çözülmedi")
		check(s.stars() == 2, "yıldız beklenen 2, gelen %d" % s.stars())
		check(s.badge == 50 + 2 * CaseSession.BADGE_PER_STAR, "yıldızlar rozeti artırmalı: %d" % s.badge)
		print("  Saat: %s, rozet: %d, yıldız: %d, gizli: %d" % [s.clock_text(), s.badge, s.stars(), s.secrets_found()]))

	run("Gizli tanık yolu: Hülya -> görevli komiser -> Rıza", func():
		var s := session()
		s.ask_topic("hulya", "sokak")
		check(has_record(s, "vardiya"), "vardiya görevi açılmadı")
		var pk := s.preview(s.get_record("vardiya"), s.get_character("murat"))
		var pm := s.preview(s.get_record("vardiya"), s.get_character("baris"))
		check(pk.hours < pm.hours and pk.scares_witness and not pm.scares_witness, "sert komiser hızlı ama tanığı ürkütmeli")
		var b := session()
		b.ask_topic("hulya", "sokak")
		task(b, "vardiya", "baris")
		check(b.get_state("riza").trust == 4, "ikna edici komiser tanığı yumuşatmalı")
		task(s, "vardiya", "murat")
		check(s.is_visible(obj(s, "riza")), "Rıza bulunmadı")
		check(s.get_state("riza").trust == 1, "Rıza ürkmüş olmalı")
		var r1 := s.ask_topic("riza", "gece", A.GENTLE)
		check(not r1.success, "ürkmüş tanık hemen konuşmamalı")
		s.ask_topic("riza", "cay")
		s.ask_topic("riza", "gece", A.GENTLE)
		check(s.has_card("ifade_riza_kamyonet"), "çaydan sonra konuşmalı")
		s.ask_topic("hulya", "selim")
		s.inspect(obj(s, "telefon"))
		s.ask_topic("selim", "gece")
		s.present_evidence("selim", "ifade_selim_ev", "kanit_telefon")
		check(s.present_evidence("selim", "ifade_selim_evden", "ifade_riza_kamyonet").success, "tanıkla çelişki")
		check(s.can_start_confrontation(), "yüzleşme açılmadı"))

	run("Meşgul komisere görev verilemez; uzman olmayan yavaş ve ayrıntı kaçırır", func():
		var s := session()
		s.inspect(obj(s, "eczane_kamerasi"))
		check(s.assign_task("otopsi", "baris").success, "otopsi görevi")
		check(not s.assign_task("kamera", "baris").success, "meşgul komiser görev almamalı")
		check(is_equal_approx(s.busy_hours_left("baris"), 10.0), "uzman olmayan iki kat sürmeli: %s" % s.busy_hours_left("baris"))
		s.wait_for_next_task()
		s.take_finished_tasks()
		check(s.has_card("kayit_otopsi") and not s.has_card("kanit_boya"), "uzman olmayan ayrıntıyı kaçırmalı")
		check(s.assign_task("kamera", "baris").success, "boşalınca görev almalı"))

	run("Fiziksel baskı: rozet, şikâyet ve geçersiz ifade", func():
		var s := session()
		s.use_force("selim")  # kibirli: konuşmaz, hemen şikâyet eder
		check(s.badge == 60 - CaseSession.FORCE_PENALTY - CaseSession.COMPLAINT_PENALTY, "kibirli şikâyet etmeli: %d" % s.badge)
		check(not s.can_talk("selim"), "baskıdan sonra kapanmalı")

		s.ask_topic("hulya", "sokak")
		task(s, "vardiya", "baris")
		var r := s.use_force("riza")  # korkak: konuşur ama ifade zorla alınmış
		check(r.success and s.has_card("ifade_riza_kamyonet") and s.is_coerced("ifade_riza_kamyonet"), "korkak konuşmalı, ifade zorla alınmış sayılmalı")
		check(s.badge == 60 - 2 * CaseSession.FORCE_PENALTY - CaseSession.COMPLAINT_PENALTY, "korkak hemen şikâyet etmemeli")
		check(s.force_used == 2, "baskı sayısı"))

	run("Zorla alınan ifade yüzleşmede geçmez, korkak sonradan şikâyet eder", func():
		var s := session()
		for id in ["telefon", "kurek", "sozlesme"]:
			s.inspect(obj(s, id))
		s.ask_topic("hulya", "sokak")
		s.ask_topic("hulya", "selim")
		task(s, "vardiya", "baris")
		s.use_force("riza")
		for i in 4:
			s.wait_for_next_task()  # saat ilerlesin
		s.ask_topic("selim", "gece")
		s.present_evidence("selim", "ifade_selim_ev", "kanit_telefon")
		s.present_evidence("selim", "ifade_selim_evden", "ifade_riza_kamyonet")
		check(s.can_start_confrontation(), "yüzleşme açılmalı")
		s.start_confrontation()
		s.accuse("selim")
		s.present_in_confrontation("kanit_kurek")
		var before := s.confrontation_mistakes
		check(not s.present_in_confrontation("ifade_riza_kamyonet").success and s.confrontation_mistakes == before + 1, "zorla alınmış ifade reddedilmeli")
		check(s.present_in_confrontation("cikarim_selim_orada").success, "fırsat")
		var badge_before := s.badge
		var end := s.present_in_confrontation("kanit_sozlesme")
		check(s.phase == CaseSession.Phase.SOLVED, "çözülmeli")
		check(s.badge == badge_before - CaseSession.COMPLAINT_PENALTY + s.final_stars * CaseSession.BADGE_PER_STAR
				and end.has_speaker(CaseSession.PROSECUTOR_SPEAKER), "korkak vaka sonunda şikâyet etmeli"))

	run("Başkomiser özellikleri etkiler", func():
		var plain := session()
		var talker := session([Traits.INTERROGATOR])
		plain.ask_topic("hulya", "nuri")
		talker.ask_topic("hulya", "nuri")
		check(talker.get_state("hulya").trust == plain.get_state("hulya").trust + 1, "konuşturma ustası daha çok güven kazanmalı")

		var sharp := session([Traits.SHARP_EYE])
		check(sharp.is_visible(obj(sharp, "kapi_kolu")) and sharp.shows_evidence_markers(), "gözlem gizli izi görmeli")

		var intu := session([Traits.INTUITION])
		check(intu.looks_suspicious("ifade_selim_ev") and not intu.looks_suspicious("ifade_hulya_temizlik")
				and not plain.looks_suspicious("ifade_selim_ev"), "sezgi yalanı işaretlemeli")

		var leader := session([Traits.LEADER])
		check(leader.preview(leader.get_record("otopsi"), leader.get_character("selin")).hours
				< plain.preview(plain.get_record("otopsi"), plain.get_character("selin")).hours, "lider görevleri hızlandırmalı")

		var auth := session([Traits.AUTHORITY])
		plain.ask_topic("emre", "anahtar", A.HARSH)
		auth.ask_topic("emre", "anahtar", A.HARSH)
		check(not plain.can_talk("emre") and auth.can_talk("emre"), "otorite sert sorguda kopmamalı"))

	run("Yanlış kanıt cezası ve mola", func():
		var s := session()
		s.inspect(obj(s, "kasa"))
		s.ask_topic("hulya", "sokak")
		var t0 := s.hours
		var r := s.present_evidence("hulya", "ifade_hulya_temizlik", "kanit_kasa")
		check(not r.success and s.wrong_presentations == 1 and s.hours > t0, "ceza uygulanmadı")
		check(s.get_state("hulya").trust == 3, "güven düşmedi"))

	run("Ekip ipuçları duruma göre değişir", func():
		var s := session()
		var h1 := s.next_hint("leyla")
		check(h1.contains("kasa"), "ilk ipucu kasa olmalı: " + h1)
		s.inspect(obj(s, "kasa"))
		check(s.next_hint("leyla") != h1, "ipucu değişmedi")
		check(s.next_hint("selin").contains("tops"), "Selin otopsiyi önermeli")
		s.ask_topic("baris", "fikir")
		check(s.hints_used == 1, "ipucu sayılmadı"))

	run("Hülya sert tavırdan sonra güven kazanılarak açılır", func():
		var s := session()
		s.ask_topic("hulya", "kira", A.HARSH)
		check(s.get_state("hulya").trust == 2, "güven 2 olmalı")
		var r := s.ask_topic("hulya", "selim")
		check(not r.success and not s.has_card("ifade_hulya_kamyonet"), "düşük güvende bilgi vermemeli")
		s.ask_topic("hulya", "nuri")
		s.ask_topic("hulya", "selim")
		check(s.has_card("ifade_hulya_kamyonet"), "güven artınca açılmalı"))

	run("Saat ve süre gösterimi", func():
		var s := session()
		check(s.clock_text() == "1. gün 06.30", s.clock_text())
		check(CaseSession.fmt_hours(2.5) == "2,5" and CaseSession.fmt_hours(3.0) == "3", "süre biçimi"))

	run("Ana sahne yükleniyor", func():
		var scene := load("res://scenes/main.tscn") as PackedScene
		check(scene != null, "ana sahne yüklenemedi")
		if scene:
			var inst := scene.instantiate()
			check(inst != null, "ana sahne örneklenemedi")
			if inst:
				inst.free())

	print("TÜM TESTLER GEÇTİ" if failures == 0 else "%d HATA" % failures)
	quit(0 if failures == 0 else 1)
