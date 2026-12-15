using System;
using System.Collections.Generic;
using System.Linq;

namespace SonIfade.Core
{
    public enum Approach { Normal, Gentle, Harsh }

    public struct Line
    {
        public string Speaker;
        public string Text;
        public Line(string speaker, string text) { Speaker = speaker; Text = text; }
    }

    /// <summary>Bir eylemin sonucu: söylenen satırlar ve dosyaya eklenen kartlar.</summary>
    public class ActionResult
    {
        public readonly List<Line> Lines = new List<Line>();
        public readonly List<CardDef> NewCards = new List<CardDef>();
        public bool Success;
    }

    public class CharacterState
    {
        public int Trust;
        public int Tension;
        /// <summary>Karakter bu oyun saatine kadar konuşmaz.</summary>
        public float ClosedUntil = -1f;
        /// <summary>Bu karaktere fiziksel baskı uygulandı mı?</summary>
        public bool Beaten;
        /// <summary>Savcılığa şikâyette bulundu mu?</summary>
        public bool Complained;
    }

    /// <summary>Bir görevin, belli bir komisere verilirse nasıl sonuçlanacağı.</summary>
    public struct AssignmentPreview
    {
        public float Hours;
        public bool Expert;
        public bool ScaresWitness;
    }

    public enum ConfrontationPhase { NotStarted, ChooseSuspect, Steps, Solved }

    /// <summary>
    /// Bir vakanın oynanış durumu. Unity'ye bağımlı değildir; Unity dışında test edilebilir.
    /// </summary>
    public class CaseSession
    {
        public const string PlayerSpeaker = "Başkomiser";
        public const string ProsecutorSpeaker = "Savcılık";

        // Sorgu kuralları
        public const float WrongPresentHours = 0.5f;
        public const int WrongPresentTrust = -1;
        public const int WrongPresentTension = 2;
        public const float ClosedHours = 2f;
        public const float ForceClosedHours = 4f;
        public const float RestHours = 1f;

        // Rozet puanı (başkomiserin meslekteki itibarı, 0–100). Oyun 60 ile başlar; vaka sonu yıldızları artırır.
        public const int BadgeStart = 60;
        public const int BadgePerStar = 5;
        public const int ForcePenalty = 15;
        public const int ComplaintPenalty = 20;
        public const int WrongAccusationPenalty = 10;
        public const int ConfrontationFailPenalty = 10;

        // Görev süreleri
        public const float OffSkillTimeFactor = 2f;
        public const float LeaderTimeFactor = 0.75f;
        public const float HarshFieldTimeFactor = 0.5f;
        public const float CarefulTimeFactor = 1.25f;

        public readonly CaseData Data;
        public readonly HashSet<string> PlayerTraits;
        public float Hours { get; private set; }
        public readonly int BadgeAtStart;
        public int Badge { get; private set; }
        /// <summary>Vaka sonu yıldızı (çözülünce sabitlenir).</summary>
        public int FinalStars { get; private set; }
        public int WrongPresentations { get; private set; }
        public int HintsUsed { get; private set; }
        public int ForceUsed { get; private set; }
        public int ConfrontationMistakesTotal { get; private set; }
        public int ConfrontationMistakes { get; private set; }
        public int ConfrontationStep { get; private set; }
        public ConfrontationPhase Phase { get; private set; } = ConfrontationPhase.NotStarted;

        readonly Dictionary<string, CardDef> cardDefs;
        readonly Dictionary<string, CharacterDef> characterDefs;
        readonly Dictionary<string, CharacterState> characterStates = new Dictionary<string, CharacterState>();
        readonly List<string> cards = new List<string>();
        readonly HashSet<string> removedCards = new HashSet<string>();
        readonly HashSet<string> coercedCards = new HashSet<string>();
        readonly HashSet<string> doneTopics = new HashSet<string>();
        readonly HashSet<string> doneRecords = new HashSet<string>();
        readonly HashSet<string> doneContradictions = new HashSet<string>();
        readonly HashSet<string> inspectedObjects = new HashSet<string>();

