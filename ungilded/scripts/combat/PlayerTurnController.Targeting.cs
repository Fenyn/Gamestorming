using System.Collections.Generic;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>Spell, skill and bomb intents: each enters its target-selection mode or runs at once.</summary>
public sealed partial class PlayerTurnController
{
    /// <summary>The slot rank the pending spontaneous cast spends; null spends the lowest free slot.</summary>
    private int? _pendingSlotRank;

    /// <summary>Begin casting a spell (or a cost-variant). Enters the matching selection mode, or
    /// casts immediately for a self-centered emanation or a cast the host places itself.</summary>
    /// <param name="slotRank">The spontaneous slot rank to spend, from the command menu's rank list.</param>
    public void BeginSpell(string spellId, int variantIndex, int? slotRank = null)
        => _exec.Run(() => AimSpell(spellId, variantIndex, slotRank));

    private void AimSpell(string spellId, int variantIndex, int? slotRank)
    {
        if (!Ready()) return;
        ClearTransient();

        var plan = _exec.GetSpellTargets(_current!, spellId, variantIndex);
        _pendingSpellId = spellId;
        _pendingVariant = variantIndex;
        _pendingSlotRank = slotRank;
        _aimed.UnionWith(plan.Creatures);

        switch (plan.Kind)
        {
            case TargetingKind.SelfArea:
                RunAction(() => _exec.ExecuteCast(_current!, spellId, variantIndex, null, slotRank));
                return;

            case TargetingKind.AreaAim:
                if (plan.Tiles.Count == 0) { Cancel(); return; }
                _spellTiles = plan.Tiles;
                _cornerAim = _exec.SpellAimsAtCorner(_current!, spellId, variantIndex);
                _pointAim = _exec.SpellAimsAtPoint(_current!, spellId, variantIndex);
                SetMode(PlayerTurnMode.SelectingAreaOrigin);
                HighlightsChanged?.Invoke(AimHighlight(_spellTiles), HighlightKind.AreaOrigin);
                break;

            case TargetingKind.SquaresAim:
                if (plan.Tiles.Count == 0) { Cancel(); return; }
                BeginSquares(plan);
                break;

            case TargetingKind.MultiEnemy:
            case TargetingKind.MultiAlly:
            case TargetingKind.MultiAny:
                if (plan.Tiles.Count == 0) { Cancel(); return; }
                _spellTiles = plan.Tiles;
                _spellTargetLimit = plan.MaxTargets;
                SetMode(PlayerTurnMode.SelectingSpellTargets);
                HighlightsChanged?.Invoke(_spellTiles, HighlightFor(plan.Kind));
                SpellTargetsChanged?.Invoke(0, _spellTargetLimit);
                break;

            default: // SingleEnemy / SingleAlly
                if (plan.Tiles.Count == 0) { Cancel(); return; }
                _spellTiles = plan.Tiles;
                SetMode(PlayerTurnMode.SelectingSpellTarget);
                HighlightsChanged?.Invoke(_spellTiles, HighlightFor(plan.Kind));
                break;
        }
    }

    /// <summary>
    /// Begin a skill / maneuver / feat action. Self-actions (Parry, Reload) fire immediately, except an
    /// Escape from two or more holders, which first asks for the holder;
    /// move chips (Shielded Stride, Tap into Blood's Step) enter a destination selection; everything
    /// else enters target-a-creature selection (Trip, Demoralize, Battle Medicine, Shove, Tumble
    /// Through, Seek, Lunge, Sudden Charge). Spell-granted commands follow their own plan: at once,
    /// at a creature, or aimed at a square.
    /// </summary>
    public void BeginSkill(string actionId) => _exec.Run(() => AimSkill(actionId));

    private void AimSkill(string actionId)
    {
        if (!Ready()) return;
        ClearTransient();

        if (PlayerActionExecutor.IsBombAction(actionId))
        {
            BeginBomb(actionId);
            return;
        }

        if (PlayerActionExecutor.IsWeaponStrike(actionId))
        {
            if (_exec.GetStrikeWeapon(_current!, actionId) is { } weapon) BeginStrike(weapon);
            else Cancel();
            return;
        }

        if (PlayerActionExecutor.IsGrantedAction(actionId) && _exec.GetSkillTargets(_current!, actionId).Kind == TargetingKind.SelfArea)
        {
            RunAction(() => _exec.ExecuteGrantedAction(_current!, actionId, null));
            return;
        }

        if (PlayerActionExecutor.IsSelfSkill(actionId) && !_exec.SelfSkillPicksTarget(_current!, actionId))
        {
            RunAction(() => _exec.ExecuteSelfSkill(_current!, actionId));
            return;
        }

        if (PlayerActionExecutor.IsMoveSkill(actionId))
        {
            _moveTiles = _exec.GetMoveSkillTiles(_current!, actionId);
            if (_moveTiles.Count == 0) { Cancel(); return; }
            _pendingSkillId = actionId;
            SetMode(PlayerTurnMode.SelectingMove);
            HighlightsChanged?.Invoke(_moveTiles, HighlightKind.Move);
            PathPreviewChanged?.Invoke(null);
            return;
        }

        var plan = _exec.GetSkillTargets(_current!, actionId);
        if (TargetFilter != null && plan.Kind != TargetingKind.AreaAim)
            plan.Tiles.RemoveWhere(tile => _exec.GetSpellTargetAt(tile, plan.Creatures) is { } creature && !Targetable(creature));
        if (plan.Tiles.Count == 0) { Cancel(); return; }

        _pendingSkillId = actionId;
        _aimed.UnionWith(plan.Creatures);
        _skillTiles = plan.Tiles;
        _skillAreaAim = plan.Kind == TargetingKind.AreaAim;
        _cornerAim = _skillAreaAim && PlayerActionExecutor.IsGrantedAction(actionId) && _exec.GrantedAimsAtCorner(_current!, actionId);
        SetMode(PlayerTurnMode.SelectingSkillTarget);
        HighlightsChanged?.Invoke(AimHighlight(_skillTiles), _skillAreaAim ? HighlightKind.AreaOrigin : HighlightFor(plan.Kind));
    }

    /// <summary>True while the pending skill aims an area at a square rather than a creature.</summary>
    private bool _skillAreaAim;

    /// <summary>Light the foes in range of the bomb; the hover shows its splash, a click throws.</summary>
    private void BeginBomb(string bombId)
    {
        foreach (var target in _exec.GetBombTargets(_current!, bombId))
        {
            if (!Targetable(target)) continue;
            foreach (var tile in CreatureTargetTiles.For(target))
                _bombTargets[tile] = target;
            _aimed.Add(target);
        }
        if (_bombTargets.Count == 0) { Cancel(); return; }
        _pendingBombId = bombId;
        SetMode(PlayerTurnMode.SelectingBombTarget);
        HighlightsChanged?.Invoke(new List<PF2eVec>(_bombTargets.Keys), HighlightKind.SpellEnemyTarget);
    }

    /// <summary>Highlight colour a target-selection mode paints its legal tiles with.</summary>
    private static HighlightKind HighlightFor(TargetingKind kind)
        => (kind == TargetingKind.SingleAlly || kind == TargetingKind.MultiAlly) ? HighlightKind.AllyTarget : HighlightKind.SpellEnemyTarget;
}
