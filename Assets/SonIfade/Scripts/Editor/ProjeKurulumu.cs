using System.IO;
using SonIfade.Game;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace SonIfade.EditorTools
{
    /// <summary>
    /// Projeyi ilk açılışta hazırlar: ana sahneyi oluşturur, derleme listesine ekler ve Android ayarlarını uygular.
    /// Menüden elle de çalıştırılabilir: Son İfade > Projeyi Hazırla.
    /// </summary>
    [InitializeOnLoad]
    public static class ProjeKurulumu
    {
        public const string ScenePath = "Assets/SonIfade/Scenes/Bolum1.unity";

        static ProjeKurulumu()
        {
            // Bulut derlemesinde (batch mode) kurulum CIDerleme tarafından yapılır.
            if (Application.isBatchMode) return;

            // Unity tam yüklendikten sonra, sahne henüz yoksa bir kez çalışır.
            EditorApplication.delayCall += () =>
            {
                if (!EditorApplication.isPlayingOrWillChangePlaymode && !File.Exists(ScenePath)) Hazirla();
            };
        }

        [MenuItem("Son İfade/Projeyi Hazırla")]
        public static void Hazirla()
        {
            AndroidAyarlari();
            SahneyiOlustur();
            Debug.Log("Son İfade: proje hazırlandı. Sahne: " + ScenePath);
        }

        [MenuItem("Son İfade/Android Ayarlarını Uygula")]
        public static void AndroidAyarlari()
        {
            PlayerSettings.companyName = "SonIfadeStudio";
            PlayerSettings.productName = "Son İfade";
            PlayerSettings.SetApplicationIdentifier(UnityEditor.Build.NamedBuildTarget.Android, "com.sonifade.oyun");
            PlayerSettings.bundleVersion = "0.1.0";
            PlayerSettings.Android.bundleVersionCode = 1;

            // Yatay ekran
            PlayerSettings.defaultInterfaceOrientation = UIOrientation.AutoRotation;
            PlayerSettings.allowedAutorotateToPortrait = false;
            PlayerSettings.allowedAutorotateToPortraitUpsideDown = false;
            PlayerSettings.allowedAutorotateToLandscapeLeft = true;
            PlayerSettings.allowedAutorotateToLandscapeRight = true;

            // Google Play: 64 bit (ARM64) zorunlu, IL2CPP gerekir.
            PlayerSettings.SetScriptingBackend(UnityEditor.Build.NamedBuildTarget.Android, ScriptingImplementation.IL2CPP);
            PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;
            // Google Play 31 Ağustos 2026'dan itibaren API 36 (Android 16) hedeflenmesini istiyor.
            PlayerSettings.Android.minSdkVersion = (AndroidSdkVersions)26;
            PlayerSettings.Android.targetSdkVersion = (AndroidSdkVersions)36;

            EditorUserBuildSettings.buildAppBundle = true; // Play Store için .aab
            AssetDatabase.SaveAssets();
        }

        [MenuItem("Son İfade/Bölüm 1 Sahnesini Oluştur")]
        public static void SahneyiOlustur()
        {
            if (!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;
            if (!File.Exists(ScenePath))
            {
                Directory.CreateDirectory(Path.GetDirectoryName(ScenePath));
                var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
                new GameObject("SonIfade").AddComponent<GameBootstrap>();
                EditorSceneManager.SaveScene(scene, ScenePath);
            }
            else
            {
                EditorSceneManager.OpenScene(ScenePath);
            }

            EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene(ScenePath, true) };
        }
    }
}
