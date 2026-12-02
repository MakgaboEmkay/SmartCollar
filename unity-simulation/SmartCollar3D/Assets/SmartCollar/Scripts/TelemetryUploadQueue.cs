using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.ComponentModel;
using UnityEngine;

namespace SmartCollar
{
    public sealed class TelemetryUploadQueue
    {
        private readonly string filePath;
        private TelemetryQueueFile state;

        public string FilePath => filePath;
        public int Count => state.readings.Count;
        public int RejectedCount => state.readings.Count(
            item => !string.IsNullOrEmpty(item.rejectionReason));

        public TelemetryUploadQueue(string filePath = null)
        {
            this.filePath = string.IsNullOrWhiteSpace(filePath)
                ? Path.Combine(Application.persistentDataPath, "smartcollar-telemetry-queue.json")
                : filePath;
            Load();
        }

        public TelemetryQueueEntry Enqueue(TelemetryReadingPayload reading)
        {
            if (reading == null)
                throw new ArgumentNullException(nameof(reading));

            string readingJson = reading.ToJson();
            TelemetryQueueEntry existing = state.readings.FirstOrDefault(
                item => string.Equals(item.eventUuid, reading.eventUuid, StringComparison.Ordinal));
            if (existing != null)
                return existing;

            TelemetryQueueEntry entry = new TelemetryQueueEntry
            {
                eventUuid = reading.eventUuid,
                readingJson = readingJson,
                rejectionReason = string.Empty
            };
            state.readings.Add(entry);
            try
            {
                Save();
            }
            catch
            {
                state.readings.Remove(entry);
                throw;
            }
            return entry;
        }

        public List<TelemetryQueueEntry> GetNextBatch(int maximumCount)
        {
            if (maximumCount < 1)
                throw new ArgumentOutOfRangeException(nameof(maximumCount));

            return state.readings
                .Where(item => string.IsNullOrEmpty(item.rejectionReason))
                .Take(maximumCount)
                .ToList();
        }

        public List<TelemetryQueueEntry> GetRejectedEntries()
        {
            return state.readings
                .Where(item => !string.IsNullOrEmpty(item.rejectionReason))
                .ToList();
        }

        public TelemetryQueueEntry FindByEventUuid(string eventUuid)
        {
            return state.readings.FirstOrDefault(
                item => string.Equals(item.eventUuid, eventUuid, StringComparison.Ordinal));
        }

        public TelemetryUploadSummary ApplyResponse(
            IList<TelemetryQueueEntry> submitted,
            TelemetryBatchResponsePayload response)
        {
            if (submitted == null)
                throw new ArgumentNullException(nameof(submitted));
            if (response == null || response.results == null)
                throw new ArgumentException("The backend response did not contain reading results.", nameof(response));

            Dictionary<string, TelemetryReadingResultPayload> results =
                new Dictionary<string, TelemetryReadingResultPayload>(StringComparer.Ordinal);
            foreach (TelemetryReadingResultPayload result in response.results)
            {
                if (result != null && !string.IsNullOrEmpty(result.eventUuid))
                    results[result.eventUuid] = result;
            }

            int acceptedCount = 0;
            int duplicateCount = 0;
            int rejectedCount = 0;
            string firstRejectionReason = null;
            bool changed = false;
            List<QueueEntrySnapshot> snapshots = new List<QueueEntrySnapshot>();
            HashSet<TelemetryQueueEntry> snapshottedEntries =
                new HashSet<TelemetryQueueEntry>();

            foreach (TelemetryQueueEntry sentEntry in submitted)
            {
                TelemetryQueueEntry queuedEntry = state.readings.FirstOrDefault(
                    item => string.Equals(item.eventUuid, sentEntry.eventUuid, StringComparison.Ordinal));
                if (queuedEntry == null)
                    continue;
                if (snapshottedEntries.Add(queuedEntry))
                {
                    snapshots.Add(new QueueEntrySnapshot(
                        queuedEntry,
                        state.readings.IndexOf(queuedEntry),
                        queuedEntry.rejectionReason));
                }

                TelemetryReadingResultPayload result;
                if (!results.TryGetValue(sentEntry.eventUuid, out result))
                {
                    queuedEntry.rejectionReason = "The backend did not return a result for this reading.";
                    rejectedCount++;
                    changed = true;
                    if (firstRejectionReason == null)
                        firstRejectionReason = queuedEntry.rejectionReason;
                    continue;
                }

                string status = result.status ?? string.Empty;
                if (string.Equals(status, "ACCEPTED", StringComparison.OrdinalIgnoreCase))
                {
                    state.readings.Remove(queuedEntry);
                    acceptedCount++;
                    changed = true;
                }
                else if (string.Equals(status, "DUPLICATE", StringComparison.OrdinalIgnoreCase))
                {
                    state.readings.Remove(queuedEntry);
                    duplicateCount++;
                    changed = true;
                }
                else
                {
                    queuedEntry.rejectionReason = string.IsNullOrWhiteSpace(result.reason)
                        ? "The backend rejected this reading."
                        : LimitReason(result.reason);
                    rejectedCount++;
                    changed = true;
                    if (firstRejectionReason == null)
                        firstRejectionReason = queuedEntry.rejectionReason;
                }
            }

            if (changed)
            {
                try
                {
                    Save();
                }
                catch
                {
                    foreach (QueueEntrySnapshot snapshot in snapshots)
                        snapshot.Entry.rejectionReason = snapshot.RejectionReason;
                    foreach (QueueEntrySnapshot snapshot in snapshots.OrderBy(item => item.Index))
                    {
                        if (!state.readings.Contains(snapshot.Entry))
                            state.readings.Insert(snapshot.Index, snapshot.Entry);
                    }
                    throw;
                }
            }

            return new TelemetryUploadSummary(
                acceptedCount, duplicateCount, rejectedCount, firstRejectionReason);
        }

