using System.Linq;
using Godot;

namespace Ungilded.Settings;

/// <summary>Puts the display options of <see cref="UserSettings"/> on the window and the root
/// viewport. Writes only what differs, so any option change may call it.</summary>
public static class DisplayOptions
{
    private const string PositionArgument = "--position";
    private const string ResolutionArgument = "--resolution";

    private static Vector2I _appliedSize;

    public static void Apply(Window root)
    {
        if (DisplayServer.GetName() == "headless") return;
        root.Scaling3DScale = UserSettings.RenderScale / 100f;
        Engine.MaxFps = UserSettings.FrameLimit;
        var sync = UserSettings.VSync ? DisplayServer.VSyncMode.Enabled : DisplayServer.VSyncMode.Disabled;
        if (DisplayServer.WindowGetVsyncMode() != sync) DisplayServer.WindowSetVsyncMode(sync);
        ApplyWindow();
    }

    private static void ApplyWindow()
    {
        if (OutOfSight()) return;
        bool full = DisplayServer.WindowGetMode() is DisplayServer.WindowMode.Fullscreen or DisplayServer.WindowMode.ExclusiveFullscreen;
        if (full != UserSettings.Fullscreen)
            DisplayServer.WindowSetMode(UserSettings.Fullscreen ? DisplayServer.WindowMode.Fullscreen : DisplayServer.WindowMode.Windowed);
        if (UserSettings.Fullscreen)
        {
            _appliedSize = Vector2I.Zero;
            return;
        }
        var size = UserSettings.WindowSize;
        if (size == _appliedSize) return;
        bool atLaunch = _appliedSize == Vector2I.Zero && Engine.GetProcessFrames() == 0;
        _appliedSize = size;
        if (size == Vector2I.Zero) size = ProjectSize;
        // A size or place given on the command line wins at launch.
        var arguments = OS.GetCmdlineArgs();
        if (atLaunch && arguments.Contains(ResolutionArgument)) return;
        if (DisplayServer.WindowGetMode() == DisplayServer.WindowMode.Maximized)
            DisplayServer.WindowSetMode(DisplayServer.WindowMode.Windowed);
        DisplayServer.WindowSetSize(size);
        if (atLaunch && arguments.Contains(PositionArgument)) return;
        var screen = DisplayServer.ScreenGetUsableRect(DisplayServer.WindowGetCurrentScreen());
        // Keep the title bar on the screen when the window is as tall as it.
        DisplayServer.WindowSetPosition((screen.Position + (screen.Size - size) / 2).Max(screen.Position));
    }

    /// <summary>True for a window put clear of every screen, as a test run is. It stays there.</summary>
    private static bool OutOfSight()
    {
        var window = new Rect2I(DisplayServer.WindowGetPosition(), DisplayServer.WindowGetSize());
        return Enumerable.Range(0, DisplayServer.GetScreenCount())
            .All(i => !window.Intersects(new Rect2I(DisplayServer.ScreenGetPosition(i), DisplayServer.ScreenGetSize(i))));
    }

    /// <summary>The window size the project starts with.</summary>
    public static Vector2I ProjectSize => new(
        ProjectSettings.GetSetting("display/window/size/viewport_width").AsInt32(),
        ProjectSettings.GetSetting("display/window/size/viewport_height").AsInt32());
}
