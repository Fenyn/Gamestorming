using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Freeplay;
using Ungilded.Freeplay.Setup;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>Asks what the homestead is called, on a grid of letters or by keyboard.</summary>
public partial class HomeNamePanel : CanvasLayer
{
    private Label _name = null!;
    private SetupList _letters = null!;
    private Button _use = null!;
    private TaskCompletionSource<string?>? _asked;
    private string _text = "";

    /// <summary>The last key wrote a letter, so Enter takes the name and not the lit letter.</summary>
    private bool _typing;

    public override void _Ready()
    {
        (_name, _letters, _use) = (GetNode<Label>("%Name"), GetNode<SetupList>("%Letters"), GetNode<Button>("%Use"));
        _letters.Pressed += Press;
        _use.Pressed += Take;
        UiFocus.FollowMouse(_use);
        Visible = false;
    }

    /// <summary>Show the panel with <paramref name="text"/> in it until the player takes a name. Null when they take none.</summary>
    public Task<string?> Ask(string text)
    {
        (_text, _typing, _asked) = (text, false, new());
        ModalStack.Instance?.Push(this);
        Draw(NameLetters.First);
        Visible = true;
        return _asked.Task;
    }

    private void Take()
    {
        if (_asked is not { } asked) return;
        _asked = null;
        Visible = false;
        ModalStack.Instance?.Pop(this);
        asked.SetResult(OwnHeroes.CleanName(_text));
    }

    private void Press(string key)
    {
        _text = NameLetters.Press(_text, key);
        Draw(_use.HasFocus() ? null : key);
    }

    private void Draw(string? lit)
    {
        _name.Text = _text;
        _letters.Present(NameLetters.Grid(_text));
        if (lit != null) UiFocus.Grab(_letters.Row(lit));
    }

    public override void _Input(InputEvent e)
    {
        if (_asked == null) return;
        if (e is InputEventJoypadButton or InputEventMouseButton) _typing = false;
        if (e is not InputEventKey { Pressed: true } key) return;
        if (key.Keycode is Key.Enter or Key.KpEnter)
        {
            if (!_typing || key.Echo) return;
            Take();
        }
        else if (NameLetters.KeyOf(key) is { } letter)
        {
            _typing = true;
            Press(letter);
        }
        else
        {
            _typing = false;
            return;
        }
        GetViewport().SetInputAsHandled();
    }
}
