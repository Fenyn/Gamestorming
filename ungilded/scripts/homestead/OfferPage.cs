using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Autoload;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <param name="Fact">Stands beside the title.</param>
/// <param name="Money">What the player has.</param>
public sealed record OfferBook(string Title, string Fact, int Money, IReadOnlyList<OfferView> Offers);

/// <summary>A list of offers, with the details of the lit one beside it: the planning board, the kitchen, the smithy, the shops. The focus stays in
/// the list. Left and right choose between the buttons of an offer. The game stands still while the page is open.</summary>
public partial class OfferPage : CanvasLayer
{
    [Export] public PackedScene LineScene { get; set; } = null!;
    [Export] public PackedScene NeedScene { get; set; } = null!;
    [Export] public PackedScene ActScene { get; set; } = null!;
    [Export] public string CloseCaption { get; set; } = "";
    [Export] public Vector2 ActSize { get; set; }

    /// <summary>The side of the picture beside the name: twice the art of an item of the homestead, three times the art of gear.</summary>
    [Export] public float PictureSide { get; set; } = 96f;

    /// <summary>An offer was taken.</summary>
    public event Action? Changed;

    private Func<OfferBook>? _read;
    private IReadOnlyList<OfferView> _offers = [];
    private readonly List<ListLine> _lines = new();
    private readonly List<Button> _acts = new();
    private KeyHintBar _hints = null!;
    private int _lit = -1, _armed = -1;

    public override void _Ready()
    {
        _hints = GetNode<KeyHintBar>("%Hints");
        _hints.Clicked += key => { if (key == InputNames.UiCancel) Close(); else Take(_armed); };
        Hide();
    }

    /// <param name="read">Reads the offers now, and again after each one taken.</param>
    public void Open(Func<OfferBook> read)
    {
        if (Visible) return;
        _read = read;
        ModalStack.Instance?.Push(this);
        GetTree().Paused = true;
        Show();
        Fill("", 0, 0);
    }

    public void Close()
    {
        if (!Visible) return;
        Hide();
        Empty();
        GetTree().Paused = false;
        ModalStack.Instance?.Pop(this);
    }

    /// <summary>Close, and do something once the pressed button is done.</summary>
    public void Leave(Action then) => Callable.From(() =>
    {
        Close();
        then();
    }).CallDeferred();

    public override void _ExitTree() => Close();

    public override void _Input(InputEvent e)
    {
        if (!Visible) return;
        bool onLine = GetViewport().GuiGetFocusOwner() is ListLine;
        if (e.IsActionPressed(InputNames.UiCancel)) Close();
        else if (onLine && e.IsActionPressed(InputNames.UiAccept)) Take(_armed);
        else if (onLine && e.IsActionPressed(InputNames.UiLeft)) Step(-1);
        else if (onLine && e.IsActionPressed(InputNames.UiRight)) Step(1);
        else return;
        GetViewport().SetInputAsHandled();
    }

    /// <summary>Read the offers and light one: the one with the key, or the one now in its place.</summary>
    private void Fill(string key, int place, int act)
    {
        var book = _read!();
        GetNode<Label>("%Title").Text = book.Title;
        GetNode<Label>("%Fact").Text = book.Fact;
        GetNode<Label>("%Money").Text = $"{book.Money}";
        Empty();
        _offers = book.Offers;
        for (int n = 0; n < _offers.Count; n++)
        {
            int at = n;
            var (offer, line) = (_offers[n], LineScene.Instantiate<ListLine>());
            GetNode<Control>("%Lines").AddChild(line);
            line.Present(offer.Name, offer.Acts.Any(a => a.Works) ? ThemeNames.PartyName : ThemeNames.ListNameDim, offer.Icon);
            line.FocusEntered += () => Light(at, 0);
            UiFocus.FollowMouse(line);
            _lines.Add(line);
        }
        if (_lines.Count == 0) { RenderHints(); return; }
        int same = _offers.ToList().FindIndex(offer => offer.Id == key);
        int next = same >= 0 ? same : Math.Min(place, _lines.Count - 1);
        Light(next, same >= 0 ? act : 0);
        UiFocus.Grab(_lines[next]);
    }

