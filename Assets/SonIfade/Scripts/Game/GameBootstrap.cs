using System.Collections.Generic;
using SonIfade.Core;
using UnityEngine;

namespace SonIfade.Game
{
    /// <summary>
    /// Oyunu başlatır: vakayı JSON'dan yükler, yer tutucu 3D sahneyi kurar, kamerayı ve arayüzü ekler.
    /// Sahnede bu bileşen yoksa Play'e basıldığında kendiliğinden oluşturulur; boş bir sahne yeterlidir.
    /// </summary>
    public class GameBootstrap : MonoBehaviour
    {
        public const string DefaultCaseResource = "Vakalar/bolum1_kapanis_saati";

        [Tooltip("Resources klasörüne göre vaka dosyasının yolu (uzantısız).")]
        public string caseResource = DefaultCaseResource;

        public CaseSession Session { get; private set; }
        public OrbitCamera Orbit { get; private set; }
        public Camera Cam { get; private set; }

        readonly Dictionary<string, GameObject> objects = new Dictionary<string, GameObject>();
        readonly Dictionary<string, SceneObjectDef> defs = new Dictionary<string, SceneObjectDef>();

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        static void AutoStart()
        {
            if (FindAnyObjectByType<GameBootstrap>() == null)
                new GameObject("SonIfade").AddComponent<GameBootstrap>();
        }

        void Awake()
        {
            Application.targetFrameRate = 30;
            Screen.sleepTimeout = SleepTimeout.NeverSleep;
            Screen.orientation = ScreenOrientation.LandscapeLeft;

            var asset = Resources.Load<TextAsset>(caseResource);
            if (asset == null)
            {
                Debug.LogError("Vaka dosyası bulunamadı: Resources/" + caseResource + ".json");
                enabled = false;
                return;
            }

            data = JsonUtility.FromJson<CaseData>(asset.text);
            foreach (var e in CaseSession.Validate(data)) Debug.LogError("Vaka verisi: " + e);

            SetupCameraAndLight();
            Restart();
        }

        CaseData data;
        Transform sceneRoot;

        /// <summary>Vakayı baştan başlatır: önce başkomiser özellik seçimi, sonra brifing.</summary>
        public void Restart()
        {
            Session = null;
            if (sceneRoot != null) Destroy(sceneRoot.gameObject);
            sceneRoot = null;
            objects.Clear();
            defs.Clear();

            var oldUi = GetComponent<GameUI>();
            if (oldUi != null) Destroy(oldUi);
            gameObject.AddComponent<GameUI>().Init(this);
        }

        public CaseData Data => data;

        /// <summary>Seçilen başkomiser özellikleriyle vakayı başlatır ve sahneyi kurar.</summary>
        public void StartCase(IEnumerable<string> playerTraits)
        {
            Session = new CaseSession(data, playerTraits);
            BuildScene(data);
            RefreshVisibility();
        }

        void SetupCameraAndLight()
        {
            Cam = Camera.main;
            if (Cam == null)
            {
                var go = new GameObject("Main Camera") { tag = "MainCamera" };
                Cam = go.AddComponent<Camera>();
                go.AddComponent<AudioListener>();
            }
            Cam.clearFlags = CameraClearFlags.SolidColor;
            Cam.backgroundColor = new Color(0.07f, 0.09f, 0.16f); // gece laciverti
            Cam.nearClipPlane = 0.1f;
            Cam.farClipPlane = 100f;
            Orbit = Cam.gameObject.GetComponent<OrbitCamera>();
            if (Orbit == null) Orbit = Cam.gameObject.AddComponent<OrbitCamera>();

            if (FindAnyObjectByType<Light>() == null)
            {
                var sun = new GameObject("Ay Işığı").AddComponent<Light>();
                sun.type = LightType.Directional;
                sun.color = new Color(0.75f, 0.8f, 1f);
                sun.intensity = 0.6f;
                sun.shadows = LightShadows.Soft;
                sun.transform.rotation = Quaternion.Euler(50f, -30f, 0f);
            }

            // İç mekânın sarı ışığı
            var lamp = new GameObject("Fırın Lambası").AddComponent<Light>();
            lamp.type = LightType.Point;
            lamp.color = new Color(1f, 0.82f, 0.55f);
            lamp.range = 12f;
            lamp.intensity = 1.6f;
            lamp.transform.position = new Vector3(0f, 2.8f, 0.5f);

            RenderSettings.ambientLight = new Color(0.32f, 0.33f, 0.4f);
        }

        void BuildScene(CaseData caseData)
        {
            var root = new GameObject("Sahne").transform;
            sceneRoot = root;
            var materials = new Dictionary<string, Material>();
            foreach (var def in caseData.sceneObjects ?? new SceneObjectDef[0])
            {
                var go = GameObject.CreatePrimitive(PrimitiveFor(def.shape));
                go.name = def.id;
                go.transform.SetParent(root, false);
                go.transform.localPosition = Vec(def.position, Vector3.zero);
                go.transform.localScale = Vec(def.scale, Vector3.one);
                go.transform.localRotation = Quaternion.Euler(0f, def.rotationY, 0f);

                var renderer = go.GetComponent<Renderer>();
                var key = string.IsNullOrEmpty(def.color) ? "#FFFFFF" : def.color;
                if (!materials.TryGetValue(key, out var mat))
                {
                    mat = new Material(renderer.sharedMaterial) { name = "Renk " + key };
                    ColorUtility.TryParseHtmlString(key, out var c);
                    mat.color = c;
                    if (mat.HasProperty("_BaseColor")) mat.SetColor("_BaseColor", c); // URP
                    materials[key] = mat;
                }
                renderer.sharedMaterial = mat;

                if (!def.decor)
                {
                    var it = go.AddComponent<SceneInteractable>();
                    it.ObjectId = def.id;
                }

                objects[def.id] = go;
                defs[def.id] = def;
            }
        }

        static PrimitiveType PrimitiveFor(string shape)
        {
            switch (shape)
            {
                case "silindir": return PrimitiveType.Cylinder;
                case "kure": return PrimitiveType.Sphere;
                case "kapsul": return PrimitiveType.Capsule;
                default: return PrimitiveType.Cube;
            }
        }

        static Vector3 Vec(float[] a, Vector3 fallback) =>
            a != null && a.Length >= 3 ? new Vector3(a[0], a[1], a[2]) : fallback;

        /// <summary>Sonradan bulunan tanık gibi koşullu nesneleri gösterir/gizler.</summary>
        public void RefreshVisibility()
        {
            if (Session == null) return;
            foreach (var kv in objects)
                kv.Value.SetActive(Session.IsVisible(defs[kv.Key]));
        }

        public IEnumerable<KeyValuePair<SceneObjectDef, GameObject>> Interactables()
        {
            foreach (var kv in objects)
            {
                var def = defs[kv.Key];
                if (!def.decor && kv.Value.activeSelf) yield return new KeyValuePair<SceneObjectDef, GameObject>(def, kv.Value);
            }
        }

        /// <summary>Ekran noktasından (sol alt köşe orijinli) dokunulan etkileşimli nesneyi bulur.</summary>
        public SceneObjectDef Pick(Vector2 screenPoint)
        {
            var ray = Cam.ScreenPointToRay(screenPoint);
            if (Physics.Raycast(ray, out var hit, 200f))
            {
                var it = hit.collider.GetComponent<SceneInteractable>();
                if (it != null) return defs[it.ObjectId];
            }
            return null;
        }
    }

    public class SceneInteractable : MonoBehaviour
    {
        public string ObjectId;
    }
}
