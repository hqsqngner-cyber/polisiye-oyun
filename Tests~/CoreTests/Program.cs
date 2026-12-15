using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using SonIfade.Core;

// Basit test çalıştırıcı: dotnet run --project "Tests~/CoreTests"
static class Program
{
    static int failures;

    static void Check(bool cond, string msg)
    {
        if (!cond) { failures++; Console.WriteLine("  HATA: " + msg); }
    }

    static CaseData Load(string file)
    {
        var opts = new JsonSerializerOptions { IncludeFields = true };
        return JsonSerializer.Deserialize<CaseData>(File.ReadAllText(file), opts);
    }

    static SceneObjectDef Obj(CaseSession s, string id) => s.Data.sceneObjects.First(o => o.id == id);

    static void Run(string name, Action test)
    {
        Console.WriteLine("- " + name);
        try { test(); }
        catch (Exception e) { failures++; Console.WriteLine("  İSTİSNA: " + e); }
    }

    static int Main()
    {
        var dir = Path.Combine(AppContext.BaseDirectory, "Vakalar");
        var files = Directory.GetFiles(dir, "*.json");
        Check(files.Length > 0, "vaka dosyası bulunamadı");

        foreach (var f in files)
            Run("Veri tutarlılığı: " + Path.GetFileName(f), () =>
            {
                var errors = CaseSession.Validate(Load(f));
                foreach (var e in errors) Console.WriteLine("  " + e);
                Check(errors.Count == 0, "vaka verisinde " + errors.Count + " hata");
            });

        var path = Path.Combine(dir, "bolum1_kapanis_saati.json");

        // Görevi verir ve sonucu gelene kadar bekler.
        void Task(CaseSession s, string rec, string member)
        {
            Check(s.AssignTask(rec, member).Success, "görev verilemedi: " + rec);
            s.WaitForNextTask();
            s.TakeFinishedTasks();
        }

        Run("Bölüm 1 baştan sona çözülebiliyor", () =>
        {
            var s = new CaseSession(Load(path), new[] { Traits.Interrogator, Traits.Leader });
            foreach (var id in new[] { "kasa", "ayak_izi", "sozlesme", "telefon", "kurek", "anahtarlik", "eczane_kamerasi", "selim", "hulya", "emre" })
                s.Inspect(Obj(s, id));
            Check(s.HasCard("kanit_kasa") && s.HasCard("kisi_selim"), "inceleme kart vermedi");
            Check(!s.IsVisible(Obj(s, "riza")), "Rıza baştan görünmemeli");
            Check(!s.IsVisible(Obj(s, "kapi_kolu")), "kapı kolu gözlem olmadan görünmemeli");
            Check(!s.CanStartConfrontation, "yüzleşme erken açıldı");

            s.AskTopic("emre", "anahtar", Approach.Gentle);
            Check(s.PresentEvidence("emre", "ifade_emre_anahtar", "kanit_anahtarlik").Success, "Emre çelişkisi");
            Check(!s.HasCard("ifade_emre_anahtar") && s.HasCard("ifade_emre_burak"), "Emre ifadesi değişmedi");

            s.AskTopic("selim", "gece");
            Check(s.PresentEvidence("selim", "ifade_selim_ev", "kanit_telefon").Success, "Selim telefon çelişkisi");

            // Kamera: uzman Aylin, otopsi: uzman Selin, aynı anda
            Check(s.AssignTask("kamera", "leyla").Success, "kamera görevi");
            Check(s.AssignTask("otopsi", "selin").Success, "otopsi görevi");
            Check(s.IsBusy("leyla") && s.IsBusy("selin"), "komiserler meşgul olmalı");
            s.WaitForNextTask();
            var done = s.TakeFinishedTasks();
            Check(s.HasCard("kayit_kamera") && s.HasCard("kayit_kamera_net"), "uzman kamera kaydı ve netleştirme gelmedi");
            Check(done.Lines.Count > 0 && !s.IsBusy("leyla") && s.IsBusy("selin"), "görev bitişi sırası");

            Task(s, "plaka", "leyla");
            Check(s.HasCard("kayit_plaka"), "plaka gelmedi");
            s.WaitForNextTask(); s.TakeFinishedTasks();
            Check(s.HasCard("kayit_otopsi") && s.HasCard("kanit_boya"), "otopsi ve uzman ayrıntısı gelmedi");

            Check(s.PresentEvidence("selim", "ifade_selim_evden", "kayit_plaka").Success, "plaka çelişkisi");
            Check(s.PresentEvidence("selim", "ifade_selim_girmedim", "kanit_boya").Success, "boya çelişkisi");
            Check(s.CanStartConfrontation, "yüzleşme açılmadı");

            s.AskTopic("selim", "ortaklik");
            Check(s.PresentEvidence("selim", "ifade_selim_ortaklik", "kanit_sozlesme").Success, "motiv çelişkisi");

            s.StartConfrontation();
            Check(!s.Accuse("emre").Success && s.Badge == 50, "yanlış şüpheli rozet düşürmeli");
            Check(s.Accuse("selim").Success, "doğru şüpheli");
            Check(!s.PresentInConfrontation("kanit_kasa").Success, "yanlış kart kabul edildi");
            Check(s.PresentInConfrontation("kayit_otopsi").Success, "nasıl");
            Check(s.PresentInConfrontation("kayit_plaka").Success, "fırsat");
            Check(s.PresentInConfrontation("cikarim_motiv").Success, "neden");
            Check(s.Phase == ConfrontationPhase.Solved, "vaka çözülmedi");
            Check(s.Stars() == 2, "yıldız beklenen 2, gelen " + s.Stars());
            Check(s.Badge == 50 + 2 * CaseSession.BadgePerStar, "yıldızlar rozeti artırmalı: " + s.Badge);
            Console.WriteLine("  Saat: " + s.ClockText() + ", rozet: " + s.Badge + ", yıldız: " + s.Stars() + ", gizli: " + s.SecretsFound());
        });

        Run("Gizli tanık yolu: Hülya -> görevli komiser -> Rıza", () =>
        {
            var s = new CaseSession(Load(path));
            s.AskTopic("hulya", "sokak");
            Check(s.AvailableRecords().Any(r => r.id == "vardiya"), "vardiya görevi açılmadı");
            var pk = s.Preview(s.GetRecord("vardiya"), s.GetCharacter("murat"));
            var pm = s.Preview(s.GetRecord("vardiya"), s.GetCharacter("baris"));
            Check(pk.Hours < pm.Hours && pk.ScaresWitness && !pm.ScaresWitness, "sert komiser hızlı ama tanığı ürkütmeli");
            var b = new CaseSession(Load(path));
            b.AskTopic("hulya", "sokak");
            Task(b, "vardiya", "baris");
            Check(b.GetState("riza").Trust == 4, "ikna edici komiser tanığı yumuşatmalı");
            Task(s, "vardiya", "murat");
            Check(s.IsVisible(Obj(s, "riza")), "Rıza bulunmadı");
            Check(s.GetState("riza").Trust == 1, "Rıza ürkmüş olmalı");
            var r1 = s.AskTopic("riza", "gece", Approach.Gentle);
            Check(!r1.Success, "ürkmüş tanık hemen konuşmamalı");
            s.AskTopic("riza", "cay");
            s.AskTopic("riza", "gece", Approach.Gentle);
            Check(s.HasCard("ifade_riza_kamyonet"), "çaydan sonra konuşmalı");
            s.AskTopic("hulya", "selim");
            s.Inspect(Obj(s, "telefon"));
            s.AskTopic("selim", "gece");
            s.PresentEvidence("selim", "ifade_selim_ev", "kanit_telefon");
            Check(s.PresentEvidence("selim", "ifade_selim_evden", "ifade_riza_kamyonet").Success, "tanıkla çelişki");
            Check(s.CanStartConfrontation, "yüzleşme açılmadı");
        });

        Run("Meşgul komisere görev verilemez; uzman olmayan yavaş ve ayrıntı kaçırır", () =>
        {
            var s = new CaseSession(Load(path));
            s.Inspect(Obj(s, "eczane_kamerasi"));
            Check(s.AssignTask("otopsi", "baris").Success, "otopsi görevi");
            Check(!s.AssignTask("kamera", "baris").Success, "meşgul komiser görev almamalı");
            Check(s.BusyHoursLeft("baris") == 10f, "uzman olmayan iki kat sürmeli: " + s.BusyHoursLeft("baris"));
            s.WaitForNextTask(); s.TakeFinishedTasks();
            Check(s.HasCard("kayit_otopsi") && !s.HasCard("kanit_boya"), "uzman olmayan ayrıntıyı kaçırmalı");
            Check(s.AssignTask("kamera", "baris").Success, "boşalınca görev almalı");
        });

        Run("Fiziksel baskı: rozet, şikâyet ve geçersiz ifade", () =>
        {
            var s = new CaseSession(Load(path));
            s.UseForce("selim"); // kibirli: konuşmaz, hemen şikâyet eder
            Check(s.Badge == 60 - CaseSession.ForcePenalty - CaseSession.ComplaintPenalty, "kibirli şikâyet etmeli: " + s.Badge);
            Check(!s.CanTalk("selim", out _), "baskıdan sonra kapanmalı");

            s.AskTopic("hulya", "sokak");
            Task(s, "vardiya", "baris");
            var r = s.UseForce("riza"); // korkak: konuşur ama ifade zorla alınmış
            Check(r.Success && s.HasCard("ifade_riza_kamyonet") && s.IsCoerced("ifade_riza_kamyonet"), "korkak konuşmalı, ifade zorla alınmış sayılmalı");
            Check(s.Badge == 60 - 2 * CaseSession.ForcePenalty - CaseSession.ComplaintPenalty, "korkak hemen şikâyet etmemeli");
            Check(s.ForceUsed == 2, "baskı sayısı");
        });

        Run("Zorla alınan ifade yüzleşmede geçmez, korkak sonradan şikâyet eder", () =>
        {
            var s = new CaseSession(Load(path));
            foreach (var id in new[] { "telefon", "kurek", "sozlesme" }) s.Inspect(Obj(s, id));
            s.AskTopic("hulya", "sokak");
            s.AskTopic("hulya", "selim");
            Task(s, "vardiya", "baris");
            s.UseForce("riza");
            s.WaitForNextTask(); s.WaitForNextTask(); s.WaitForNextTask(); s.WaitForNextTask(); // Selim'in kapanması değil, saat ilerlesin
            s.AskTopic("selim", "gece");
            s.PresentEvidence("selim", "ifade_selim_ev", "kanit_telefon");
            s.PresentEvidence("selim", "ifade_selim_evden", "ifade_riza_kamyonet");
            Check(s.CanStartConfrontation, "yüzleşme açılmalı");
            s.StartConfrontation();
            s.Accuse("selim");
            s.PresentInConfrontation("kanit_kurek");
            int before = s.ConfrontationMistakes;
            Check(!s.PresentInConfrontation("ifade_riza_kamyonet").Success && s.ConfrontationMistakes == before + 1, "zorla alınmış ifade reddedilmeli");
            Check(s.PresentInConfrontation("cikarim_selim_orada").Success, "fırsat");
            int badgeBefore = s.Badge;
            var end = s.PresentInConfrontation("kanit_sozlesme");
            Check(s.Phase == ConfrontationPhase.Solved, "çözülmeli");
            Check(s.Badge == badgeBefore - CaseSession.ComplaintPenalty + s.FinalStars * CaseSession.BadgePerStar && end.Lines.Any(l => l.Speaker == CaseSession.ProsecutorSpeaker), "korkak vaka sonunda şikâyet etmeli");
        });

        Run("Başkomiser özellikleri etkiler", () =>
        {
            var plain = new CaseSession(Load(path));
            var talker = new CaseSession(Load(path), new[] { Traits.Interrogator });
            plain.AskTopic("hulya", "nuri");
            talker.AskTopic("hulya", "nuri");
            Check(talker.GetState("hulya").Trust == plain.GetState("hulya").Trust + 1, "konuşturma ustası daha çok güven kazanmalı");

            var sharp = new CaseSession(Load(path), new[] { Traits.SharpEye });
            Check(sharp.IsVisible(Obj(sharp, "kapi_kolu")) && sharp.ShowsEvidenceMarkers, "gözlem gizli izi görmeli");

            var intu = new CaseSession(Load(path), new[] { Traits.Intuition });
            Check(intu.LooksSuspicious("ifade_selim_ev") && !intu.LooksSuspicious("ifade_hulya_temizlik") && !plain.LooksSuspicious("ifade_selim_ev"), "sezgi yalanı işaretlemeli");

            var leader = new CaseSession(Load(path), new[] { Traits.Leader });
            Check(leader.Preview(leader.GetRecord("otopsi"), leader.GetCharacter("selin")).Hours <
                  plain.Preview(plain.GetRecord("otopsi"), plain.GetCharacter("selin")).Hours, "lider görevleri hızlandırmalı");

            var auth = new CaseSession(Load(path), new[] { Traits.Authority });
            plain.AskTopic("emre", "anahtar", Approach.Harsh);
            auth.AskTopic("emre", "anahtar", Approach.Harsh);
            Check(plain.CanTalk("emre", out _) == false && auth.CanTalk("emre", out _), "otorite sert sorguda kopmamalı");
        });

        Run("Yanlış kanıt cezası ve mola", () =>
        {
            var s = new CaseSession(Load(path));
            s.Inspect(Obj(s, "kasa"));
            s.AskTopic("hulya", "sokak");
            var t0 = s.Hours;
            var r = s.PresentEvidence("hulya", "ifade_hulya_temizlik", "kanit_kasa");
            Check(!r.Success && s.WrongPresentations == 1 && s.Hours > t0, "ceza uygulanmadı");
            Check(s.GetState("hulya").Trust == 3, "güven düşmedi");
        });

        Run("Ekip ipuçları duruma göre değişir", () =>
        {
            var s = new CaseSession(Load(path));
            var h1 = s.NextHint("leyla");
            Check(h1.Contains("kasa"), "ilk ipucu kasa olmalı: " + h1);
            s.Inspect(Obj(s, "kasa"));
            Check(s.NextHint("leyla") != h1, "ipucu değişmedi");
            Check(s.NextHint("selin").Contains("tops"), "Selin otopsiyi önermeli");
            s.AskTopic("baris", "fikir");
            Check(s.HintsUsed == 1, "ipucu sayılmadı");
        });

        Run("Hülya sert tavırdan sonra güven kazanılarak açılır", () =>
        {
            var s = new CaseSession(Load(path));
            s.AskTopic("hulya", "kira", Approach.Harsh);
            Check(s.GetState("hulya").Trust == 2, "güven 2 olmalı");
            var r = s.AskTopic("hulya", "selim");
            Check(!r.Success && !s.HasCard("ifade_hulya_kamyonet"), "düşük güvende bilgi vermemeli");
            s.AskTopic("hulya", "nuri");
            s.AskTopic("hulya", "selim");
            Check(s.HasCard("ifade_hulya_kamyonet"), "güven artınca açılmalı");
        });

        Run("Saat gösterimi", () =>
        {
            var s = new CaseSession(Load(path));
            Check(s.ClockText() == "1. gün 06.30", s.ClockText());
        });

        Console.WriteLine(failures == 0 ? "TÜM TESTLER GEÇTİ" : failures + " HATA");
        return failures == 0 ? 0 : 1;
    }
}
