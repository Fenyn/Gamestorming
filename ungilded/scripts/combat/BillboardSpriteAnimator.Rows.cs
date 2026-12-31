using System.Collections.Generic;
using Godot;
using Ungilded.Data;

namespace Ungilded.Combat;

/// <summary>A body whose art has <see cref="EnemySpriteDefinition.Rows"/> is drawn by one <see cref="SpriteRow"/>
/// for each. This node still runs the clips, the facing and the effects, but its own quad stays hidden.</summary>
public partial class BillboardSpriteAnimator
{
    private readonly List<SpriteRow> _rows = new();

    /// <summary>The sprites that draw the body, or empty when this node draws it.</summary>
    public IReadOnlyList<SpriteRow> Rows => _rows;

    private void BuildRows(EnemySpriteDefinition definition)
    {
        if (definition.Rows.Count == 0) return;
        foreach (var art in definition.Rows)
        {
            var row = new SpriteRow(art, definition, this, _lit, _silhouette);
            _rows.Add(row);
            AddChild(row);
        }
        VisibilityChanged += HideOwnQuad;
        RenderingServer.FramePreDraw += RefreshRows;
        HideOwnQuad();
        RefreshRows();
    }

    /// <summary>The creatures that stand in the body's space: the feet, and the height as W. The rows behind them darken
    /// around them. The shader holds four.</summary>
    public void SetCrowd(IReadOnlyList<Vector4> crowd)
    {
        if (_rows.Count == 0 || crowd.Count == 0 && !_crowded) return;
        _crowded = crowd.Count > 0;
        var held = new Vector4[4];
        for (int i = 0; i < held.Length && i < crowd.Count; i++) held[i] = crowd[i];
        SetLit("crowd", held);
        SetLit("crowd_count", Mathf.Min(crowd.Count, held.Length));
    }

    private bool _crowded;

    private void ClearRows()
    {
        if (_rows.Count == 0) return;
        VisibilityChanged -= HideOwnQuad;
        RenderingServer.FramePreDraw -= RefreshRows;
        foreach (var row in _rows) row.QueueFree();
        _rows.Clear();
        RenderingServer.InstanceSetVisible(GetInstance(), IsVisibleInTree());
    }

    /// <summary>Visible and Layers stay as the owner sets them, because the rows follow both. The engine shows the
    /// quad again with each change of visibility.</summary>
    private void HideOwnQuad() => RenderingServer.InstanceSetVisible(GetInstance(), false);

    private void RefreshRows()
    {
        foreach (var row in _rows) row.Follow(this, _enemyAnimation.Animation, _enemyAnimation.FrameIndex, ResolveCamera());
    }

    private const string ShadowPushParameter = "shadow_push";
    private float? _shadowPush;

    /// <summary>Stand the shadow's caster this far behind the body, or at the authored distance for null.</summary>
    public void SetShadowPush(float? metres)
    {
        if (_lit == null) return;
        float authored = _shadowPush ??= _lit.GetShaderParameter(ShadowPushParameter).AsSingle();
        SetLit(ShadowPushParameter, metres ?? authored);
    }

    private void SetLit(StringName parameter, Variant value)
    {
        _lit?.SetShaderParameter(parameter, value);
        foreach (var row in _rows) row.Lit?.SetShaderParameter(parameter, value);
    }

    private void SetOutline(StringName parameter, Variant value)
    {
        foreach (var pass in _overlays) pass.SetShaderParameter(parameter, value);
        foreach (var row in _rows) row.Outline?.SetShaderParameter(parameter, value);
    }
}
