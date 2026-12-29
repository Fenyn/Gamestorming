using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Autoload;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <param name="Fact">Stands beside the title.</param>
public sealed record OfferBook(string Title, string Fact, IReadOnlyList<OfferView> Offers);

/// <summary>A list of offers: the planning board, the kitchen, the cart. The game stands still while it is open.</summary>
public partial class OfferPage : CanvasLayer
{
    [Export] public PackedScene RowScene { get; set; } = null!;
    [Export] public string PickCaption { get; set; } = "";
    [Export] public string CloseCaption { get; set; } = "";

    /// <summary>A longer list scrolls, in pixels.</summary>
    [Export] public float MostHeight { get; set; } = 800f;

    /// <summary>An offer was taken.</summary>
    public event Action? Changed;

    private Func<OfferBook>? _read;
    private readonly List<OfferRow> _rows = new();
    private KeyHintBar _hints = null!;

    public override void _Ready()
    {
        _hints = GetNode<KeyHintBar>("%Hints");
        _hints.Clicked += key => { if (key == InputNames.UiCancel) Close(); };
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
        _hints.Show(new (StringName, string)[] { (InputNames.UiAccept, PickCaption), (InputNames.UiCancel, CloseCaption) });
        Fill(0, 0);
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
        if (!Visible || !e.IsActionPressed(InputNames.UiCancel)) return;
        Close();
        GetViewport().SetInputAsHandled();
    }

    private void Fill(int row, int act)
    {
        var book = _read!();
        GetNode<Label>("%Title").Text = book.Title;
        GetNode<Label>("%Fact").Text = book.Fact;
        Empty();
        foreach (var offer in book.Offers)
        {
            var made = RowScene.Instantiate<OfferRow>();
            GetNode<Control>("%Rows").AddChild(made);
            made.Show(offer);
            made.Done += () => Taken(made);
            _rows.Add(made);
        }
        // A scroll box asks for no height of its own.
        float high = GetNode<Control>("%Rows").GetCombinedMinimumSize().Y;
        GetNode<Control>("%Scroll").CustomMinimumSize = new Vector2(GetNode<Control>("%Rows").GetCombinedMinimumSize().X, Math.Min(high, MostHeight));
        // The same button again, or the nearest that works.
        var working = _rows.SelectMany((r, i) => r.Acts.Select((b, n) => (Button: b, Row: i, Act: n))).Where(b => !b.Button.Disabled);
        UiFocus.Grab(working.OrderBy(b => (Math.Abs(b.Row - row), Math.Abs(b.Act - act))).FirstOrDefault().Button);
    }

    private void Taken(OfferRow row)
    {
        int at = _rows.IndexOf(row), act = row.Acts.ToList().FindIndex(b => b.HasFocus());
        Changed?.Invoke();
        // The pressed button is still at work in this call.
        Callable.From(() => { if (Visible) Fill(at, Math.Max(0, act)); }).CallDeferred();
    }

    private void Empty()
    {
        foreach (var row in _rows)
        {
            row.GetParent().RemoveChild(row);
            row.QueueFree();
        }
        _rows.Clear();
    }
}