        private void Load()
        {
            if (!File.Exists(filePath))
            {
                state = new TelemetryQueueFile();
                return;
            }

            try
            {
                byte[] savedBytes = File.ReadAllBytes(filePath);
                bool needsEncryption = !QueueFileProtection.IsProtected(savedBytes);
                byte[] jsonBytes = needsEncryption
                    ? savedBytes
                    : QueueFileProtection.Unprotect(savedBytes);
                string json = Encoding.UTF8.GetString(jsonBytes);
                state = JsonUtility.FromJson<TelemetryQueueFile>(json);
                if (state == null || state.readings == null)
                    throw new InvalidDataException("The saved queue does not contain a readings list.");
                foreach (TelemetryQueueEntry entry in state.readings)
                {
                    if (entry == null ||
                        string.IsNullOrEmpty(entry.eventUuid) ||
                        string.IsNullOrEmpty(entry.readingJson))
                        throw new InvalidDataException("The saved queue contains an incomplete reading.");
                }
                if (needsEncryption)
                    Save();
            }
            catch (Exception exception) when (
                exception is IOException ||
                exception is UnauthorizedAccessException ||
                exception is ArgumentException ||
                exception is InvalidDataException)
            {
                throw new IOException("The persisted telemetry queue could not be loaded.", exception);
            }
        }

        private void Save()
        {
            string directory = Path.GetDirectoryName(filePath);
            if (!string.IsNullOrEmpty(directory))
                Directory.CreateDirectory(directory);

            string temporaryPath = filePath + ".tmp";
            byte[] plaintext = Encoding.UTF8.GetBytes(JsonUtility.ToJson(state));
            byte[] protectedBytes;
            try
            {
                protectedBytes = QueueFileProtection.Protect(plaintext);
            }
            finally
            {
                Array.Clear(plaintext, 0, plaintext.Length);
            }
            File.WriteAllBytes(temporaryPath, protectedBytes);
            if (File.Exists(filePath))
                File.Replace(temporaryPath, filePath, null);
            else
                File.Move(temporaryPath, filePath);
        }

        private static string LimitReason(string reason)
        {
            const int maximumLength = 180;
            string trimmed = reason.Trim();
            return trimmed.Length <= maximumLength
                ? trimmed
                : trimmed.Substring(0, maximumLength);
        }

        private sealed class QueueEntrySnapshot
        {
            public readonly TelemetryQueueEntry Entry;
            public readonly int Index;
            public readonly string RejectionReason;

            public QueueEntrySnapshot(
                TelemetryQueueEntry entry, int index, string rejectionReason)
            {
                Entry = entry;
                Index = index;
                RejectionReason = rejectionReason;
            }
        }
    }

