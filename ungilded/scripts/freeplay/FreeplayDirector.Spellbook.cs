using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Data;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    [Export] public PackedScene SpellbookPaletteScene { get; set; } = null!;
    [Export] public PackedScene SpellbookSlotScene { get; set; } = null!;
    [Export] public PackedScene SpellbookPaletteLayoutScene { get; set; } = null!;
    [Export] public SpellIconCatalog? SpellIcons { get; set; }
    [Export] public PackedScene SpellbookPreviewScene { get; set; } = null!;

    public void ShowSpellbook(string heroId, int rank = 0, int slot = 0, string? selectedId = null)
    {
        _selectedHero = heroId;
        var p = Session.Progress; var build = p.PreviewBuild(heroId);
        var hero = PresetCharacters.BuildFreeplay(build, p.StartingLevel);
        if (hero.Spellcasting is not { } casting) return;
        var rankLayout = FreeplaySpellbookLayout.Ranks(hero, MaximumLevel);
        rank = Math.Clamp(rank, 0, rankLayout.Count - 1);
        if (rank == 0 && selectedId != null) selectedId = FreeplaySpellbook.NormalizeCantripId(selectedId);
        if (rankLayout[rank].CurrentPositionCount == 0 && !rankLayout[rank].IsAvailable)
            rank = rankLayout.FirstOrDefault(r => r.IsAvailable)?.Rank ?? 0;
        CampDetail($"{hero.Name}'s spellbook", $"{casting.PrimaryTradition}   /   "
            + (casting.IsPreparedCaster ? "Prepared spells" : "Spell repertoire"), true);
        CharacterNavigation(heroId, "Spellbook", hero);
        SetCampBack(() => ShowCharacter(heroId), "Back to loadout");
        string contextToken = Guid.NewGuid().ToString("N");
        var assigned = FreeplaySpellbook.Assigned(hero, rank);
        var pool = FreeplaySpellbook.Pool(hero, rank);
        int targetSlot = assigned.Count == 0 ? 0 : Math.Clamp(slot, 0, assigned.Count - 1);
        int hoverSlot = -1;
        string? dragId = null;
        string? previewId = selectedId ?? (assigned.Count > 0 ? FreeplaySpellbook.BaseId(assigned[targetSlot]) : null);
        bool armed = false, focusPreview = false;
        ActionDetail? focusDetail = null;
        string? focusId = null;
        string slotKind = rank == 0 ? "Cantrip" : casting.IsPreparedCaster ? "Prepared" : "Repertoire";
        var rows = new Dictionary<string, SpellbookPaletteRow>();
        var focusRows = new Dictionary<string, SpellbookPaletteRow>();
        var slots = new List<SpellbookSlot>();

        _assembly.SpellRanks.Present(rank, rankLayout);
        CampHeading(_assembly.Left, "Spells");
        if (p.Run == null && FreeplayPreparation.Applies(hero))
            Button(_assembly.Left, "Edit spellbook", () => Guard(() => ShowCampWizardBook(heroId))).Name = "EditWizardBook";
        var count = CampContext(_assembly.Left, "");
        var palette = SpellbookPaletteLayoutScene.Instantiate<VBoxContainer>(); _assembly.Left.AddChild(palette);
        var emptyPreview = CampContext(_assembly.Middle, "No eligible spells");
        var preview = SpellbookPreviewScene.Instantiate<SpellbookPreview>();
        _assembly.Middle.AddChild(preview);
        var previewContext = preview.Context;
        var assign = preview.Assign;
        assign.Pressed += () => Guard(() =>
        {
            if (previewId != null && !focusPreview) Assign(targetSlot, previewId);
        });
        _assembly.OpenSpellbook(rank == 0 ? "Cantrip slots" : casting.IsPreparedCaster ? "Prepared slots" : "Repertoire slots",
            $"{(rank == 0 ? "Cantrips" : $"Rank {rank}")}   /   {assigned.Count} assigned");

        bool Active() => IsInstanceValid(palette) && palette.IsInsideTree();
        bool Legal(int index, string id) => Active() && p.Heroes.Contains(heroId)
            && FreeplaySpellbook.CanAssign(hero, rank, index, id);

        void RefreshPreview()
        {
            if (focusPreview && dragId == null && focusDetail != null)
            {
                emptyPreview.Visible = false; preview.Visible = true;
                preview.Present(focusDetail, SpellIcons?.ForSpell(focusId!), false);
                return;
            }
            string? shownId = dragId ?? previewId;
            var selected = pool.FirstOrDefault(s => s.SpellId == shownId);
            preview.Visible = selected != null; emptyPreview.Visible = selected == null;
            if (selected == null) return;
            int index = hoverSlot >= 0 ? hoverSlot : targetSlot;
            previewContext.Text = assigned.Count == 0 ? "Spell" : $"{slotKind} slot {index + 1:00}   /   {assigned[index].ActionName}";
            preview.Present(ActionDetails.ForAction(selected, rank == 0 ? (p.StartingLevel + 1) / 2 : rank),
                SpellIcons?.ForSpell(selected.SpellId), assigned.Count > 0);
            bool same = assigned.Count > 0 && FreeplaySpellbook.BaseId(assigned[index]) == selected.SpellId;
            assign.Text = same ? "Assigned" : $"Assign to slot {index + 1:00}";
            assign.Disabled = dragId != null || !Legal(index, selected.SpellId);
        }

        void RefreshSlots()
        {
            foreach (var cell in slots)
            {
                var spell = assigned[cell.SlotIndex];
                cell.Present(FreeplaySpellbook.BaseId(spell), spell.ActionName,
                    SpellIcons?.ForSpell(spell.SpellId), !focusPreview && cell.SlotIndex == targetSlot);
                cell.SetTarget(dragId != null ? Legal(cell.SlotIndex, dragId)
                    : armed && previewId != null && Legal(cell.SlotIndex, previewId));
            }
        }

        void Choose(string id)
        {
            previewId = id; armed = true; focusPreview = false;
            RefreshRows(); RefreshSlots(); RefreshPreview();
        }

        void RefreshRows()
        {
            count.Text = $"{pool.Count} {(rank == 0 ? "cantrips" : $"rank {rank} spells")}";
            foreach (string id in rows.Keys.Except(pool.Select(s => s.SpellId)).ToArray())
            { var old = rows[id]; palette.RemoveChild(old); old.QueueFree(); rows.Remove(id); }
            int position = 0;
            foreach (var spell in pool)
            {
                string id = spell.SpellId;
                if (!rows.TryGetValue(id, out var row))
                {
                    row = SpellbookPaletteScene.Instantiate<SpellbookPaletteRow>();
                    row.Name = $"Spell_{id}"; row.SpellId = id; row.ContextToken = contextToken;
                    palette.AddChild(row); rows.Add(id, row);
                    row.Pressed += () => Guard(() => Choose(id));
                    row.DragStarted += dragged =>
                    {
                        if (!Active()) return;
                        dragId = dragged; RefreshSlots(); RefreshPreview();
                    };
                    row.DragEnded += () =>
                    {
                        if (!Active()) return;
                        dragId = null; hoverSlot = -1; RefreshSlots(); RefreshPreview();
                    };
                }
                palette.MoveChild(row, position++);
                var savedSlots = assigned.Select((s, i) => (s, i))
                    .Where(pair => FreeplaySpellbook.BaseId(pair.s) == id).Select(pair => $"{pair.i + 1:00}").ToArray();
                string saved = string.Join(", ", savedSlots);
                string state = savedSlots.Length > 2 ? $"{savedSlots.Length} slots" : saved.Length > 0 ? $"Slot {saved}" : "";
                row.CanDrag = slots.Any(cell => Legal(cell.SlotIndex, id));
                row.Present(spell.ActionName, state, SpellIcons?.ForSpell(id), !focusPreview && previewId == id,
                    saved.Length > 0 ? $"Slot {saved}" : null,
                    unavailable: !p.Heroes.Contains(heroId) || !row.CanDrag && saved.Length == 0);
            }
            foreach (var (id, row) in focusRows)
                row.SetPressedNoSignal(focusPreview && focusId == id);
        }

        void Assign(int index, string id)
        {
            if (!Legal(index, id) || !FreeplaySpellbook.Assign(build, hero, rank, index, id)) return;
            p.Builds[heroId] = build;
            hero = PresetCharacters.BuildFreeplay(build, p.StartingLevel);
            assigned = FreeplaySpellbook.Assigned(hero, rank); pool = FreeplaySpellbook.Pool(hero, rank);
            targetSlot = index; previewId = id; armed = false; focusPreview = false; hoverSlot = -1;
            Save(); RefreshRows(); RefreshSlots(); RefreshPreview(); slots[index].Pulse();
        }

        for (int i = 0; i < assigned.Count; i++)
        {
            int index = i;
            var cell = SpellbookSlotScene.Instantiate<SpellbookSlot>();
            cell.Name = $"SpellSlot{index + 1:00}"; cell.SlotIndex = index; cell.ContextToken = contextToken;
            cell.CanAssign = id => Legal(index, id);
            _assembly.SlotBar.Slots.AddChild(cell); slots.Add(cell);
            cell.Pressed += () => Guard(() =>
            {
                if (armed && previewId != null && Legal(index, previewId)) { Assign(index, previewId); return; }
                targetSlot = index;
                previewId = FreeplaySpellbook.BaseId(assigned[index]); armed = false; focusPreview = false;
                RefreshRows(); RefreshSlots(); RefreshPreview();
            });
            cell.DropRequested += id => Guard(() => Assign(index, id));
            cell.DropHovered += id => { if (!Active()) return; hoverSlot = index; RefreshPreview(); };
            cell.DropExited += () => { if (!Active()) return; if (hoverSlot == index) hoverSlot = -1; RefreshPreview(); };
        }
        foreach (var position in rankLayout[rank].Slots.Where(s => s.State == FreeplaySpellSlotState.Unavailable))
        {
            var cell = SpellbookSlotScene.Instantiate<SpellbookSlot>();
            cell.Name = $"UnavailableSpellSlot{position.Index + 1:00}";
            cell.SlotIndex = position.Index;
            _assembly.SlotBar.Slots.AddChild(cell);
            cell.PresentUnavailable("Unavailable", "No spell assigned.");
        }
        var focus = casting.LeveledSpells.Where(s => s.Spell.IsFocusSpell).ToArray();
        if (focus.Length > 0)
        {
            CampHeading(_assembly.SpellbookResources, "Focus spells");
            CampContext(_assembly.SpellbookResources, $"Focus points   /   {casting.MaxFocusPoints}");
            foreach (var spell in focus)
            {
                var row = SpellbookPaletteScene.Instantiate<SpellbookPaletteRow>();
                _assembly.SpellbookResources.AddChild(row);
                row.Name = $"FocusSpell_{spell.SpellId}"; row.SpellId = spell.SpellId;
                row.Present(spell.ActionName, "", SpellIcons?.ForSpell(spell.SpellId), false,
                    unavailable: !p.Heroes.Contains(heroId));
                focusRows[spell.SpellId] = row;
                row.Pressed += () => Guard(() =>
                {
                    armed = false; focusPreview = true; previewId = null;
                    focusId = spell.SpellId; focusDetail = ActionDetails.ForAction(spell, (p.StartingLevel + 1) / 2);
                    RefreshRows(); RefreshSlots(); RefreshPreview();
                });
            }
        }
        if (rank > 0 && assigned.Count > 0 && hero.Features.ActiveFeatures.OfType<PF2e.RuleEvents.Features.SignatureSpellsFeature>().Any())
        {
            CampHeading(_assembly.SpellbookResources, "Signature spell").TooltipText = SignatureHover;
            var marked = casting.GetSignatureSpell(rank);
            var signatureGroup = new ButtonGroup();
            foreach (var spell in assigned.DistinctBy(FreeplaySpellbook.BaseId))
            {
                string id = FreeplaySpellbook.BaseId(spell);
                var row = _assembly.AddChoice(_assembly.SpellbookResources, spell.ActionName, "", "",
                    marked != null && FreeplaySpellbook.BaseId(marked) == id, signatureGroup,
                    () => Guard(() => ChooseSignature(id)), SignatureHover);
                row.Name = $"Signature_{id}";
            }
        }
        if (casting.DivineFont is { } font)
        {
            if (font.FontSpellIdentity != null) CampContext(_assembly.SpellbookResources,
                $"Divine font   /   Heal {font.GetRemainingFontSlots(PF2e.Spellcasting.DivineSpellCatalog.HealIdentity)}   /   Harm {font.GetRemainingFontSlots(PF2e.Spellcasting.DivineSpellCatalog.HarmIdentity)}");
            if (font.RestrictedGrantOwners.Count > 0) CampContext(_assembly.SpellbookResources,
                $"Restricted slots   /   {font.CurrentSlots - font.FontSlotsRemaining}");
        }
        _assembly.SetSpellbookResourcesVisible(_assembly.SpellbookResources.GetChildCount() > 0);
        RefreshRows(); RefreshSlots(); RefreshPreview();

        void ChooseSignature(string id)
        {
            if (!Active() || !p.Heroes.Contains(heroId) || !FreeplaySpellbook.SetSignature(build, rank, id)) return;
            p.Builds[heroId] = build; Save();
            ShowSpellbook(heroId, rank, targetSlot);
        }
    }

    private const string SignatureHover = "A signature spell can be cast from any higher slot at that slot's rank.";
}
