using System;
using System.Collections.Generic;
using System.Globalization;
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
        public const int MaximumQueueEntries = 100000;

        private readonly string filePath;
        private readonly string backupPath;
        private readonly int maximumQueueEntries;
        private TelemetryQueueFile state;

        public string FilePath => filePath;
        public int Count => state.readings.Count;
        public int RejectedCount => state.readings.Count(
            item => !string.IsNullOrEmpty(item.rejectionReason));
        public int LocalEventCount => state.localEvents.Count;
        public int SynchronizationFailureCount => state.synchronizationFailureCount;
        public string[] AppliedRetryCommandIds =>
            state.appliedRetryCommandIds.ToArray();
        public DateTime? LastSuccessfulSyncAtUtc => ParseUtc(state.lastSuccessfulSyncAtUtc);
        public DateTime? OldestPendingMeasuredAtUtc => state.readings
            .Select(item => ReadMeasuredAt(item.readingJson))
            .Where(item => item.HasValue)
            .Select(item => item.Value)
            .OrderBy(item => item)
            .Select(item => (DateTime?)item)
            .FirstOrDefault();

        public TelemetryUploadQueue(string filePath = null)
            : this(filePath, MaximumQueueEntries)
        {
        }

        public TelemetryUploadQueue(string filePath, int maximumQueueEntries)
        {
            if (maximumQueueEntries < 1 || maximumQueueEntries > MaximumQueueEntries)
                throw new ArgumentOutOfRangeException(nameof(maximumQueueEntries));

            this.filePath = string.IsNullOrWhiteSpace(filePath)
                ? Path.Combine(Application.persistentDataPath, "smartcollar-telemetry-queue.json")
                : filePath;
            backupPath = this.filePath + ".bak";
            this.maximumQueueEntries = maximumQueueEntries;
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
            if (state.readings.Count >= maximumQueueEntries)
                throw new InvalidOperationException(
                    "The local telemetry queue is full; the new reading was not retained.");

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

        public List<SimulatorRejectedReadingReportPayload> GetRejectedReports(
            int maximumCount = 1000)
        {
            if (maximumCount < 1)
                throw new ArgumentOutOfRangeException(nameof(maximumCount));
            return state.readings
                .Where(item => !string.IsNullOrEmpty(item.rejectionReason))
                .Take(maximumCount)
                .Select(item => new SimulatorRejectedReadingReportPayload
                {
                    eventUuid = item.eventUuid,
                    reasonCode = "BACKEND_REJECTED"
                })
                .ToList();
        }

        public List<TelemetryLocalEventEntry> GetPendingLocalEvents(int maximumCount)
        {
            if (maximumCount < 1)
                throw new ArgumentOutOfRangeException(nameof(maximumCount));
            return state.localEvents
                .Where(item => string.Equals(
                    item.backendSyncStatus, "PENDING", StringComparison.Ordinal))
                .Take(maximumCount)
                .ToList();
        }

        public List<TelemetryLocalEventEntry> GetLocalEventHistory()
        {
            return state.localEvents
                .Select(item => new TelemetryLocalEventEntry
                {
                    eventUuid = item.eventUuid,
                    occurredAtUtc = item.occurredAtUtc,
                    eventType = item.eventType,
                    backendSyncStatus = item.backendSyncStatus,
                    responseStatus = item.responseStatus
                })
                .ToList();
        }

        public bool RecordLocalEvent(
            string eventUuid,
            DateTime occurredAtUtc,
            string eventType)
        {
            if (!Guid.TryParse(eventUuid, out Guid parsedUuid))
                throw new ArgumentException("A valid local event UUID is required.", nameof(eventUuid));
            if (!string.Equals(eventType, "SIMULATOR_TEST_ONLY", StringComparison.Ordinal))
                throw new ArgumentException("Only test-only simulator events are supported.", nameof(eventType));

            string canonicalUuid = parsedUuid.ToString("D");
            if (state.localEvents.Any(item => string.Equals(
                item.eventUuid, canonicalUuid, StringComparison.OrdinalIgnoreCase)))
                return false;
            if (state.localEvents.Count >= 1000)
                throw new InvalidOperationException(
                    "The local event history is full; existing events were preserved.");

            TelemetryLocalEventEntry entry = new TelemetryLocalEventEntry
            {
                eventUuid = canonicalUuid,
                occurredAtUtc = occurredAtUtc.ToUniversalTime().ToString(
                    "o", CultureInfo.InvariantCulture),
                eventType = eventType,
                backendSyncStatus = "PENDING",
                responseStatus = "PENDING"
            };
            state.localEvents.Add(entry);
            try
            {
                Save();
            }
            catch
            {
                state.localEvents.Remove(entry);
                throw;
            }
            return true;
        }

        public bool SetLocalEventResponseStatus(string eventUuid, string responseStatus)
        {
            if (string.IsNullOrWhiteSpace(eventUuid))
                throw new ArgumentException("An event UUID is required.", nameof(eventUuid));
            if (responseStatus != "ACTIVE" && responseStatus != "ACKNOWLEDGED")
                throw new ArgumentException("Unsupported local response state.", nameof(responseStatus));

            TelemetryLocalEventEntry entry = state.localEvents.FirstOrDefault(item =>
                string.Equals(item.eventUuid, eventUuid, StringComparison.OrdinalIgnoreCase));
            if (entry == null ||
                string.Equals(entry.responseStatus, responseStatus, StringComparison.Ordinal))
                return false;
            if (responseStatus == "ACTIVE" && entry.responseStatus != "PENDING")
                return false;
            if (responseStatus == "ACKNOWLEDGED" && entry.responseStatus != "ACTIVE")
                return false;

            string previousStatus = entry.responseStatus;
            entry.responseStatus = responseStatus;
            try
            {
                Save();
            }
            catch
            {
                entry.responseStatus = previousStatus;
                throw;
            }
            return true;
        }

        public void MarkLocalEventsSynchronized(IEnumerable<string> eventUuids)
        {
            SetLocalEventSyncStatus(eventUuids, "SYNCED");
        }

        public void MarkLocalEventsRejected(IEnumerable<string> eventUuids)
        {
            SetLocalEventSyncStatus(eventUuids, "REJECTED");
        }

        private void SetLocalEventSyncStatus(
            IEnumerable<string> eventUuids,
            string synchronizationStatus)
        {
            if (eventUuids == null)
                throw new ArgumentNullException(nameof(eventUuids));
            HashSet<string> ids = new HashSet<string>(
                eventUuids, StringComparer.OrdinalIgnoreCase);
            List<TelemetryLocalEventEntry> changed = state.localEvents
                .Where(item => ids.Contains(item.eventUuid) && item.backendSyncStatus == "PENDING")
                .ToList();
            if (changed.Count == 0)
                return;

            foreach (TelemetryLocalEventEntry entry in changed)
                entry.backendSyncStatus = synchronizationStatus;
            try
            {
                Save();
            }
            catch
            {
                foreach (TelemetryLocalEventEntry entry in changed)
                    entry.backendSyncStatus = "PENDING";
                throw;
            }
        }

        public bool ApplyRetryCommand(string commandId, string eventUuid)
        {
            if (!Guid.TryParse(commandId, out Guid parsedCommandId))
                throw new ArgumentException("A valid retry command ID is required.", nameof(commandId));
            if (!Guid.TryParse(eventUuid, out Guid parsedEventUuid))
                throw new ArgumentException("A valid event UUID is required.", nameof(eventUuid));

            string canonicalCommandId = parsedCommandId.ToString("D");
            if (state.appliedRetryCommandIds.Contains(
                canonicalCommandId, StringComparer.OrdinalIgnoreCase))
                return false;
            if (state.appliedRetryCommandIds.Count >= 1000)
                return false;

            TelemetryQueueEntry entry = FindByEventUuid(parsedEventUuid.ToString("D"));
            if (entry == null || string.IsNullOrEmpty(entry.rejectionReason))
                return false;
            string previousReason = entry == null ? null : entry.rejectionReason;
            entry.rejectionReason = string.Empty;
            state.appliedRetryCommandIds.Add(canonicalCommandId);
            try
            {
                Save();
            }
            catch
            {
                state.appliedRetryCommandIds.Remove(canonicalCommandId);
                entry.rejectionReason = previousReason;
                throw;
            }
            return true;
        }

        public void AcknowledgeAppliedRetryCommands()
        {
            if (state.appliedRetryCommandIds.Count == 0)
                return;

            List<string> previousIds = new List<string>(state.appliedRetryCommandIds);
            state.appliedRetryCommandIds.Clear();
            try
            {
                Save();
            }
            catch
            {
                state.appliedRetryCommandIds.AddRange(previousIds);
                throw;
            }
        }

        public void RecordSynchronizationFailure()
        {
            if (state.synchronizationFailureCount >= 1000000)
                return;
            int previousCount = state.synchronizationFailureCount;
            state.synchronizationFailureCount++;
            try
            {
                Save();
            }
            catch
            {
                state.synchronizationFailureCount = previousCount;
                throw;
            }
        }

        public bool RetryRejected(string eventUuid)
        {
            if (string.IsNullOrWhiteSpace(eventUuid))
                throw new ArgumentException("An event UUID is required.", nameof(eventUuid));

            TelemetryQueueEntry entry = FindByEventUuid(eventUuid);
            if (entry == null || string.IsNullOrEmpty(entry.rejectionReason))
                return false;

            string previousReason = entry.rejectionReason;
            entry.rejectionReason = string.Empty;
            try
            {
                Save();
            }
            catch
            {
                entry.rejectionReason = previousReason;
                throw;
            }
            return true;
        }

        public TelemetryUploadSummary ApplyResponse(
            IList<TelemetryQueueEntry> submitted,
            TelemetryBatchResponsePayload response,
            DateTime? successfulSyncAtUtc = null)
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
            string previousSyncAtUtc = state.lastSuccessfulSyncAtUtc;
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

            if (successfulSyncAtUtc.HasValue && (acceptedCount > 0 || duplicateCount > 0))
            {
                state.lastSuccessfulSyncAtUtc = successfulSyncAtUtc.Value
                    .ToUniversalTime()
                    .ToString("o", CultureInfo.InvariantCulture);
                changed = true;
            }

            if (changed)
            {
                try
                {
                    Save();
                }
                catch
                {
                    state.lastSuccessfulSyncAtUtc = previousSyncAtUtc;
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
            string temporaryPath = filePath + ".tmp";
            List<PersistedSnapshot> snapshots = new List<PersistedSnapshot>();
            Exception firstFailure = null;
            ReadSnapshot(filePath, 0, snapshots, ref firstFailure);
            ReadSnapshot(temporaryPath, 1, snapshots, ref firstFailure);
            ReadSnapshot(backupPath, 2, snapshots, ref firstFailure);

            if (snapshots.Count == 0)
            {
                if (File.Exists(filePath) ||
                    File.Exists(temporaryPath) ||
                    File.Exists(backupPath))
                    throw new IOException(
                        "The persisted telemetry queue could not be loaded.",
                        firstFailure);

                state = new TelemetryQueueFile();
                return;
            }

            PersistedSnapshot selected = snapshots
                .OrderByDescending(item => item.State.revision)
                .ThenBy(item => item.Priority)
                .First();
            state = selected.State;
            if (state.localEvents == null)
                state.localEvents = new List<TelemetryLocalEventEntry>();
            if (state.appliedRetryCommandIds == null)
                state.appliedRetryCommandIds = new List<string>();

            if (!string.Equals(selected.Path, filePath, StringComparison.Ordinal))
                PromoteSnapshot(selected);
            if (!selected.IsProtected)
                Save();
        }

        private void Save()
        {
            string directory = Path.GetDirectoryName(filePath);
            if (!string.IsNullOrEmpty(directory))
                Directory.CreateDirectory(directory);

            string temporaryPath = filePath + ".tmp";
            long previousRevision = state.revision;
            if (previousRevision == long.MaxValue)
                throw new InvalidOperationException("The telemetry queue revision limit was reached.");
            state.revision = previousRevision + 1;
            byte[] plaintext = Encoding.UTF8.GetBytes(JsonUtility.ToJson(state));
            byte[] protectedBytes;
            try
            {
                protectedBytes = QueueFileProtection.Protect(plaintext);
            }
            catch
            {
                state.revision = previousRevision;
                throw;
            }
            finally
            {
                Array.Clear(plaintext, 0, plaintext.Length);
            }

            try
            {
                using (FileStream stream = new FileStream(
                    temporaryPath,
                    FileMode.Create,
                    FileAccess.Write,
                    FileShare.None,
                    4096,
                    FileOptions.WriteThrough))
                {
                    stream.Write(protectedBytes, 0, protectedBytes.Length);
                    stream.Flush(true);
                }

                if (File.Exists(filePath))
                {
                    if (File.Exists(backupPath))
                        File.Delete(backupPath);
                    File.Replace(temporaryPath, filePath, backupPath);
                }
                else
                {
                    File.Move(temporaryPath, filePath);
                }
            }
            catch
            {
                state.revision = previousRevision;
                throw;
            }
            finally
            {
                Array.Clear(protectedBytes, 0, protectedBytes.Length);
            }
        }

        private void ReadSnapshot(
            string path,
            int priority,
            List<PersistedSnapshot> snapshots,
            ref Exception firstFailure)
        {
            if (!File.Exists(path))
                return;

            try
            {
                byte[] savedBytes = File.ReadAllBytes(path);
                bool isProtected = QueueFileProtection.IsProtected(savedBytes);
                byte[] jsonBytes = isProtected
                    ? QueueFileProtection.Unprotect(savedBytes)
                    : savedBytes;
                string json = Encoding.UTF8.GetString(jsonBytes);
                TelemetryQueueFile loadedState = JsonUtility.FromJson<TelemetryQueueFile>(json);
                if (loadedState == null ||
                    loadedState.readings == null ||
                    loadedState.revision < 0 ||
                    loadedState.synchronizationFailureCount < 0 ||
                    loadedState.synchronizationFailureCount > 1000000 ||
                    loadedState.readings.Count > maximumQueueEntries ||
                    (loadedState.localEvents != null && loadedState.localEvents.Count > 1000) ||
                    (loadedState.appliedRetryCommandIds != null &&
                     loadedState.appliedRetryCommandIds.Count > 1000))
                    throw new InvalidDataException("The saved queue snapshot is incomplete.");

                foreach (TelemetryQueueEntry entry in loadedState.readings)
                {
                    if (entry == null ||
                        string.IsNullOrEmpty(entry.eventUuid) ||
                        string.IsNullOrEmpty(entry.readingJson))
                        throw new InvalidDataException(
                            "The saved queue contains an incomplete reading.");
                }

                if (loadedState.localEvents != null)
                {
                    foreach (TelemetryLocalEventEntry entry in loadedState.localEvents)
                    {
                        if (entry == null ||
                            !Guid.TryParse(entry.eventUuid, out _) ||
                            !ParseUtc(entry.occurredAtUtc).HasValue ||
                            entry.eventType != "SIMULATOR_TEST_ONLY" ||
                            (entry.backendSyncStatus != "PENDING" &&
                             entry.backendSyncStatus != "SYNCED" &&
                             entry.backendSyncStatus != "REJECTED") ||
                            (entry.responseStatus != "PENDING" &&
                             entry.responseStatus != "ACTIVE" &&
                             entry.responseStatus != "ACKNOWLEDGED"))
                            throw new InvalidDataException(
                                "The saved queue contains an incomplete local event.");
                    }
                }

                if (loadedState.appliedRetryCommandIds != null &&
                    loadedState.appliedRetryCommandIds.Any(item => !Guid.TryParse(item, out _)))
                    throw new InvalidDataException(
                        "The saved queue contains an invalid retry command ID.");

                snapshots.Add(new PersistedSnapshot(
                    path, priority, savedBytes, isProtected, loadedState));
                if (!ReferenceEquals(jsonBytes, savedBytes))
                    Array.Clear(jsonBytes, 0, jsonBytes.Length);
            }
            catch (Exception exception) when (
                exception is IOException ||
                exception is UnauthorizedAccessException ||
                exception is ArgumentException ||
                exception is InvalidDataException)
            {
                if (firstFailure == null)
                    firstFailure = exception;
            }
        }

        private void PromoteSnapshot(PersistedSnapshot snapshot)
        {
            string temporaryPath = filePath + ".tmp";
            if (string.Equals(snapshot.Path, temporaryPath, StringComparison.Ordinal))
            {
                if (File.Exists(filePath))
                {
                    if (File.Exists(backupPath))
                        File.Delete(backupPath);
                    File.Replace(temporaryPath, filePath, backupPath);
                }
                else
                {
                    File.Move(temporaryPath, filePath);
                }
                return;
            }

            using (FileStream stream = new FileStream(
                temporaryPath,
                FileMode.Create,
                FileAccess.Write,
                FileShare.None,
                4096,
                FileOptions.WriteThrough))
            {
                stream.Write(snapshot.Bytes, 0, snapshot.Bytes.Length);
                stream.Flush(true);
            }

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

        private static DateTime? ReadMeasuredAt(string readingJson)
        {
            if (string.IsNullOrWhiteSpace(readingJson))
                return null;

            try
            {
                TelemetryReadingPayload reading =
                    JsonUtility.FromJson<TelemetryReadingPayload>(readingJson);
                return reading != null ? ParseUtc(reading.measuredAt) : null;
            }
            catch (ArgumentException)
            {
                return null;
            }
        }

        private static DateTime? ParseUtc(string value)
        {
            DateTime parsed;
            return DateTime.TryParse(
                value,
                CultureInfo.InvariantCulture,
                DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal,
                out parsed)
                ? parsed
                : (DateTime?)null;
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

        private sealed class PersistedSnapshot
        {
            public readonly string Path;
            public readonly int Priority;
            public readonly byte[] Bytes;
            public readonly bool IsProtected;
            public readonly TelemetryQueueFile State;

            public PersistedSnapshot(
                string path,
                int priority,
                byte[] bytes,
                bool isProtected,
                TelemetryQueueFile state)
            {
                Path = path;
                Priority = priority;
                Bytes = bytes;
                IsProtected = isProtected;
                State = state;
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
