using Godot;
using Ungilded.Dev;
using Ungilded.UI;

namespace Ungilded.Feedback;

/// <summary>The tester's feedback form, autoloaded: F1 in a release build, F2 in a debug build, where F1 is the bug reporter's.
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
    private TextureRect _preview = null!;
    private Button _send = null!;
    private Label _problem = null!, _notice = null!;
    private Control _noticeBox = null!;
    private Timer _noticeTimer = null!;
    private Image? _picture;
    /// <summary>Counts the times the form opened, so a slow answer does not close a later form.</summary>
    private int _opened;
    private bool _pausedBefore;
    private Input.MouseModeEnum _mouseBefore;

    private bool ReporterOpen => GetNodeOrNull(ReporterPath)?.Call("is_open").AsBool() == true;

    public override void _Ready()
    {
        _window = GetNode<Window>("%Window");
        _note = GetNode<TextEdit>("%Note");
        _preview = GetNode<TextureRect>("%Preview");
        _send = GetNode<Button>("%Send");
        _problem = GetNode<Label>("%Problem");
        _notice = GetNode<Label>("%Notice");
        _noticeBox = GetNode<Control>("%NoticeBox");
        _noticeTimer = GetNode<Timer>("%NoticeTimer");
        _send.Pressed += Send;
        GetNode<Button>("%Cancel").Pressed += Close;
        _note.TextChanged += () => _send.Disabled = string.IsNullOrWhiteSpace(_note.Text);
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
        var key = OS.IsDebugBuild() ? DebugKey : ReleaseKey;
        if (e is InputEventKey { Pressed: true, Echo: false } pressed && pressed.Keycode == key && !_window.Visible && !ReporterOpen) Open();
    }

    private void OnFormInput(InputEvent e)
    {
        if (!e.IsActionPressed(InputNames.UiCancel)) return;
        // After the window has passed the key on.
        Callable.From(Close).CallDeferred();
    }

    public void Open()
    {
        if (_window.Visible) return;
        _picture = ScreenPicture.Take(GetViewport());
        _preview.Texture = ImageTexture.CreateFromImage(_picture);
        _pausedBefore = GetTree().Paused;
        GetTree().Paused = true;
        _mouseBefore = Input.MouseMode;
        Input.MouseMode = Input.MouseModeEnum.Visible;
        _opened++;
        _noticeBox.Hide();
        _problem.Text = "";
        _note.Editable = true;
        _note.Clear();
        _send.Disabled = true;
        _window.Position = Vector2I.Zero;
        _window.Size = (Vector2I)GetTree().Root.GetVisibleRect().Size;
        _window.Show();
        UiFocus.Grab(_note);
    }

    public void Close()
    {
        if (!_window.Visible) return;
        _window.Hide();
        _preview.Texture = null;
        GetTree().Paused = _pausedBefore;
        Input.MouseMode = _mouseBefore;
    }

    /// <summary>The form stays up until Discord answers, and keeps the text when the report does not get there.</summary>
    private async void Send()
    {
        if (_picture == null) return;
        int form = _opened;
        _send.Disabled = true;
        _note.Editable = false;
        _problem.Text = "Sending";
        bool sent = await FeedbackDelivery.Send(FeedbackReport.Of(_note.Text.Trim(), _picture, GetTree()));
        if (!IsInsideTree() || form != _opened) return;
        bool waiting = _window.Visible;
        if (sent) Close();
        if (sent || !waiting) Notice(sent ? "Feedback sent" : NotSent);
        if (sent || !waiting) return;
        _problem.Text = NotSent;
        _send.Disabled = false;
        _note.Editable = true;
        UiFocus.Grab(_note);
    }

    private const string NotSent = "The report could not be sent.";

    /// <summary>A line at the foot of the screen.</summary>
    private void Notice(string text)
    {
        _notice.Text = text;
        _noticeBox.Show();
        _noticeTimer.Start(NoticeSeconds);
    }
}
