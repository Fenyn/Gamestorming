using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// The field polish on roamers (design/onboarding/sewer_polish.md D7, D8, E11). The s5 roamer the
/// chase check uses draws the field creature look (rim and shadow) and the heroes do not; a party in
/// its reach makes it stop for <see cref="FieldRoamer.AlertSeconds"/> turned to the leader under one
/// alert emote over its head, then chase, and the party's HP rows show; a party that gets away ends
/// the chase; the chase fight that follows alerts once more. The contact lead-in runs before that
/// fight is prepared: the flash, the push and the battle cut toward where the leader and the roamer
/// meet, timed in FieldRoamSpike.LeadIn.cs. The chest's found line shows no letterbox. Rendered, it
/// saves a rat beside the party, a roamer mid-alert with the HP rows, and the lead-in sheet. With
/// <c>--polish-only</c> after <c>--</c>, the spike stops after the roamer's fight.
/// </summary>
public partial class FieldRoamSpike
{
    [Export] public string RimShotFile { get; set; } = "polish_field_rim.png";
    [Export] public string AlertShotFile { get; set; } = "polish_field_alert.png";

    /// <summary>Metres from the roamer the party stands, held, for the rim shot.</summary>
    [Export] public float RimStandMetres { get; set; } = 1.5f;

    /// <summary>Seconds of chase watched before the party gets away.</summary>
    [Export] public float AlertChaseSeconds { get; set; } = 0.25f;

    /// <summary>Seconds into the alert the rendered shot is taken, once the bubble has popped in.</summary>
    [Export] public float AlertShotSeconds { get; set; } = 0.25f;

    private const string PolishOnlyArg = "--polish-only";
    private static bool PolishOnly => OS.GetCmdlineUserArgs().Contains(PolishOnlyArg);

    private int _alertsSeen;
    private int _contactCalls = -1;
    private Vector3? _contactPoint;

    private async Task CheckAlert(FieldSegment field, PartyWalker walker, Follower follower)
    {
        var roamer = field.Roamers.Standing.FirstOrDefault(r => r.ScreenId == RoamScreen);
        Check($"{RoamScreen} has a roamer for the alert", roamer?.Actor != null);
        if (roamer?.Actor is not { } actor) return;
        string id = $"{roamer.ScreenId}:{roamer.Id}";
        CheckLook(roamer, walker, follower);
        var far = field.Party.Arrival(RoamScreen, field.Floor.Plan.Screens[RoamScreen].StartExit).At;

        if (!Headless && StandNear(roamer, RimStandMetres) is { } beside)
        {
            field.Held = true;
            Stand(walker, follower, beside, roamer.GlobalPosition);
            field.Camera.SnapToFollowTarget();
            await WaitSeconds(1f);
            await Shot(RimShotFile);
            field.Held = false;
        }

        roamer.Alerted += _ => _alertsSeen++;
        // The rows also show while a roamer stands within their preview distance of a hurt party. The screen's
        // roamers hold still while the party, standing clear of all of them, waits out any earlier preview.
        var still = field.Roamers.Standing.Where(r => r.ScreenId == RoamScreen).ToList();
        foreach (var r in still) r.Frozen = true;
        float clear = (field.PartyHp?.PreviewMetres ?? 0f) + HpClearMarginMetres;
        // A roamer mid-screen leaves no tile clear of it there, so the party waits in the opening screen, which has none.
        var empty = field.Party.Arrival(OpeningScreen, field.Floor.Plan.Screens[OpeningScreen].StartExit).At;
        Stand(walker, follower, OpenTileClearOf(still, roamer, clear) ?? new Vector2(empty.X, empty.Z), roamer.GlobalPosition);
        float away = NearestRoamerMetres(field, walker);
        if (field.PartyHp is { } rows) await WaitSeconds(rows.HoldSeconds + HpHideMarginSeconds);
        CheckHpHidden(field, $"while no roamer has seen the party (nearest {away:0.0} m)");
        foreach (var r in still) r.Frozen = false;
        var stand = StandNear(roamer, ChaseFromMetres);
        Check($"a tile {ChaseFromMetres:0} m from roamer {id} on open floor exists ({stand})", stand != null);
        if (stand == null) return;
        int emotesBefore = actor.Emotes.Count;
        float alertedAt = -1f, chasedAt = -1f, now = 0f, facing = 0f, stillMoved = 0f;
        Vector3 alertFrom = default;
        void Watch()
        {
            now += (float)GetPhysicsProcessDeltaTime();
            if (roamer.Alerting && alertedAt < 0f)
            {
                alertedAt = now;
                alertFrom = roamer.GlobalPosition;
                var toLeader = walker.GlobalPosition - roamer.GlobalPosition;
                facing = actor.Facing.Normalized().Dot(new Vector2(toLeader.X, toLeader.Z).Normalized());
            }
            if (roamer.Alerting) stillMoved = Mathf.Max(stillMoved, Plane(roamer.GlobalPosition - alertFrom).Length());
            if (roamer.Chasing && chasedAt < 0f) chasedAt = now;
        }
        GetTree().PhysicsFrame += Watch;
        Stand(walker, follower, stand.Value, roamer.GlobalPosition);
        await Until(() => alertedAt >= 0f);
        CheckHpOnAlert(field);
        if (!Headless)
        {
            await WaitSeconds(AlertShotSeconds);
            await Shot(AlertShotFile);
            await Shot(FieldHpShotFile);
        }
        if (roamer.Look is { } look) Check(FieldCreatureChecks.EmoteLead($"roamer {id}", actor, look));
        await Until(() => chasedAt >= 0f && now - chasedAt >= AlertChaseSeconds);
        int emotesInChase = actor.Emotes.Count - emotesBefore;
        int alertsInChase = _alertsSeen;
        Stand(walker, follower, new Vector2(far.X, far.Z), roamer.GlobalPosition);
        await Until(() => !roamer.Chasing && !roamer.Alerting);
        GetTree().PhysicsFrame -= Watch;

        Check($"roamer {id} stopped for its alert before the chase ({chasedAt - alertedAt:0.00} s, AlertSeconds {roamer.AlertSeconds:0.00})",
            alertedAt >= 0f && chasedAt > alertedAt && Mathf.Abs(chasedAt - alertedAt - roamer.AlertSeconds) <= 0.1f);
        Check($"it stood still while alerted (moved {stillMoved:0.000} m) and turned to the leader (facing {facing:0.00})",
            stillMoved < 0.01f && facing > 0.5f);
        Check($"one alert and one {roamer.AlertEmote} emote for the chase so far ({alertsInChase} alerts, {emotesInChase} emotes)",
            alertsInChase == 1 && emotesInChase == 1 && actor.Emotes[^1].Emote == roamer.AlertEmote);
        Check($"roamer {id} gave up the chase once the party got away", !roamer.Chasing && !roamer.HasTouched);
    }

