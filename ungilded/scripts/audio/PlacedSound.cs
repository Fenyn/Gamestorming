using System.Linq;
using Godot;
using Ungilded.World;

namespace Ungilded.Audio;

/// <summary>
/// A sound with a place on a walked map, louder as the party's leader comes near. <see cref="Loop"/> runs all the time.
/// <see cref="SoundName"/> plays every so often, on frames of a person's work, or when <see cref="Play"/> is called.
/// </summary>
public partial class PlacedSound : Node3D
{
    /// <summary>A name in the sound bank.</summary>
    [Export] public string SoundName { get; set; } = "";

    [Export] public AudioStream? Loop { get; set; }

    /// <summary>Added to the loop, or to the bank's own loudness.</summary>
    [Export] public float VolumeDb { get; set; }

    /// <summary>Added to <see cref="SoundName"/> while a talk or a menu is open.</summary>
    [Export] public float TalkDb { get; set; }

    /// <summary>Full volume up to here.</summary>
    [Export] public float NearMetres { get; set; } = 2.5f;

    /// <summary>Silent from here on.</summary>
    [Export] public float FarMetres { get; set; } = 14f;

    /// <summary>Points of a stream, in this node's metres: the sound comes from the nearest place on the line through them.</summary>
    [Export] public Vector3[] Along { get; set; } = System.Array.Empty<Vector3>();

    /// <summary>Silent while the party is closer than this, as frogs are.</summary>
    [Export] public float HushMetres { get; set; }

    /// <summary>Once hushed it stays silent, for a bird that has flown.</summary>
    [Export] public bool GoneOnceHushed { get; set; }

    /// <summary>Seconds between plays of <see cref="SoundName"/>. 0: it does not play by itself.</summary>
    [Export] public float EverySeconds { get; set; }

    /// <summary>Up to this many seconds more, chosen each time.</summary>
    [Export] public float SpreadSeconds { get; set; }

    /// <summary>The <see cref="WardPerson"/> the sound comes from, wherever they stand. Empty: it comes from this node.</summary>
    [Export] public StringName PersonId { get; set; } = "";

    [Export] public StringName Clip { get; set; } = "work";

    /// <summary>The frames of <see cref="Clip"/> the sound falls on, from 0.</summary>
    [Export] public int[] StrikeFrames { get; set; } = System.Array.Empty<int>();

    private const float QuietestDb = -30f;

    private AudioStreamPlayer? _loop;
    private WardPerson? _person;
    private int _struck = -1;
    private double _wait;
    private bool _gone;

    public override void _Ready()
    {
        _wait = GD.RandRange(0f, EverySeconds + SpreadSeconds);
        if (Loop == null) return;
        if (Loop is AudioStreamOggVorbis ogg) ogg.Loop = true;
        _loop = new AudioStreamPlayer { Stream = Loop, Bus = "Ambience", VolumeDb = QuietestDb };
        AddChild(_loop);
        _loop.Play(GD.Randf() * (float)Loop.GetLength());
        _loop.StreamPaused = true;
    }

    public override void _Process(double delta)
    {
        if (!PersonId.IsEmpty)
        {
            if (!IsInstanceValid(_person))
                _person = GetTree().GetNodesInGroup(WardPerson.Group).OfType<WardPerson>().FirstOrDefault(p => p.PersonId == PersonId);
            if (_person != null)
            {
                GlobalPosition = _person.GlobalPosition;
                Follow(_person);
            }
        }
        if (EverySeconds > 0f && (_wait -= delta) <= 0)
        {
            _wait = EverySeconds + GD.RandRange(0f, SpreadSeconds);
            Play();
        }
        if (_loop == null && !GoneOnceHushed) return;
        bool heard = Heard(out float quieter);
        if (_loop == null) return;
        _loop.StreamPaused = !heard;
        if (heard) _loop.VolumeDb = VolumeDb + quieter;
    }

    private void Follow(WardPerson person)
    {
        if (StrikeFrames.Length == 0 || person.Actor?.Sprite is not { } sprite) return;
        var (clip, frame) = sprite.Showing;
        int now = clip == Clip && StrikeFrames.Contains(frame) ? frame : -1;
        if (now >= 0 && now != _struck) Play();
        _struck = now;
    }

    public void Play()
    {
        if (Heard(out float quieter)) SoundBoard.Instance!.Play(SoundName, VolumeDb + quieter + (Autoload.ModalStack.Instance?.IsOpen == true ? TalkDb : 0f));
    }

    private bool Heard(out float quieter)
    {
        quieter = QuietestDb;
        if (_gone || !IsVisibleInTree() || !PersonId.IsEmpty && _person?.IsVisibleInTree() != true) return false;
        if (SoundBoard.Instance?.Ear is not { } ear || !IsInstanceValid(ear)) return false;
        float distance = MetresTo(ear.GlobalPosition);
        if (distance < HushMetres)
        {
            _gone = GoneOnceHushed;
            return false;
        }
        quieter = QuietestDb * Mathf.Clamp((distance - NearMetres) / Mathf.Max(0.01f, FarMetres - NearMetres), 0f, 1f);
        return distance < FarMetres;
    }

    /// <summary>Over the ground, whatever the height.</summary>
    private float MetresTo(Vector3 ear)
    {
        var at = new Vector2(ear.X, ear.Z);
        if (Along.Length < 2) return at.DistanceTo(new Vector2(GlobalPosition.X, GlobalPosition.Z));
        var line = Along.Select(ToGlobal).Select(point => new Vector2(point.X, point.Z)).ToArray();
        return line.Zip(line.Skip(1), (from, to) => at.DistanceTo(Geometry2D.GetClosestPointToSegment(at, from, to))).Min();
    }
}
