using System;
using System.Collections;
using System.Text;
using UnityEngine.Networking;

namespace SmartCollar
{
    public interface ITelemetryHttpTransport
    {
        IEnumerator SendAsync(
            string url,
            string authorizationHeader,
            string requestBody,
            Action<TelemetryHttpResponse> completed);
    }

    public sealed class UnityTelemetryHttpTransport : ITelemetryHttpTransport
    {
        private const int RequestTimeoutSeconds = 20;

        public IEnumerator SendAsync(
            string url,
            string authorizationHeader,
            string requestBody,
            Action<TelemetryHttpResponse> completed)
        {
            if (string.IsNullOrWhiteSpace(url))
                throw new ArgumentException("A telemetry endpoint URL is required.", nameof(url));
            if (completed == null)
                throw new ArgumentNullException(nameof(completed));

            byte[] body = Encoding.UTF8.GetBytes(requestBody ?? string.Empty);
            using (UnityWebRequest request = new UnityWebRequest(url, UnityWebRequest.kHttpVerbPOST))
            {
                request.uploadHandler = new UploadHandlerRaw(body);
                request.downloadHandler = new DownloadHandlerBuffer();
                request.timeout = RequestTimeoutSeconds;
                request.SetRequestHeader("Content-Type", "application/json");
                request.SetRequestHeader("Accept", "application/json");
                request.SetRequestHeader("Authorization", authorizationHeader);
                yield return request.SendWebRequest();

                bool networkError =
                    request.result == UnityWebRequest.Result.ConnectionError ||
                    request.result == UnityWebRequest.Result.DataProcessingError;
                completed(new TelemetryHttpResponse(
                    request.responseCode,
                    request.downloadHandler != null ? request.downloadHandler.text : string.Empty,
                    networkError));
            }
        }
    }
}
