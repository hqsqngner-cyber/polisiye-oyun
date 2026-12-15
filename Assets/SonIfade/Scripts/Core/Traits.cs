using System.Collections.Generic;

namespace SonIfade.Core
{
    public class TraitInfo
    {
        public readonly string Id;
        public readonly string Name;
        public readonly string Description;
        public TraitInfo(string id, string name, string description) { Id = id; Name = name; Description = description; }
    }

    /// <summary>
    /// Kişilik ve yetenek özellikleri. Vakadan bağımsızdır; bütün bölümlerde aynı kurallar geçerlidir.
    /// </summary>
    public static class Traits
    {
        // ---- Başkomiserin (oyuncunun) seçebileceği özellikler ----
        public const string Interrogator = "konusturma";
        public const string SharpEye = "keskin_goz";
        public const string Leader = "lider";
        public const string Authority = "otorite";

        public const int PlayerTraitCount = 2;

        public static readonly TraitInfo[] PlayerTraits =
        {
            new TraitInfo(Interrogator, "Konuşturma ustası",
                "Anlayışlı yaklaşım daha çok güven kazandırır; insanlar size daha kolay açılır."),
            new TraitInfo(SharpEye, "Keskin göz",
                "Olay yerinde incelenmemiş ayrıntılar işaretlenir; başkalarının kaçırdığı izleri görürsünüz."),
            new TraitInfo(Leader, "Lider",
                "Ekibiniz verdiğiniz görevleri daha hızlı bitirir."),
            new TraitInfo(Authority, "Otorite",
                "Sert yaklaştığınızda karşınızdaki daha az gerilir; sorgu kolay kopmaz."),
        };

        // ---- Komiserlerin kişilikleri ----
        public const string Harsh = "sert";
        public const string Careful = "dikkatli";
        public const string Patient = "sabirli";
        public const string Analytic = "analitik";

        // ---- Komiserlerin uzmanlıkları (kayıt görevlerinin gerektirdiği beceri) ----
        public const string SkillTech = "teknik";   // kamera, telefon, plaka
        public const string SkillField = "saha";    // tanık bulma, belediye, mahalle
        public const string SkillForensic = "adli"; // otopsi, laboratuvar

        // ---- Sorgulanan kişilerin kişilikleri ----
        public const string Coward = "korkak";
        public const string Brave = "cesur";
        public const string Arrogant = "kibirli";
        public const string Calm = "sakin";
        public const string Angry = "ofkeli";

        static readonly Dictionary<string, string> names = new Dictionary<string, string>
        {
            { Harsh, "Sert" }, { Careful, "Dikkatli" }, { Patient, "Sabırlı" }, { Analytic, "Analitik" },
            { SkillTech, "Teknik takip" }, { SkillField, "Saha ve tanık" }, { SkillForensic, "Adli tıp ve laboratuvar" },
            { Coward, "Korkak" }, { Brave, "Cesur" }, { Arrogant, "Kibirli" }, { Calm, "Sakin" }, { Angry, "Öfkeli" },
        };

        public static string Name(string id)
        {
            foreach (var t in PlayerTraits) if (t.Id == id) return t.Name;
            return names.TryGetValue(id ?? "", out var n) ? n : id;
        }
    }
}
