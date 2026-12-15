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
        public const string SharpEye = "gozlem";
        public const string Intuition = "sezgi";
        public const string Leader = "liderlik";
        public const string Authority = "otorite";

        public const int PlayerTraitCount = 2;

        public static readonly TraitInfo[] PlayerTraits =
        {
            new TraitInfo(Interrogator, "Konuşturma",
                "Güven daha hızlı artar, saklanan bilgi daha kolay açılır, korkak tanıklar daha çabuk konuşur."),
            new TraitInfo(Authority, "Otorite",
                "Sert tavırda karşınızdaki daha geç kapanır; korkaklar bile kopmaz."),
            new TraitInfo(SharpEye, "Gözlem",
                "Olay yerinde gizli ayrıntıları gösteren işaretler belirir; başkalarının göremediği izleri bulursunuz."),
            new TraitInfo(Intuition, "Sezgi",
                "Yalan olabilecek ifadelerin yanında küçük bir şüphe işareti çıkar."),
            new TraitInfo(Leader, "Liderlik",
                "Komiserleriniz görevleri daha hızlı bitirir."),
        };

        // ---- Komiserlerin kişilikleri ----
        public const string Harsh = "sert";
        public const string Careful = "dikkatli";
        public const string Persuasive = "ikna_edici";
        public const string Analytic = "analitik";

        // ---- Komiserlerin uzmanlıkları (kayıt görevlerinin gerektirdiği beceri) ----
        public const string SkillTech = "teknik";   // kamera, telefon, plaka
        public const string SkillField = "saha";    // tanık bulma, belediye, mahalle
        public const string SkillForensic = "adli"; // otopsi, laboratuvar

        // ---- Sorgulanan kişilerin kişilikleri ----
        public const string Coward = "korkak";
        public const string Brave = "cesur";
        public const string Cunning = "kurnaz";
        public const string Arrogant = "kibirli";
        public const string Angry = "sinirli";
        public const string Calm = "sogukkanli";

        static readonly Dictionary<string, string> names = new Dictionary<string, string>
        {
            { Harsh, "Sert" }, { Careful, "Dikkatli" }, { Persuasive, "İkna edici" }, { Analytic, "Analitik" },
            { SkillTech, "Teknik takip" }, { SkillField, "Saha ve tanık" }, { SkillForensic, "Adli tıp ve laboratuvar" },
            { Coward, "Korkak" }, { Brave, "Cesur" }, { Cunning, "Kurnaz" }, { Arrogant, "Kibirli" }, { Angry, "Sinirli" }, { Calm, "Soğukkanlı" },
        };

        public static string Name(string id)
        {
            foreach (var t in PlayerTraits) if (t.Id == id) return t.Name;
            return names.TryGetValue(id ?? "", out var n) ? n : id;
        }
    }
}
