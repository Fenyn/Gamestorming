using System.Collections.Generic;
using Godot;
using Ungilded.Fx;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Hazards;

/// <summary>The look of a hazard on its square, in the walked room and on a fight's board. The way to its wall or tree is -Z.</summary>
public partial class HazardModel : Node3D
{
    /// <summary>Shown until it is spent, from then on, and only once it went off. Each can be empty.</summary>
    [Export] public Node3D? Before { get; set; }
    [Export] public Node3D? After { get; set; }
    [Export] public Node3D? Struck { get; set; }

    [Export] public PackedScene? BlastScene { get; set; }
    [Export] public float BlastScale { get; set; } = 1f;
    /// <summary>A sound of the sound bank as it starts, and one as it strikes.</summary>
    [Export] public string Sound { get; set; } = "";
    [Export] public string HitSound { get; set; } = "";
    /// <summary>Seconds until it strikes.</summary>
    [Export] public float HitSeconds { get; set; } = 0.3f;

    protected HazardSite Site { get; private set; } = null!;

    public void Stand(HazardSite site)
    {
        Site = site;
        if (site.Toward != PF2eVec.zero) Rotation = new Vector3(0f, Mathf.Atan2(-site.Toward.x, -site.Toward.y), 0f);
        Show(site.Hazard.Spent, site.WentOff);
        Lay();
    }

    /// <summary>Fit the parts to the site.</summary>
    protected virtual void Lay() { }

    public void Show(bool spent, bool wentOff)
    {
        if (Before != null) Before.Visible = !spent;
        if (After != null) After.Visible = spent;
        if (Struck != null) Struck.Visible = spent && wentOff;
    }

    /// <summary>Play it going off over <paramref name="tiles"/>. Returns the seconds until it strikes.</summary>
    public float GoOff(IReadOnlyList<PF2eVec> tiles)
    {
        Ungilded.Audio.SoundBoard.Instance?.Play(Sound);
        var tween = CreateTween();
        Spring(tween, tiles);
        tween.TweenCallback(Callable.From(Strike));
        return HitSeconds;
    }

    /// <summary>What moves before it strikes. It lasts <see cref="HitSeconds"/>.</summary>
    protected virtual void Spring(Tween tween, IReadOnlyList<PF2eVec> tiles) => tween.TweenInterval(HitSeconds);

    /// <summary>It sounds and looks spent.</summary>
    protected void Land()
    {
        Ungilded.Audio.SoundBoard.Instance?.Play(HitSound);
        Show(true, true);
    }

    protected virtual void Strike()
    {
        Land();
        Blast(Vector3.Zero);
    }

    protected void Blast(Vector3 at)
    {
        if (BlastScene?.Instantiate<Node3D>() is not { } blast) return;
        if (blast is OneShotFx fx) fx.FxScale = BlastScale;
        blast.Position = at;
        if (blast is StockSpellFx stock) stock.GroundPosition = at;
        AddChild(blast);
    }
}