        public CaseSession(CaseData data, IEnumerable<string> playerTraits = null, int badge = BadgeStart)
        {
            Badge = BadgeAtStart = badge;
            Data = data ?? throw new ArgumentNullException(nameof(data));
            PlayerTraits = new HashSet<string>(playerTraits ?? Enumerable.Empty<string>());
            cardDefs = Arr(data.cards).ToDictionary(c => c.id);
            characterDefs = Arr(data.characters).ToDictionary(c => c.id);
            foreach (var c in Arr(data.characters))
                characterStates[c.id] = new CharacterState { Trust = c.startTrust, Tension = c.startTension };
        }

        static T[] Arr<T>(T[] a) => a ?? Array.Empty<T>();

        public bool PlayerHas(string trait) => PlayerTraits.Contains(trait);
        public static bool HasTrait(CharacterDef c, string trait) => Arr(c.traits).Contains(trait);
        public static bool HasSkill(CharacterDef c, string skill) => Arr(c.skills).Contains(skill);

        // ---------- Kartlar ----------

        public IReadOnlyList<string> CardIds => cards;
        public IEnumerable<CardDef> Cards => cards.Select(GetCard);
        public bool HasCard(string id) => cards.Contains(id);
        public bool HasAll(string[] ids) => Arr(ids).All(HasCard);
        public bool HasAny(string[] ids) => Arr(ids).Any(HasCard);
        /// <summary>Fiziksel baskıyla alınmış kart: savcılık bunu delil saymaz.</summary>
        public bool IsCoerced(string cardId) => coercedCards.Contains(cardId);

        public CardDef GetCard(string id)
        {
            if (!cardDefs.TryGetValue(id, out var c))
                throw new KeyNotFoundException("Vaka verisinde kart yok: " + id);
            return c;
        }

        public CharacterDef GetCharacter(string id)
        {
            if (!characterDefs.TryGetValue(id, out var c))
                throw new KeyNotFoundException("Vaka verisinde karakter yok: " + id);
            return c;
        }

        public CharacterState GetState(string characterId) => characterStates[characterId];

        public string SpeakerName(string characterId) =>
            characterDefs.TryGetValue(characterId ?? "", out var c) ? c.name : PlayerSpeaker;

        void GiveCards(string[] ids, ActionResult result, bool coerced = false)
        {
            foreach (var id in Arr(ids))
            {
                var def = GetCard(id);
                if (cards.Contains(id) || removedCards.Contains(id)) continue;
                cards.Add(id);
                if (coerced) coercedCards.Add(id);
                result.NewCards.Add(def);
            }
        }

        void RemoveCards(string[] ids)
        {
            foreach (var id in Arr(ids))
            {
                cards.Remove(id);
                removedCards.Add(id);
            }
        }

        void AddLines(ActionResult result, string speakerId, string[] lines)
        {
            var name = SpeakerName(speakerId);
            foreach (var l in Arr(lines)) result.Lines.Add(new Line(name, l));
        }

        void PassTime(float h)
        {
            if (h > 0) Hours += h;
            foreach (var t in pending.Where(p => p.DoneAt <= Hours + 0.001f).OrderBy(p => p.DoneAt).ToList())
            {
                pending.Remove(t);
                CompleteTask(t);
            }
        }

        void LoseBadge(int amount) => Badge = Math.Max(0, Badge - amount);

        /// <summary>Gün içindeki saat, "1. gün 06.30" biçiminde.</summary>
        public string ClockText()
        {
            float t = Data.startHour + Hours;
            int day = (int)(t / 24f) + 1;
            float inDay = t % 24f;
            int h = (int)inDay;
            int m = (int)Math.Round((inDay - h) * 60f);
            if (m == 60) { h = (h + 1) % 24; m = 0; }
            return string.Format("{0}. gün {1:00}.{2:00}", day, h, m);
        }

        // ---------- Olay yeri ----------

        public bool IsVisible(SceneObjectDef obj) =>
            HasAll(obj.requiresCards) && (string.IsNullOrEmpty(obj.requiresTrait) || PlayerHas(obj.requiresTrait));

        public bool IsInspected(string objectId) => inspectedObjects.Contains(objectId);

        /// <summary>Gözlem özelliği varsa incelenmemiş ayrıntılar işaretlenir.</summary>
        public bool ShowsEvidenceMarkers => PlayerHas(Traits.SharpEye);

        public ActionResult Inspect(SceneObjectDef obj)
        {
            var r = new ActionResult { Success = true };
            inspectedObjects.Add(obj.id);
            AddLines(r, null, obj.inspectLines);
            GiveCards(obj.givesCards, r);
            return r;
        }

