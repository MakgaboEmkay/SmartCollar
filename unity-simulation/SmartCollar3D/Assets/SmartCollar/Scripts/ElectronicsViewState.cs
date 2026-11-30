using System;
using System.Collections.Generic;
using UnityEngine;

namespace SmartCollar
{
    /// <summary>
    /// Stores original component positions so editor exploded-view toggles are reversible.
    /// </summary>
    public sealed class ElectronicsViewState : MonoBehaviour
    {
        [Serializable]
        private sealed class ExplodedPart
        {
            public Transform transform;
            public Vector3 originalLocalPosition;
            public Vector3 explodedOffset;
        }

        [SerializeField] private List<ExplodedPart> explodedParts = new List<ExplodedPart>();
        [SerializeField] private GameObject enclosureShell;
        [SerializeField] private GameObject enclosureLid;
        [SerializeField] private bool isExploded;

        public bool IsExploded => isExploded;
        public GameObject EnclosureShell => enclosureShell;
        public GameObject EnclosureLid => enclosureLid;

        public Transform[] GetExplodedPartTransforms()
        {
            Transform[] transforms = new Transform[explodedParts.Count];
            for (int i = 0; i < explodedParts.Count; i++)
                transforms[i] = explodedParts[i] != null ? explodedParts[i].transform : null;
            return transforms;
        }

        public void ClearExplodedParts()
        {
            explodedParts.Clear();
            isExploded = false;
        }

        public void RegisterExplodedPart(Transform part, Vector3 explodedOffset)
        {
            if (part == null)
                throw new ArgumentNullException(nameof(part));

            explodedParts.Add(new ExplodedPart
            {
                transform = part,
                originalLocalPosition = part.localPosition,
                explodedOffset = explodedOffset
            });
        }

        public void ConfigureCutaway(GameObject shell, GameObject lid)
        {
            if (shell == null)
                throw new ArgumentNullException(nameof(shell));
            if (lid == null)
                throw new ArgumentNullException(nameof(lid));

            enclosureShell = shell;
            enclosureLid = lid;
        }

        public bool ToggleExplodedView()
        {
            if (explodedParts.Count == 0)
            {
                Debug.LogError("ElectronicsViewState: No internal parts have been registered.", this);
                return false;
            }

            for (int i = 0; i < explodedParts.Count; i++)
            {
                if (explodedParts[i] == null || explodedParts[i].transform == null)
                {
                    Debug.LogError("ElectronicsViewState: An exploded-view part reference is missing.", this);
                    return false;
                }
            }

            isExploded = !isExploded;
            for (int i = 0; i < explodedParts.Count; i++)
            {
                ExplodedPart part = explodedParts[i];
                part.transform.localPosition = isExploded
                    ? part.originalLocalPosition + part.explodedOffset
                    : part.originalLocalPosition;
            }

            return true;
        }

        public bool ToggleEnclosureCutaway()
        {
            if (enclosureShell == null || enclosureLid == null)
            {
                Debug.LogError("ElectronicsViewState: The enclosure shell or lid reference is missing.", this);
                return false;
            }

            bool showEnclosure = !enclosureShell.activeSelf || !enclosureLid.activeSelf;
            enclosureShell.SetActive(showEnclosure);
            enclosureLid.SetActive(showEnclosure);
            return true;
        }
    }
}
