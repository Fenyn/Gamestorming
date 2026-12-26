using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using Ungilded.Autoload;

namespace Ungilded.Freeplay;

public sealed partial class FreeplaySession
{
    private readonly Dictionary<string, ICharacter> _fieldedMounts = new();

    public bool BuyMount(string heroId, string kind)
    {
        var hero = Heroes.FirstOrDefault(h => h.Id == heroId);
        if (!AtShop || hero == null || FreeplayMounts.For(DataManager.Instance, hero).FirstOrDefault(m => m.Offer.Kind == kind) is not { Offer: { } offer }
            || Run.Gold < offer.Gold || Run.Mounts.GetValueOrDefault(heroId)?.Kind == kind) return false;
        Run.Gold -= offer.Gold;
        Run.Mounts[heroId] = new FreeplayMount { Kind = kind };
        Capture(); return true;
    }

    /// <summary>The heroes' mounts for the fight about to start.</summary>
    public IReadOnlyList<(ICharacter Rider, ICharacter Mount)> FieldMounts()
    {
        _fieldedMounts.Clear();
        foreach (var hero in Heroes)
            if (Run.Mounts.TryGetValue(hero.Id, out var owned) && FreeplayMounts.Find(DataManager.Instance, owned.Kind) is { } animal)
                _fieldedMounts[hero.Id] = FreeplayMounts.Create(animal, owned);
        return Heroes.Where(h => _fieldedMounts.ContainsKey(h.Id)).Select(h => ((ICharacter)h, _fieldedMounts[h.Id])).ToList();
    }

    /// <summary>Keep the Hit Points the mounts have left. A dead mount is gone.</summary>
    private void CaptureMounts()
    {
        foreach (var (heroId, mount) in _fieldedMounts)
            if (mount.Health.IsDead) Run.Mounts.Remove(heroId);
            else if (Run.Mounts.TryGetValue(heroId, out var owned)) owned.Hp = mount.Health.IsFullHealth ? null : mount.Health.CurrentHP;
    }

    /// <summary>A rest heals a mount in full, as it does a hero.</summary>
    private void RestMounts()
    {
        _fieldedMounts.Clear();
        foreach (var owned in Run.Mounts.Values) owned.Hp = null;
    }
}
