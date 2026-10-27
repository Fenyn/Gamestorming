using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// The move command's layer: walk, fly to an altitude, or burrow. The layer list comes from the
/// executor; a grounded actor starts on the walk, an airborne or burrowed one on its own layer.
/// Raising or lowering the layer while the bands are up rebuilds them for that layer.
/// </summary>
public sealed partial class PlayerTurnController
{
    private IReadOnlyList<int?> _layers = Array.Empty<int?>();
    private int? _moveLayer;

    /// <summary>The layer the bands end at while moving: null walks, negative burrows, otherwise the
    /// altitude in feet. Null outside the move command.</summary>
    public int? MoveLayerFeet => _mode == PlayerTurnMode.Moving ? _moveLayer : null;

    /// <summary>True while moving with more than one layer to choose from.</summary>
    public bool CanChangeMoveLayer => _mode == PlayerTurnMode.Moving && _layers.Count > 1;

    /// <summary>The move layer changed; the bands were rebuilt.</summary>
    public event Action? MoveLayerChanged;

    /// <summary>Pick the starting layer and build its plan.</summary>
    private MovePlan PlanMove(ICharacter actor)
    {
        _layers = _exec.GetMoveLayers(actor);
        _moveLayer = actor.AltitudeFeet != 0 ? actor.AltitudeFeet : null;
        if (_layers.Count > 0 && !_layers.Contains(_moveLayer)) _moveLayer = _layers[0];
        return _exec.GetMovePlan(actor, _moveLayer);
    }

    /// <summary>Raise (+1) or lower (-1) the move layer one step and rebuild the bands. The bands
    /// may come back empty (a climb the actor cannot afford); the layer still changes.</summary>
    public void ChangeMoveLayer(int direction) => _exec.Run(() => StepMoveLayer(direction));

    private void StepMoveLayer(int direction)
    {
        if (!Ready() || !CanChangeMoveLayer || direction == 0) return;
        int index = -1;
        for (int i = 0; i < _layers.Count; i++) if (_layers[i] == _moveLayer) index = i;
        int next = Math.Clamp(index + Math.Sign(direction), 0, _layers.Count - 1);
        if (next == index) return;
        _moveLayer = _layers[next];
        _plan = _exec.GetMovePlan(_current!, _moveLayer);
        MoveBandsChanged?.Invoke(_plan.Options);
        MoveHoverChanged?.Invoke(null);
        PathPreviewChanged?.Invoke(null);
        MoveLayerChanged?.Invoke();
    }

    private MoveHoverView HoverView(MoveOption option)
        => new(option.Actions, option.Kind, option.Kind == MoveKind.Fly ? _plan?.LayerFeet : null);
}
