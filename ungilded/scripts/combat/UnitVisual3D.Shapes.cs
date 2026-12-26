using System.Linq;
using Godot;
using PF2e.Spellcasting.Forms;
using Ungilded.Data;

namespace Ungilded.Combat;

/// <summary>A monster in another shape is drawn by that shape's sprite folder (<see cref="ShapeArt"/>).</summary>
public partial class UnitVisual3D
{
    /// <summary>The longest the board keeps a shape that the rules have not confirmed yet.</summary>
    private const ulong ShapeWaitMs = 3000;

    private PF2e.Data.CreatureSize _pictureSize;
    private ulong _shapeWaitEnds;

    /// <summary>The folder of the shape on the board, or null while the creature's own sprite is.</summary>
    public string? ShapeFolder { get; private set; }

    /// <summary>The board changed the creature's picture.</summary>
    public event System.Action? ShapeShown;

    /// <summary>The change is on the board before the rules make it. Its size and tint wait for them.</summary>
    private bool ShapeAhead => Time.GetTicksMsec() < _shapeWaitEnds;

    /// <summary>The picture itself shows the form, so no tint has to.</summary>
    public bool DrawsItsForm => ShapeFolder != null || ShapeAhead;

    /// <summary>The size of its stat block. The live size is still that of the other shape while a change back plays.</summary>
    private PF2e.Data.CreatureSize OwnSize => _character.CreatureStats!.SourceDefinition?.StatBlock.CreatureSize ?? _character.CreatureStats.Size;

    private string OwnFolder => _enemyFolder ?? EnemySpriteMap.DefaultFolder;

    /// <summary>Draw the shape the rules say the creature is in. A dead one keeps its shape until its death is shown.</summary>
    public void FollowShape()
    {
        if (_character?.CreatureStats == null || _character.Health?.IsDead == true) return;
        string? shape = CreatureShapes.Of(_character);
        if (ShapeArt.FolderOf(_character, shape) == ShapeFolder) _shapeWaitEnds = 0;
        else if (!ShapeAhead) ShowShape(shape);
    }

    /// <summary>Play the first half of a change into <paramref name="shape"/>, or into its own for null.</summary>
    /// <returns>Seconds until <see cref="FinishShapeChange"/> is due; 0 when the art has no clip.</returns>
    public float BeginShapeChange(string? shape)
    {
        string? folder = ShapeArt.FolderOf(_character, shape);
        if (_dead || folder == ShapeFolder || !_sprite.PlayShapeClip(EnemyActionClip.IntoPrefix, folder ?? OwnFolder, out float seconds)) return 0;
        RevealNow();
        return seconds;
    }

    /// <summary>Swap the picture and play the second half.</summary>
    /// <returns>Seconds the second half takes.</returns>
    public float FinishShapeChange(string? shape)
    {
        string from = ShapeFolder ?? OwnFolder;
        if (_dead || ShapeArt.FolderOf(_character, shape) == ShapeFolder) return 0;
        ShowShape(shape);
        _shapeWaitEnds = Time.GetTicksMsec() + ShapeWaitMs;
        return _sprite.PlayShapeClip(EnemyActionClip.OutOfPrefix, from, out float seconds) ? seconds : 0;
    }

    /// <summary>Go back to the creature's own sprite, as a creature that dies does.</summary>
    public void ShowOwnShape()
    {
        if (ShapeFolder != null && !_dead) ShowShape(null);
    }

    private void ShowShape(string? shape)
    {
        string? folder = ShapeArt.FolderOf(_character, shape);
        if (_dead || folder == ShapeFolder) return;
        ShapeFolder = folder;
        // Each picture is drawn for the size of its own shape.
        _sprite.Scale /= TokenSizeScale.For(_renderedSize) / TokenSizeScale.For(_pictureSize);
        _pictureSize = (folder == null ? null : CreatureShapes.ShapesOf(_character).FirstOrDefault(s => s.Id == shape)?.Size) ?? OwnSize;
        _renderedSize = _pictureSize;
        _spriteMoveTween?.Kill();
        ConfigureSprite();
        _sprite.SetMoving(_walking);
        if (_creatureGlow != null) _creatureGlow.Visible = folder == null;
        PlaceOverBody();
        ShapeShown?.Invoke();
    }
}