        // ---------- Konuşma ----------

        public bool CanTalk(string characterId, out string reason)
        {
            var def = GetCharacter(characterId);
            var st = GetState(characterId);
            reason = null;
            if (def.isTeam) return true;
            if (st.ClosedUntil > Hours)
            {
                reason = def.closedLine;
                return false;
            }
            return true;
        }

        public IEnumerable<TopicDef> AvailableTopics(string characterId) =>
            Arr(GetCharacter(characterId).topics)
                .Where(t => HasAll(t.requiresCards) && !HasAny(t.hiddenIfCards));

        public bool IsTopicDone(string characterId, string topicId) => doneTopics.Contains(characterId + "/" + topicId);

        public static bool HasApproachChoice(TopicDef t) => t.gentle != null && t.gentle.HasContent;

        public ActionResult AskTopic(string characterId, string topicId, Approach approach = Approach.Normal)
        {
            var ch = GetCharacter(characterId);
            var topic = Arr(ch.topics).FirstOrDefault(t => t.id == topicId)
                        ?? throw new KeyNotFoundException("Konu yok: " + topicId);
            var r = new ActionResult();

            if (!CanTalk(characterId, out var reason))
            {
                r.Lines.Add(new Line(ch.name, reason));
                return r;
            }

            if (topic.isHint)
            {
                PassTime(topic.hours);
                HintsUsed++;
                r.Success = true;
                r.Lines.Add(new Line(ch.name, NextHint(characterId)));
                return r;
            }

            ResponseDef resp;
            if (HasApproachChoice(topic))
                resp = approach == Approach.Harsh ? topic.harsh : topic.gentle;
            else
            {
                resp = topic.reply;
                approach = Approach.Normal;
            }

            PassTime(topic.hours);
            var key = characterId + "/" + topicId;
            ApplyResponse(ch, resp, r, !doneTopics.Contains(key), approach);
            if (r.Success) doneTopics.Add(key);
            return r;
        }

        /// <summary>Güven eşiği; konuşturma ustası bir puan avantajlıdır.</summary>
        int EffectiveMinTrust(ResponseDef resp) =>
            PlayerHas(Traits.Interrogator) && resp.minTrust > 0 && resp.minTrust < 50 ? resp.minTrust - 1 : resp.minTrust;

        void ApplyResponse(CharacterDef ch, ResponseDef resp, ActionResult r, bool firstTime, Approach approach,
            bool coerced = false)
        {
            if (resp == null) return;
            var st = GetState(ch.id);

            if (!ch.isTeam && st.Trust < EffectiveMinTrust(resp))
            {
                AddLines(r, ch.id, resp.failLines);
                ChangeStats(ch, resp.trustDelta < 0 ? resp.trustDelta : 0, resp.tensionDelta, approach, r);
                return;
            }

            r.Success = true;
            AddLines(r, ch.id, resp.lines);
            if (firstTime) ChangeStats(ch, resp.trustDelta, resp.tensionDelta, approach, r);
            RemoveCards(resp.removesCards);
            GiveCards(resp.givesCards, r, coerced);
        }

        /// <summary>Güven ve gerginlik değişimi; kişilik ve başkomiser özellikleri burada etkiler.</summary>
        void ChangeStats(CharacterDef ch, int trustDelta, int tensionDelta, Approach approach, ActionResult r)
        {
            if (ch.isTeam) return;

            if (approach != Approach.Harsh && trustDelta > 0)
            {
                if (approach == Approach.Gentle && (HasTrait(ch, Traits.Arrogant) || HasTrait(ch, Traits.Cunning) || HasTrait(ch, Traits.Calm)))
                    trustDelta = 0; // kibirli, kurnaz, soğukkanlı: yumuşaklık işlemez
                else if (PlayerHas(Traits.Interrogator)) trustDelta += 1;
            }
            if (approach == Approach.Harsh && tensionDelta > 0)
            {
                if (PlayerHas(Traits.Authority)) tensionDelta = Math.Max(0, tensionDelta - 1); // otorite: korkağı da ürkütmez
                else if (HasTrait(ch, Traits.Coward)) tensionDelta *= 2; // korkak: sertlikte çabuk kapanır
                if (HasTrait(ch, Traits.Brave) || HasTrait(ch, Traits.Angry)) tensionDelta += 1; // cesur kapanır, sinirli patlar
            }
            if (HasTrait(ch, Traits.Calm) && tensionDelta > 0) tensionDelta = (tensionDelta + 1) / 2; // soğukkanlı

            var st = GetState(ch.id);
            st.Trust = Clamp(st.Trust + trustDelta, 0, 10);
            st.Tension = Clamp(st.Tension + tensionDelta, 0, 10);
            if (ch.tensionLimit > 0 && st.Tension >= ch.tensionLimit) Close(ch, ClosedHours, r);
        }

