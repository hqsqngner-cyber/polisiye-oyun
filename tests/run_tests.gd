## Oyun kuralları testleri. Çalıştırma (proje kökünde):
##   godot --headless --path . --script res://tests/run_tests.gd
## Hepsi geçerse çıkış kodu 0, aksi hâlde 1.
extends SceneTree

const CaseSession := preload("res://scripts/core/case_session.gd")
const City := preload("res://scripts/game/city.gd")
const Ambient := preload("res://scripts/game/ambient.gd")
const Deliller := preload("res://scripts/game/deliller.gd")
const Tema := preload("res://scripts/game/tema.gd")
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

	run("Telefon zinciri: Emre Burak'ın adını verir, numara büroda Leyla'dan, arayınca yeri haritada", func():
		var s := session()
		s.inspect(obj(s, "anahtarlik"))
		s.ask_topic("emre", "anahtar", A.GENTLE)
		s.present_evidence("emre", "ifade_emre_anahtar", "kanit_anahtarlik")
		check(s.has_card("kisi_burak"), "Emre Burak'ın adını vermeli")
		check(s.number_requests().any(func(c): return c.id == "burak"), "Burak'ın numarası istenebilmeli")
		check(not s.is_visible(obj(s, "burak")), "Burak yeri bilinmeden haritada/şehirde görünmemeli")
		var r1 := s.request_number("baris", "burak", true)
		check(not r1.success and not s.has_number("burak") and r1.lines[0].text.contains("Leyla"), "numara işine Leyla bakar")
		var r2 := s.request_number("leyla", "burak", false)
		check(not r2.success and not s.has_number("burak"), "numara telefonla istenemez, büroda yüz yüze istenir")
		var t0 := s.hours
		var r3 := s.request_number("leyla", "burak", true)
		check(r3.success and s.has_number("burak") and is_equal_approx(s.hours, t0 + CaseSession.NUMBER_REQUEST_HOURS), "Leyla numarayı vermeli")
		check(s.contacts().size() == 1 and s.number_requests().is_empty(), "rehber güncellenmeli")
		var c := s.call_person("burak")
		check(c.success and s.is_located("burak") and s.is_visible(obj(s, "burak")), "arama konumu işaretlemeli")
		check(s.character_place("burak") == "spor_salonu", "Burak spor salonunda")
		check(s.call_person("burak").lines.size() >= 2, "ikinci arama da cevaplanmalı")
		s.ask_topic("burak", "nuri")
		check(not s.has_card("ifade_burak_nuri"), "Burak önce biraz güvenmeli")
		s.ask_topic("burak", "anahtar")
		s.ask_topic("burak", "nuri")
		check(s.has_card("ifade_burak_nuri"), "Burak telefondaki konuşmayı anlatmalı")
		s.ask_topic("selim", "gece")
		check(s.present_evidence("selim", "ifade_selim_ev", "ifade_burak_nuri").success and s.has_card("ifade_selim_evden"),
				"Burak'ın ifadesi Selim'in yalanını çürütmeli"))

	run("Yeni yol: Selim -> Sevgi -> tefeci Cengiz ile vaka çözülür", func():
		var s := session()
		s.ask_topic("selim", "aile")
		check(s.has_card("kisi_sevgi"), "Selim kız kardeşinin adını vermeli")
		s.request_number("leyla", "sevgi", true)
		s.call_person("sevgi")
		check(s.is_located("sevgi") and s.character_place("sevgi") == "kalkan_evi", "Sevgi evde")
		check(not s.ask_topic("sevgi", "gece", A.GENTLE).success, "Sevgi önce teselli edilmeli")
		s.ask_topic("sevgi", "taziye")
		s.ask_topic("sevgi", "gece", A.GENTLE)
		check(s.has_card("kanit_sevgi_mesaj"), "Nuri'nin mesajı")
		s.ask_topic("sevgi", "selim")
		check(s.has_card("kisi_cengiz") and s.has_card("ifade_sevgi_borc"), "Sevgi tefecinin adını vermeli")
		s.ask_topic("selim", "gece")
		check(s.present_evidence("selim", "ifade_selim_ev", "kanit_sevgi_mesaj").success, "mesaj Selim'i çürütmeli")
		check(s.can_start_confrontation(), "yüzleşme açılmalı")
		s.request_number("leyla", "cengiz", true)
		s.call_person("cengiz")
		s.ask_topic("cengiz", "selim")
		check(s.present_evidence("cengiz", "ifade_cengiz_tanimam", "ifade_sevgi_borc").success and s.has_card("ifade_cengiz_borc"), "Cengiz borcu itiraf etmeli")
		s.inspect(obj(s, "kurek"))
		s.start_confrontation()
		check(not s.accuse("cengiz").success, "tefeci katil değil")
		check(s.accuse("selim").success, "doğru şüpheli")
		check(s.present_in_confrontation("kanit_kurek").success, "nasıl")
		check(s.present_in_confrontation("kanit_sevgi_mesaj").success, "fırsat: mesaj")
		check(s.present_in_confrontation("ifade_cengiz_borc").success, "neden: borç")
		check(s.phase == CaseSession.Phase.SOLVED, "vaka çözülmeli"))

	run("Kamyonetteki un ve eczacı: şehirde dolaşınca bulunan ipuçları", func():
		var s := session()
		check(s.character_place("kemal") == "eczane" and s.is_visible(obj(s, "kemal")), "eczacı eczanede")
		s.ask_topic("kemal", "kamera")
		check(s.has_card("kanit_eczane_kamerasi"), "eczacı kamerayı söylemeli")
		s.inspect(obj(s, "kamyonet"))
		check(s.has_card("kanit_kamyonet_un"), "kamyonette un")
		s.inspect(obj(s, "telefon"))
		s.ask_topic("hulya", "selim")
		s.ask_topic("selim", "gece")
		s.present_evidence("selim", "ifade_selim_ev", "kanit_telefon")
		s.inspect(obj(s, "eczane_kamerasi"))
		task(s, "kamera", "leyla")
		check(s.present_evidence("selim", "ifade_selim_evden", "kayit_kamera").success, "kamera")
		check(s.present_evidence("selim", "ifade_selim_girmedim", "kanit_kamyonet_un").success and s.has_card("cikarim_selim_icerde"), "un Selim'i içeri sokar"))

	run("Kamyonet kanıtı Selim'in kamyonet sözünü ve 'evdeydim' sözünü çürütür; yanlış söze ceza yok, yön gösterilir", func():
		var s := session()
		s.inspect(obj(s, "kamyonet"))
		s.ask_topic("hulya", "selim")
		check(s.has_card("ifade_hulya_kamyonet"), "Hülya kamyoneti söylemeli")
		s.ask_topic("selim", "gece")
		s.ask_topic("selim", "kamyonet")
		check(s.has_card("ifade_selim_kamyonet"), "Selim'in kamyonet sözü dosyaya girmeli")
		# "Gece evdeydim" sözüne un kanıtı da uyar
		var t0 := s.hours
		check(s.present_evidence("selim", "ifade_selim_kamyonet", "kanit_kamyonet_un").success, "un, 'kamyonet evdeydi' sözünü çürütmeli")
		check(s.has_card("cikarim_selim_orada") and not s.has_card("ifade_selim_ev") and not s.has_card("ifade_selim_kamyonet"), "Selim oradaydı; eski sözler kalkar")
		var s2 := session()
		s2.inspect(obj(s2, "telefon"))
		s2.inspect(obj(s2, "kamyonet"))
		s2.ask_topic("selim", "gece")
		s2.ask_topic("hulya", "selim")
		s2.ask_topic("selim", "kamyonet")
		var w2 := s2.wrong_presentations
		# telefon kaydı "evdeydim" sözüyle çelişir, "kamyonet" sözüyle değil: ceza yok, yön gösterilir
		var h := s2.present_evidence("selim", "ifade_selim_kamyonet", "kanit_telefon")
		check(not h.success and s2.wrong_presentations == w2, "başka sözle çelişen kanıta ceza yok")
		check(h.lines.any(func(l): return "Gece evdeydim" in String(l.text)), "hangi sözle çeliştiği söylenmeli")
		var r2 := s2.present_evidence("selim", "ifade_selim_ev", "kanit_kamyonet_un")
		check(r2.success, "un 'evdeydim' sözünü de çürütmeli")
		check(s2.wrong_presentations == w2, "doğru eşleşme ceza saymaz")
		check(s.hours >= t0, "saat ilerler"))

	run("Yolda geçen süre ve yolda biten görevler", func():
		var s := session()
		s.travel(100.0)
		check(is_equal_approx(s.hours, 0.3), "100 m yürümek 0,3 saat: %s" % s.hours)
		s.travel(100.0, true)
		check(is_equal_approx(s.hours, 0.38), "100 m araçla 0,08 saat: %s" % s.hours)
		check(s.assign_task("otopsi", "selin").success, "otopsi")
		s.travel(2000.0, true)
		check(s.is_busy("selin"), "otopsi henüz bitmemeli")
		s.travel(1500.0)
		check(not s.is_busy("selin") and s.has_card("kayit_otopsi"), "yolda biten görev sonuç vermeli")
		check(int(s.walked_meters) == 1600 and int(s.driven_meters) == 2100, "yol sayaçları"))

	run("Burak'ı bulan komiser onu haritada işaretler", func():
		var s := session()
		s.inspect(obj(s, "anahtarlik"))
		s.ask_topic("emre", "anahtar", A.GENTLE)
		s.present_evidence("emre", "ifade_emre_anahtar", "kanit_anahtarlik")
		task(s, "burak", "baris")
		check(s.is_located("burak") and s.has_card("kayit_burak"), "Burak bulunmalı ve işaretlenmeli"))

	run("Şehir: her yer haritada, her yere yoldan gidilir", func():
		var city := City.new()
		city.load_layout()
		var d := load_case()
		for o in CaseSession.arr(d, "sceneObjects"):
			var pl := CaseSession.s(o, "place")
			check(pl != "" and city.places.has(pl), "nesnenin yeri şehirde yok: %s (%s)" % [o.id, pl])
		var start: Vector2i = city.nearest_road_tile(city.place_entrance("firin"))
		for id in city.places:
			var p: Dictionary = city.places[id]
			check(city.cell(p.tile[0], p.tile[1]) == "P", "yer karosu P değil: " + id)
			var to: Vector2i = city.nearest_road_tile(city.place_entrance(id))
			var path: Array[Vector2i] = city.road_path(start, to)
			check(not path.is_empty(), "fırından yola çıkılamıyor: " + id)
			check(city.place_at(city.place_point(id, Vector3.ZERO)) == id, "yer konumu: " + id)
		city.free())

	run("Şehir: girilebilen yerlerin odaları ve vaka nesnelerinin odaları", func():
		var city := City.new()
		city.load_layout()
		var room_ids := {}
		for r in city.data.get("rooms", []):
			room_ids[r.id] = r
			check(city.places.has(r.place), "odanın yeri yok: " + r.id)
		for id in city.places:
			if city.places[id].get("enterable", false):
				var n := 0
				for r in room_ids.values():
					if r.place == id:
						n += 1
				check(n >= 1, "girilebilen yerin odası yok: " + id)
		var buro_rooms := []
		for r in room_ids.values():
			if r.place == "buro":
				buro_rooms.append(r.id)
		for want in ["ofis", "sorgu", "savci", "adli_tip"]:
			check(buro_rooms.has(want), "büroda oda eksik: " + want)
		var d := load_case()
		for o in CaseSession.arr(d, "sceneObjects"):
			var rm := CaseSession.s(o, "room")
			if rm != "":
				check(room_ids.has(rm), "nesnenin odası yok: %s (%s)" % [o.id, rm])
				check(room_ids[rm].place == CaseSession.s(o, "place"), "oda başka yerin: " + o.id)
		city.free())

	run("Telefonla sorguya çağırma: bir saat sonra sorgu odasında, serbest bırakınca geri döner", func():
		var s := session()
		s.inspect(obj(s, "anahtarlik"))
		s.ask_topic("emre", "anahtar", CaseSession.Approach.GENTLE)
		s.present_evidence("emre", "ifade_emre_anahtar", "kanit_anahtarlik")
		check(not s.can_summon("burak"), "numarası olmayan çağrılamaz")
		s.request_number("leyla", "burak", true)
		check(s.can_summon("burak"), "numarası olan çağrılabilir")
		check(not s.can_summon("leyla"), "ekip çağrılmaz")
		var t0 := s.hours
		var r := s.summon("burak")
		check(r.success and s.is_summoned("burak") and not s.summon_arrived("burak"), "çağrıldı, yolda")
		check(r.has_speaker(CaseSession.PLAYER_SPEAKER), "başkomiser çağırır")
		check(not s.can_summon("burak"), "iki kez çağrılmaz")
		s.rest()
		check(s.summon_arrived("burak") and s.hours >= t0 + CaseSession.SUMMON_HOURS, "bir saat içinde geldi")
		s.release("burak")
		check(not s.is_summoned("burak") and s.can_summon("burak"), "serbest bırakıldı"))

	run("Bütün konuşmalar dosyada: kim, ne soruldu, ne cevap verdi", func():
		var s := session()
		s.ask_topic("emre", "anahtar", CaseSession.Approach.GENTLE)
		s.ask_topic("selim", "gece", CaseSession.Approach.GENTLE)
		var em := s.transcript_of("emre")
		check(em.size() == 1, "Emre ile bir konuşma: %d" % em.size())
		if em.size() == 1:
			check(em[0].title != "" and not (em[0].lines as Array).is_empty(), "konu başlığı ve satırlar")
			check(String(em[0].clock).begins_with("1. gün"), "saat yazılı")
		check(s.transcript_people() == ["emre", "selim"], "kişiler sırayla")
		s.inspect(obj(s, "anahtarlik"))
		s.present_evidence("emre", "ifade_emre_anahtar", "kanit_anahtarlik")
		check(s.transcript_of("emre").size() == 2, "kanıt gösterme de dökümde")
		s.request_number("leyla", "burak", true)
		check(s.transcript_of("leyla").size() == 1, "numara isteme de dökümde"))

	run("Savcı: konuşulur ama baskı uygulanamaz, sorguya çağrılamaz", func():
		var s := session()
		var r := s.ask_topic("savci", "cagirma")
		check(r.success and not r.lines.is_empty(), "savcı konuşur")
		check(not s.can_summon("savci"), "savcı çağrılmaz")
		check(s.badge == CaseSession.BADGE_START, "rozet değişmedi"))

	run("Saat ve süre gösterimi", func():
		var s := session()
		check(s.clock_text() == "1. gün 06.30", s.clock_text())
		check(CaseSession.fmt_hours(2.5) == "2,5" and CaseSession.fmt_hours(3.0) == "3", "süre biçimi"))

	run("Bütün betikler derleniyor ve ana sahne yükleniyor", func():
		for dir in ["res://scripts/core", "res://scripts/game"]:
			for f in DirAccess.get_files_at(dir):
				if f.ends_with(".gd"):
					var sc := load(dir + "/" + f) as Script
					check(sc != null and sc.can_instantiate(), "betik derlenemedi: " + f)
		var scene := load("res://scenes/main.tscn") as PackedScene
		check(scene != null, "ana sahne yüklenemedi")
		if scene:
			var inst := scene.instantiate()
			check(inst != null, "ana sahne örneklenemedi")
			if inst:
				inst.free())

	run("Şehir: harita düzgün, yerler çakışmıyor, trafik turları yolda kalıyor", func():
		var city := City.new()
		city.load_layout()
		for row in city.grid:
			check(String(row).length() == city.width, "satır genişliği farklı: " + String(row))
		var used := {}
		for id in city.places:
			var p: Dictionary = city.places[id]
			var sz: Array = p.get("size", [1, 1])
			for x in sz[0]:
				for z in sz[1]:
					var t := Vector2i(p.tile[0] + x, p.tile[1] + z)
					check(city.cell(t.x, t.y) == "P", "yer karosu P değil: %s %s" % [id, t])
					check(not used.has(t), "iki yer aynı karoda: %s, %s" % [id, used.get(t, "")])
					used[t] = id
		var amb := Ambient.new()
		amb.game = {"city": city}
		var loops: Array = amb._turlar()
		check(loops.size() >= Ambient.TRAFIK.size(), "trafik için yeterli tur yok: %d" % loops.size())
		amb.free()
		city.free())

	run("Arabalar: modeller var, plakalar uydurma il koduyla", func():
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/araba/arabalar.json"))
		var names := ["polis", "kamyonet"]
		for t in City.ARABALAR + Ambient.TRAFIK:
			if not t[0] in names:
				names.append(t[0])
		for n in names:
			check(info.has(n) and ResourceLoader.exists("res://assets/araba/%s.glb" % n), "araba modeli yok: " + n)
		for i in 200:
			check(City.plaka(i).begins_with("82 "), "plaka gerçek bir il koduyla başlıyor: " + City.plaka(i))
		for o in CaseSession.arr(load_case(), "sceneObjects"):
			if CaseSession.s(o, "plate") != "":
				check(CaseSession.s(o, "plate").begins_with("82 "), "vaka arabasının plakası: " + o.id))

	run("Deliller: incelenen her nesnenin gerçek bir modeli var", func():
		for o in CaseSession.arr(load_case(), "sceneObjects"):
			if CaseSession.s(o, "characterId") != "":
				continue
			var m := CaseSession.s(o, "model")
			check(m != "", "nesne düz kutu olarak çizilir: " + o.id)
			if m.begins_with("delil/"):
				var n := Deliller.yap(m.get_slice("/", 1))
				check(n.get_child_count() > 0, "delil modeli boş: " + m)
				n.free())

	run("Arayüz: yazı tipleri Türkçe karakterleri, simgeler dosyalarını içeriyor", func():
		for f in ["metin", "metin_kalin", "baslik", "baslik_kalin"]:
			var font := Tema.font(f)
			for ch in "çğıöşüÇĞİÖŞÜâ•–…":
				check(font != null and font.has_char(ch.unicode_at(0)), "%s yazı tipinde yok: %s" % [f, ch])
		var re := RegEx.create_from_string("\\.svg$")
		var icons := 0
		for f in DirAccess.get_files_at("res://assets/arayuz"):
			icons += 1 if re.search(f) else 0
		check(icons >= 30, "simge sayısı: %d" % icons)
		for k in Tema.TURLER:
			check(Tema.simge(Tema.TURLER[k][1]) != null, "kart simgesi yok: " + k))

	print("TÜM TESTLER GEÇTİ" if failures == 0 else "%d HATA" % failures)
	quit(0 if failures == 0 else 1)
