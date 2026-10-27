using System.Linq;
using System.Text.Json;
using PF2e.Data;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckMinorMagicRunChoices()
    {
        var progress = new FreeplayProgress { StartingLevel = 2 };
        var session = new FreeplaySession(progress, Rules); session.Start(8821);
        var build = session.Run.Party.Single(hero => hero.HeroId == "elara");
        build.Picks.RemoveAll(pick => pick.Level >= 2);
        session.Run.Drafts.Clear(); session.Run.Drafts.Add(new() { HeroId = "elara", Level = 2,
            Slot = FreeplayOptions.Class, Options = ["minor-magic", "mobility", "quick-draw"] });
        var offered = session.PrepareDraft()!.Options.ToArray();
        Check("Minor Magic run choice requires a complete selection", !session.Choose("minor-magic") && session.Run.Drafts.Count == 1
            && session.PrepareDraft()!.Options.SequenceEqual(offered));
        var invalid = new FreeplayMinorMagicChoice(SpellcastingTradition.Divine, ["missing-spell", "missing-spell"]);
        Check("Invalid Minor Magic selection preserves the draft", !session.Choose("minor-magic", invalid)
            && !build.Picks.Any(pick => pick.Option == "minor-magic"));
        var choice = FreeplayMinorMagic.Default(SpellcastingTradition.Primal);
        Check("Minor Magic can be chosen despite its roster lock", session.Choose("minor-magic", choice)
            && !progress.Unlocked.Contains("minor-magic") && session.Run.Drafts.Count == 0);
        var saved = JsonSerializer.Deserialize<FreeplayProgress>(JsonSerializer.Serialize(progress))!;
        var resumed = new FreeplaySession(saved, Rules);
        Check("Minor Magic run save preserves both chosen cantrips", resumed.Heroes.Single(hero => hero.Id == "elara").Spellcasting.Cantrips
            .Select(spell => spell.SpellId).SequenceEqual(choice.Cantrips));
        var changed = FreeplayMinorMagic.Default(SpellcastingTradition.Divine);
        Check("Minor Magic cannot change outside a retraining visit", !session.Retrain("elara", "minor-magic", changed));
        session.Run.Current = new(992, FreeplayNodeKind.Retraining, 3, "forest", "iron"); session.Run.CurrentResolved = true;
        Check("Retraining can change Minor Magic's tradition and cantrips", session.Retrain("elara", "minor-magic", changed)
            && session.Heroes.Single(hero => hero.Id == "elara").Spellcasting.Cantrips.Select(spell => spell.SpellId).SequenceEqual(changed.Cantrips));
        Check("Minor Magic retraining consumes its visit", session.Run.Current == null && !session.Retrain("elara", "minor-magic", choice));
    }
}