        void Close(CharacterDef ch, float hours, ActionResult r)
        {
            var st = GetState(ch.id);
            st.ClosedUntil = Hours + hours;
            st.Tension = Math.Max(0, ch.tensionLimit - 3);
            if (!string.IsNullOrEmpty(ch.closedLine)) r.Lines.Add(new Line(ch.name, ch.closedLine));
        }

        static int Clamp(int v, int min, int max) => v < min ? min : v > max ? max : v;

        /// <summary>Karakterin dosyadaki ifade kartları (çelişki yakalamak için seçilebilir).</summary>
        public IEnumerable<CardDef> StatementsOf(string characterId) =>
            Cards.Where(c => c.kind == CardKind.Statement && c.ownerId == characterId);

        /// <summary>Bir ifadeye karşı dosyadan bir kart gösterir.</summary>
        public ActionResult PresentEvidence(string characterId, string statementCardId, string evidenceCardId)
        {
            var ch = GetCharacter(characterId);
            var r = new ActionResult();
            if (!CanTalk(characterId, out var reason))
            {
                r.Lines.Add(new Line(ch.name, reason));
                return r;
            }
            if (!HasCard(statementCardId) || !HasCard(evidenceCardId))
                throw new InvalidOperationException("Dosyada olmayan kart gösterilemez.");

            var c = Arr(Data.contradictions).FirstOrDefault(x =>
                x.characterId == characterId && x.statementCardId == statementCardId &&
                x.evidenceCardId == evidenceCardId && !doneContradictions.Contains(x.id));

            if (c != null)
            {
                if (!HasAll(c.requiresCards))
                {
                    AddLines(r, characterId, c.incompleteLines);
                    return r;
                }
                doneContradictions.Add(c.id);
                ApplyResponse(ch, c.response, r, true, Approach.Normal);
                r.Success = true;
                return r;
            }

            WrongPresentations++;
            PassTime(WrongPresentHours);
            r.Lines.Add(new Line(ch.name, WrongPresentLine(ch)));
            ChangeStats(ch, WrongPresentTrust, WrongPresentTension, Approach.Normal, r);
            return r;
        }

        static string WrongPresentLine(CharacterDef ch) =>
            ch.isSuspect ? "Bunun söylediğimle ne ilgisi var? Boşa vakit harcıyorsunuz." : "Anlamadım... Bunun benimle ne ilgisi var?";

        public bool IsContradictionDone(string id) => doneContradictions.Contains(id);

        /// <summary>
        /// Sorguda fiziksel baskı. Her zaman rozet düşürür. Korkak biri bildiğini söyleyebilir ama ifade
        /// "zorla alınmış" sayılır ve yüzleşmede geçmez. Korkak olmayanlar hemen savcılığa şikâyet eder;
        /// korkaklar ise vaka kapandıktan sonra.
        /// </summary>
        public ActionResult UseForce(string characterId)
        {
            var ch = GetCharacter(characterId);
            if (ch.isTeam) throw new InvalidOperationException("Ekip üyesine baskı uygulanamaz.");
            var st = GetState(characterId);
            var r = new ActionResult();
            if (!CanTalk(characterId, out var reason))
            {
                r.Lines.Add(new Line(ch.name, reason));
                return r;
            }

            ForceUsed++;
            st.Beaten = true;
            PassTime(0.5f);
            LoseBadge(ForcePenalty);
            r.Lines.Add(new Line(PlayerSpeaker, "Sorgu odasının kapısını kapattınız. Birkaç dakika sonra " + ch.name + " başını kaldıramıyordu."));
            r.Lines.Add(new Line("Rozet", "Fiziksel baskı uyguladınız. Rozet puanı -" + ForcePenalty + "."));

            bool coward = HasTrait(ch, Traits.Coward);
            if (coward && ch.force != null && ch.force.HasContent)
            {
                AddLines(r, ch.id, ch.force.lines);
                RemoveCards(ch.force.removesCards);
                GiveCards(ch.force.givesCards, r, coerced: true);
                if (r.NewCards.Count > 0)
                    r.Lines.Add(new Line(PlayerSpeaker, "Bu ifade zorla alındı. Savcılık bunu delil saymaz; başka yoldan doğrulamam gerek."));
                r.Success = r.NewCards.Count > 0;
            }
            else if (HasTrait(ch, Traits.Brave) || HasTrait(ch, Traits.Arrogant) || HasTrait(ch, Traits.Cunning) || HasTrait(ch, Traits.Calm))
            {
                r.Lines.Add(new Line(ch.name, "Vurun bakalım. Bir şey öğrenemeyeceksiniz. Ama bunun hesabını vereceksiniz."));
            }
            else
            {
                r.Lines.Add(new Line(ch.name, "Ben... Ben bildiğimi söyledim zaten!"));
            }

            st.Trust = 0;
            Close(ch, ForceClosedHours, r);

            if (!coward) Complain(ch, r);
            return r;
        }

