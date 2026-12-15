using System.Collections.Generic;
using System.Linq;
using SonIfade.Core;
using UnityEngine;

namespace SonIfade.Game
{
    /// <summary>
    /// Yer tutucu dokunmatik arayüz (IMGUI). Amaç sistemleri telefonda denemek; son arayüz ayrıca tasarlanacak.
    /// Tüm yerleşim 1280x720 referans çözünürlüğüne göre yapılır ve ekran yüksekliğine göre ölçeklenir.
    /// </summary>
    public class GameUI : MonoBehaviour
    {
        enum Mode { TraitSelect, Briefing, Explore, Talk, PickStatement, PickEvidence, Dossier, Team, Confront, Ended }

        const float RefHeight = 720f;
        const float TapSlop = 12f; // piksel; bundan az kayan dokunuş "tıklama" sayılır

        GameBootstrap game;
        CaseSession session;

        Mode mode = Mode.TraitSelect;
        readonly Queue<Line> dialogue = new Queue<Line>();
        string talkCharacterId;
        string pickedStatementId;
        string approachTopicId;
        bool forceConfirm;
        readonly List<string> chosenTraits = new List<string>();
        Vector2 scroll;

        float scale = 1f;
        float vw, vh; // sanal ekran boyutu
        readonly List<Rect> blockers = new List<Rect>();
        bool uiEnabled = true; // diyalog kutusu açıkken arkadaki düğmeler kapalı

        // dokunma takibi
        bool pointerDown;
        Vector2 pointerStart, pointerLast;
        bool dragged;

        GUIStyle sBox, sText, sSmall, sTitle, sButton, sButtonDone, sSpeaker, sLabel, sLabelDim;
        Texture2D texPanel, texDialog, texButton, texButtonHover, texBar, texBarBg;

        public void Init(GameBootstrap g)
        {
            game = g;
            mode = Mode.TraitSelect;
        }

        void BeginCase()
        {
            game.StartCase(chosenTraits);
            session = game.Session;
            var data = session.Data;
            var speaker = session.SpeakerName(data.briefingSpeakerId);
            dialogue.Enqueue(new Line(data.title, data.subtitle));
            foreach (var l in data.briefing ?? new string[0]) dialogue.Enqueue(new Line(speaker, l));
            mode = Mode.Briefing;
        }

        // ---------- Stiller ----------

        static Texture2D Tex(Color c)
        {
            var t = new Texture2D(1, 1) { hideFlags = HideFlags.HideAndDontSave };
            t.SetPixel(0, 0, c);
            t.Apply();
            return t;
        }

        void EnsureStyles()
        {
            if (sBox != null) return;
            texPanel = Tex(new Color(0.08f, 0.09f, 0.13f, 0.92f));
            texDialog = Tex(new Color(0.05f, 0.06f, 0.09f, 0.95f));
            texButton = Tex(new Color(0.85f, 0.79f, 0.66f, 1f));   // eski kâğıt
            texButtonHover = Tex(new Color(0.95f, 0.89f, 0.74f, 1f));
            texBar = Tex(Color.white);
            texBarBg = Tex(new Color(1f, 1f, 1f, 0.15f));

            sBox = new GUIStyle { normal = { background = texPanel }, padding = new RectOffset(16, 16, 12, 12) };
            sText = new GUIStyle { fontSize = 24, wordWrap = true, richText = true, normal = { textColor = new Color(0.95f, 0.94f, 0.9f) } };
            sSmall = new GUIStyle(sText) { fontSize = 19, normal = { textColor = new Color(0.78f, 0.78f, 0.75f) } };
            sTitle = new GUIStyle(sText) { fontSize = 28, fontStyle = FontStyle.Bold, wordWrap = false };
            sSpeaker = new GUIStyle(sText) { fontSize = 24, fontStyle = FontStyle.Bold, normal = { textColor = new Color(0.95f, 0.75f, 0.4f) } };
            sButton = new GUIStyle
            {
                fontSize = 22, alignment = TextAnchor.MiddleLeft, wordWrap = true,
                padding = new RectOffset(14, 14, 6, 6),
                normal = { background = texButton, textColor = new Color(0.15f, 0.12f, 0.1f) },
                hover = { background = texButtonHover, textColor = new Color(0.15f, 0.12f, 0.1f) },
                active = { background = texButtonHover, textColor = Color.black }
            };
            sButtonDone = new GUIStyle(sButton) { normal = { background = Tex(new Color(0.55f, 0.52f, 0.46f)), textColor = new Color(0.15f, 0.12f, 0.1f) } };
            sLabel = new GUIStyle { fontSize = 20, alignment = TextAnchor.MiddleCenter, fontStyle = FontStyle.Bold, normal = { textColor = Color.white, background = Tex(new Color(0f, 0f, 0f, 0.6f)) }, padding = new RectOffset(8, 8, 3, 3) };
            sLabelDim = new GUIStyle(sLabel) { fontStyle = FontStyle.Normal, normal = { textColor = new Color(1f, 1f, 1f, 0.55f), background = sLabel.normal.background } };
        }

