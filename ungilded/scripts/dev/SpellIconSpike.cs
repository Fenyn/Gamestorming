using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using Godot;
using PF2e.Spellcasting.Catalog;
using Ungilded.Autoload;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Dev;

/// <summary>Checks executable spell icon coverage and writes labeled 32 px and 48 px sheets.</summary>
public partial class SpellIconSpike : SpikeBase
{
    [Export] public SpellIconCatalog SpellIcons { get; set; } = null!;
    [Export] public Theme SheetTheme { get; set; } = null!;
    [Export] public string ShotPath { get; set; } = "";
    private const int SheetColumns = 6;
    private const int SheetRows = 8;
    private const int CellWidth = 220;
    private const int CellHeight = 90;

    protected override async Task RunSpikeAsync(DataManager data)
    {
        PresetSpells.EnsureRegistered();
        string[] catalogIds = SpellCatalog.Ids.Where(id => !id.Contains("-rank-", StringComparison.Ordinal))
            .Distinct(StringComparer.Ordinal).OrderBy(id => id, StringComparer.Ordinal).ToArray();
        var presetSpells = PresetSpells.Canonical().ToArray();
        var freeplayCatalog = FreeplaySpellbook.Catalog().ToArray();
        var rosterSpellIds = new SortedDictionary<string, string[]>(StringComparer.Ordinal);
        foreach (var hero in FreeplayRoster.All)
        {
            try
            {
                var built = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = hero.Id, Weapon = hero.Weapon }, 10);
                var spellIds = built.Spellcasting == null ? Array.Empty<string>() : built.Spellcasting.Cantrips
                    .Concat(built.Spellcasting.LeveledSpells).Select(spell => spell.SpellId)
                    .Distinct(StringComparer.Ordinal).OrderBy(id => id, StringComparer.Ordinal).ToArray();
                rosterSpellIds[hero.Id] = spellIds;
            }
            catch (Exception exception)
            {
                Check($"build {hero.Id} spell list: {exception.Message}", false);
                rosterSpellIds[hero.Id] = Array.Empty<string>();
            }
        }

        string[] presetIds = presetSpells.Select(spell => spell.SpellId).ToArray();
        string[] freeplayCatalogIds = freeplayCatalog.Select(spell => spell.SpellId).ToArray();
        string[] allRuntimeIds = catalogIds.Concat(catalogIds.Select(id => SpellCatalog.Create(id).SpellId)).Concat(presetIds).Concat(freeplayCatalogIds)
            .Concat(rosterSpellIds.Values.SelectMany(ids => ids)).Distinct(StringComparer.Ordinal)
            .OrderBy(id => id, StringComparer.Ordinal).ToArray();
        (string Alias, string Canonical)[] aliases =
        [
            ("heal", "preset-heal"), ("preset-heal", "heal"), ("harm", "freeplay-harm"), ("freeplay-harm", "harm"),
            ("preset-force-bolt", "force-bolt"), ("force-bolt", "force-bolt"),
            ("preset-breathe-fire", "breathe-fire"), ("feat-caustic-blast", "caustic-blast"),
            ("preset-daze", "daze"), ("deja-vu", "déjà-vu"), ("preset-electric-arc", "electric-arc"),
            ("freeplay-enfeeble", "enfeeble"), ("preset-fear", "fear"), ("preset-fireball", "fireball"),
            ("preset-force-barrage", "force-barrage"), ("preset-frostbite", "frostbite"),
            ("freeplay-grim-tendrils", "grim-tendrils"), ("feat-haunting-hymn", "haunting-hymn"),
            ("freeplay-searing-light", "holy-light"), ("preset-ignition", "ignition"),
            ("freeplay-lightning-bolt", "lightning-bolt"), ("freeplay-needle-darts", "needle-darts"),
            ("freeplay-inner-radiance-torrent", "noise-blast"), ("freeplay-slow", "slow"),
            ("preset-soothe", "soothe"), ("preset-telekinetic-projectile", "telekinetic-projectile"),
            ("feat-timber", "timber"), ("feat-void-warp", "void-warp"),
            ("freeplay-shocking-grasp", "thunderstrike"), ("freeplay-thunderstrike", "thunderstrike"),
            ("freeplay-scorching-ray", "blazing-bolt"), ("freeplay-acid-arrow", "splinter-volley"),
        ];
        WriteRuntimeInventory(catalogIds, presetIds, freeplayCatalogIds, rosterSpellIds, allRuntimeIds, aliases);

        var missing = catalogIds.Where(id => !SpellIcons.Icons.ContainsKey(id) || SpellIcons.ForSpell(id) == null
            || SpellIcons.ForSpell(id) == SpellIcons.Fallback).ToArray();
        foreach (string id in missing) GD.Print($"  missing explicit spell icon: {id}");
        Check($"every executable SpellCatalog id has an explicit loaded icon ({catalogIds.Length - missing.Length}/{catalogIds.Length})", missing.Length == 0);
        Check("every executable spell id resolves to its explicit catalog texture", catalogIds.All(id =>
            SpellIcons.Icons.ContainsKey(id) && SpellIcons.ForSpell(id) == SpellIcons.Icons[id]));

        var runtimeMissing = allRuntimeIds.Where(id => SpellIcons.ForSpell(id) == null
            || SpellIcons.ForSpell(id) == SpellIcons.Fallback).ToArray();
        foreach (string id in runtimeMissing) GD.Print($"  missing runtime spell icon: {id}");
        Check($"preset, freeplay catalog and roster spell IDs resolve to icons ({allRuntimeIds.Length - runtimeMissing.Length}/{allRuntimeIds.Length})",
            runtimeMissing.Length == 0);

        var heighteningFailures = new List<string>();
        foreach (string id in allRuntimeIds.Where(id => !id.Contains("-rank-", StringComparison.Ordinal)))
        {
            Texture2D? baseIcon = SpellIcons.ForSpell(id);
            for (int rank = 1; rank <= 10; rank++)
                if (SpellIcons.ForSpell($"{id}-rank-{rank}") != baseIcon)
                    heighteningFailures.Add($"{id}-rank-{rank}");
        }
        int heightenedCount = allRuntimeIds.Count(id => !id.Contains("-rank-", StringComparison.Ordinal)) * 10;
        Check($"heightened spell ids reuse base icons ({heightenedCount - heighteningFailures.Count}/{heightenedCount})", heighteningFailures.Count == 0);

        var aliasFailures = new List<string>();
        foreach (var (alias, canonical) in aliases)
        {
            if (SpellIcons.ForSpell(alias) == null || SpellIcons.ForSpell(alias) == SpellIcons.Fallback
                || SpellIcons.ForSpell(alias) != SpellIcons.ForSpell(canonical))
                aliasFailures.Add($"{alias} -> {canonical}");
        }
        foreach (string failure in aliasFailures) GD.Print($"  alias icon mismatch: {failure}");
        Check($"runtime preset, freeplay and utility spell ids resolve to their canonical icons ({aliases.Length - aliasFailures.Count}/{aliases.Length})", aliasFailures.Count == 0);

        if (Headless)
        {
            GD.Print("[capture] skipped contact sheets in headless mode");
            return;
        }

        var contactIds = allRuntimeIds.Select(BaseSpellId).Distinct(StringComparer.Ordinal)
            .OrderBy(id => id, StringComparer.Ordinal).ToArray();
        var catalogTextures = contactIds.Select(id => (Id: id,
            Texture: SpellIcons.ForSpell(id) ?? SpellIcons.Fallback!)).ToArray();
        await BuildContactSheet(catalogTextures, 32);
        await BuildContactSheet(catalogTextures, 48);
    }

    private void WriteRuntimeInventory(string[] catalogIds, string[] presetIds, string[] freeplayCatalogIds,
        SortedDictionary<string, string[]> rosterSpellIds, string[] allRuntimeIds,
        (string Alias, string Canonical)[] aliases)
    {
        string path = ProjectSettings.GlobalizePath(ShotPath.PathJoin("spell_icon_runtime_inventory.json"));
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        var payload = new
        {
            schema_version = 1,
            spell_catalog_ids = catalogIds,
            preset_spell_ids = presetIds,
            freeplay_catalog_ids = freeplayCatalogIds,
            freeplay_roster_spell_ids = rosterSpellIds,
            all_runtime_spell_ids = allRuntimeIds,
            runtime_spell_id_aliases = RuntimeAliases(allRuntimeIds, aliases),
        };
        File.WriteAllText(path, JsonSerializer.Serialize(payload, new JsonSerializerOptions { WriteIndented = true }));
        GD.Print($"[inventory] {allRuntimeIds.Length} runtime spell IDs: {path}");
    }

    private static SortedDictionary<string, string> RuntimeAliases(string[] ids,
        (string Alias, string Canonical)[] declaredAliases)
    {
        var aliases = new SortedDictionary<string, string>(StringComparer.Ordinal);
        foreach (string id in ids)
        {
            string baseId = BaseSpellId(id);
            if (baseId != id)
            {
                aliases[id] = baseId;
                continue;
            }
            string? canonical = PresetSpells.Get(id)?.SpellId ?? SpellCatalog.Resolve(id);
            if (!string.IsNullOrEmpty(canonical) && canonical != id) aliases[id] = canonical;
        }
        foreach (var (alias, canonical) in declaredAliases) aliases[alias] = canonical;
        return aliases;
    }

    private async Task BuildContactSheet((string Id, Texture2D Texture)[] entries, int iconSize)
    {
        int perPage = SheetColumns * SheetRows;
        int pages = (entries.Length + perPage - 1) / perPage;
        for (int page = 0; page < pages; page++)
            await BuildContactSheetPage(entries.Skip(page * perPage).Take(perPage).ToArray(), iconSize, page + 1, pages);
    }

    private async Task BuildContactSheetPage((string Id, Texture2D Texture)[] entries, int iconSize, int page, int pages)
    {
        int width = SheetColumns * CellWidth;
        int height = SheetRows * CellHeight;
        var sheet = new SubViewport
        {
            Size = new Vector2I(width, height),
            TransparentBg = false,
            RenderTargetUpdateMode = SubViewport.UpdateMode.Always,
        };
        AddChild(sheet);
        var background = new ColorRect { Color = UiColors.Surface, Size = sheet.Size };
        sheet.AddChild(background);
        var grid = new GridContainer { Columns = SheetColumns, Size = sheet.Size, Theme = SheetTheme };
        grid.AddThemeConstantOverride("h_separation", 0);
        grid.AddThemeConstantOverride("v_separation", 0);
        sheet.AddChild(grid);
        foreach (var (id, texture) in entries)
        {
            var cell = new PanelContainer
            {
                CustomMinimumSize = new Vector2(CellWidth, CellHeight),
                Theme = SheetTheme,
            };
            var row = new HBoxContainer { Alignment = BoxContainer.AlignmentMode.Center, Theme = SheetTheme };
            var icon = new TextureRect
            {
                Texture = texture,
                CustomMinimumSize = new Vector2(iconSize, iconSize),
                Size = new Vector2(iconSize, iconSize),
                SizeFlagsHorizontal = Control.SizeFlags.ShrinkBegin,
                SizeFlagsVertical = Control.SizeFlags.ShrinkCenter,
                ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
                StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
                TextureFilter = CanvasItem.TextureFilterEnum.Nearest,
            };
            var label = new Label
            {
                Text = id,
                CustomMinimumSize = new Vector2(CellWidth - iconSize - 48, 0),
                AutowrapMode = TextServer.AutowrapMode.WordSmart,
                VerticalAlignment = VerticalAlignment.Center,
                Theme = SheetTheme,
            };
            label.AddThemeFontSizeOverride("font_size", 15);
            row.AddChild(icon);
            row.AddChild(label);
            cell.AddChild(row);
            grid.AddChild(cell);
        }
        var preview = new TextureRect
        {
            Texture = sheet.GetTexture(),
            Position = new Vector2(12, 12),
            Size = new Vector2(900, 500),
            ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
            StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
            TextureFilter = CanvasItem.TextureFilterEnum.Nearest,
        };
        AddChild(preview);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
        string path = ShotPath.PathJoin($"spell_icons_{iconSize}_p{page:00}.png");
        string overrideDirectory = OS.GetEnvironment("UNGILDED_SHOT_DIRECTORY");
        if (!string.IsNullOrEmpty(overrideDirectory)) path = overrideDirectory.PathJoin(path.GetFile());
        DirAccess.MakeDirRecursiveAbsolute(ProjectSettings.GlobalizePath(path.GetBaseDir()));
        using Image image = sheet.GetTexture().GetImage();
        image.Convert(Image.Format.Rgba8);
        Error error = image.SavePng(path);
        GD.Print($"[capture] {path.GetFile()} page {page}/{pages} {image.GetWidth()}x{image.GetHeight()}: {error}");
        Check($"save contact sheet {iconSize}px page {page}", error == Error.Ok);
        preview.QueueFree();
        sheet.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    private static string BaseSpellId(string id)
    {
        int rankMarker = id.LastIndexOf("-rank-", StringComparison.Ordinal);
        return rankMarker > 0 ? id[..rankMarker] : id;
    }
}
