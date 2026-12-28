using Godot;
using Ungilded.Fx;

namespace Ungilded.Combat;

public partial class BillboardSpriteAnimator
{
    /// <summary>What a mark looks like on this body: <see cref="SetMark"/> then says how much of it shows.</summary>
    /// <param name="from">The side it came from as the camera sees it, x to the right and y up.</param>
    public void DressMark(ThreeMarkLook look, Vector2 from)
    {
        SetLit("mark_kind", (int)look.Body);
        SetLit("mark_dark", look.BodyDark);
        SetLit("mark_pale", look.BodyPale);
        SetLit("mark_glow", look.BodyGlow);
        SetLit("mark_from", from);
        SetLit("mark_height", BodyHeight > 0 ? BodyHeight : 1.6f);
    }

    /// <summary>Share of the body it covers, how hot it still is, and the share of the bright-edged black shape at contact.</summary>
    public void SetMark(float cover, float heat, float shape) => SetLit("mark_state", new Vector3(cover, heat, shape));

    public void ClearMark() => SetLit("mark_kind", 0);
}