        // ---------- Ana çizim ----------

        void OnGUI()
        {
            EnsureStyles();
            scale = Screen.height / RefHeight;
            vw = Screen.width / scale;
            vh = RefHeight;
            GUI.matrix = Matrix4x4.Scale(new Vector3(scale, scale, 1f));
            blockers.Clear();
            uiEnabled = dialogue.Count == 0;
            GUI.enabled = uiEnabled;

            if (mode == Mode.TraitSelect)
            {
                DrawTraitSelect();
                return;
            }

            if (mode != Mode.Briefing) DrawWorldLabels();
            DrawTopBar();

            switch (mode)
            {
                case Mode.Talk: DrawTalk(); break;
                case Mode.PickStatement: DrawPickStatement(); break;
                case Mode.PickEvidence: DrawCardPicker("Hangi kartı göstereceksiniz?", c => c.id != pickedStatementId, PresentPicked, () => mode = Mode.PickStatement); break;
                case Mode.Dossier: DrawCardPicker("Dosya", null, null, () => mode = Mode.Explore); break;
                case Mode.Team: DrawTeam(); break;
                case Mode.Confront: DrawConfront(); break;
                case Mode.Ended: DrawEnded(); break;
            }

            if (mode == Mode.Explore || mode == Mode.Talk) DrawZoomButtons();
            GUI.enabled = true;
            if (dialogue.Count > 0) DrawDialogue();
            else if (mode == Mode.Briefing) mode = Mode.Explore;

            HandleScenePointer();
        }

        Rect Block(Rect r)
        {
            blockers.Add(r);
            return r;
        }

        bool Button(Rect r, string text, GUIStyle style = null)
        {
            return GUI.Button(r, text, style ?? sButton);
        }

        // ---------- Başkomiser özellik seçimi ----------

        void DrawTraitSelect()
        {
            float w = Mathf.Min(1000, vw - 80), h = vh - 60;
            var p = Block(new Rect((vw - w) / 2, 30, w, h));
            GUI.Box(p, GUIContent.none, sBox);
            float x = p.x + 24, iw = w - 48, y = p.y + 18;
            GUI.Label(new Rect(x, y, iw, 40), "Başkomiser dosyanız", sTitle); y += 46;
            GUI.Label(new Rect(x, y, iw, 56), "Kıyıkent cinayet bürosunun başına atandınız. Sizi siz yapan " + Traits.PlayerTraitCount +
                                               " özelliği seçin. Seçiminiz sorgularda, olay yerinde ve ekibinizle çalışırken fark yaratır.", sSmall);
            y += 66;
            float bh = 86;
            foreach (var t in Traits.PlayerTraits)
            {
                bool on = chosenTraits.Contains(t.Id);
                var r = new Rect(x, y, iw, bh);
                if (GUI.Button(r, GUIContent.none, on ? sButton : sButtonDone))
                {
                    if (on) chosenTraits.Remove(t.Id);
                    else if (chosenTraits.Count < Traits.PlayerTraitCount) chosenTraits.Add(t.Id);
                }
                var dark = new GUIStyle(sText) { fontStyle = FontStyle.Bold, normal = { textColor = new Color(0.15f, 0.12f, 0.1f) } };
                var darkSmall = new GUIStyle(sSmall) { normal = { textColor = new Color(0.2f, 0.17f, 0.14f) } };
                GUI.Label(new Rect(r.x + 16, r.y + 8, iw - 32, 32), (on ? "[X]  " : "[  ]  ") + t.Name, dark);
                GUI.Label(new Rect(r.x + 16, r.y + 42, iw - 32, 40), t.Description, darkSmall);
                y += bh + 10;
            }
            GUI.enabled = chosenTraits.Count == Traits.PlayerTraitCount;
            if (Button(new Rect(x, p.yMax - 70, iw, 54), "Göreve başla  (" + chosenTraits.Count + "/" + Traits.PlayerTraitCount + ")",
                    new GUIStyle(sButton) { alignment = TextAnchor.MiddleCenter }))
                BeginCase();
            GUI.enabled = true;
        }

