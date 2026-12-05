using System;
using System.IO;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEngine;

namespace SmartCollar.Editor
{
    public static class SmartCollarDashboardBuild
    {
        private const string SimulatorScene =
            "Assets/SmartCollar/Scenes/SmartCollarSimulator.unity";

        [MenuItem("SmartCollar/Build Dashboard WebGL")]
        public static void BuildDashboardWebGL()
        {
            if (!File.Exists(SimulatorScene))
                throw new FileNotFoundException("The SmartCollar simulator scene was not found.", SimulatorScene);
            if (!BuildPipeline.IsBuildTargetSupported(BuildTargetGroup.WebGL, BuildTarget.WebGL))
                throw new InvalidOperationException(
                    "Install Unity's WebGL Build Support module before building the Flutter dashboard.");

            string outputPath = Path.GetFullPath(Path.Combine(
                Application.dataPath,
                "..",
                "..",
                "..",
                "frontend",
                "web",
                "unity",
                "smartcollar"));
            Directory.CreateDirectory(outputPath);

            string originalTemplate = PlayerSettings.WebGL.template;
            try
            {
                PlayerSettings.WebGL.template = "PROJECT:SmartCollarDashboard";
                BuildReport report = BuildPipeline.BuildPlayer(new BuildPlayerOptions
                {
                    scenes = new[] { SimulatorScene },
                    locationPathName = outputPath,
                    target = BuildTarget.WebGL,
                    options = BuildOptions.None
                });
                if (report.summary.result != BuildResult.Succeeded)
                    throw new InvalidOperationException(
                        $"The SmartCollar WebGL build failed with result {report.summary.result}.");
            }
            finally
            {
                PlayerSettings.WebGL.template = originalTemplate;
            }

            Debug.Log($"SmartCollar WebGL dashboard build completed at {outputPath}.");
        }
    }
}
