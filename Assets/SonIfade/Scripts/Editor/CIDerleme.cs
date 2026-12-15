using System;
using System.IO;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace SonIfade.EditorTools
{
    /// <summary>
    /// GitHub Actions (GameCI) için Android APK derlemesi.
    /// Unity'yi komut satırından çalıştırır: -executeMethod SonIfade.EditorTools.CIDerleme.Android
    /// GameCI çıkış yolunu -customBuildPath ile verir; verilmezse Builds/Android/SonIfade.apk kullanılır.
    /// </summary>
    public static class CIDerleme
    {
        public static void Android()
        {
            try
            {
                string yol = Arguman("-customBuildPath");
                if (string.IsNullOrEmpty(yol)) yol = "Builds/Android/SonIfade.apk";
                if (!yol.EndsWith(".apk", StringComparison.OrdinalIgnoreCase)) yol = Path.Combine(yol, "SonIfade.apk");
                Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(yol)));

                ProjeKurulumu.AndroidAyarlari();
                SahneyiHazirla();

                // Telefona doğrudan kurulabilen APK (Play Store için .aab ayrıca üretilecek).
                EditorUserBuildSettings.buildAppBundle = false;

                var secenekler = new BuildPlayerOptions
                {
                    scenes = new[] { ProjeKurulumu.ScenePath },
                    locationPathName = yol,
                    target = BuildTarget.Android,
                    options = BuildOptions.None,
                };

                BuildReport rapor = BuildPipeline.BuildPlayer(secenekler);
                var ozet = rapor.summary;
                Debug.Log($"Son İfade derleme sonucu: {ozet.result}, hata: {ozet.totalErrors}, boyut: {ozet.totalSize} bayt, yol: {yol}");
                if (ozet.result != BuildResult.Succeeded) EditorApplication.Exit(1);
            }
            catch (Exception e)
            {
                Debug.LogException(e);
                EditorApplication.Exit(1);
            }
        }

        static void SahneyiHazirla()
        {
            string tamYol = ProjeKurulumu.ScenePath;
            if (!File.Exists(tamYol))
            {
                Directory.CreateDirectory(Path.GetDirectoryName(tamYol));
                var sahne = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
                new GameObject("SonIfade").AddComponent<SonIfade.Game.GameBootstrap>();
                if (!EditorSceneManager.SaveScene(sahne, tamYol)) throw new Exception("Sahne kaydedilemedi: " + tamYol);
                AssetDatabase.Refresh();
            }
            EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene(tamYol, true) };
        }

        static string Arguman(string ad)
        {
            string[] args = Environment.GetCommandLineArgs();
            for (int i = 0; i < args.Length - 1; i++)
                if (args[i] == ad) return args[i + 1];
            return null;
        }
    }
}