        // ---------- Üst çubuk ----------

        void DrawTopBar()
        {
            var bar = Block(new Rect(0, 0, vw, 64));
            GUI.Box(bar, GUIContent.none, sBox);
            GUI.Label(new Rect(16, 14, 400, 40), session.Data.title, sTitle);
            GUI.Label(new Rect(410, 18, 200, 36), session.ClockText(), sText);
            var badgeColor = session.Badge >= 80 ? new Color(0.95f, 0.85f, 0.45f) : session.Badge >= 50 ? new Color(0.95f, 0.6f, 0.3f) : new Color(0.95f, 0.35f, 0.3f);
            GUI.Label(new Rect(610, 18, 160, 36), "Rozet: " + session.Badge, new GUIStyle(sText) { fontStyle = FontStyle.Bold, normal = { textColor = badgeColor } });

            if (mode == Mode.Briefing || mode == Mode.Ended) return;
            float x = vw - 16;
            x = TopButton(x, 150, session.HasPendingTasks ? "Ekibi bekle" : "Mola (1 sa)", () => Enqueue(session.WaitForNextTask()));
            GUI.enabled = uiEnabled && session.CanStartConfrontation;
            x = TopButton(x, 130, "Yüzleş", StartConfrontation);
            GUI.enabled = uiEnabled;
            x = TopButton(x, 110, "Ekip", () => { mode = Mode.Team; scroll = Vector2.zero; });
            TopButton(x, 150, "Dosya (" + session.CardIds.Count + ")", () => { mode = Mode.Dossier; scroll = Vector2.zero; });
        }

        float TopButton(float right, float w, string text, System.Action onClick)
        {
            var r = new Rect(right - w, 10, w - 8, 44);
            if (Button(r, text, new GUIStyle(sButton) { alignment = TextAnchor.MiddleCenter }) && dialogue.Count == 0) onClick();
            return right - w;
        }

        void DrawZoomButtons()
        {
            var plus = Block(new Rect(16, vh - 140, 60, 60));
            var minus = Block(new Rect(16, vh - 72, 60, 60));
            var center = new GUIStyle(sButton) { alignment = TextAnchor.MiddleCenter, fontSize = 30 };
            if (GUI.Button(plus, "+", center)) game.Orbit.Zoom(-1.5f);
            if (GUI.Button(minus, "-", center)) game.Orbit.Zoom(1.5f);
        }

        // ---------- Sahnedeki etiketler ----------

