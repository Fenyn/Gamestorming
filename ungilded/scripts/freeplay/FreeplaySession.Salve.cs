using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

/// <summary>The Greater Salve of Antiparalysis. It is above the level merchants stock, so they offer it only while a hero is
/// petrified. To take it out: this file, its shop row, its hero card button and its skill entry.</summary>
public sealed partial class FreeplaySession
{
    public bool OffersSalve(string heroId) => Heroes.Any(PetrifiedRules.IsPetrified)
        && Heroes.FirstOrDefault(hero => hero.Id == heroId) is { } buyer && CanAct(buyer);

    public bool BuySalve(string heroId)
    {
        if (!AtShop || !OffersSalve(heroId) || Run.Gold < AntiparalysisSalve.PriceGp) return false;
        Run.Gold -= AntiparalysisSalve.PriceGp;
        CarriedItemRules.Add(Heroes.First(hero => hero.Id == heroId), AntiparalysisSalve.Create());
        Capture(); return true;
    }

    /// <summary>The petrified or paralyzed heroes this hero carries a salve for.</summary>
    public IReadOnlyList<PF2eCharacter> SalvePatients(string heroId)
        => Heroes.FirstOrDefault(hero => hero.Id == heroId) is { } user && AntiparalysisSalve.Carried(user) > 0
            ? Heroes.Where(hero => hero != user && AntiparalysisSalve.CanHelp(hero)).ToList() : [];

    public bool UseSalve(string heroId, string patientId)
    {
        var patient = SalvePatients(heroId).FirstOrDefault(hero => hero.Id == patientId);
        if (patient == null || Run.Defeated || Run.Drafts.Count > 0 || Run.Current != null && !Run.CurrentResolved) return false;
        var user = Heroes.First(hero => hero.Id == heroId);
        if (!CanAct(user)) return false;
        bool stone = PetrifiedRules.IsPetrified(patient);
        using (Exploration.Enter()) AntiparalysisSalve.Apply(user, patient);
        if (stone) Notice = $"{patient.Name} is flesh again";
        Capture(); return true;
    }
}