    internal static class QueueFileProtection
    {
        private static readonly byte[] Header = Encoding.ASCII.GetBytes("SCQ1");
        private const uint UiForbidden = 0x1;

        [StructLayout(LayoutKind.Sequential)]
        private struct DataBlob
        {
            public int Size;
            public IntPtr Data;
        }

        [DllImport("crypt32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        private static extern bool CryptProtectData(
            ref DataBlob input,
            string description,
            IntPtr optionalEntropy,
            IntPtr reserved,
            IntPtr prompt,
            uint flags,
            out DataBlob output);

        [DllImport("crypt32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        private static extern bool CryptUnprotectData(
            ref DataBlob input,
            out IntPtr description,
            IntPtr optionalEntropy,
            IntPtr reserved,
            IntPtr prompt,
            uint flags,
            out DataBlob output);

        [DllImport("kernel32.dll")]
        private static extern IntPtr LocalFree(IntPtr memory);

        public static bool IsProtected(byte[] value)
        {
            if (value == null || value.Length < Header.Length)
                return false;
            for (int i = 0; i < Header.Length; i++)
            {
                if (value[i] != Header[i])
                    return false;
            }
            return true;
        }

        public static byte[] Protect(byte[] plaintext)
        {
            EnsureWindows();
            DataBlob input;
            GCHandle inputPin;
            input = Pin(plaintext, out inputPin);
            DataBlob output = new DataBlob();
            try
            {
                if (!CryptProtectData(
                    ref input,
                    "SmartCollar simulator queue",
                    IntPtr.Zero,
                    IntPtr.Zero,
                    IntPtr.Zero,
                    UiForbidden,
                    out output))
                    throw new IOException(
                        "Windows could not protect the simulator telemetry queue.",
                        new Win32Exception(Marshal.GetLastWin32Error()));

                byte[] protectedValue = new byte[Header.Length + output.Size];
                Buffer.BlockCopy(Header, 0, protectedValue, 0, Header.Length);
                Marshal.Copy(output.Data, protectedValue, Header.Length, output.Size);
                return protectedValue;
            }
            finally
            {
                if (output.Data != IntPtr.Zero)
                    LocalFree(output.Data);
                inputPin.Free();
            }
        }

        public static byte[] Unprotect(byte[] protectedValue)
        {
            EnsureWindows();
            if (!IsProtected(protectedValue))
                throw new InvalidDataException("The simulator queue protection header is invalid.");

            byte[] ciphertext = new byte[protectedValue.Length - Header.Length];
            Buffer.BlockCopy(protectedValue, Header.Length, ciphertext, 0, ciphertext.Length);
            DataBlob input;
            GCHandle inputPin;
            input = Pin(ciphertext, out inputPin);
            DataBlob output = new DataBlob();
            IntPtr description = IntPtr.Zero;
            try
            {
                if (!CryptUnprotectData(
                    ref input,
                    out description,
                    IntPtr.Zero,
                    IntPtr.Zero,
                    IntPtr.Zero,
                    UiForbidden,
                    out output))
                    throw new IOException(
                        "Windows could not decrypt the simulator telemetry queue.",
                        new Win32Exception(Marshal.GetLastWin32Error()));

                byte[] plaintext = new byte[output.Size];
                Marshal.Copy(output.Data, plaintext, 0, output.Size);
                return plaintext;
            }
            finally
            {
                if (description != IntPtr.Zero)
                    LocalFree(description);
                if (output.Data != IntPtr.Zero)
                    LocalFree(output.Data);
                inputPin.Free();
                Array.Clear(ciphertext, 0, ciphertext.Length);
            }
        }

        private static DataBlob Pin(byte[] value, out GCHandle pin)
        {
            pin = GCHandle.Alloc(value, GCHandleType.Pinned);
            return new DataBlob
            {
                Size = value.Length,
                Data = pin.AddrOfPinnedObject()
            };
        }

        private static void EnsureWindows()
        {
#if !UNITY_EDITOR_WIN && !UNITY_STANDALONE_WIN
            throw new IOException(
                "The simulator queue requires Windows DPAPI protection on this build target.",
                new PlatformNotSupportedException());
#endif
        }
    }
}