        void DrawWorldLabels()
        {
            var cam = game.Cam;
            foreach (var kv in game.Interactables())
            {
                var def = kv.Key;
                var go = kv.Value;
                var top = go.transform.position + Vector3.up * (go.transform.localScale.y + 0.35f);
                var sp = cam.WorldToScreenPoint(top);
                if (sp.z < 0) continue;
                var p = new Vector2(sp.x / scale, (Screen.height - sp.y) / scale);

                string text;
                GUIStyle st;
                if (!string.IsNullOrEmpty(def.characterId))
                {
                    var ch = session.GetCharacter(def.characterId);
                    text = ch.isTeam ? ch.name : ch.name.Split(' ')[0];
                    st = sLabel;
                }
                else
                {
                    bool done = session.IsInspected(def.id);
                    // Gözlem: incelenmemiş ayrıntının adı da görünür; yoksa yalnızca "?" işareti.
                    text = done ? def.label : session.ShowsEvidenceMarkers ? "? " + def.label : "?";
                    st = done ? sLabelDim : sLabel;
                }
                var size = st.CalcSize(new GUIContent(text));
                GUI.Label(new Rect(p.x - size.x / 2, p.y - size.y, size.x, size.y), text, st);
            }
        }

        // ---------- Sahneye dokunma ----------

        void HandleScenePointer()
        {
            var e = Event.current;
            // Olay koordinatlarını gerçek ekran pikseline çevir.
            GUI.matrix = Matrix4x4.identity;
            var pos = e.mousePosition;
            bool overUi = blockers.Any(r => r.Contains(pos / scale)) || dialogue.Count > 0 || mode == Mode.Briefing || mode == Mode.Ended;
            bool sceneMode = mode == Mode.Explore || mode == Mode.Talk || mode == Mode.Team;

            switch (e.type)
            {
                case EventType.MouseDown:
                    if (overUi || !sceneMode) return;
                    pointerDown = true;
                    dragged = false;
                    pointerStart = pointerLast = pos;
                    break;
                case EventType.MouseDrag:
                    if (!pointerDown) return;
                    var d = pos - pointerLast;
                    pointerLast = pos;
                    if ((pos - pointerStart).magnitude > TapSlop) dragged = true;
                    if (dragged) game.Orbit.Rotate(new Vector2(d.x, d.y));
                    e.Use();
                    break;
                case EventType.MouseUp:
                    if (!pointerDown) return;
                    pointerDown = false;
                    if (!dragged && !game.Orbit.IsPinching)
                    {
                        var def = game.Pick(new Vector2(pos.x, Screen.height - pos.y));
                        if (def != null) OnSceneObjectTapped(def);
                    }
                    e.Use();
                    break;
                case EventType.ScrollWheel:
                    if (overUi) return;
                    game.Orbit.Zoom(e.delta.y * 0.3f);
                    e.Use();
                    break;
            }
        }

        void OnSceneObjectTapped(SceneObjectDef def)
        {
            if (!string.IsNullOrEmpty(def.characterId))
            {
                Enqueue(session.Inspect(def)); // kişi kartı (ilk tanışma)
                OpenTalk(def.characterId);
                return;
            }
            Enqueue(session.Inspect(def));
            game.RefreshVisibility();
        }

        // ---------- Diyalog kutusu ----------

        void Enqueue(ActionResult r)
        {
            if (r == null) return;
            EnqueueLines(r);
            EnqueueLines(session.TakeFinishedTasks()); // bu sırada biten ekip görevleri
            game.RefreshVisibility();
            if (session.Phase == ConfrontationPhase.Solved) mode = Mode.Ended;
        }

        void EnqueueLines(ActionResult r)
        {
            foreach (var l in r.Lines) dialogue.Enqueue(l);
            foreach (var c in r.NewCards)
                dialogue.Enqueue(new Line("Dosyaya eklendi", CardKind.DisplayName(c.kind) + ": " + c.title +
                                                             (session.IsCoerced(c.id) ? "  (zorla alındı, delil sayılmaz)" : "")));
        }

        void DrawDialogue()
        {
            var r = Block(new Rect(0, vh - 190, vw, 190));
            GUI.Box(r, GUIContent.none, new GUIStyle(sBox) { normal = { background = texDialog } });
            var line = dialogue.Peek();
            GUI.Label(new Rect(40, r.y + 16, vw - 80, 34), line.Speaker, sSpeaker);
            GUI.Label(new Rect(40, r.y + 54, vw - 240, 120), line.Text, sText);
            GUI.Label(new Rect(vw - 200, r.y + 140, 170, 34), "Devam  >", new GUIStyle(sSmall) { alignment = TextAnchor.MiddleRight });
            // Kutunun herhangi bir yerine dokunmak ilerletir.
            if (GUI.Button(r, GUIContent.none, GUIStyle.none)) dialogue.Dequeue();
        }

