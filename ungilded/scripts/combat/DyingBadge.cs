using Ungilded.UI;
using Godot;
using PF2e.Conditions;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// The one condition mark on the board: a dying unit's Dying icon and "value/threshold" on an ink
/// plate with an accent top edge, right of its HP bar: the timeline number holds the left. The
/// threshold is the dying value that kills (4, plus 1 for Diehard, less Doomed). A hero who is prone
/// and not dying shows the Prone icon and the condition's name on the plate, since the sprite has no
/// prone pose. Every
/// part is drawn under the name plates. The node sits at the HP bar's centre; each frame it faces the
/// camera like the bar and lays the parts out rightward from the bar's edge in screen pixels. A host
/// can give the badge a hover (<see cref="CapHover"/>) that shows over the plate while the unit's
/// dying value is capped; an empty hover shows nothing.
/// </summary>
public partial class DyingBadge : Node3D
{
    [Export] public ConditionIconSet Icons { get; set; } = null!;
    /// <summary>Screen pixels per art pixel; the pack's art is 22 px.</summary>
    [Export] public int IconScale { get; set; } = 1;
    [Export] public int NativeIconSize { get; set; } = 32;
    /// <summary>Screen pixels between the plate and the bar, and between the icon and the value.</summary>
    [Export] public float Gap { get; set; } = 4;
    [Export] public float Padding { get; set; } = 3;
    [Export] public float EdgeHeight { get; set; } = 2;

    private Sprite3D _icon = null!;
    private System.Func<float> _barZoom = () => 1f;
    private Label3D _value = null!;
    private MeshInstance3D _plate = null!;
    private MeshInstance3D _edge = null!;
    private Control _hover = null!;
    private ICharacter? _character;
    private float _barHalfPixels;

    /// <summary>The Dying value on show, 0 while hidden.</summary>
    public int Value { get; private set; }

    /// <summary>The dying value that kills the unit now.</summary>
    public int Threshold { get; private set; } = PF2eRules.DyingThreshold;

    /// <summary>The badge's text: "value/threshold", or the condition's name while it shows Prone.</summary>
    public string Text => _value.Text;

    /// <summary>The hover over the plate while the unit's dying value is capped (a house rule).
    /// Empty shows no hover.</summary>
    public string CapHover { get; set; } = "";

    /// <summary>True while the cap hover is live over the plate.</summary>
    public bool CapHoverShown => _hover.Visible;

    /// <summary>True while the badge stands for Prone (a hero prone and not dying).</summary>
    public bool ProneShown { get; private set; }

    private int _shownValue = -1, _shownThreshold = -1;
    private bool _shownProne;
    private Texture2D? _dyingIcon, _proneIcon;

    private float IconPixels => UI.PixelBadge.Snap(this, NativeIconSize * IconScale);

    public override void _Ready()
    {
        _icon = GetNode<Sprite3D>("%DyingIcon");
        _value = GetNode<Label3D>("%DyingValue");
        _plate = GetNode<MeshInstance3D>("%DyingPlate");
        _edge = GetNode<MeshInstance3D>("%DyingEdge");
        _hover = GetNode<Control>("%DyingHover");
        _hover.Visible = false;
        _dyingIcon = Icons.Find(nameof(Condition.Dying));
        _proneIcon = Icons.Find(nameof(Condition.Prone));
        _icon.Texture = _dyingIcon;
        _value.Modulate = UiColors.Text;
        _value.OutlineModulate = UiColors.Ink;
        _plate.MaterialOverride = Flat(UiColors.Ink, _icon.RenderPriority - 2);
        _edge.MaterialOverride = Flat(UiColors.Accent, _icon.RenderPriority - 1);
        Visible = false;
    }

    /// <param name="barScreenWidth">The HP bar's full-size width in screen pixels; the badge sits right of it.</param>
    /// <param name="barZoom">The bar's current size step (<see cref="ZoomScale"/>). The badge's 18 px
    /// value keeps its size, but it follows the bar's edge as the bar shrinks.</param>
    /// <param name="barPosition">The bar's centre this frame; the badge follows it when the plate
    /// layout lifts the bar clear of another unit's plate.</param>
    /// <param name="shownHp">The HP the bar shows. The badge waits while the bar trails the live HP,
    /// so it never appears while the roll that dropped the unit still plays.</param>
    public void Configure(ICharacter character, float barScreenWidth, System.Func<float> barZoom, System.Func<Vector3> barPosition,
        System.Func<int> shownHp)
    {
        _character = character;
        _barHalfPixels = barScreenWidth / 2;
        _barZoom = barZoom;
        _barPosition = barPosition;
        _shownHp = shownHp;
    }

    private System.Func<int>? _shownHp;

    private System.Func<Vector3>? _barPosition;

    private float BarHalfPixels => _barHalfPixels * _barZoom();

