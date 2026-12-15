using System;

namespace SonIfade.Core
{
    // Vaka verisi. Bölümler kodla değil, Resources/Vakalar altındaki JSON dosyalarıyla yazılır.
    // Alanlar Unity JsonUtility ile uyumlu olsun diye public alan (field) ve dizi olarak tutulur.

    [Serializable]
    public class CaseData
    {
        public string id;
        public string title;
        public string subtitle;
        /// <summary>Oyun saatinin başladığı an, gün içindeki saat olarak (6.5 = 06.30).</summary>
        public float startHour;
        /// <summary>Brifingi veren ekip üyesinin kimliği.</summary>
        public string briefingSpeakerId;
        public string[] briefing;
        /// <summary>Çözüm için şart olmayan, değerlendirmede "gizli ayrıntı" sayılan kartlar.</summary>
        public string[] secretCards;
        public CardDef[] cards;
        public CharacterDef[] characters;
        public SceneObjectDef[] sceneObjects;
        public RecordDef[] records;
        public ContradictionDef[] contradictions;
        public HintDef[] hints;
        public ConfrontationDef confrontation;
        public string[] epilogue;
    }

    public static class CardKind
    {
        public const string Evidence = "Kanit";
        public const string Statement = "Ifade";
        public const string Record = "Kayit";
        public const string Person = "Kisi";
        public const string Deduction = "Cikarim";

        public static string DisplayName(string kind)
        {
            switch (kind)
            {
                case Evidence: return "Kanıt";
                case Statement: return "İfade";
                case Record: return "Kayıt";
                case Person: return "Kişi";
                case Deduction: return "Çıkarım";
                default: return kind;
            }
        }
    }

    [Serializable]
    public class CardDef
    {
        public string id;
        /// <summary>CardKind sabitlerinden biri.</summary>
        public string kind;
        public string title;
        public string description;
        /// <summary>İfade kartlarında ifadeyi veren karakter.</summary>
        public string ownerId;
    }

    [Serializable]
    public class CharacterDef
    {
        public string id;
        public string name;
        public string role;
        /// <summary>true ise oyuncunun ekibindendir (komiser). Her zaman konuşulabilir, güven/gerginlik yoktur.</summary>
        public bool isTeam;
        /// <summary>Yüzleşmede "Kim?" sorusunda seçilebilir mi?</summary>
        public bool isSuspect;
        public int startTrust;
        public int startTension;
        /// <summary>Gerginlik bu değere ulaşınca karakter bir süre konuşmayı keser.</summary>
        public int tensionLimit;
        public string closedLine;
        public string greeting;
        public string color;
        /// <summary>Kişilik özellikleri (Traits sabitleri). Sorgulananlarda: korkak, cesur, kurnaz, kibirli, sinirli, sogukkanli.
        /// Komiserlerde: sert, dikkatli, ikna_edici, analitik.</summary>
        public string[] traits;
        /// <summary>Yalnızca komiserler: uzmanlık alanları (teknik, saha, adli).</summary>
        public string[] skills;
        /// <summary>Komiser, uzmanlığı olmayan bir görevi bitirince söyler.</summary>
        public string offSkillLine;
        /// <summary>Sert komiser korkak bir tanığı getirince söyler.</summary>
        public string scaredWitnessLine;
        /// <summary>Fiziksel baskı uygulanınca karakterin söyledikleri. Kartlar "zorla alınmış" sayılır.</summary>
        public ResponseDef force;
        public TopicDef[] topics;
    }

    [Serializable]
    public class TopicDef
    {
        public string id;
        public string title;
        /// <summary>Konunun açılması için dosyada bulunması gereken kartlar.</summary>
        public string[] requiresCards;
        /// <summary>Bu kartlardan biri dosyadaysa konu gizlenir.</summary>
        public string[] hiddenIfCards;
        public float hours;
        /// <summary>true ise yanıt, ekip üyesinin sıradaki ipucudur (HintDef listesi).</summary>
        public bool isHint;
        /// <summary>Tavır seçimi olmayan konunun yanıtı.</summary>
        public ResponseDef reply;
        /// <summary>Doluysa oyuncu tavır seçer: Anlayışlı / Sert.</summary>
        public ResponseDef gentle;
        public ResponseDef harsh;
    }

    [Serializable]
    public class ResponseDef
    {
        public string[] lines;
        public string[] givesCards;
        public string[] removesCards;
        public int trustDelta;
        public int tensionDelta;
        /// <summary>Bu güvenin altındaysa failLines söylenir ve kart verilmez.</summary>
        public int minTrust;
        public string[] failLines;

        public bool HasContent => lines != null && lines.Length > 0;
    }

    [Serializable]
    public class SceneObjectDef
    {
        public string id;
        public string label;
        /// <summary>kup, silindir, kure, kapsul</summary>
        public string shape;
        public float[] position;
        public float[] scale;
        public float rotationY;
        public string color;
        /// <summary>Doluysa dokununca bu karakterle konuşma açılır.</summary>
        public string characterId;
        /// <summary>Dokununca oyuncuya söylenen inceleme metni.</summary>
        public string[] inspectLines;
        public string[] givesCards;
        /// <summary>Nesne yalnızca bu kartlar dosyadaysa görünür (ör. sonradan bulunan tanık).</summary>
        public string[] requiresCards;
        /// <summary>true ise yalnızca dekor; dokunulamaz.</summary>
        public bool decor;
        /// <summary>Doluysa nesne yalnızca başkomiserde bu özellik varsa görünür (ör. gozlem).</summary>
        public string requiresTrait;
    }

    [Serializable]
    public class RecordDef
    {
        public string id;
        public string title;
        public string description;
        /// <summary>Görevin gerektirdiği uzmanlık (teknik, saha, adli). Uzman olmayan komiser daha yavaştır ve ayrıntı kaçırır.</summary>
        public string skill;
        public string[] requiresCards;
        public float hours;
        /// <summary>Görevi yapan komiserin söyledikleri.</summary>
        public string[] lines;
        public string[] givesCards;
        /// <summary>Yalnızca uzman komiserin fark ettiği ek ayrıntı.</summary>
        public string[] bonusLines;
        public string[] bonusCards;
        /// <summary>Görev bir tanığı getiriyorsa tanığın kimliği (sert komiser korkak tanığı ürkütür).</summary>
        public string witnessId;
    }

    [Serializable]
    public class ContradictionDef
    {
        public string id;
        public string characterId;
        public string statementCardId;
        public string evidenceCardId;
        /// <summary>Doğru eşleşme ama destekleyen kartlar eksikse incompleteLines söylenir, ceza yoktur.</summary>
        public string[] requiresCards;
        public string[] incompleteLines;
        public ResponseDef response;
    }

    [Serializable]
    public class HintDef
    {
        public string speakerId;
        /// <summary>Dosyada bu kart yoksa ipucu geçerlidir.</summary>
        public string ifMissingCard;
        public string[] requiresCards;
        public string text;
    }

    [Serializable]
    public class ConfrontationDef
    {
        public string suspectId;
        public string[] requiresCards;
        public string introLine;
        public int maxMistakes;
        public float failHours;
        public string wrongSuspectLine;
        public string failLine;
        public ConfrontationStepDef[] steps;
    }

    [Serializable]
    public class ConfrontationStepDef
    {
        public string question;
        public string objection;
        public string[] acceptedCards;
        public string successLine;
        public string wrongLine;
    }
}