    private void Light(int at, int act)
    {
        if (at == _lit) return;
        _lit = at;
        var offer = _offers[at];
        GetNode<Label>("%Name").Text = offer.Name;
        GetNode<Label>("%Does").Text = offer.Does;
        var picture = GetNode<TextureRect>("%Picture");
        (picture.Texture, picture.Visible) = (offer.Icon, offer.Icon != null);
        if (offer.Icon != null) picture.CustomMinimumSize = new(PictureSide, PictureSide);
        ClearDetails();
        bool counts = offer.Amounts.Any(amount => amount.Need.Length > 0);
        GetNode<Control>("%Columns").Visible = offer.Amounts.Count > 0;
        GetNode<Control>("%HaveWord").Visible = counts;
        GetNode<Control>("%NeedWord").Visible = counts;
        GetNode<Control>("%PriceWord").Visible = !counts;
        foreach (var amount in offer.Amounts)
        {
            var row = NeedScene.Instantiate<NeedRow>();
            GetNode<Control>("%Needs").AddChild(row);
            row.Present(amount);
        }
        GetNode<Label>("%Note").Text = offer.Note;
        for (int n = 0; n < offer.Acts.Count; n++)
        {
            int index = n;
            var button = ActScene.Instantiate<Button>();
            (button.Text, button.Disabled, button.FocusMode, button.CustomMinimumSize) = (offer.Acts[n].Word, !offer.Acts[n].Works, Control.FocusModeEnum.None, ActSize);
            button.Pressed += () => Take(index);
            button.MouseEntered += () => Arm(index);
            GetNode<Control>("%Acts").AddChild(button);
            _acts.Add(button);
        }
        _armed = -1;
        var works = Enumerable.Range(0, _acts.Count).Where(n => !_acts[n].Disabled).ToArray();
        if (works.Length > 0) Arm(works.MinBy(n => Math.Abs(n - act))); else RenderHints();
    }

    /// <summary>Make a button the one that accept presses.</summary>
    private void Arm(int act)
    {
        if (act < 0 || act >= _acts.Count || _acts[act].Disabled) return;
        _armed = act;
        for (int n = 0; n < _acts.Count; n++) _acts[n].ThemeTypeVariation = n == act ? ThemeNames.SetupActOn : ThemeNames.SetupAct;
        RenderHints();
    }

    private void Step(int by)
    {
        int next = _armed + by;
        while (next >= 0 && next < _acts.Count && _acts[next].Disabled) next += by;
        Arm(next);
    }

    private void Take(int act)
    {
        if (_lit < 0 || act < 0 || act >= _acts.Count || _acts[act].Disabled) return;
        var (offer, place, read) = (_offers[_lit], _lit, _read);
        offer.Acts[act].Do();
        Changed?.Invoke();
        // The pressed button is still at work in this call, and it can open another page.
        Callable.From(() => { if (Visible && _read == read) Fill(offer.Id, place, act); }).CallDeferred();
    }

    private void RenderHints()
    {
        var hints = new List<(StringName, string)>();
        if (_armed >= 0) hints.Add((InputNames.UiAccept, _acts[_armed].Text));
        hints.Add((InputNames.UiCancel, CloseCaption));
        _hints.Show(hints);
    }

    private static void Clear(Node box)
    {
        foreach (var child in box.GetChildren()) { box.RemoveChild(child); child.QueueFree(); }
    }

    private void ClearDetails()
    {
        Clear(GetNode("%Needs"));
        Clear(GetNode("%Acts"));
        _acts.Clear();
    }

    private void Empty()
    {
        ClearDetails();
        Clear(GetNode("%Lines"));
        _lines.Clear();
        (_lit, _armed) = (-1, -1);
    }
}
