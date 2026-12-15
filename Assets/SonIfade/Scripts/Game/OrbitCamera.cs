using UnityEngine;

namespace SonIfade.Game
{
    /// <summary>
    /// Diorama kamerası: sahnenin etrafında döner ve yakınlaşır.
    /// Tek parmak sürükleme ve dokunma GameUI üzerinden gelir (IMGUI olayları; eski ve yeni giriş sisteminde çalışır).
    /// İki parmakla yakınlaştırma yalnızca eski giriş sistemi (Input Manager) açıksa çalışır; her durumda +/- düğmeleri vardır.
    /// </summary>
    public class OrbitCamera : MonoBehaviour
    {
        public Vector3 target = new Vector3(0f, 0.6f, 1.8f);
        public float yaw = 0f;
        public float pitch = 38f;
        public float distance = 13f;
        public float minDistance = 5f;
        public float maxDistance = 20f;
        public float minPitch = 12f;
        public float maxPitch = 75f;
        public float degreesPerPixel = 0.25f;

        /// <summary>İki parmakla yakınlaştırma sürerken tek parmak sürüklemesi yok sayılır.</summary>
        public bool IsPinching { get; private set; }

        public void Rotate(Vector2 pixelDelta)
        {
            if (IsPinching) return;
            yaw += pixelDelta.x * degreesPerPixel;
            pitch = Mathf.Clamp(pitch + pixelDelta.y * degreesPerPixel, minPitch, maxPitch);
        }

        public void Zoom(float amount)
        {
            distance = Mathf.Clamp(distance + amount, minDistance, maxDistance);
        }

        void Update()
        {
#if ENABLE_LEGACY_INPUT_MANAGER
            if (Input.touchCount == 2)
            {
                var a = Input.GetTouch(0);
                var b = Input.GetTouch(1);
                float now = (a.position - b.position).magnitude;
                float before = ((a.position - a.deltaPosition) - (b.position - b.deltaPosition)).magnitude;
                Zoom((before - now) * 0.02f);
                IsPinching = true;
            }
            else if (Input.touchCount == 0)
            {
                IsPinching = false;
            }
#endif
        }

        void LateUpdate()
        {
            var rot = Quaternion.Euler(pitch, yaw, 0f);
            transform.position = target + rot * new Vector3(0f, 0f, -distance);
            transform.LookAt(target);
        }
    }
}
