using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>
/// The moment a party hero goes down or dies: the board dims round the hero, a line names them, and the board
/// waits. A death also takes the color out of the board, and the light on the hero goes out at the end. Heroes who
/// fall while a moment plays join it, and a moment soon after another is shorter. <see cref="Current"/> always
/// completes: at the end, after a skip, and when the fight goes away.
/// </summary>
public partial class FallenMoment : CanvasLayer
{
    private const int MaxPools = 4;

    [ExportGroup("Down")]
    [Export] public float DownSeconds { get; set; } = 0.8f;
    [Export] public float DownDim { get; set; } = 0.7f;
    [Export] public float DownDrain { get; set; } = 0.25f;
    [Export] public float DownWordsAt { get; set; } = 0.12f;
    /// <summary>When the body lands.</summary>
    [Export] public float ThudAt { get; set; } = 0.18f;

    [ExportGroup("Death")]
    [Export] public float DeathSeconds { get; set; } = 2.1f;
    [Export] public float DeathDim { get; set; } = 0.93f;
    [Export] public float DeathWordsAt { get; set; } = 0.4f;
    [Export] public float BellAt { get; set; } = 0.3f;
    [Export] public float BellPitch { get; set; } = 0.55f;
    [Export] public float LightOutAt { get; set; } = 1.35f;
    [Export] public float LightOutSeconds { get; set; } = 0.35f;
    /// <summary>The share of the music that is left at the height of a death.</summary>
    [Export] public float Quiet { get; set; } = 0.04f;

    [ExportGroup("Both")]
    [Export] public float RiseSeconds { get; set; } = 0.16f;
    [Export] public float LiftSeconds { get; set; } = 0.24f;
    /// <summary>The time left at least when another hero joins.</summary>
    [Export] public float JoinSeconds { get; set; } = 0.5f;
    [Export] public float RepeatWithinSeconds { get; set; } = 3f;
    [Export] public float RepeatShare { get; set; } = 0.55f;
    /// <summary>A press this early does not skip, so the click that ended the last roll cannot hide a death.</summary>
    [Export] public float SkipGraceSeconds { get; set; } = 0.35f;
    [Export] public float PoolMetres { get; set; } = 1.25f;
    [Export] public float PoolLift { get; set; } = 0.4f;
    [Export] public float WordsHigh { get; set; } = 0.135f;
    /// <summary>Where the words go when the hero lies at the top of the screen.</summary>
    [Export] public float WordsLow { get; set; } = 0.66f;
    [Export] public Vector2 HighBand { get; set; } = new(0.02f, 0.4f);

    /// <summary>A multiplier on the time, 1 at the normal combat speed.</summary>
    public Func<float> Pace { get; set; } = () => 1f;

    /// <summary>Called with true as a moment starts and false as it ends, to clear the board of cards.</summary>
    public Action<bool> Holding { get; set; } = _ => { };

    public Task Current => _over?.Task ?? Task.CompletedTask;
    public bool Playing => _over != null;
    public string DownText => _down.Text;
    public string DeathText => _death.Text;

    private ColorRect _shade = null!;
    private ShaderMaterial _light = null!;
    private Control _words = null!;
    private Label _down = null!, _death = null!;
    private TaskCompletionSource? _over;
    private readonly List<UnitVisual3D> _heroes = new();
    private readonly List<string> _downs = new(), _deaths = new();
    private readonly Vector3[] _pools = new Vector3[MaxPools];
    private bool _dies, _sounded;
    private float _clock, _share = 1f, _dim, _drain, _lit;
    private ulong _endedAt;

    private float Total => _dies ? DeathSeconds : DownSeconds;

    public override void _Ready()
    {
        _shade = GetNode<ColorRect>("%Shade");
        _light = (ShaderMaterial)_shade.Material;
        _words = GetNode<Control>("%Words");
        (_down, _death) = (GetNode<Label>("%DownText"), GetNode<Label>("%DeathText"));
        Clear();
    }

    public override void _ExitTree() => Stop();

    public Task ShowDown(UnitVisual3D hero) => Show(hero, dies: false);

    public Task ShowDeath(UnitVisual3D hero) => Show(hero, dies: true);