        // ---------- Konuşma ----------

        void OpenTalk(string characterId)
        {
            talkCharacterId = characterId;
            approachTopicId = null;
            forceConfirm = false;
            scroll = Vector2.zero;
            mode = Mode.Talk;
            var ch = session.GetCharacter(characterId);
            if (session.CanTalk(characterId, out var reason))
                dialogue.Enqueue(new Line(ch.name, ch.greeting));
            else
                dialogue.Enqueue(new Line(ch.name, reason));
        }

        Rect SidePanel()
        {
            float w = Mathf.Min(600, vw * 0.46f);
            return Block(new Rect(vw - w - 12, 76, w, vh - 88));
        }

        void DrawTalk()
        {
            var ch = session.GetCharacter(talkCharacterId);
            var p = SidePanel();
            GUI.Box(p, GUIContent.none, sBox);
            float x = p.x + 16, w = p.width - 32, y = p.y + 12;

            GUI.Label(new Rect(x, y, w, 36), ch.name, sTitle); y += 38;
            GUI.Label(new Rect(x, y, w, 28), ch.role, sSmall); y += 30;
            var traitText = "Kişilik: " + string.Join(", ", (ch.traits ?? new string[0]).Select(Traits.Name));
            if (ch.isTeam) traitText += "   Uzmanlık: " + string.Join(", ", (ch.skills ?? new string[0]).Select(Traits.Name));
            GUI.Label(new Rect(x, y, w, 28), traitText, sSmall); y += 34;
            if (ch.isTeam && session.IsBusy(ch.id))
            {
                GUI.Label(new Rect(x, y, w, 52), "Görevde: " + session.BusyTaskTitle(ch.id) + " (" + session.BusyHoursLeft(ch.id).ToString("0.#") + " sa kaldı)",
                    new GUIStyle(sSmall) { normal = { textColor = new Color(0.95f, 0.75f, 0.4f) } });
                y += 56;
            }

            if (!ch.isTeam)
            {
                var st = session.GetState(ch.id);
                Bar(new Rect(x, y, w / 2 - 8, 26), "Güven", st.Trust / 10f, new Color(0.4f, 0.75f, 0.5f));
                Bar(new Rect(x + w / 2 + 8, y, w / 2 - 8, 26), "Gerginlik", st.Tension / (float)Mathf.Max(1, ch.tensionLimit), new Color(0.85f, 0.4f, 0.35f));
                y += 38;
            }

            bool canTalk = session.CanTalk(ch.id, out _);
            float bottomReserve = 70;
            var listRect = new Rect(x, y, w, p.yMax - y - bottomReserve);

            var buttons = new List<(string text, bool done, System.Action act)>();
            if (forceConfirm)
            {
                buttons.Add(("Evet, fiziksel baskı uygula (rozet -" + CaseSession.ForcePenalty + ", savcılığa şikâyet riski)", false, () =>
                {
                    forceConfirm = false;
                    Enqueue(session.UseForce(talkCharacterId));
                }));
                buttons.Add(("< Vazgeç", false, () => forceConfirm = false));
            }
            else if (approachTopicId != null)
            {
                var t = ch.topics.First(tt => tt.id == approachTopicId);
                buttons.Add(("Anlayışlı: \"" + t.title + "\"", false, () => Ask(t, Approach.Gentle)));
                buttons.Add(("Sert: \"" + t.title + "\"", false, () => Ask(t, Approach.Harsh)));
                buttons.Add(("< Vazgeç", false, () => approachTopicId = null));
            }
            else
            {
                foreach (var t in session.AvailableTopics(ch.id))
                {
                    var topic = t;
                    bool done = session.IsTopicDone(ch.id, t.id);
                    string cost = t.hours > 0 ? "  (" + t.hours.ToString("0.#") + " sa)" : "";
                    buttons.Add((t.title + cost, done, () =>
                    {
                        if (CaseSession.HasApproachChoice(topic) && !session.IsTopicDone(ch.id, topic.id)) approachTopicId = topic.id;
                        else Ask(topic, Approach.Gentle);
                    }));
                }
                if (ch.isTeam && !session.IsBusy(ch.id))
                {
                    foreach (var rec in session.AvailableRecords())
                    {
                        var rc = rec;
                        var pv = session.Preview(rec, ch);
                        string note = pv.Hours.ToString("0.#") + " sa, " + (pv.Expert ? "uzmanlık alanı" : "uzmanlığı değil, ayrıntı kaçabilir");
                        if (pv.ScaresWitness) note += ", tanığı ürkütebilir";
                        buttons.Add(("Görev ver: " + rec.title + "\n(" + note + ")", false, () => Enqueue(session.AssignTask(rc.id, ch.id))));
                    }
                }
            }

            float bh = 66, gap = 8;
            var content = new Rect(0, 0, listRect.width - 24, buttons.Count * (bh + gap));
            scroll = GUI.BeginScrollView(listRect, scroll, content);
            GUI.enabled = uiEnabled && canTalk;
            for (int i = 0; i < buttons.Count; i++)
            {
                var b = buttons[i];
                if (Button(new Rect(0, i * (bh + gap), content.width, bh), b.text, b.done ? sButtonDone : sButton)) b.act();
            }
            GUI.enabled = uiEnabled;
            GUI.EndScrollView();

            float by = p.yMax - 60;
            var center = new GUIStyle(sButton) { alignment = TextAnchor.MiddleCenter };
            if (!ch.isTeam)
            {
                GUI.enabled = uiEnabled && canTalk && session.StatementsOf(ch.id).Any();
                if (Button(new Rect(x, by, w * 0.4f - 8, 50), "Kanıt göster", center)) { mode = Mode.PickStatement; scroll = Vector2.zero; }
                GUI.enabled = uiEnabled && canTalk;
                if (Button(new Rect(x + w * 0.4f, by, w * 0.3f - 8, 50), "Baskı", center)) { forceConfirm = true; approachTopicId = null; }
                GUI.enabled = uiEnabled;
            }
            if (Button(new Rect(x + w * 0.7f, by, w * 0.3f, 50), "Kapat", center)) { mode = Mode.Explore; approachTopicId = null; forceConfirm = false; }
        }