    /// <summary>Screen rectangle of the plate for this frame's camera, or null while hidden.</summary>
    public Rect2? ScreenRect(Camera3D camera)
    {
        if (!IsVisibleInTree() || camera.IsPositionBehind(_value.GlobalPosition)) return null;
        var size = PlateSize();
        var edge = camera.UnprojectPosition(GlobalPosition) + new Vector2(BarHalfPixels, 0);
        return new Rect2(edge.X + Gap, edge.Y - size.Y / 2, size.X, size.Y);
    }

    public override void _Process(double delta)
    {
        bool barCaughtUp = _shownHp == null || _shownHp() <= (_character?.Health?.CurrentHP ?? 0);
        Value = _character?.Health?.IsDead == false && barCaughtUp
            ? _character.Conditions?.GetConditionValue(Condition.Dying) ?? 0 : 0;
        Threshold = _character?.Health?.DyingSystem?.DyingThreshold ?? PF2eRules.DyingThreshold;
        ProneShown = Value == 0 && _character is { TeamId: 1, Health.IsDead: false }
            && _character.Conditions?.HasCondition(Condition.Prone) == true;
        if (Value != _shownValue || Threshold != _shownThreshold || ProneShown != _shownProne)
        {
            _shownValue = Value;
            _shownThreshold = Threshold;
            _shownProne = ProneShown;
            _value.Text = Value > 0 ? $"{Value}/{Threshold}" : ProneShown ? ProneName() : "";
            _icon.Texture = ProneShown ? _proneIcon : _dyingIcon;
        }
        var camera = GetViewport()?.GetCamera3D();
        float height = GetViewport()?.GetVisibleRect().Size.Y ?? 0;
        Visible = (Value > 0 || ProneShown) && camera != null && height > 0;
        if (!Visible)
        {
            _hover.Visible = false;
            return;
        }
        if (_barPosition != null) GlobalPosition = _barPosition();
        GlobalBasis = camera!.GlobalBasis;
        float depth = ZoomScale.Depth(camera, GlobalPosition);
        float pixel = 2f * Mathf.Tan(Mathf.DegToRad(camera.Fov) / 2f) / height;
        float unit = pixel * depth;
        _value.PixelSize = pixel;
        var anchor = new Vector3(BarHalfPixels * unit, 0, 0);
        _value.Position = anchor;
        _icon.Position = anchor;
        float valueWidth = ValueWidth();
        _value.Offset = new Vector2(2 * Gap + Padding + IconPixels + valueWidth / 2, 0);
        int texture = _icon.Texture?.GetWidth() ?? 1;
        _icon.PixelSize = pixel * IconPixels / texture;
        _icon.Offset = new Vector2((Gap + Padding + IconPixels / 2) * texture / IconPixels, 0);

        var size = PlateSize();
        float centre = Gap + size.X / 2;
        _plate.Position = anchor + new Vector3(centre * unit, 0, 0);
        _plate.Scale = new Vector3(size.X * unit, size.Y * unit, 1);
        _edge.Position = anchor + new Vector3(centre * unit, (size.Y - EdgeHeight) / 2 * unit, 0);
        _edge.Scale = new Vector3(size.X * unit, EdgeHeight * unit, 1);
        PlaceHover(camera);
    }

    /// <summary>The condition's name as the condition marks print it ("Prone"): the icon alone does
    /// not read at this size, and the sprite has no prone pose.</summary>
    private static string ProneName()
        => ConditionDatabase.Instance?.Prone is { } prone ? ConditionMarks.Name(prone) : nameof(Condition.Prone);

    /// <summary>The hover covers the plate while the dying value is capped and the hover has text.</summary>
    private void PlaceHover(Camera3D camera)
    {
        bool capped = Value > 0 && _character?.Health?.MaxDyingValue is int cap && cap < Threshold;
        _hover.Visible = capped && CapHover.Length > 0 && ScreenRect(camera) is not null;
        if (!_hover.Visible || ScreenRect(camera) is not { } rect) return;
        _hover.TooltipText = CapHover;
        _hover.Position = rect.Position;
        _hover.Size = rect.Size;
    }

    private Vector2 PlateSize()
        => new(IconPixels + (_value.Text.Length > 0 ? Gap + ValueWidth() : 0) + 2 * Padding,
            Mathf.Max(IconPixels, _value.FontSize + _value.OutlineSize) + 2 * Padding);

    private float ValueWidth()
        => _value.Text.Length == 0 ? 0
            : _value.Font.GetStringSize(_value.Text, HorizontalAlignment.Left, -1, _value.FontSize).X + _value.OutlineSize;

    private static StandardMaterial3D Flat(Color color, int priority) => new()
    {
        RenderPriority = priority,
        ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
        Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
        AlbedoColor = color,
        CullMode = BaseMaterial3D.CullModeEnum.Disabled,
        NoDepthTest = true,
    };
}
