using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Settings;

namespace Ungilded.UI;

/// <summary>
/// The options on four tabs: Display, Gameplay, Sound and Controls. The title and the pause menu share
/// it. A change takes effect and saves at once. Q and E, or a click, change the tab. The owner
/// calls <see cref="Open"/> as it shows the panel and handles <see cref="BackPressed"/>.
/// </summary>
public partial class OptionsPanel : VBoxContainer
{
    public event Action? BackPressed;

    /// <summary>Sizes offered for the window. One larger than the screen is left out.</summary>
    [Export] public Godot.Collections.Array<Vector2I> WindowSizes { get; set; } = new();

    /// <summary>Frame limits offered. Zero is no limit.</summary>
    [Export] public int[] FrameLimits { get; set; } = Array.Empty<int>();

    /// <summary>3D resolutions offered, in percent, from low to high.</summary>
    [Export] public int[] RenderScales { get; set; } = Array.Empty<int>();

    /// <summary>Volumes offered, in percent, from low to high.</summary>
    [Export] public int[] Volumes { get; set; } = Array.Empty<int>();

    private Button[] _tabs = null!;
    private ScrollContainer[] _pages = null!;
    private OptionRow _fullscreen = null!, _windowSize = null!, _renderScale = null!, _vSync = null!, _frameLimit = null!;
    private OptionRow _textSpeed = null!, _combatSpeed = null!, _dice = null!, _shake = null!, _autoReactions = null!, _planOrders = null!;
    private OptionRow _master = null!, _music = null!, _effects = null!, _ambience = null!;
    private KeyBindList _keys = null!;
    private Label _hint = null!;
    private Vector2I[] _sizes = Array.Empty<Vector2I>();
    private int _tab;

    public override void _Ready()
    {
        _tabs = new[] { GetNode<Button>("%DisplayTab"), GetNode<Button>("%GameplayTab"), GetNode<Button>("%SoundTab"), GetNode<Button>("%ControlsTab") };
        _pages = new[] { GetNode<ScrollContainer>("%DisplayPage"), GetNode<ScrollContainer>("%GameplayPage"), GetNode<ScrollContainer>("%SoundPage"), GetNode<ScrollContainer>("%KeysPage") };
        _hint = GetNode<Label>("%Hint");
        _keys = GetNode<KeyBindList>("%KeyBinds");
        for (int i = 0; i < _tabs.Length; i++)
        {
            int tab = i;
            _tabs[i].Pressed += () => OpenTab(tab);
        }
        _fullscreen = Toggle("%Fullscreen", on => UserSettings.Fullscreen = on);
        _vSync = Toggle("%VSync", on => UserSettings.VSync = on);
        _dice = Toggle("%DiceReveal", on => UserSettings.DiceReveal = on);
        _shake = Toggle("%CameraShake", on => UserSettings.CameraShake = on);
        _autoReactions = Toggle("%AutoReactions", on => UserSettings.AutoReactions = on);
        _planOrders = Toggle("%PlanOrders", on => UserSettings.PlanOrders = on);
        _windowSize = Row("%WindowSize", i => UserSettings.WindowSize = _sizes[i]);
        _frameLimit = Row("%FrameLimit", i => UserSettings.FrameLimit = FrameLimits[i]);
        _renderScale = Row("%RenderScale", i => UserSettings.RenderScale = RenderScales[i]);
        _master = Volume("%MasterVolume", percent => UserSettings.MasterVolume = percent);
        _music = Volume("%MusicVolume", percent => UserSettings.MusicVolume = percent);
        _effects = Volume("%EffectsVolume", percent => UserSettings.EffectsVolume = percent);
        _ambience = Volume("%AmbienceVolume", percent => UserSettings.AmbienceVolume = percent);
        // The choices of these two are in the enums' order.
        _textSpeed = Row("%TextSpeed", i => UserSettings.TextSpeed = (TextSpeed)i);
        _combatSpeed = Row("%CombatSpeed", i => UserSettings.CombatSpeed = (CombatSpeed)i);
        _frameLimit.SetChoices(FrameLimits.Select(f => f == 0 ? "None" : $"{f} FPS"));
        _renderScale.SetChoices(RenderScales.Select(s => $"{s}%"));
        foreach (var row in _pages.SelectMany(Rows)) row.Lit += lit => _hint.Text = lit.Hint;
        var restore = GetNode<Button>("%RestoreDefaults");
        var back = GetNode<Button>("%Back");
        restore.Pressed += RestoreDefaults;
        back.Pressed += () => BackPressed?.Invoke();
        foreach (var button in new[] { restore, back }) button.FocusEntered += () => _hint.Text = "";
        KeyBindings.Watch(this, () =>
        {
            GetNode<Label>("%PreviousKey").Text = InputNames.KeyLabelFor(InputNames.MenuPrev);
            GetNode<Label>("%NextKey").Text = InputNames.KeyLabelFor(InputNames.MenuNext);
        });
        Refresh();
        ShowTab(0);
    }

