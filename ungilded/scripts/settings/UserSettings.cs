using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.Settings;

/// <summary>How quickly combat presents its beats. The paces themselves are exports on the combat scene.</summary>
public enum CombatSpeed { Slow, Normal, Fast }

/// <summary>How quickly dialogue types out. The rates themselves are exports on the dialogue box.</summary>
public enum TextSpeed { Slow, Normal, Fast, Instant }

/// <summary>Options the player sets on the title or in the pause menu, persisted to a small config
/// file with the player's key binds.</summary>
public static class UserSettings
{
    private const string Section = "options";
    private const int MinRenderScale = 25;
    private const int DefaultMasterVolume = 65;
    private const int DefaultMusicVolume = 80;
    private static bool _fullscreen;
    private static Vector2I _windowSize;
    private static bool _vSync = true;
    private static int _frameLimit;
    private static int _renderScale = 100;
    private static bool _diceReveal = true;
    private static bool _cameraShake = true;
    private static bool _autoReactions;
    private static bool _planOrders;
    private static CombatSpeed _combatSpeed = CombatSpeed.Normal;
    private static TextSpeed _textSpeed = TextSpeed.Normal;
    private static int _masterVolume = DefaultMasterVolume, _musicVolume = DefaultMusicVolume, _effectsVolume = 100, _ambienceVolume = 100;

    /// <summary>Raised after any option changes.</summary>
    public static event Action? Changed;

    public static string Path { get; private set; } = "";

    public static bool Fullscreen { get => _fullscreen; set => Set(ref _fullscreen, value); }

    /// <summary>The window's size while not fullscreen. Zero until the player picks one, which
    /// leaves the project's size.</summary>
    public static Vector2I WindowSize { get => _windowSize; set => Set(ref _windowSize, value); }

    public static bool VSync { get => _vSync; set => Set(ref _vSync, value); }

    /// <summary>Frames per second at most. Zero is no limit.</summary>
    public static int FrameLimit { get => _frameLimit; set => Set(ref _frameLimit, value); }

    /// <summary>The 3D view's resolution as a percentage of the window's.</summary>
    public static int RenderScale { get => _renderScale; set => Set(ref _renderScale, value); }

    /// <summary>The dice panel's short d20 reveal. Off skips the animation and never gates combat.</summary>
    public static bool DiceReveal { get => _diceReveal; set => Set(ref _diceReveal, value); }

    /// <summary>The camera's jolt on critical hits, deaths and quakes.</summary>
    public static bool CameraShake { get => _cameraShake; set => Set(ref _cameraShake, value); }

    /// <summary>Heroes' reactions fire without a prompt.</summary>
    public static bool AutoReactions { get => _autoReactions; set => Set(ref _autoReactions, value); }

    /// <summary>Moves and single-target actions wait for a second click before they resolve.</summary>
    public static bool PlanOrders { get => _planOrders; set => Set(ref _planOrders, value); }

    /// <summary>The pace of combat's beats, dice and damage numbers. Walking keeps its speed.</summary>
    public static CombatSpeed CombatSpeed { get => _combatSpeed; set => Set(ref _combatSpeed, value); }

    public static TextSpeed TextSpeed { get => _textSpeed; set => Set(ref _textSpeed, value); }

    /// <summary>Volumes in percent, 0 to 100.</summary>
    public static int MasterVolume { get => _masterVolume; set => Set(ref _masterVolume, value); }
    public static int MusicVolume { get => _musicVolume; set => Set(ref _musicVolume, value); }
    public static int EffectsVolume { get => _effectsVolume; set => Set(ref _effectsVolume, value); }
    public static int AmbienceVolume { get => _ambienceVolume; set => Set(ref _ambienceVolume, value); }

    private static void Set<T>(ref T field, T value)
    {
        if (EqualityComparer<T>.Default.Equals(field, value)) return;
        field = value;
        Changed?.Invoke();
    }