        void Ask(TopicDef t, Approach a)
        {
            approachTopicId = null;
            Enqueue(session.AskTopic(talkCharacterId, t.id, a));
        }

        void Bar(Rect r, string label, float v, Color c)
        {
            GUI.DrawTexture(r, texBarBg);
            var prev = GUI.color;
            GUI.color = c;
            GUI.DrawTexture(new Rect(r.x, r.y, r.width * Mathf.Clamp01(v), r.height), texBar);
            GUI.color = prev;
            GUI.Label(new Rect(r.x + 8, r.y, r.width, r.height), label, new GUIStyle(sSmall) { fontSize = 17, alignment = TextAnchor.MiddleLeft, normal = { textColor = Color.white } });
        }

        void DrawPickStatement()
        {
            var ch = session.GetCharacter(talkCharacterId);
            var statements = session.StatementsOf(ch.id).ToList();
            DrawList("Hangi ifadeye itiraz ediyorsunuz?", statements, c =>
            {
                pickedStatementId = c.id;
                mode = Mode.PickEvidence;
                scroll = Vector2.zero;
            }, () => mode = Mode.Talk);
        }

        void PresentPicked(CardDef evidence)
        {
            mode = Mode.Talk;
            Enqueue(session.PresentEvidence(talkCharacterId, pickedStatementId, evidence.id));
        }

        // ---------- Kart listeleri ----------

        void DrawCardPicker(string title, System.Func<CardDef, bool> filter, System.Action<CardDef> onPick, System.Action onBack)
        {
            var cards = session.Cards.Where(c => filter == null || filter(c))
                .OrderBy(c => KindOrder(c.kind)).ToList();
            DrawList(title, cards, onPick, onBack);
        }