        void Complain(CharacterDef ch, ActionResult r)
        {
            var st = GetState(ch.id);
            if (st.Complained) return;
            st.Complained = true;
            LoseBadge(ComplaintPenalty);
            r.Lines.Add(new Line(ProsecutorSpeaker, ch.name + " savcılığa ifade verdi: sorguda darp edildiğini söylüyor. Hakkınızda soruşturma açıldı. Rozet puanı -" + ComplaintPenalty + "."));
        }

        public ActionResult Rest()
        {
            PassTime(RestHours);
            var r = new ActionResult { Success = true };
            r.Lines.Add(new Line(PlayerSpeaker, "Bir çay içip notlarımı toparladım. (1 saat geçti)"));
            return r;
        }

        // ---------- Ekip, görevler ve ipuçları ----------

        public IEnumerable<CharacterDef> Team => Arr(Data.characters).Where(c => c.isTeam);

        public string NextHint(string speakerId)
        {
            var hint = Arr(Data.hints).FirstOrDefault(h =>
                           h.speakerId == speakerId && !HasCard(h.ifMissingCard) && HasAll(h.requiresCards))
                       ?? Arr(Data.hints).FirstOrDefault(h => !HasCard(h.ifMissingCard) && HasAll(h.requiresCards));
            return hint?.text ?? "Bence elimizde yeterince şey var, Başkomiserim. Şüpheliyi karşımıza alma zamanı.";
        }

        public IEnumerable<RecordDef> AvailableRecords() =>
            Arr(Data.records).Where(x => !doneRecords.Contains(x.id) && HasAll(x.requiresCards));

        public RecordDef GetRecord(string id) => Arr(Data.records).FirstOrDefault(x => x.id == id)
                                                 ?? throw new KeyNotFoundException("Kayıt yok: " + id);

        /// <summary>Görevi bu komisere verirsem ne olur? (Arayüzde seçim yaparken gösterilir.)</summary>
        public AssignmentPreview Preview(RecordDef rec, CharacterDef member)
        {
            bool expert = string.IsNullOrEmpty(rec.skill) || HasSkill(member, rec.skill);
            float h = rec.hours * (expert ? 1f : OffSkillTimeFactor);
            if (HasTrait(member, Traits.Harsh) && rec.skill == Traits.SkillField) h *= HarshFieldTimeFactor;
            if (HasTrait(member, Traits.Careful)) h *= CarefulTimeFactor; // dikkatli: yavaş ama eksiksiz
            if (PlayerHas(Traits.Leader)) h *= LeaderTimeFactor;
            bool scares = false;
            if (!string.IsNullOrEmpty(rec.witnessId) && HasTrait(member, Traits.Harsh))
                scares = HasTrait(GetCharacter(rec.witnessId), Traits.Coward);
            return new AssignmentPreview { Hours = (float)Math.Round(h * 2f) / 2f, Expert = expert, ScaresWitness = scares };
        }

        class PendingTask
        {
            public RecordDef Record;
            public CharacterDef Member;
            public AssignmentPreview Preview;
            public float DoneAt;
        }

        readonly List<PendingTask> pending = new List<PendingTask>();
        readonly ActionResult finished = new ActionResult();

        /// <summary>Komiser şu an bir görevde mi? Görevdeyken ona yeni görev verilemez.</summary>
        public bool IsBusy(string memberId) => pending.Any(p => p.Member.id == memberId);

