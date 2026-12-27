using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story;

/// <summary>A full-screen painting over the field, held until the player advances
/// (<see cref="PrologueBeat.Picture"/>). It lies under the black of <see cref="FadeOverlay"/>, which covers both changes.</summary>
public partial class PictureView : CanvasLayer
{
    /// <summary>Seconds the painting stands before it takes a click.</summary>
    [Export] public float LeadSeconds { get; set; } = 0.8f;

    private Control _slot = null!;
    private AdvanceMark _mark = null!;
    private TaskCompletionSource? _advance;
    private CrawlScenery? _scenery;

    public override void _Ready()
    {
        _slot = GetNode<Control>("%Slot");
        _mark = GetNode<AdvanceMark>("%Mark");
    }

    /// <summary>Load ahead what <paramref name="picture"/> needs to open.</summary>
    public static void Prepare(PackedScene picture)
    {
        var scenery = picture.Instantiate<CrawlScenery>();
        scenery.Prepare();
        scenery.Free();
    }

    public void Open(PackedScene picture)
    {
        Close();
        _scenery = picture.Instantiate<CrawlScenery>();
        _slot.AddChild(_scenery);
        Show();
        _scenery.Play();
    }

    /// <summary>Wait for the picture's opening camera move. Returns at once for a picture with none.</summary>
    public Task Arrive() => _scenery?.Arrive() ?? Task.CompletedTask;

    /// <summary>Bring the camera to its rest sooner, without a jump.</summary>
    public void Hurry() => _scenery?.Hurry();

    /// <summary>The left and right edge of <paramref name="speaker"/> on the picture, as shares of its width, or null.</summary>
    public Vector2? SpanOf(string speaker) => _scenery?.SpanOf(speaker);

    public async Task WaitForAdvance()
    {
        await ToSignal(GetTree().CreateTimer(LeadSeconds), SceneTreeTimer.SignalName.Timeout);
        _advance = new TaskCompletionSource();
        _mark.Show();
        await _advance.Task;
        _advance = null;
        _mark.Hide();
    }

    public void Close()
    {
        _scenery = null;
        foreach (var child in _slot.GetChildren()) child.QueueFree();
        Hide();
    }

    public override void _Input(InputEvent @event)
    {
        if (_advance == null || !StoryInput.IsAdvanceKey(@event) && !StoryInput.IsAdvanceClick(@event)) return;
        GetViewport().SetInputAsHandled();
        _advance.TrySetResult();
    }
}