    /// <summary>The roamer draws the field creature look; the heroes' sprites take no rim.</summary>
    private void CheckLook(FieldRoamer roamer, PartyWalker walker, Follower follower)
    {
        var actor = roamer.Actor!;
        if (roamer.Look is { } look) Check(FieldCreatureChecks.Look($"roamer {roamer.Id}", actor, look));
        else Check($"roamer {roamer.Id} has the field look", false);
        Check("the heroes' sprites draw no rim",
            walker.Actor?.RimLight == 0f && follower.Actor?.RimLight == 0f);
    }

    private void Check((string Label, bool Ok) check) => Check(check.Label, check.Ok);

    /// <summary>Watch the next contact: the runner calls made before it, its point, and the cut.</summary>
    private void WatchRoamerContact(FieldSegment field)
    {
        int callsBefore = _runner.Calls.Count;
        void OnContact(Vector3 point)
        {
            field.Framing.ContactStarted -= OnContact;
            _contactCalls = _runner.Calls.Count - callsBefore;
            _contactPoint = point;
            StartLeadInWatch(field);
        }
        field.Framing.ContactStarted += OnContact;
    }

    /// <summary>After the chase fight: its contact ran before the fight was prepared, at the meeting of
    /// the leader and the roamer, with the timed cut (FieldRoamSpike.LeadIn.cs); the chase alerted
    /// once more.</summary>
    private async Task CheckRoamerLeadIn(FieldSegment field, PartyWalker walker)
    {
        var at = walker.GlobalPosition;
        float off = _contactPoint is { } point ? Plane(point - at).Length() : float.MaxValue;
        Check($"the contact lead-in ran before the roamer fight was prepared ({_contactCalls} runner calls before it)", _contactCalls == 0);
        Check($"the contact point lies between the leader and the roamer ({off:0.00} m from the party's tile)", off <= 1.5f);
        await CheckLeadIn(field);
        Check($"the battle cut is clear back on the field (flash {field.Framing.ContactCut.Flash:0.00}, cut {field.Framing.ContactCut.Cut:0.00})",
            field.Framing.ContactCut.Flash == 0f && field.Framing.ContactCut.Cut == 0f);
        Check($"the chase fight's roamer alerted once more ({_alertsSeen} alerts in all)", _alertsSeen == 2);
    }

    /// <summary>A found line, a gate line or a bark shows no letterbox.</summary>
    private void CheckNoBars(string way, PrologueDirector director, string what) =>
        Check($"{way}: the letterbox stays out for {what}", !director.Letterbox.IsShown);
}