        /// <summary>Komiserin görevinin bitmesine kalan oyun saati (boşsa 0).</summary>
        public float BusyHoursLeft(string memberId)
        {
            var p = pending.FirstOrDefault(x => x.Member.id == memberId);
            return p == null ? 0f : Math.Max(0f, p.DoneAt - Hours);
        }

        /// <summary>Komiserin üzerindeki görevin adı (boşsa null).</summary>
        public string BusyTaskTitle(string memberId) => pending.FirstOrDefault(x => x.Member.id == memberId)?.Record.title;

        public bool HasPendingTasks => pending.Count > 0;

        /// <summary>
        /// Görevi bir komisere verir. Komiser görev süresince meşguldür; sonuç, oyun saati
        /// o süreyi geçince gelir (TakeFinishedTasks ile alınır).
        /// </summary>
        public ActionResult AssignTask(string recordId, string assigneeId)
        {
            var rec = GetRecord(recordId);
            var member = GetCharacter(assigneeId);
            if (!member.isTeam) throw new InvalidOperationException("Görev yalnızca ekipten birine verilebilir.");
            var r = new ActionResult();
            if (IsBusy(member.id))
            {
                r.Lines.Add(new Line(member.name, "Başkomiserim, elimdeki iş bitmeden yetişemem. (" + BusyTaskTitle(member.id) + ")"));
                return r;
            }
            if (doneRecords.Contains(rec.id) || !HasAll(rec.requiresCards)) return r;

            var pv = Preview(rec, member);
            doneRecords.Add(rec.id);
            pending.Add(new PendingTask { Record = rec, Member = member, Preview = pv, DoneAt = Hours + pv.Hours });
            r.Lines.Add(new Line(member.name, "Emredersiniz, hemen başlıyorum. Yaklaşık " + pv.Hours.ToString("0.#") + " saat sürer."));
            r.Success = true;
            return r;
        }

        void CompleteTask(PendingTask t)
        {
            var rec = t.Record;
            var member = t.Member;
            var r = finished;
            r.Lines.Add(new Line("Görev tamamlandı", member.name + ": " + rec.title));
            AddLines(r, member.id, rec.lines);
            GiveCards(rec.givesCards, r);
            if (t.Preview.Expert)
            {
                AddLines(r, member.id, rec.bonusLines);
                GiveCards(rec.bonusCards, r);
            }
            else if (!string.IsNullOrEmpty(member.offSkillLine))
            {
                r.Lines.Add(new Line(member.name, member.offSkillLine));
            }
            if (!string.IsNullOrEmpty(rec.witnessId) && HasTrait(member, Traits.Persuasive))
            {
                var ws = GetState(rec.witnessId);
                ws.Trust = Math.Min(10, ws.Trust + 1); // ikna edici komiser tanığı yumuşatarak getirir
            }
            if (t.Preview.ScaresWitness)
            {
                var ws = GetState(rec.witnessId);
                ws.Trust = Math.Max(0, ws.Trust - 2);
                ws.Tension = Math.Min(10, ws.Tension + 3);
                if (!string.IsNullOrEmpty(member.scaredWitnessLine)) r.Lines.Add(new Line(member.name, member.scaredWitnessLine));
            }
            r.Success = true;
        }

        /// <summary>Zaman ilerledikçe biten görevlerin sonuçlarını verir ve kuyruğu boşaltır.</summary>
        public ActionResult TakeFinishedTasks()
        {
            var r = new ActionResult { Success = finished.Success };
            r.Lines.AddRange(finished.Lines);
            r.NewCards.AddRange(finished.NewCards);
            finished.Lines.Clear();
            finished.NewCards.Clear();
            finished.Success = false;
            return r;
        }

        /// <summary>İlk biten göreve kadar bekler (görev yoksa 1 saat mola).</summary>
        public ActionResult WaitForNextTask()
        {
            if (pending.Count == 0) return Rest();
            float until = pending.Min(p => p.DoneAt);
            var r = new ActionResult { Success = true };
            float h = Math.Max(0f, until - Hours);
            r.Lines.Add(new Line(PlayerSpeaker, "Ekibin dönmesini bekledim. (" + h.ToString("0.#") + " saat geçti)"));
            PassTime(h);
            return r;
        }

        // ---------- Yüzleşme ----------

