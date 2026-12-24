using Godot;
using Ungilded.Settings;
using Ungilded.UI;

namespace Ungilded.World;

/// <summary>The key to press, floating over an exit or a spot the leader can use. Shows the key
/// bound to the interact action; the scene's own text stands until that action exists.
/// <see cref="Flash"/> shows other text for a moment, then hides, so a use with no system behind it
/// yet still shows something.</summary>
public partial class InteractCue : Label3D
{
    private string _key = "";
    private SceneTreeTimer? _flash;

    public override void _Ready()
    {
        _key = Text;
        if (InputMap.HasAction(InputNames.Interact)) KeyBindings.Watch(this, ReadKey);
        Visible = false;
    }

    private void ReadKey()
    {
        string shown = _key;
        _key = InputNames.KeyLabelFor(InputNames.Interact);
        if (Text == shown) Text = _key;
    }

    /// <summary>Show the key over <paramref name="at"/>, and what it does when <paramref name="use"/> names it.</summary>
    public void ShowKey(Vector3 at, string use = "")
    {
        _flash = null;
        Text = use.Length > 0 ? $"{_key}  {use}" : _key;
        GlobalPosition = at;
        Visible = true;
    }

    /// <summary>Show <paramref name="text"/> over <paramref name="at"/> for <paramref name="seconds"/>,
    /// then hide.</summary>
    public void Flash(string text, Vector3 at, float seconds)
    {
        Text = text;
        GlobalPosition = at;
        Visible = true;
        var timer = GetTree().CreateTimer(seconds);
        _flash = timer;
        timer.Timeout += () =>
        {
            if (_flash != timer || !IsInstanceValid(this)) return;
            _flash = null;
            Dismiss();
        };
    }

    /// <summary>Hide and put the key back.</summary>
    public void Dismiss()
    {
        _flash = null;
        Visible = false;
        Text = _key;
    }

    /// <summary>True while a <see cref="Flash"/> shows.</summary>
    public bool Flashing => _flash != null;
}
