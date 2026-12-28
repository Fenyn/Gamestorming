using System.Linq;
using Godot;
using Ungilded.Terrain;

namespace Ungilded.Combat;

public partial class BillboardSpriteAnimator
{
    private Vector2I? _measuredBack;

    public bool RiderInFront => _enemyDefinition?.RiderInFront == true;

    /// <summary>World point where a rider sits, or null when no camera draws the body. Art with no
    /// <see cref="Data.EnemySpriteDefinition.SaddlePixel"/> uses the top of the body's middle in the idle picture.</summary>
    public Vector3? SaddlePoint
    {
        get
        {
            if (_enemyDefinition is not { } definition) return null;
            var pixel = definition.SaddlePixel != Vector2I.Zero ? definition.SaddlePixel : _measuredBack ??= MeasureBack(definition);
            if (_enemyAnimation.Animation is { } clip) pixel.X += definition.LeftPixels(clip);
            // A taller page has its extra rows on top.
            if (Texture != null && definition.Frames is { } frames && frames.HasAnimation(definition.IdleAnimation)
                && frames.GetFrameTexture(definition.IdleAnimation, 0) is { } rest) pixel.Y += Texture.GetHeight() - rest.GetHeight();
            if (_enemyActing && definition.ActionClips.FirstOrDefault(c => c.SaddleShift.Count > 0 && c.Animation == _enemyAnimation.Animation) is { SaddleShift: var shifts })
                pixel += shifts[Mathf.Min(_enemyAnimation.FrameIndex, shifts.Count - 1)];
            return PixelPoint(pixel);
        }
    }

    private static Vector2I MeasureBack(Data.EnemySpriteDefinition definition)
    {
        if (definition.Frames is not { } frames || !frames.HasAnimation(definition.IdleAnimation)
            || frames.GetFrameTexture(definition.IdleAnimation, 0) is not { } picture || picture.GetImage() is not { } image) return Vector2I.Zero;
        using (image)
        {
            if (image.IsCompressed()) image.Decompress();
            var body = image.GetUsedRect();
            int middle = body.GetCenter().X, top = body.Position.Y;
            while (top < body.End.Y && image.GetPixel(middle, top).A < PixelSprite.ScissorThreshold) top++;
            return new Vector2I(middle, top);
        }
    }
}