        public bool CanStartConfrontation => Data.confrontation != null && Phase != ConfrontationPhase.Solved &&
                                             HasAll(Data.confrontation.requiresCards);

        public IEnumerable<CharacterDef> Suspects => Arr(Data.characters).Where(c => c.isSuspect);

        public ConfrontationStepDef CurrentStep =>
            Phase == ConfrontationPhase.Steps ? Data.confrontation.steps[ConfrontationStep] : null;

        public ActionResult StartConfrontation()
        {
            if (!CanStartConfrontation) throw new InvalidOperationException("Yüzleşme için henüz yeterli kanıt yok.");
            Phase = ConfrontationPhase.ChooseSuspect;
            ConfrontationStep = 0;
            ConfrontationMistakes = 0;
            var r = new ActionResult { Success = true };
            r.Lines.Add(new Line(PlayerSpeaker, Data.confrontation.introLine));
            return r;
        }

        public ActionResult Accuse(string characterId)
        {
            if (Phase != ConfrontationPhase.ChooseSuspect) throw new InvalidOperationException("Şüpheli seçme aşamasında değil.");
            var conf = Data.confrontation;
            var r = new ActionResult();
            if (characterId == conf.suspectId)
            {
                r.Success = true;
                Phase = ConfrontationPhase.Steps;
                var suspect = GetCharacter(conf.suspectId);
                r.Lines.Add(new Line(suspect.name, conf.steps[0].objection));
                return r;
            }
            r.Lines.Add(new Line(SpeakerName(characterId), conf.wrongSuspectLine));
            LoseBadge(WrongAccusationPenalty);
            r.Lines.Add(new Line("Rozet", "Yanlış kişiyi suçladınız. Rozet puanı -" + WrongAccusationPenalty + "."));
            Mistake(r);
            return r;
        }

        public ActionResult PresentInConfrontation(string cardId)
        {
            if (Phase != ConfrontationPhase.Steps) throw new InvalidOperationException("Yüzleşme aşamasında değil.");
            if (!HasCard(cardId)) throw new InvalidOperationException("Dosyada olmayan kart gösterilemez.");
            var conf = Data.confrontation;
            var step = conf.steps[ConfrontationStep];
            var suspect = GetCharacter(conf.suspectId);
            var r = new ActionResult();

            if (IsCoerced(cardId))
            {
                r.Lines.Add(new Line(suspect.name, "Dayakla alınmış ifade mi? Avukatım buna bayılacak."));
                r.Lines.Add(new Line(ProsecutorSpeaker, "Zorla alınan ifade delil sayılmaz."));
                Mistake(r);
                return r;
            }

            if (Arr(step.acceptedCards).Contains(cardId))
            {
                r.Success = true;
                r.Lines.Add(new Line(PlayerSpeaker, step.successLine));
                ConfrontationStep++;
                if (ConfrontationStep >= conf.steps.Length) Solve(r);
                else r.Lines.Add(new Line(suspect.name, conf.steps[ConfrontationStep].objection));
                return r;
            }

            r.Lines.Add(new Line(suspect.name, step.wrongLine));
            Mistake(r);
            return r;
        }

        void Solve(ActionResult r)
        {
            Phase = ConfrontationPhase.Solved;
            AddLines(r, null, Data.epilogue);
            // Korkaklar şikâyeti sonradan, vaka kapanınca yapar.
            foreach (var c in Arr(Data.characters))
                if (!c.isTeam && GetState(c.id).Beaten) Complain(c, r);
            FinalStars = Stars();
            int reward = FinalStars * BadgePerStar;
            Badge = Math.Min(100, Badge + reward);
            r.Lines.Add(new Line("Rozet", "Vaka kapandı: " + FinalStars + " yıldız. Rozet puanı +" + reward + "."));
        }

        /// <summary>Sezgi: bu ifade bir çelişkiyle çürütülebiliyorsa (yani yalan ya da eksikse) şüphe işareti gösterilir.</summary>
        public bool LooksSuspicious(string statementCardId) =>
            PlayerHas(Traits.Intuition) && Arr(Data.contradictions).Any(c => c.statementCardId == statementCardId);

