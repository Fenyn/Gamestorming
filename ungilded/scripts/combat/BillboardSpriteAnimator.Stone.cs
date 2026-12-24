using Godot;

namespace Ungilded.Combat;

public partial class BillboardSpriteAnimator
{
    /// <summary>The frame the stone picture was made from. Its normal page still shapes the statue.</summary>
    private Texture2D? _stoneOf;

    /// <summary>True while the body stands as a statue.</summary>
    public bool Stone => _stoneOf != null;

    /// <summary>Stop on the frame on screen as grey stone, or come back to life. Only authored art has it.</summary>
    public void SetStone(bool stone)
    {
        if (stone == Stone || _isHero || _enemyDefinition == null) return;
        if (!stone)
        {
            _stoneOf = null;
            Frozen = false;
            _enemyActing = false;
            PlayEnemyAnimation(StanceClip(_enemyDefinition));
            ApplyEnemyTexture();
            return;
        }
        if (Frozen || Texture == null || ReadFrame() is not { } read || StonePage.Of(read.Frame) is not { } page) return;
        _stoneOf = Texture;
        Frozen = true;
        Texture = ImageTexture.CreateFromImage(page);
    }
}
