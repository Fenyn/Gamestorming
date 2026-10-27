using System.Linq;
using System.Text.Json;
using System.Text.Json.Nodes;
using PF2e.RuleEvents.Features;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private static readonly JsonSerializerOptions SorcererJson = new() { IncludeFields = true };

    private void CheckSorcererBloodlineSave()
    {
        var progress = new FreeplayProgress { StartingLevel = 3, Party = ["flick", "player", "elara", "tharr"] };
        progress.Builds["flick"] = new() { HeroId = "flick", Bloodline = "draconic", BloodlineChoice = "red" };
        string json = JsonSerializer.Serialize(progress, SorcererJson);
        var loaded = JsonSerializer.Deserialize<FreeplayProgress>(json, SorcererJson)!;
        var build = loaded.Builds["flick"];
        Check("Bloodline and sub-choice survive a save round trip", build.Bloodline == "draconic" && build.BloodlineChoice == "red");
        var dragon = PresetCharacters.BuildFreeplay(build, 3);
        Check("A saved red dragon bloodline builds an arcane draconic sorcerer", SorcererBloodlineFeature.Get(dragon) is { } feature
            && feature.Bloodline.Id == "draconic" && feature.Choice?.Id == "red" && dragon.Spellcasting.PrimaryTradition == PF2e.Data.SpellcastingTradition.Arcane);

        var old = JsonNode.Parse(json)!;
        var oldBuild = old["Builds"]!["flick"]!.AsObject();
        oldBuild.Remove("Bloodline"); oldBuild.Remove("BloodlineChoice"); oldBuild.Remove("Signatures");
        var legacy = JsonSerializer.Deserialize<FreeplayProgress>(old.ToJsonString(), SorcererJson)!.Builds["flick"];
        Check("A save without bloodline fields loads as elemental fire", legacy.Bloodline == "elemental" && legacy.BloodlineChoice == "fire"
            && SorcererBloodlineFeature.Get(PresetCharacters.BuildFreeplay(legacy, 1)) is { Bloodline.Id: "elemental", Choice.Id: "fire" });

        var fire = new FreeplayBuild { HeroId = "flick" };
        var hero = PresetCharacters.BuildFreeplay(fire, 3);
        var rankOne = FreeplaySpellbook.Assigned(hero, 1);
        int gift = rankOne.FindIndex(spell => WayfarerCasting.IsGift(hero, spell));
        Check("The rank-1 gift spell holds one repertoire position", gift >= 0 && rankOne.Count == hero.Spellcasting.GetMaxSlots(1));
        Check("The gift spell position is locked", gift >= 0 && FreeplaySpellbook.Eligible(hero, 1, gift).Count == 0);
        Check("A gift spell is not offered for another position", Enumerable.Range(0, rankOne.Count).Where(i => i != gift)
            .SelectMany(i => FreeplaySpellbook.Eligible(hero, 1, i)).All(spell => !WayfarerCasting.IsGiftId(hero, spell.SpellId)));
        string other = FreeplaySpellbook.BaseId(rankOne.First(spell => !WayfarerCasting.IsGift(hero, spell)));
        Check("Choosing a signature spell saves it once per rank", FreeplaySpellbook.SetSignature(fire, 1, other)
            && !FreeplaySpellbook.SetSignature(fire, 1, other) && fire.Signatures.Count == 1);
        var signed = PresetCharacters.BuildFreeplay(JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(fire, SorcererJson), SorcererJson)!, 3);
        Check("The saved signature spell is marked after a reload", signed.Spellcasting.GetSignatureSpell(1) is { } marked
            && FreeplaySpellbook.BaseId(marked) == other);
        Check("Without a saved pick the gift spell is the signature spell", hero.Spellcasting.GetSignatureSpell(1) is { } defaulted
            && WayfarerCasting.IsGift(hero, defaulted));
    }
}
