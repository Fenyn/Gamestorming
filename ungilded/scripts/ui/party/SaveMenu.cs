using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using Godot;
using Ungilded.Autoload;
using Ungilded.Story;

namespace Ungilded.UI;

/// <summary>
/// The list of save slots, to save in at a save point and to load from on the title. It asks before a save goes
/// over a used slot. It reads the slots and writes none: the host does what <see cref="Chosen"/> says. Open, it
/// pauses the tree and holds the modal stack.
/// </summary>
public partial class SaveMenu : CanvasLayer
{
    /// <summary>A place's name by its screen id.</summary>
    [Export] public Godot.Collections.Dictionary<string, string> PlaceNames { get; set; } = new();

    /// <summary>The name of a screen that has none.</summary>
    [Export] public string OtherPlace { get; set; } = "";

    [Export] public string TimeFormat { get; set; } = "MMM d, yyyy, h:mm tt";

    /// <summary>The player picked this slot. The menu has closed.</summary>
    public event Action<int>? Chosen;

    /// <summary>The player went back without a pick.</summary>
    public event Action? Cancelled;

    private static readonly StringName[] Keys =
        { InputNames.UiCancel, InputNames.UiAccept, InputNames.Interact, InputNames.UiUp, InputNames.UiDown };
    private static readonly string[] Answers = { "Save", "Cancel" };
    private static readonly NodePath ReporterPath = "/root/BugReporter";
    private static readonly StringName ReporterIsOpen = "is_open";

    private Label _title = null!, _question = null!;
    private Control _backdrop = null!, _page = null!, _confirm = null!;
    private PartyRowList _answers = null!;
    private KeyHintBar _hints = null!;
    private IReadOnlyList<SaveSlot> _slots = Array.Empty<SaveSlot>();
    private bool _saving, _held;

    public bool IsOpen => Visible;
    public bool Asking => _confirm.Visible;
    public PartyRowList List { get; private set; } = null!;

    private bool ReporterOpen => GetNodeOrNull(ReporterPath)?.Call(ReporterIsOpen).AsBool() == true;
    private SaveSlot Lit => _slots[List.Index];

    public override void _Ready()
    {
        _backdrop = GetNode<Control>("%Backdrop");
        _page = GetNode<Control>("%Page");
        _title = GetNode<Label>("%PageTitle");
        List = GetNode<PartyRowList>("%SlotRows");
        _confirm = GetNode<Control>("%Confirm");
        _question = GetNode<Label>("%Question");
        _answers = GetNode<PartyRowList>("%Answers");
        _hints = GetNode<KeyHintBar>("%Hints");
        List.Chosen += _ => Pick();
        List.Lit += _ => ShowHints();
        _answers.SetRows(Answers.Length, (row, i) => row.Text = Answers[i], Answers.Length - 1);
        _answers.Chosen += i => { if (i == 0) Finish(); else Ask(false); };
        _hints.Clicked += OnKey;
        Hide();
    }

    public override void _ExitTree()
    {
        Release();
    }

    /// <param name="slot">The slot to light first: the run's own, or the newest save.</param>
    public void OpenToSave(int slot) => Open("Save", saving: true, slot);

    public void OpenToLoad(int slot) => Open("Load", saving: false, slot);

    private void Open(string title, bool saving, int slot)
    {
        if (_held) return;
        _held = true;
        (_title.Text, _saving, _slots) = (title, saving, StorySaves.Slots());
        ModalStack.Instance?.Push(this);
        GetTree().Paused = true;
        Show();
        Ask(false);
        List.SetRows(_slots.Count, (row, i) => Fill((SaveSlotRow)row, _slots[i]), _slots.ToList().FindIndex(s => s.Number == slot));
        MenuMotion.FadeIn(_backdrop);
        MenuMotion.FadeIn(_page);
        List.Enter();
        ShowHints();
    }

    private void Fill(SaveSlotRow row, SaveSlot slot)
    {
        string place = slot.Save is { } save ? PlaceNames.TryGetValue(save.Place.Screen, out var name) ? name : OtherPlace
            : slot.Used ? "Can't be read" : "Empty";
        row.Show(slot.Number, place, slot.When?.ToString(TimeFormat, CultureInfo.InvariantCulture) ?? "");
        row.Dim = slot.Save == null;
    }

    private bool CanPick => _saving || Lit.Save != null;

    private void Pick()
    {
        if (!CanPick) return;
        if (_saving && Lit.Used) Ask(true);
        else Finish();
    }

    private void Ask(bool asking)
    {
        _confirm.Visible = asking;
        List.Active = !asking;
        if (asking)
        {
            _question.Text = $"Save over slot {Lit.Number}?";
            _answers.Light(Answers.Length - 1);
        }
        ShowHints();
    }

    private void Finish()
    {
        int slot = Lit.Number;
        Close(() => Chosen?.Invoke(slot));
    }

    private void Back()
    {
        if (Asking)
        {
            Ask(false);
            return;
        }
        Close(() => Cancelled?.Invoke());
    }

    /// <summary>The tree stays paused until the key press that closed the menu is old. The field reads the interact
    /// key's state, so the same press would open the slots again.</summary>
    private async void Close(Action then)
    {
        Hide();
        var tree = GetTree();
        await ToSignal(tree, SceneTree.SignalName.PhysicsFrame);
        await ToSignal(tree, SceneTree.SignalName.PhysicsFrame);
        await ToSignal(tree, SceneTree.SignalName.ProcessFrame);
        if (!_held) return;
        Release();
        then();
    }

    private void Release()
    {
        if (!_held) return;
        _held = false;
        GetTree().Paused = false;
        ModalStack.Instance?.Pop(this);
    }

    /// <summary>The menu takes its keys before anything under it, and stands aside for the F1 reporter.</summary>
    public override void _Input(InputEvent e)
    {
        if (!Visible || ReporterOpen) return;
        foreach (var key in Keys)
        {
            if (!e.IsActionPressed(key, allowEcho: key == InputNames.UiUp || key == InputNames.UiDown)) continue;
            GetViewport().SetInputAsHandled();
            OnKey(key);
            return;
        }
    }

    private void OnKey(StringName key)
    {
        var live = Asking ? _answers : List;
        switch ((string)key)
        {
            case InputNames.UiCancel: Back(); break;
            case InputNames.UiAccept or InputNames.Interact: live.Choose(); break;
            case InputNames.UiUp: live.Step(-1); break;
            case InputNames.UiDown: live.Step(1); break;
        }
    }

    private void ShowHints() => _hints.Show(Hints());

    private IEnumerable<(StringName, string)> Hints()
    {
        if (Asking) yield return (InputNames.UiAccept, "Select");
        else if (_slots.Count > 0 && CanPick) yield return (InputNames.UiAccept, _title.Text);
        yield return (InputNames.UiCancel, Asking || !_saving ? "Back" : "Close");
    }
}