    /// <summary>Show the first tab with the current values and light its first row.</summary>
    public void Open()
    {
        Refresh();
        OpenTab(0);
    }

    public void OpenTab(int tab)
    {
        ShowTab(tab);
        _pages[tab].ScrollVertical = 0;
        UiFocus.Grab(Rows(_pages[tab]).FirstOrDefault(r => r.Visible));
    }

    private void ShowTab(int tab)
    {
        _keys.StopListening();
        _tab = tab;
        for (int i = 0; i < _tabs.Length; i++)
        {
            _tabs[i].SetPressedNoSignal(i == tab);
            _pages[i].Visible = i == tab;
        }
    }

    private static IEnumerable<SettingRow> Rows(ScrollContainer page) => page.GetChild(0).GetChildren().OfType<SettingRow>();

    public override void _UnhandledInput(InputEvent e)
    {
        if (!IsVisibleInTree()) return;
        int step = e.IsActionPressed(InputNames.MenuNext) ? 1 : e.IsActionPressed(InputNames.MenuPrev) ? -1 : 0;
        if (step == 0) return;
        OpenTab(Mathf.PosMod(_tab + step, _tabs.Length));
        GetViewport().SetInputAsHandled();
    }

    /// <summary>An Off and On row.</summary>
    private OptionRow Toggle(string path, Action<bool> set)
    {
        var row = Row(path, i => set(i == 1));
        row.SetChoices(new[] { "Off", "On" });
        return row;
    }

    private OptionRow Volume(string path, Action<int> set)
    {
        var row = Row(path, i => set(Volumes[i]));
        row.SetChoices(Volumes.Select(v => $"{v}%"));
        return row;
    }

    private OptionRow Row(string path, Action<int> set)
    {
        var row = GetNode<OptionRow>(path);
        row.Picked += index => Commit(() => set(index));
        return row;
    }

    private void Commit(Action change)
    {
        change();
        var error = UserSettings.Save();
        if (error != Error.Ok) GD.PushWarning($"[Options] Could not save {UserSettings.Path}: {error}");
        Refresh();
    }

    private void Refresh()
    {
        _fullscreen.Show(UserSettings.Fullscreen ? 1 : 0);
        _vSync.Show(UserSettings.VSync ? 1 : 0);
        _dice.Show(UserSettings.DiceReveal ? 1 : 0);
        _shake.Show(UserSettings.CameraShake ? 1 : 0);
        _autoReactions.Show(UserSettings.AutoReactions ? 1 : 0);
        _planOrders.Show(UserSettings.PlanOrders ? 1 : 0);
        RefreshSizes();
        _frameLimit.Show(Array.IndexOf(FrameLimits, UserSettings.FrameLimit));
        _renderScale.Show(Array.IndexOf(RenderScales, UserSettings.RenderScale));
        _textSpeed.Show((int)UserSettings.TextSpeed);
        _combatSpeed.Show((int)UserSettings.CombatSpeed);
        _master.Show(Array.IndexOf(Volumes, UserSettings.MasterVolume));
        _music.Show(Array.IndexOf(Volumes, UserSettings.MusicVolume));
        _effects.Show(Array.IndexOf(Volumes, UserSettings.EffectsVolume));
        _ambience.Show(Array.IndexOf(Volumes, UserSettings.AmbienceVolume));
    }

    /// <summary>Fullscreen has no window to size, so the row hides.</summary>
    private void RefreshSizes()
    {
        var current = UserSettings.WindowSize == Vector2I.Zero ? DisplayOptions.ProjectSize : UserSettings.WindowSize;
        var screen = DisplayServer.ScreenGetSize(DisplayServer.WindowGetCurrentScreen());
        _sizes = WindowSizes.Where(s => s == current || (s.X <= screen.X && s.Y <= screen.Y)).ToArray();
        _windowSize.SetChoices(_sizes.Select(s => $"{s.X} x {s.Y}"));
        _windowSize.Show(Array.IndexOf(_sizes, current));
        _windowSize.Visible = !UserSettings.Fullscreen;
    }

    /// <summary>Put every option on every tab back to its default.</summary>
    private void RestoreDefaults()
    {
        _keys.StopListening();
        _windowSize.CancelPick();
        KeyBindings.RestoreDefaults();
        Commit(UserSettings.RestoreDefaults);
    }
}
