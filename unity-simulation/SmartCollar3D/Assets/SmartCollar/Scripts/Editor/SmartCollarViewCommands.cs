using System;
using System.Collections.Generic;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace SmartCollar.Editor
{
    /// <summary>
    /// Applies inspection views to the single prototype instance in the simulator scene.
    /// </summary>
    public static class SmartCollarViewCommands
    {
        private const string ScenePath = "Assets/SmartCollar/Scenes/SmartCollarSimulator.unity";
        private const string RootName = "SmartCollarPrototype";

        [MenuItem("SmartCollar/Views/Toggle Exploded View")]
        public static void ToggleExplodedView()
        {
            ApplyViewChange(
                "Toggle SmartCollar Exploded View",
                state => state.ToggleExplodedView(),
                explodedView: true);
        }

        [MenuItem("SmartCollar/Views/Toggle Enclosure Cutaway")]
        public static void ToggleEnclosureCutaway()
        {
            ApplyViewChange(
                "Toggle SmartCollar Enclosure Cutaway",
                state => state.ToggleEnclosureCutaway(),
                explodedView: false);
        }

        private static void ApplyViewChange(
            string undoName,
            Func<ElectronicsViewState, bool> change,
            bool explodedView)
        {
            Scene scene = SceneManager.GetActiveScene();
            if (!scene.IsValid() || scene.path != ScenePath)
            {
                EditorUtility.DisplayDialog(
                    "SmartCollar Views",
                    "Open Assets/SmartCollar/Scenes/SmartCollarSimulator.unity before using this view command.",
                    "OK");
                return;
            }

            GameObject prototypeRoot = null;
            int rootCount = 0;
            foreach (GameObject root in scene.GetRootGameObjects())
            {
                if (root.name != RootName)
                    continue;

                prototypeRoot = root;
                rootCount++;
            }

            if (rootCount != 1 || prototypeRoot == null)
            {
                EditorUtility.DisplayDialog(
                    "SmartCollar Views",
                    "Expected exactly one SmartCollarPrototype root in the active simulator scene.",
                    "OK");
                return;
            }

            ElectronicsViewState state = prototypeRoot.GetComponentInChildren<ElectronicsViewState>(true);
            if (state == null)
            {
                EditorUtility.DisplayDialog(
                    "SmartCollar Views",
                    "The prototype does not contain an ElectronicsViewState component. Rebuild the prototype first.",
                    "OK");
                return;
            }

            List<UnityEngine.Object> undoTargets = new List<UnityEngine.Object> { state };
            if (explodedView)
            {
                Transform[] parts = state.GetExplodedPartTransforms();
                for (int i = 0; i < parts.Length; i++)
                {
                    if (parts[i] != null)
                        undoTargets.Add(parts[i]);
                }
            }
            else
            {
                if (state.EnclosureShell != null)
                    undoTargets.Add(state.EnclosureShell);
                if (state.EnclosureLid != null)
                    undoTargets.Add(state.EnclosureLid);
            }

            bool isPlaying = EditorApplication.isPlaying;
            if (!isPlaying)
                Undo.RecordObjects(undoTargets.ToArray(), undoName);

            bool changed = change(state);
            if (!changed || isPlaying)
                return;

            EditorUtility.SetDirty(state);
            PrefabUtility.RecordPrefabInstancePropertyModifications(state);
            EditorSceneManager.MarkSceneDirty(scene);
            if (!EditorSceneManager.SaveScene(scene))
                Debug.LogError("SmartCollarViewCommands: Could not save the simulator scene after changing the view.");
        }
    }
}