    /// <summary>Put every option back to its default. Key binds have their own
    /// <see cref="KeyBindings.RestoreDefaults"/>.</summary>
    public static void RestoreDefaults()
    {
        Read(new ConfigFile());
        Changed?.Invoke();
    }

    public static void Load(string path)
    {
        Path = path;
        var file = new ConfigFile();
        if (file.Load(path) != Error.Ok) return;
        Read(file);
        KeyBindings.Read(file);
        Changed?.Invoke();
    }

    private static void Read(ConfigFile file)
    {
        _fullscreen = file.GetValue(Section, nameof(Fullscreen), false).AsBool();
        _windowSize = file.GetValue(Section, nameof(WindowSize), Vector2I.Zero).AsVector2I();
        _vSync = file.GetValue(Section, nameof(VSync), true).AsBool();
        _frameLimit = Mathf.Max(0, file.GetValue(Section, nameof(FrameLimit), 0).AsInt32());
        _renderScale = Mathf.Clamp(file.GetValue(Section, nameof(RenderScale), 100).AsInt32(), MinRenderScale, 100);
        _diceReveal = file.GetValue(Section, nameof(DiceReveal), true).AsBool();
        _cameraShake = file.GetValue(Section, nameof(CameraShake), true).AsBool();
        _autoReactions = file.GetValue(Section, nameof(AutoReactions), false).AsBool();
        _planOrders = file.GetValue(Section, nameof(PlanOrders), false).AsBool();
        _combatSpeed = ReadEnum(file, nameof(CombatSpeed), CombatSpeed.Normal);
        _textSpeed = ReadEnum(file, nameof(TextSpeed), TextSpeed.Normal);
        _masterVolume = ReadVolume(file, nameof(MasterVolume), DefaultMasterVolume);
        _musicVolume = ReadVolume(file, nameof(MusicVolume), DefaultMusicVolume);
        _effectsVolume = ReadVolume(file, nameof(EffectsVolume), 100);
        _ambienceVolume = ReadVolume(file, nameof(AmbienceVolume), 100);
    }

    private static int ReadVolume(ConfigFile file, string key, int fallback)
        => Mathf.Clamp(file.GetValue(Section, key, fallback).AsInt32(), 0, 100);

    private static T ReadEnum<T>(ConfigFile file, string key, T fallback) where T : struct, Enum
        => Enum.TryParse(file.GetValue(Section, key, fallback.ToString()).AsString(), out T value) && Enum.IsDefined(value)
            ? value : fallback;

    /// <summary>Points saves at another file without loading it. Spikes use it to keep the player's file untouched.</summary>
    public static void Redirect(string path) => Path = path;

    public static Error Save()
    {
        if (Path.Length == 0) return Error.Unconfigured;
        var file = new ConfigFile();
        file.SetValue(Section, nameof(Fullscreen), _fullscreen);
        file.SetValue(Section, nameof(WindowSize), _windowSize);
        file.SetValue(Section, nameof(VSync), _vSync);
        file.SetValue(Section, nameof(FrameLimit), _frameLimit);
        file.SetValue(Section, nameof(RenderScale), _renderScale);
        file.SetValue(Section, nameof(DiceReveal), _diceReveal);
        file.SetValue(Section, nameof(CameraShake), _cameraShake);
        file.SetValue(Section, nameof(AutoReactions), _autoReactions);
        file.SetValue(Section, nameof(PlanOrders), _planOrders);
        file.SetValue(Section, nameof(CombatSpeed), _combatSpeed.ToString());
        file.SetValue(Section, nameof(TextSpeed), _textSpeed.ToString());
        file.SetValue(Section, nameof(MasterVolume), _masterVolume);
        file.SetValue(Section, nameof(MusicVolume), _musicVolume);
        file.SetValue(Section, nameof(EffectsVolume), _effectsVolume);
        file.SetValue(Section, nameof(AmbienceVolume), _ambienceVolume);
        KeyBindings.Write(file);
        return file.Save(Path);
    }
}
