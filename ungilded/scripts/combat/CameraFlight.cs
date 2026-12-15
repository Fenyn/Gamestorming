using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.Combat;

/// <summary>
/// A camera move through timed <see cref="CameraPose"/> keys. Each channel (pivot x, y and z, yaw,
/// pitch, distance) follows a cubic Hermite curve. The slope at an inner key is the slope between its
/// two neighbours over their times (Catmull-Rom on the key times), so the speed changes smoothly
/// through every key. The last key is reached at rest, and so is the first unless a start rate is
/// given. Each key's yaw is unwrapped against the key before, so every leg turns the short way.
/// </summary>
public sealed class CameraFlight
{
    private const int Channels = 6;
    private const int YawChannel = 3;

    private readonly double[] _times;
    private readonly float[][] _values;
    private readonly float[][] _slopes;

    /// <summary>Seconds from the first key to the last.</summary>
    public double Length => _times[^1];

    /// <param name="keys">Each pose and the seconds from the start at which the camera reaches it, in
    /// rising order.</param>
    /// <param name="startRate">How fast each channel already changes at the first key, per second. Null
    /// starts at rest.</param>
    public CameraFlight(IReadOnlyList<(CameraPose Pose, double At)> keys, CameraPose? startRate = null)
    {
        if (keys.Count < 2) throw new ArgumentException("A flight needs two keys or more.", nameof(keys));
        int count = keys.Count;
        _times = new double[count];
        _values = new float[count][];
        _slopes = new float[count][];
        for (int i = 0; i < count; i++)
        {
            _times[i] = keys[i].At;
            _values[i] = ToChannels(keys[i].Pose);
            if (i > 0)
                _values[i][YawChannel] = _values[i - 1][YawChannel]
                    + Mathf.Wrap(_values[i][YawChannel] - _values[i - 1][YawChannel], -180f, 180f);
        }
        for (int i = 0; i < count; i++)
        {
            _slopes[i] = new float[Channels];
            if (i == 0 || i == count - 1) continue;
            double span = _times[i + 1] - _times[i - 1];
            if (span <= 0) continue;
            for (int c = 0; c < Channels; c++)
                _slopes[i][c] = (float)((_values[i + 1][c] - _values[i - 1][c]) / span);
        }
        if (startRate is { } rate) _slopes[0] = ToChannels(rate);
    }

    /// <summary>The pose <paramref name="seconds"/> into the flight, held at the ends.</summary>
    public CameraPose At(double seconds) => Sample(seconds, rate: false);

    /// <summary>How fast each part of the pose changes <paramref name="seconds"/> into the flight, per
    /// second.</summary>
    public CameraPose RateAt(double seconds) => Sample(seconds, rate: true);

    private CameraPose Sample(double seconds, bool rate)
    {
        double t = Math.Clamp(seconds, 0, Length);
        int i = 0;
        while (i < _times.Length - 2 && t > _times[i + 1]) i++;
        double h = _times[i + 1] - _times[i];
        var result = new float[Channels];
        if (h <= 0)
        {
            if (!rate) Array.Copy(_values[i + 1], result, Channels);
            return FromChannels(result);
        }
        double s = (t - _times[i]) / h;
        var (a, b, c, d) = rate ? SlopeWeights(s, h) : Weights(s, h);
        for (int ch = 0; ch < Channels; ch++)
            result[ch] = (float)(a * _values[i][ch] + b * _slopes[i][ch] + c * _values[i + 1][ch] + d * _slopes[i + 1][ch]);
        return FromChannels(result);
    }

    /// <summary>Hermite weights of the two values and the two slopes at <paramref name="s"/> along a leg
    /// of <paramref name="h"/> seconds.</summary>
    private static (double, double, double, double) Weights(double s, double h)
    {
        double s2 = s * s, s3 = s2 * s;
        return (2 * s3 - 3 * s2 + 1, (s3 - 2 * s2 + s) * h, -2 * s3 + 3 * s2, (s3 - s2) * h);
    }

    /// <summary>The weights of <see cref="Weights"/> differentiated by time.</summary>
    private static (double, double, double, double) SlopeWeights(double s, double h)
    {
        double s2 = s * s;
        return ((6 * s2 - 6 * s) / h, 3 * s2 - 4 * s + 1, (-6 * s2 + 6 * s) / h, 3 * s2 - 2 * s);
    }

    private static float[] ToChannels(CameraPose pose) =>
        new[] { pose.Pivot.X, pose.Pivot.Y, pose.Pivot.Z, pose.Yaw, pose.Pitch, pose.Distance };

    private static CameraPose FromChannels(float[] v) => new(new Vector3(v[0], v[1], v[2]), v[3], v[4], v[5]);
}
