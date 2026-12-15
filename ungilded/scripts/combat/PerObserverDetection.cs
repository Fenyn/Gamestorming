using System;
using System.Threading;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>
/// Ungilded keeps detection per observer: a Seek updates only the seeker's record, read through
/// <see cref="DetectionRules.StateOf"/>. Core's switch for that (<see cref="DetectionRules.SeekWritesGlobalConditions"/>)
/// is process-wide, so each scope that can Seek (an encounter, the freeplay map) holds a claim. The first claim turns
/// the global writes off and the last release restores the value it found.
/// </summary>
public static class PerObserverDetection
{
    private static readonly object Gate = new();
    private static int _claims;
    private static bool _found;

    public static IDisposable Claim()
    {
        lock (Gate)
        {
            if (_claims++ == 0)
            {
                _found = DetectionRules.SeekWritesGlobalConditions;
                DetectionRules.SeekWritesGlobalConditions = false;
            }
        }
        return new Release();
    }

    private sealed class Release : IDisposable
    {
        private int _released;

        public void Dispose()
        {
            if (Interlocked.Exchange(ref _released, 1) != 0) return;
            lock (Gate)
                if (--_claims == 0) DetectionRules.SeekWritesGlobalConditions = _found;
        }
    }
}
