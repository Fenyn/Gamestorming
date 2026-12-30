using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Settings;

namespace Ungilded.Audio;

/// <summary>
/// Plays everything the game sounds: named one-shots from the <see cref="Bank"/>, the music and ambience
/// of the current place, and a fight's music over them. A name the bank does not have is silent.
/// </summary>
public partial class SoundBoard : Node
{
    public static SoundBoard? Instance { get; private set; }

    private static readonly StringName EffectsBus = "Effects";

    [Export] public SoundBank Bank { get; set; } = null!;
    [Export] public int Voices { get; set; } = 24;
    [Export] public float SceneFadeSeconds { get; set; } = 2f;
    [Export] public float FightFadeSeconds { get; set; } = 0.5f;

    /// <summary>Seconds the place's own music takes to come back after a fight.</summary>
    [Export] public float ReturnFadeSeconds { get; set; } = 3f;

    [Export] public MusicDeck Scene { get; set; } = null!;
    [Export] public MusicDeck Ambience { get; set; } = null!;
    [Export] public MusicDeck Fight { get; set; } = null!;
    [Export] public AudioStreamPlayer Jingle { get; set; } = null!;

    /// <summary>The walked party's leader, or null outside a field. <see cref="PlacedSound"/> listens from here.</summary>
    public Node3D? Ear { get; set; }

    /// <summary>Each name played, for spikes.</summary>
    public event Action<string>? Played;

    private readonly List<AudioStreamPlayer> _players = new();
    private readonly Dictionary<string, ulong> _last = new();
    private readonly Dictionary<string, int> _take = new();
    private int _next;
    private bool _fighting;

    public override void _EnterTree() => Instance = this;

    public override void _ExitTree()
    {
        UserSettings.Changed -= ApplyVolumes;
        if (Instance == this) Instance = null;
    }

    public override void _Ready()
    {
        for (int i = 0; i < Voices; i++)
        {
            var player = new AudioStreamPlayer { Bus = EffectsBus };
            AddChild(player);
            _players.Add(player);
        }
        Jingle.Finished += () => { if (!_fighting) ReturnToScene(); };
        AudioServer.SetBusMute(0, IsProbe());
        ApplyVolumes();
        UserSettings.Changed += ApplyVolumes;
    }

    /// <summary>True for a run started on a script or a spike scene, which plays no sound on the desktop.</summary>
    private static bool IsProbe() => OS.GetCmdlineArgs().Any(argument =>
        argument is "-s" or "--script" || argument.Contains("_spike"));

    private static void ApplyVolumes()
    {
        SetVolume("Master", UserSettings.MasterVolume);
        SetVolume("Music", UserSettings.MusicVolume);
        SetVolume(EffectsBus, UserSettings.EffectsVolume);
        SetVolume("Ambience", UserSettings.AmbienceVolume);
    }

    private static float _dip = 1f;

    /// <summary>Leave <paramref name="share"/> of the music and the ambience, over the player's own volumes. 1 is all of it.</summary>
    public void Dip(float share)
    {
        if (Mathf.IsEqualApprox(_dip, share)) return;
        _dip = share;
        SetVolume("Music", UserSettings.MusicVolume, share);
        SetVolume("Ambience", UserSettings.AmbienceVolume, share);
    }

    /// <summary>Squared, so each step of the option sounds about as big as the last.</summary>
    private static void SetVolume(StringName bus, int percent, float share = 1f)
        => AudioServer.SetBusVolumeDb(AudioServer.GetBusIndex(bus), Mathf.LinearToDb(Mathf.Max(0.0001f, percent * percent / 10000f * share)));

    /// <summary>Play one take of <paramref name="name"/>. False when the bank has no such sound.</summary>
    public bool Play(string name, float volumeDb = 0f, float pitch = 1f)
    {
        if (!Bank.Sounds.TryGetValue(name, out var set) || set.Takes.Count == 0) return false;
        ulong now = Time.GetTicksMsec();
        if (_last.TryGetValue(name, out ulong last) && now - last < set.GapSeconds * 1000f) return true;
        _last[name] = now;
        var player = FreePlayer();
        player.Stream = set.Takes[NextTake(name, set.Takes.Count)];
        player.VolumeDb = set.VolumeDb + volumeDb - Random.Shared.NextSingle() * set.VolumeSpread;
        player.PitchScale = pitch * (1f + (Random.Shared.NextSingle() * 2f - 1f) * set.PitchSpread);
        player.Play();
        Played?.Invoke(name);
        return true;
    }

    /// <summary>A take at random, never the one that played last.</summary>
    private int NextTake(string name, int count)
    {
        int take = Random.Shared.Next(count);
        if (count > 1 && _take.TryGetValue(name, out int before) && take == before) take = (take + 1 + Random.Shared.Next(count - 1)) % count;
        return _take[name] = take;
    }

    /// <summary>Play the "<paramref name="moment"/>_" sound of the first kind of magic in <paramref name="effect"/>.</summary>
    public bool PlayMagic(string moment, string? effect)
        => effect != null && Bank.MagicKinds.FirstOrDefault(kind => effect.Contains(kind)) is { } kind && Play($"{moment}_{kind}");