    private Task Show(UnitVisual3D hero, bool dies)
    {
        string name = hero.Character.Name;
        if (_over == null)
        {
            Clear();
            bool repeat = _endedAt > 0 && Time.GetTicksMsec() - _endedAt < RepeatWithinSeconds * 1000f;
            _share = repeat ? RepeatShare : 1f;
            _over = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
            _shade.Visible = _words.Visible = true;
            Holding(true);
        }
        if (dies)
        {
            _downs.Remove(name);
            if (!_deaths.Contains(name)) _deaths.Add(name);
            if (!_dies) (_dies, _clock, _sounded) = (true, 0f, false);
        }
        else if (!_deaths.Contains(name) && !_downs.Contains(name)) _downs.Add(name);
        if (!_heroes.Contains(hero)) _heroes.Add(hero);
        _clock = Mathf.Min(_clock, Total - LiftSeconds - JoinSeconds);
        _down.Text = _downs.Count == 0 ? "" : $"{FateMark.Names(_downs)} {(_downs.Count == 1 ? "is" : "are")} down";
        _death.Text = _deaths.Count == 0 ? "" : $"{FateMark.Names(_deaths)} {(_deaths.Count == 1 ? "dies" : "die")}";
        (_down.Visible, _death.Visible) = (_downs.Count > 0, _deaths.Count > 0);
        PlacePools();
        PlaceWords();
        return _over.Task;
    }

    /// <summary>End at once, as the fight goes away.</summary>
    public void Stop()
    {
        if (_over == null) return;
        Clear();
        _endedAt = 0;
        Finish();
    }

    private void Finish()
    {
        var over = _over;
        _over = null;
        if (over == null) return;
        Holding(false);
        over.TrySetResult();
    }

    private void Clear()
    {
        _heroes.Clear();
        _downs.Clear();
        _deaths.Clear();
        (_dies, _sounded, _clock, _dim, _drain, _lit) = (false, false, 0f, 0f, 0f, 1f);
        _words.Modulate = Colors.Transparent;
        _shade.Visible = _words.Visible = false;
        Audio.SoundBoard.Instance?.Dip(1f);
    }

    public override void _Input(InputEvent input)
    {
        if (_over == null || !DiceRollPanel.IsSkip(input)) return;
        GetViewport()?.SetInputAsHandled();
        if (_clock >= SkipGraceSeconds) _clock = Mathf.Max(_clock, Total - LiftSeconds);
    }

    public override void _Process(double delta)
    {
        if (_over == null) return;
        float step = (float)delta / Mathf.Max(0.05f, Pace() * _share);
        _clock += step;
        bool lifts = _clock >= Total - LiftSeconds;
        float speed = step / (lifts ? LiftSeconds : RiseSeconds);
        _dim = Mathf.MoveToward(_dim, lifts ? 0f : _dies ? DeathDim : DownDim, speed);
        _drain = Mathf.MoveToward(_drain, lifts ? 0f : _dies ? 1f : DownDrain, speed);
        bool goesOut = _dies && _clock >= LightOutAt;
        _lit = Mathf.MoveToward(_lit, goesOut ? 0f : 1f, step / (goesOut ? LightOutSeconds : RiseSeconds));
        bool speaks = !lifts && _clock >= (_dies ? DeathWordsAt : DownWordsAt);
        _words.Modulate = Colors.White with { A = Mathf.MoveToward(_words.Modulate.A, speaks ? 1f : 0f, step / RiseSeconds) };
        if (!_sounded && _clock >= (_dies ? BellAt : ThudAt))
        {
            _sounded = true;
            if (_dies) Audio.SoundBoard.Instance?.Play("hero_dies", pitch: BellPitch);
            else Audio.SoundBoard.Instance?.Play("downed");
        }
        if (_dies) Audio.SoundBoard.Instance?.Dip(Mathf.Lerp(1f, Quiet, _drain));
        PlacePools();
        _light.SetShaderParameter("dim", _dim);
        _light.SetShaderParameter("drain", _drain);
        _light.SetShaderParameter("lit", _lit);
        _light.SetShaderParameter("cold", _dies ? 1f : 0f);
        if (_clock < Total) return;
        _endedAt = Time.GetTicksMsec();
        Clear();
        Finish();
    }

    /// <summary>The light on each hero: its place as a share of the screen, and its radius as a share of the height.</summary>
    private void PlacePools()
    {
        int count = 0;
        if (GetViewport()?.GetCamera3D() is { } camera)
        {
            var screen = GetViewport().GetVisibleRect().Size;
            foreach (var hero in _heroes.Where(IsInstanceValid).Reverse().Take(MaxPools))
            {
                var at = hero.GlobalPosition + Vector3.Up * PoolLift;
                if (camera.IsPositionBehind(at)) continue;
                var middle = camera.UnprojectPosition(at);
                float radius = middle.DistanceTo(camera.UnprojectPosition(at + camera.GlobalBasis.X * PoolMetres));
                _pools[count++] = new Vector3(middle.X / screen.X, middle.Y / screen.Y, radius / screen.Y);
            }
        }
        _light.SetShaderParameter("pools", _pools);
        _light.SetShaderParameter("pool_count", count);
        _poolCount = count;
    }

    private int _poolCount;

    private void PlaceWords()
    {
        bool covered = _pools.Take(_poolCount).Any(pool => pool.Y > HighBand.X && pool.Y < HighBand.Y);
        float top = covered ? WordsLow : WordsHigh;
        (_words.AnchorTop, _words.AnchorBottom) = (top, top);
    }
}
