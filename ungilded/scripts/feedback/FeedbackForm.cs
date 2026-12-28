using Godot;
using Ungilded.Dev;
using Ungilded.UI;

namespace Ungilded.Feedback;

/// <summary>The tester's feedback form, autoloaded: a note and marks drawn on the frozen picture of the game. F1 in a release build, F2 in a debug build, where F1 is the bug reporter's.
/// It is an exclusive window, so no key or click reaches the game while it is open. The tree pauses and goes back to
/// what it was.</summary>
public partial class FeedbackForm : Node
{
    [Export] public Key ReleaseKey { get; set; } = Key.F1;
    [Export] public Key DebugKey { get; set; } = Key.F2;
    [Export] public NodePath ReporterPath { get; set; } = "/root/BugReporter";
    [Export] public float NoticeSeconds { get; set; } = 6f;

    private Window _window = null!;
    private TextEdit _note = null!;
    private TextureRect _shot = null!;
    /// <summary>The bug reporter's drawing layer (addons/bug_reporter/bug_sketch.gd).</summary>
    private Control _marks = null!;
    private Button _send = null!;
    private Label _problem = null!, _notice = null!;
    private FeedbackHint _hint = null!;
    private Control _noticeBox = null!;
    private Timer _noticeTimer = null!;
    private Image? _picture;
    /// <summary>Counts the times the form opened, so a slow answer does not close a later form.</summary>
    private int _opened;
    private bool _opening;
    private bool _pausedBefore;
    private Input.MouseModeEnum _mouseBefore;

    private Key FormKey => OS.IsDebugBuild() ? DebugKey : ReleaseKey;
    private bool ReporterOpen => GetNodeOrNull(ReporterPath)?.Call("is_open").AsBool() == true;

    public override void _Ready()
    {
        _window = GetNode<Window>("%Window");
        _note = GetNode<TextEdit>("%Note");
        _shot = GetNode<TextureRect>("%Shot");
        _marks = GetNode<Control>("%Marks");
        _send = GetNode<Button>("%Send");
        _problem = GetNode<Label>("%Problem");
        _notice = GetNode<Label>("%Notice");
        _noticeBox = GetNode<Control>("%NoticeBox");
        _noticeTimer = GetNode<Timer>("%NoticeTimer");
        _hint = GetNode<FeedbackHint>("%Hint");
        if (TesterBuild.ForTester) _hint.ShowKey(FormKey);
        _send.Pressed += Send;
        GetNode<Button>("%Cancel").Pressed += Close;
        GetNode<Button>("%Clear").Pressed += () => _marks.Call("clear");
        _window.WindowInput += OnFormInput;
        _noticeTimer.Timeout += _noticeBox.Hide;
        // Raised before any node of the game sees the key.
        GetTree().Root.WindowInput += OnGameInput;
    }

    public override void _ExitTree()
    {
        GetTree().Root.WindowInput -= OnGameInput;
    }

    private void OnGameInput(InputEvent e)
    {
        if (e is InputEventKey { Pressed: true, Echo: false } pressed && pressed.Keycode == FormKey && !_window.Visible && !ReporterOpen) Open();
    }

    private void OnFormInput(InputEvent e)
    {
        if (!e.IsActionPressed(InputNames.UiCancel)) return;
        // After the window has passed the key on.
        Callable.From(Close).CallDeferred();
    }

    public async void Open()
    {
        if (_window.Visible || _opening) return;
        _opening = true;
        _pausedBefore = GetTree().Paused;
        GetTree().Paused = true;
        // The picture is taken from a frame drawn without the line and the notice.
        _hint.Hide();
        _noticeBox.Hide();
        await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
        _opening = false;
        _picture = ScreenPicture.Take(GetViewport());
        _shot.Texture = ImageTexture.CreateFromImage(_picture);
        _marks.Call("begin", _picture.GetSize());
        _mouseBefore = Input.MouseMode;
        Input.MouseMode = Input.MouseModeEnum.Visible;
        _opened++;
        _problem.Hide();
        _note.Clear();
        Lock(false);
        _window.Position = Vector2I.Zero;
        _window.Size = (Vector2I)GetTree().Root.GetVisibleRect().Size;
        _window.Show();
        UiFocus.Grab(_note);
    }

    public void Close()
    {
        if (!_window.Visible) return;
        _window.Hide();
        _hint.Visible = TesterBuild.ForTester;
        _shot.Texture = null;
        GetTree().Paused = _pausedBefore;
        Input.MouseMode = _mouseBefore;
    }

    /// <summary>The form stays up until Discord answers, and keeps the text when the report does not get there.</summary>
    private async void Send()
    {
        if (_picture == null) return;
        int form = _opened;
        Lock(true);
        _problem.Hide();
        var marked = _marks.Call("render_marked", _picture).As<Image?>();
        bool sent = await FeedbackDelivery.Send(FeedbackReport.Of(_note.Text.Trim(), _picture, marked, GetTree()));
        if (!IsInsideTree() || form != _opened) return;
        if (sent || !_window.Visible)
        {
            Close();
            Notice(sent ? "Sent" : NotSent);
            return;
        }
        _problem.Text = NotSent;
        _problem.Show();
        Lock(false);
        UiFocus.Grab(_note);
    }

    private void Lock(bool sending)
    {
        _send.Disabled = sending;
        _note.Editable = !sending;
        _marks.MouseFilter = sending ? Control.MouseFilterEnum.Ignore : Control.MouseFilterEnum.Stop;
    }

    private const string NotSent = "Couldn't send";

    /// <summary>A line at the foot of the screen.</summary>
    private void Notice(string text)
    {
        _notice.Text = text;
        _noticeBox.Show();
        _noticeTimer.Start(NoticeSeconds);
    }
}