    public void PlayVoice(string moment, string folder)
    {
        if (Bank.Voices.TryGetValue(folder.GetFile(), out var voice)) Play($"{moment}_{voice}");
    }

    private AudioStreamPlayer FreePlayer()
    {
        for (int i = 0; i < _players.Count; i++)
        {
            _next = (_next + 1) % _players.Count;
            if (!_players[_next].Playing) return _players[_next];
        }
        _next = (_next + 1) % _players.Count;
        return _players[_next];
    }

    /// <summary>Go over to the music and ambience of a place or beat. One with no score changes nothing.
    /// The ambience is that of <paramref name="ambienceOf"/> where the bank has such a score.</summary>
    /// <param name="seconds">Seconds the change takes. 0 takes <see cref="SceneFadeSeconds"/>.</param>
    public void EnterScene(string name, string ambienceOf = "", float seconds = 0f)
    {
        if (!Bank.Scores.TryGetValue(name, out var score)) return;
        LeaveContact();
        if (seconds <= 0f) seconds = SceneFadeSeconds;
        GD.Print($"[Sound] scene {name}{(_carriesInto == name ? ", under the fight's music" : "")}");
        Scene.Play(score.Music, score.MusicDb, seconds, score.MusicFrom);
        if (_carriesInto == name) return;
        var around = Bank.Scores.TryGetValue(ambienceOf, out var other) ? other : score;
        Ambience.Play(around.Ambience, around.AmbienceDb, seconds);
        EndCarry(SceneFadeSeconds);
    }

    private string _carriesInto = "";

    /// <summary>The fight's music goes on after the fight and through the scene <paramref name="name"/>, whose own waits for
    /// <see cref="EndCarry"/>.</summary>
    public void CarryFight(string name)
    {
        if (_fighting) _carriesInto = name;
    }

    /// <summary>The carried music of a fight fades over <paramref name="seconds"/>, and the scene's own comes in.</summary>
    public void EndCarry(float seconds)
    {
        if (_carriesInto.Length == 0) return;
        if (Bank.Scores.TryGetValue(_carriesInto, out var score)) Ambience.Play(score.Ambience, score.AmbienceDb, seconds);
        GD.Print("[Sound] the fight's music fades");
        _carriesInto = "";
        _fighting = false;
        Fight.Play("", 0f, seconds);
        ReturnToScene();
    }

    /// <summary>Cut the music and the ambience at once. The next scene starts its own.</summary>
    public void Hush()
    {
        const float cut = 0.03f;
        EndCarry(cut);
        Scene.Play("", 0f, cut);
        Ambience.Play("", 0f, cut);
    }

    /// <summary>The score that started at a contact whose fight has not opened yet, or empty.</summary>
    private string _contact = "";

    /// <summary>The party touched its foes: the fight's music starts here and goes on when <see cref="EnterFight"/> names it.</summary>
    public void MeetFight(string name)
    {
        if (!Bank.Scores.ContainsKey(name)) return;
        EnterFight(name);
        _contact = name;
    }

    /// <summary>The place's music comes back if a contact's fight never opened.</summary>
    public void LeaveContact()
    {
        if (_contact.Length == 0) return;
        _contact = "";
        LeaveFight();
    }

    /// <summary>Start a fight's music at full volume. The place's own waits under it. Music that began at the contact goes on.</summary>
    public void EnterFight(string name)
    {
        if (!Bank.Scores.TryGetValue(name, out var score)) return;
        bool begun = _contact == name;
        _contact = "";
        if (begun)
        {
            GD.Print($"[Sound] fight {name} goes on from the contact");
            return;
        }
        _fighting = true;
        _carriesInto = "";
        GD.Print($"[Sound] fight {name}");
        Jingle.Stop();
        Scene.Hold(FightFadeSeconds);
        Fight.Play(score.Music, score.MusicDb, 0f, score.MusicFrom);
    }

    /// <summary>The fight is decided: its short piece plays, then the place's music comes back.</summary>
    public void EndFight(bool won)
    {
        _contact = "";
        if (!_fighting) return;
        _fighting = false;
        Fight.Play("", 0f, FightFadeSeconds);
        if (!Bank.Sounds.TryGetValue(won ? "fight_won" : "fight_lost", out var set) || set.Takes.Count == 0)
        {
            ReturnToScene();
            return;
        }
        Jingle.Stream = set.Takes[0];
        Jingle.VolumeDb = set.VolumeDb;
        Jingle.Play();
    }

    /// <summary>The fight went away undecided. Between a contact and its fight only an older board goes away.</summary>
    public void LeaveFight()
    {
        if (!_fighting || _carriesInto.Length > 0 || _contact.Length > 0) return;
        _fighting = false;
        Fight.Play("", 0f, FightFadeSeconds);
        ReturnToScene();
    }

    private void ReturnToScene() => Scene.Release(ReturnFadeSeconds);
}