        void Mistake(ActionResult r)
        {
            var conf = Data.confrontation;
            ConfrontationMistakes++;
            ConfrontationMistakesTotal++;
            if (ConfrontationMistakes >= conf.maxMistakes)
            {
                Phase = ConfrontationPhase.NotStarted;
                ConfrontationStep = 0;
                ConfrontationMistakes = 0;
                PassTime(conf.failHours);
                LoseBadge(ConfrontationFailPenalty);
                r.Lines.Add(new Line(PlayerSpeaker, conf.failLine));
            }
        }

        public void CancelConfrontation()
        {
            if (Phase == ConfrontationPhase.Solved) return;
            Phase = ConfrontationPhase.NotStarted;
            ConfrontationStep = 0;
            ConfrontationMistakes = 0;
        }

        // ---------- Değerlendirme ----------

        /// <summary>Vaka sonu yıldızı (1–3). Rozet puanı, yanlış kanıtlar ve ipucu kullanımı düşürür.</summary>
        public int Stars()
        {
            if (Phase == ConfrontationPhase.Solved && FinalStars > 0) return FinalStars;
            int b = 3;
            if (Badge < BadgeAtStart) b--;
            if (Badge < BadgeAtStart - 30) b--;
            if (WrongPresentations > 3 || HintsUsed > 3) b--;
            return Math.Max(1, b);
        }

        /// <summary>Çözüm için şart olmayan gizli ayrıntılardan bulunanların sayısı.</summary>
        public int SecretsFound() => Arr(Data.secretCards).Count(HasCard);

        /// <summary>Vaka verisindeki kimliklerin tutarlılığını denetler; hataları döndürür.</summary>
        public static List<string> Validate(CaseData d)
        {
            var errors = new List<string>();
            var cardIds = new HashSet<string>();
            foreach (var c in Arr(d.cards))
                if (!cardIds.Add(c.id)) errors.Add("Tekrarlanan kart: " + c.id);
            var charIds = new HashSet<string>(Arr(d.characters).Select(c => c.id));

            void Cards(string where, string[] ids)
            {
                foreach (var id in Arr(ids))
                    if (!cardIds.Contains(id)) errors.Add(where + ": bilinmeyen kart " + id);
            }
            void Resp(string where, ResponseDef r)
            {
                if (r == null) return;
                Cards(where, r.givesCards);
                Cards(where, r.removesCards);
            }
            void Char(string where, string id)
            {
                if (!string.IsNullOrEmpty(id) && !charIds.Contains(id)) errors.Add(where + ": bilinmeyen karakter " + id);
            }

            Cards("gizli ayrıntılar", d.secretCards);
            foreach (var c in Arr(d.cards)) Char("kart " + c.id, c.ownerId);
            foreach (var ch in Arr(d.characters))
            {
                Resp(ch.id + "/baskı", ch.force);
                foreach (var t in Arr(ch.topics))
                {
                    var w = ch.id + "/" + t.id;
                    Cards(w, t.requiresCards);
                    Cards(w, t.hiddenIfCards);
                    Resp(w, t.reply);
                    Resp(w, t.gentle);
                    Resp(w, t.harsh);
                }
            }
            foreach (var o in Arr(d.sceneObjects))
            {
                Cards("nesne " + o.id, o.givesCards);
                Cards("nesne " + o.id, o.requiresCards);
                Char("nesne " + o.id, o.characterId);
            }
            foreach (var r in Arr(d.records))
            {
                Cards("kayıt " + r.id, r.requiresCards);
                Cards("kayıt " + r.id, r.givesCards);
                Cards("kayıt " + r.id, r.bonusCards);
                Char("kayıt " + r.id, r.witnessId);
            }
            foreach (var c in Arr(d.contradictions))
            {
                Char("çelişki " + c.id, c.characterId);
                Cards("çelişki " + c.id, new[] { c.statementCardId, c.evidenceCardId });
                Cards("çelişki " + c.id, c.requiresCards);
                Resp("çelişki " + c.id, c.response);
            }
            foreach (var h in Arr(d.hints))
            {
                Char("ipucu", h.speakerId);
                Cards("ipucu", new[] { h.ifMissingCard });
                Cards("ipucu", h.requiresCards);
            }
            if (d.confrontation != null)
            {
                Char("yüzleşme", d.confrontation.suspectId);
                Cards("yüzleşme", d.confrontation.requiresCards);
                foreach (var s in Arr(d.confrontation.steps)) Cards("yüzleşme " + s.question, s.acceptedCards);
            }
            return errors;
        }
    }
}
