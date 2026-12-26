using Godot;

namespace Ungilded.Audio;

/// <summary>One looping layer that crossfades to the next track and can be held while another layer plays.</summary>
public partial class MusicDeck : Node
{
    private const float SilentDb = -60f;

    [Export] public StringName Bus { get; set; } = "Music";

    public string Path { get; private set; } = "";

    private AudioStreamPlayer? _player;
    private Tween? _fade;
    private float _volumeDb;
    private bool _held;

    /// <summary>Go over to the track at <paramref name="path"/>. The track already on keeps its place and goes to the new volume.</summary>
    public void Play(string path, float volumeDb, float seconds)
    {
        if (path == Path)
        {
            if (Mathf.IsEqualApprox(volumeDb, _volumeDb)) return;
            _volumeDb = volumeDb;
            if (_player != null && !_held) FadeTo(volumeDb, seconds);
            return;
        }
        Path = path;
        _volumeDb = volumeDb;
        _fade?.Kill();
        if (_player is { } old)
        {
            _player = null;
            if (_held) old.QueueFree();
            else
            {
                var leave = CreateTween();
                leave.TweenProperty(old, "volume_db", SilentDb, seconds).SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.In);
                leave.TweenCallback(Callable.From(old.QueueFree));
            }
        }
        if (path.Length == 0) return;
        if (ResourceLoader.Load<AudioStream>(path) is not { } stream)
        {
            GD.PushWarning($"[Sound] {path} did not load.");
            return;
        }
        if (stream is AudioStreamOggVorbis ogg) ogg.Loop = true;
        _player = new AudioStreamPlayer { Stream = stream, Bus = Bus, VolumeDb = SilentDb };
        AddChild(_player);
        _player.Play();
        if (_held) _player.StreamPaused = true;
        else FadeTo(volumeDb, seconds);
    }

    /// <summary>Fade out and wait. <see cref="Release"/> goes on from the same place.</summary>
    public void Hold(float seconds)
    {
        if (_held) return;
        _held = true;
        if (_player is not { } player) return;
        FadeTo(SilentDb, seconds);
        _fade!.TweenCallback(Callable.From(() => player.StreamPaused = true));
    }

    public void Release(float seconds)
    {
        if (!_held) return;
        _held = false;
        if (_player == null) return;
        _player.StreamPaused = false;
        FadeTo(_volumeDb, seconds);
    }

    private void FadeTo(float volumeDb, float seconds)
    {
        _fade?.Kill();
        _fade = CreateTween();
        _fade.TweenProperty(_player, "volume_db", volumeDb, seconds).SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.Out);
    }
}