        static int KindOrder(string kind)
        {
            switch (kind)
            {
                case CardKind.Deduction: return 0;
                case CardKind.Evidence: return 1;
                case CardKind.Record: return 2;
                case CardKind.Statement: return 3;
                default: return 4;
            }
        }

        void DrawList(string title, List<CardDef> cards, System.Action<CardDef> onPick, System.Action onBack)
        {
            var p = Block(new Rect(40, 76, vw - 80, vh - 88));
            GUI.Box(p, GUIContent.none, sBox);
            float titleH = sTitle.CalcSize(new GUIContent(title)).y;
            GUI.Label(new Rect(p.x + 16, p.y + 12, p.width - 200, titleH), title, sTitle);
            var center = new GUIStyle(sButton) { alignment = TextAnchor.MiddleCenter };
            if (Button(new Rect(p.xMax - 176, p.y + 10, 160, 46), "< Geri", center)) { onBack(); scroll = Vector2.zero; return; }

            float listTop = Mathf.Max(68, titleH + 24);
            var list = new Rect(p.x + 16, p.y + listTop, p.width - 32, p.height - listTop - 12);
            float w = list.width - 24;
            var heights = cards.Select(c => 44 + sSmall.CalcHeight(new GUIContent(c.description), w - 32) + 16).ToList();
            var content = new Rect(0, 0, w, heights.Sum() + 8 * cards.Count);
            scroll = GUI.BeginScrollView(list, scroll, content);
            float y = 0;
            for (int i = 0; i < cards.Count; i++)
            {
                var c = cards[i];
                var r = new Rect(0, y, w, heights[i]);
                if (onPick != null)
                {
                    GUI.enabled = uiEnabled;
                    if (GUI.Button(r, GUIContent.none, sButton)) onPick(c);
                    GUI.enabled = uiEnabled;
                }
                else GUI.Box(r, GUIContent.none, sButtonDone);
                var dark = new GUIStyle(sText) { fontStyle = FontStyle.Bold, normal = { textColor = new Color(0.15f, 0.12f, 0.1f) } };
                var darkSmall = new GUIStyle(sSmall) { normal = { textColor = new Color(0.2f, 0.17f, 0.14f) } };
                GUI.Label(new Rect(r.x + 16, r.y + 8, w - 32, 32), "[" + CardKind.DisplayName(c.kind) + "]  " + c.title + (session.IsCoerced(c.id) ? "   (zorla alındı)" : "") +
                                                                     (session.LooksSuspicious(c.id) ? "   [sezgi: şüpheli]" : ""), dark);
                GUI.Label(new Rect(r.x + 16, r.y + 42, w - 32, heights[i] - 44), c.description, darkSmall);
                y += heights[i] + 8;
            }
            if (cards.Count == 0) GUI.Label(new Rect(0, 0, w, 40), "Burada henüz kart yok.", sText);
            GUI.EndScrollView();
        }

        // ---------- Ekip ----------

        void DrawTeam()
        {
            var p = SidePanel();
            GUI.Box(p, GUIContent.none, sBox);
            float x = p.x + 16, w = p.width - 32, y = p.y + 12;
            GUI.Label(new Rect(x, y, w, 36), "Ekibiniz", sTitle); y += 48;
            int open = session.AvailableRecords().Count();
            GUI.Label(new Rect(x, y, w, 60), "Komiserlerinize her an danışabilirsiniz. Görev vermek için birini seçin; görevdeki komiser iş bitene kadar meşguldür." +
                (open > 0 ? "  Bekleyen görev: " + open : ""), sSmall); y += 70;
            foreach (var m in session.Team)
            {
                string status = session.IsBusy(m.id)
                    ? "Görevde, " + session.BusyHoursLeft(m.id).ToString("0.#") + " sa kaldı"
                    : "Müsait";
                string text = m.name + "  (" + string.Join(", ", (m.traits ?? new string[0]).Select(Traits.Name)) + ")\n" + m.role + "  •  " + status;
                if (Button(new Rect(x, y, w, 76), text) && dialogue.Count == 0) OpenTalk(m.id);
                y += 84;
            }
            if (Button(new Rect(x, p.yMax - 60, w, 50), "Kapat", new GUIStyle(sButton) { alignment = TextAnchor.MiddleCenter })) mode = Mode.Explore;
        }

