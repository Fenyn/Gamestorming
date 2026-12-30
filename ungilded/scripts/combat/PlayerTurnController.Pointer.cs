using System;
using System.Collections.Generic;
using PF2e.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>Board hover and click, routed by the current mode.</summary>
public sealed partial class PlayerTurnController
{
    /// <summary>The tile under the pointer, so a picker that opens under a still pointer shows its forecast.</summary>
    private PF2eVec? _hoverTile;

    public PF2eVec? HoverTile => _hoverTile;

    /// <summary>The walk now shown goes up a ledge or into a gap at <paramref name="tile"/>, which costs as difficult terrain.</summary>
    public bool WalksAsDifficultInto(PF2eVec tile) => _mode == PlayerTurnMode.Moving && _plan is { } plan
        && plan.Options.TryGetValue(tile, out var option) && option.Kind is MoveKind.Stride or MoveKind.Crawl
        && plan.PathTo(tile, out _) is { Count: > 1 } path && _current is { } walker && _exec.WalksAsDifficult(walker, path[^2], tile);

    public void TileHovered(PF2eVec? pos) => _exec.Run(() => Hover(pos));

    private void Hover(PF2eVec? pos)
    {
        _hoverTile = pos;
        HoverTileChanged?.Invoke(pos);
        if (_current == null) return;

        switch (_mode)
        {
            case PlayerTurnMode.Moving:
                // The plan is null while busy or off-turn, so a hover mid-walk previews nothing.
                if (pos.HasValue && _plan != null && _plan.Options.TryGetValue(pos.Value, out var option))
                {
                    PathPreviewChanged?.Invoke(_plan.PathTo(pos.Value, out _));
                    MoveHoverChanged?.Invoke(HoverView(option));
                }
                else
                {
                    PathPreviewChanged?.Invoke(null);
                    MoveHoverChanged?.Invoke(null);
                }
                break;

            case PlayerTurnMode.SelectingMove:
                if (pos.HasValue && _moveTiles.Contains(pos.Value))
                    PathPreviewChanged?.Invoke(_exec.GetPathTo(_current, pos.Value));
                else
                    PathPreviewChanged?.Invoke(null);
                break;

            case PlayerTurnMode.SelectingStrike:
                if (pos.HasValue && TargetAt(_strikeTargets, pos.Value, out var target))
                    AttackPreviewChanged?.Invoke(ForecastBuilder.Strike(_exec, _current, target, _strikeWeapon));
                else
                    AttackPreviewChanged?.Invoke(null);
                break;

            case PlayerTurnMode.SelectingAreaOrigin:
                // A cone or line previews from any hovered square; a burst only from a legal corner.
                var areaAim = !pos.HasValue ? null : _cornerAim ? AimFor(pos.Value, _spellTiles) : pos;
                var point = areaAim.HasValue ? PointFor(areaAim.Value) : null;
                AttackPreviewChanged?.Invoke(areaAim.HasValue
                    ? _exec.GetSpellTargetPreview(_current, _pendingSpellId, _pendingVariant, areaAim.Value, point) : null);
                if (areaAim.HasValue)
                    AreaPreviewChanged?.Invoke(_exec.GetAreaTemplateTiles(_current, _pendingSpellId, areaAim.Value, _pendingVariant, point));
                else
                    AreaPreviewChanged?.Invoke(Array.Empty<PF2eVec>());
                ShowAimCorner(areaAim);
                break;

            case PlayerTurnMode.SelectingAreaSquares:
                HoverSquares(pos);
                break;

            case PlayerTurnMode.SelectingSpellTargets:
                PreviewPicks(pos);
                break;

            case PlayerTurnMode.SelectingSpellTarget:
                AttackPreviewChanged?.Invoke(pos.HasValue
                    ? _exec.GetSpellTargetPreview(_current, _pendingSpellId, _pendingVariant, pos.Value) : null);
                break;
            case PlayerTurnMode.SelectingSkillTarget when _skillAreaAim:
                var skillAim = pos.HasValue ? AimFor(pos.Value, _skillTiles) : null;
                AreaPreviewChanged?.Invoke(skillAim.HasValue
                    ? _exec.GetGrantedAreaTiles(_current, _pendingSkillId, skillAim.Value) : Array.Empty<PF2eVec>());
                ShowAimCorner(skillAim);
                break;
            case PlayerTurnMode.SelectingSkillTarget:
                AttackPreviewChanged?.Invoke(pos.HasValue
                    ? _exec.GetAbilityTargetPreview(_current, _pendingSkillId, pos.Value) : null);
                break;

            // A picker before the command's Strike forecasts that Strike from the hovered square or
            // against the hovered foe; other pickers forecast nothing.
            case PlayerTurnMode.SelectingFeatDestination:
                AttackPreviewChanged?.Invoke(pos.HasValue && _featActor != null && _featDestinationTiles.Contains(pos.Value)
                    ? _exec.GetFeatChoicePreview(_featActor, pos.Value, null) : null);
                break;

            case PlayerTurnMode.SelectingFeatTarget:
                AttackPreviewChanged?.Invoke(pos.HasValue && TargetAt(_featTargets, pos.Value, out var foe)
                    ? _exec.GetFeatChoicePreview(_current, null, foe) : null);
                break;

            case PlayerTurnMode.SelectingBombTarget:
                if (pos.HasValue && TargetAt(_bombTargets, pos.Value, out var primary))
                {
                    AttackPreviewChanged?.Invoke(_exec.GetBombPreview(_current, _pendingBombId, primary));
                    AreaPreviewChanged?.Invoke(_exec.GetSplashTiles(primary));
                }
                else
                {
                    AttackPreviewChanged?.Invoke(null);
                    AreaPreviewChanged?.Invoke(Array.Empty<PF2eVec>());
                }
                break;
        }
    }

