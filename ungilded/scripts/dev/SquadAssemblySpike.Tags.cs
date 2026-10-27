using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Import;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckTagPanels(FreeplayDirector screen, SquadAssembly ui)
    {
        foreach (var resolution in DetailResolutions)
        {
            GetWindow().Size = resolution;
            screen.ShowEquipment("player", FreeplayEquipmentSlot.Weapon, preview: "warhammer");
            var item = GameDataLoader.FindEquipment("warhammer")!;
            var weapon = item.ToWeaponDefinition();
            var tags = Descendants<TagList>(ui.Right).Single();
            await WaitSeconds(.2f);
            Check($"weapon category group and traits use separate pills at {resolution}", TagTexts(tags)
                .SequenceEqual(new[] { weapon.Category.ToString(), weapon.Group.ToString() }
                    .Concat(item.Traits.Select(RosterFeats.Name)).Distinct(StringComparer.OrdinalIgnoreCase)));
            CheckTagBounds(tags, resolution);
            await Capture($"tags_weapon_{resolution.X}x{resolution.Y}.png");

            screen.ShowUnlocks();
            SelectChoice(ui.Middle, "Sudden Charge");
            await WaitSeconds(.2f);
            var card = Descendants<ActionDetailCard>(ui.Right).First();
            var original = card.Detail!;
            tags = card.GetNode<TagList>("%ActionTraits");
            Check($"feat pills hide class traits and keep combat traits at {resolution}",
                original.Traits.Contains("Fighter") && !TagTexts(tags).Contains("Fighter")
                && !TagTexts(tags).Contains("Barbarian") && TagTexts(tags).Contains("Flourish"));
            CheckTagBounds(tags, resolution);
            await Capture($"tags_feat_{resolution.X}x{resolution.Y}.png");
            card.Present(original with { Traits = ["Attack", "Magical", "Move", "Attack", "", "Unknown trait", " Cleric ", "wizard", "ROGUE", "Sorcerer"] });
            await WaitSeconds(.15f);
            Check($"trait families use distinct themed pills and remove duplicates at {resolution}",
                TagTexts(tags).SequenceEqual(new[] { "Attack", "Magical", "Move", "Unknown trait" })
                && tags.GetChildren().OfType<PanelContainer>().Select(pill => pill.ThemeTypeVariation.ToString())
                    .SequenceEqual(new[] { "TagAttack", "TagMagic", "TagMove", "TagPill" }));
            tags.SizeFlagsHorizontal = Control.SizeFlags.ShrinkBegin;
            tags.CustomMinimumSize = new(210, 0);
            tags.Size = new(210, tags.Size.Y);
            await WaitSeconds(.2f);
            CheckTagBounds(tags, resolution);
            Check($"narrow tag lists wrap onto multiple lines at {resolution}",
                tags.GetChildren().OfType<Control>().Select(pill => pill.Position.Y).Distinct().Count() > 1);
            card.Present(original with { Traits = ["Fighter", "Barbarian", "Rogue", "Sorcerer", "Wizard", "Cleric"] });
            Check($"class-only cards hide their pill row without changing metadata at {resolution}",
                !tags.Visible && tags.GetChildCount() == 0 && card.Detail!.Traits.Count == 6);
            card.Present(original with { Traits = Array.Empty<string>() });
            Check($"reused cards remove old pills and hide empty tag lists at {resolution}", !tags.Visible && tags.GetChildCount() == 0);

            screen.ShowSpellbook("fenwick", 0);
            var cantrip = SpellRows(ui).First();
            Press(cantrip);
            await WaitSeconds(.2f);
            tags = Descendants<SpellbookPreview>(ui.Middle).Single().GetNode<TagList>("%ActionTraits");
            Check($"spell header keeps traits as pills at {resolution}", tags.Visible
                && TagTexts(tags).Length > 0 && TagTexts(tags).All(tag => !tag.Contains(" / ")));
            CheckTagBounds(tags, resolution);
            await Capture($"tags_spell_{resolution.X}x{resolution.Y}.png");
        }
    }

    private static string[] TagTexts(TagList list) => list.GetChildren().OfType<PanelContainer>()
        .Select(pill => pill.GetNode<Label>("%TagText").Text).ToArray();

    private void CheckTagBounds(TagList list, Vector2I resolution)
    {
        var pills = list.GetChildren().OfType<Control>().ToArray();
        Check($"tag pills stay within their panel and do not overlap at {resolution}",
            pills.All(pill => list.GetGlobalRect().Grow(1).Encloses(pill.GetGlobalRect()))
            && pills.SelectMany((pill, index) => pills.Skip(index + 1)
                .Select(other => !pill.GetGlobalRect().Intersects(other.GetGlobalRect()))).All(value => value));
        Check($"tag labels stay within their pills at {resolution}", pills.All(pill =>
            pill.GetGlobalRect().Grow(1).Encloses(pill.GetNode<Label>("%TagText").GetGlobalRect())));
        Check($"tag pills use their colored flat styles at {resolution}", pills.Cast<PanelContainer>()
            .All(pill => pill.GetThemeStylebox("panel") is StyleBoxFlat style && style.CornerRadiusTopLeft > 0));
    }
}