        // ---------- Yüzleşme ----------

        void StartConfrontation()
        {
            Enqueue(session.StartConfrontation());
            mode = Mode.Confront;
            scroll = Vector2.zero;
        }

        void DrawConfront()
        {
            if (session.Phase == ConfrontationPhase.NotStarted)
            {
                mode = Mode.Explore; // üç yanlıştan sonra soruşturmaya dönüldü
                return;
            }
            if (session.Phase == ConfrontationPhase.Solved) { mode = Mode.Ended; return; }

            var conf = session.Data.confrontation;
            int left = conf.maxMistakes - session.ConfrontationMistakes;
            if (session.Phase == ConfrontationPhase.ChooseSuspect)
            {
                var p = SidePanel();
                GUI.Box(p, GUIContent.none, sBox);
                float x = p.x + 16, w = p.width - 32, y = p.y + 12;
                GUI.Label(new Rect(x, y, w, 36), "Yüzleşme: Kim?", sTitle); y += 44;
                GUI.Label(new Rect(x, y, w, 30), "Kalan hata hakkı: " + left, sSmall); y += 40;
                foreach (var s in session.Suspects)
                {
                    var id = s.id;
                    GUI.enabled = uiEnabled;
                    if (Button(new Rect(x, y, w, 60), s.name + "  –  " + s.role)) Enqueue(session.Accuse(id));
                    GUI.enabled = uiEnabled;
                    y += 68;
                }
                if (Button(new Rect(x, p.yMax - 60, w, 50), "Geri çekil", new GUIStyle(sButton) { alignment = TextAnchor.MiddleCenter }))
                {
                    session.CancelConfrontation();
                    mode = Mode.Explore;
                }
                return;
            }

            var step = session.CurrentStep;
            var suspect = session.GetCharacter(conf.suspectId);
            DrawCardPicker(
                "Yüzleşme: " + step.question + "   (kalan hata hakkı: " + left + ")\n" + suspect.name + ": \"" + step.objection + "\"",
                null,
                c => Enqueue(session.PresentInConfrontation(c.id)),
                () => { session.CancelConfrontation(); mode = Mode.Explore; });
        }

        // ---------- Sonuç ----------

        void DrawEnded()
        {
            if (dialogue.Count > 0) return;
            float w = 760, h = 480;
            var p = Block(new Rect((vw - w) / 2, (vh - h) / 2, w, h));
            GUI.Box(p, GUIContent.none, sBox);
            float x = p.x + 24, y = p.y + 20, iw = w - 48;
            GUI.Label(new Rect(x, y, iw, 40), "Vaka çözüldü", sTitle); y += 56;
            GUI.Label(new Rect(x, y, iw, 34), "Değerlendirme: " + session.Stars() + " / 3 yıldız    Rozet puanı: " + session.Badge, sSpeaker); y += 44;
            var secrets = session.Data.secretCards ?? new string[0];
            GUI.Label(new Rect(x, y, iw, 220),
                "Geçen süre: " + session.Hours.ToString("0.#") + " saat (" + session.ClockText() + ")\n" +
                "Yanlış gösterilen kanıt: " + session.WrongPresentations + "\n" +
                "Yüzleşmedeki hatalar: " + session.ConfrontationMistakesTotal + "\n" +
                "Fiziksel baskı: " + session.ForceUsed + "\n" +
                "Ekipten alınan ipucu: " + session.HintsUsed + "\n" +
                "Bulunan gizli ayrıntı: " + session.SecretsFound() + " / " + secrets.Length, sText);
            if (Button(new Rect(x, p.yMax - 70, iw, 52), "Vakayı yeniden oyna", new GUIStyle(sButton) { alignment = TextAnchor.MiddleCenter }))
                game.Restart();
        }
    }
}