    /// <summary>Forecast a cast at several against the creatures picked so far and the one under the pointer.</summary>
    private void PreviewPicks(PF2eVec? pos)
    {
        var hovered = pos is { } at && _spellTiles.Contains(at) && _exec.GetSpellTargetAt(at, _aimed) is { } found
            && found.Health?.IsAlive == true ? found : null;
        var creatures = new List<PF2e.Core.ICharacter>(_selectedSpellTargets);
        if (hovered != null && !creatures.Contains(hovered)) creatures.Add(hovered);
        AttackPreviewChanged?.Invoke(_exec.GetSpellCreaturesPreview(_current!, _pendingSpellId, _pendingVariant, creatures, hovered));
    }

    /// <summary>The Strike forecast against <paramref name="target"/> while Strike aims and it is a
    /// legal target, else null.</summary>
    public Forecast? StrikePreview(PF2e.Core.ICharacter target)
        => _mode == PlayerTurnMode.SelectingStrike && _current is { } actor && _aimed.Contains(target)
            ? _exec.GetStrikeForecast(actor, target, _strikeWeapon) : null;

    public void TileClicked(PF2eVec pos) => _exec.Run(() => Click(pos));

    private void Click(PF2eVec pos)
    {
        if (_busy && _mode == PlayerTurnMode.SelectingFeatDestination)
        {
            if (_featDestinationTiles.Contains(pos)) _featDestinationChoice?.TrySetResult(pos);
            return;
        }
        if (_busy && _mode == PlayerTurnMode.SelectingFeatTarget)
        {
            if (TargetAt(_featTargets, pos, out var target)) _featTargetChoice?.TrySetResult(target);
            return;
        }
        if (!Ready()) return;

        if ((_mode is PlayerTurnMode.Moving or PlayerTurnMode.SelectingMove) && MoveFilter?.Invoke(pos) == false)
        {
            MoveRefused?.Invoke(pos);
            return;
        }

        switch (_mode)
        {
            case PlayerTurnMode.Moving:
                if (_plan != null && _plan.PathTo(pos, out var legs) != null)
                {
                    var actor = _current!;
                    var kind = _plan.Options[pos].Kind;
                    var layer = _plan.LayerFeet;
                    if (kind == MoveKind.Step)
                        RunAction(() => _exec.ExecuteStep(actor, pos));
                    else
                        RunAction(() => WalkLegs(actor, legs, kind, layer));
                }
                break;

            case PlayerTurnMode.SelectingMove: // a move chip: Shielded Stride, Tap into Blood's Step
                if (_moveTiles.Contains(pos))
                {
                    string moveId = _pendingSkillId;
                    RunAction(() => _exec.ExecuteMoveSkill(_current!, moveId, pos));
                }
                break;

            case PlayerTurnMode.SelectingStrike:
                if (TargetAt(_strikeTargets, pos, out var target))
                {
                    var weapon = _strikeWeapon;
                    RunAction(() => _exec.ExecuteStrike(_current!, target, weapon), new PlayerOrder(PlayerOrderKind.Strike, target));
                }
                break;

            case PlayerTurnMode.SelectingBombTarget:
                if (TargetAt(_bombTargets, pos, out var bombTarget))
                {
                    string bombId = _pendingBombId;
                    RunAction(() => _exec.ExecuteBombThrow(_current!, bombId, bombTarget),
                        new PlayerOrder(PlayerOrderKind.Bomb, bombTarget));
                }
                break;

            case PlayerTurnMode.SelectingSpellTargets:
                if (_spellTiles.Contains(pos) && _exec.GetSpellTargetAt(pos, _aimed) is { } selected
                    && selected.Health?.IsAlive == true)
                {
                    if (!_selectedSpellTargets.Remove(selected) && _selectedSpellTargets.Count < _spellTargetLimit)
                        _selectedSpellTargets.Add(selected);
                    var tiles = new HashSet<PF2eVec>();
                    foreach (var creature in _selectedSpellTargets)
                        tiles.UnionWith(CreatureTargetTiles.For(creature));
                    AreaPreviewChanged?.Invoke(tiles);
                    SpellTargetsChanged?.Invoke(_selectedSpellTargets.Count, _spellTargetLimit);
                    if (_selectedSpellTargets.Count == _spellTargetLimit)
                        ConfirmSpellTargets();
                    else PreviewPicks(pos);
                }
                break;

            case PlayerTurnMode.SelectingAreaSquares:
                ClickSquare(pos);
                break;

            // A spell target and an area origin are both just the aim point ExecuteCast takes; a burst's is a corner.
            case PlayerTurnMode.SelectingSpellTarget:
            case PlayerTurnMode.SelectingAreaOrigin:
                if (AimFor(pos, _spellTiles) is { } spellAim)
                {
                    string sid = _pendingSpellId;
                    int vi = _pendingVariant;
                    int? rank = _pendingSlotRank;
                    var point = PointFor(spellAim);
                    RunAction(() => _exec.ExecuteCast(_current!, sid, vi, spellAim, rank, point));
                }
                break;

            case PlayerTurnMode.SelectingSkillTarget:
                if (AimFor(pos, _skillTiles) is { } skillTile)
                {
                    pos = skillTile;
                    string aid = _pendingSkillId;
                    // Sudden Charge repositions the actor then Strikes (its own executor path);
                    // every other targeted maneuver resolves through the generic skill executor.
                    // The order names the foe as a Strike, so the tutorial's strike rules and forced
                    // rolls cover the charge's Strike.
                    if (SkillActionCatalog.Get(aid)?.Mode == SkillExecutionMode.ChargeTile)
                        RunAction(() => _exec.ExecuteSuddenChargeTile(_current!, pos),
                            new PlayerOrder(PlayerOrderKind.Strike, _exec.GetSpellTargetAt(pos, _aimed)));
                    else
                        RunAction(() => _exec.ExecuteSkillAction(_current!, aid, pos));
                }
                break;
        }
    }

    public void ConfirmSpellTargets() => _exec.Run(ConfirmTargets);

    private void ConfirmTargets()
    {
        if (Ready() && _mode == PlayerTurnMode.SelectingAreaSquares) { ConfirmSquares(); return; }
        if (!Ready() || _mode != PlayerTurnMode.SelectingSpellTargets || _selectedSpellTargets.Count == 0) return;
        var targets = _selectedSpellTargets.ToArray();
        var actor = _current!;
        string id = _pendingSpellId;
        int variant = _pendingVariant;
        int? rank = _pendingSlotRank;
        RunAction(() => _exec.ExecuteCastTargets(actor, id, variant, targets, rank));
    }
}
