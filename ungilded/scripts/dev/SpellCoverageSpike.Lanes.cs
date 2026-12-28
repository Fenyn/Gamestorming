using System.Collections.Generic;

namespace Ungilded.Dev;

/// <summary>Batch of each in-scope spell id, from section 3 of engineering/spell-coverage-plan.md.</summary>
public partial class SpellCoverageSpike
{
    private static readonly (string Lane, string Ids)[] LaneTable =
    {
        ("CANTRIP-1", "bramble-bush"),
        ("DMG-1", "caustic-blast daze divine-lance electric-arc frostbite haunting-hymn ignition telekinetic-projectile void-warp vitality-lash live-wire phase-bolt gouging-claw puff-of-poison spout"),
        ("DMG-2", "acidic-burst breathe-fire concordant-choir force-barrage sacred-beasts thunderstrike enfeeble fear shockwave blazing-bolt noise-blast sudden-blight vomit-swarm blistering-invective deafness fear-the-sun ghoulish-cravings stupefy crashing-wave fireball lightning-bolt blindness slow"),
        ("DMG-3", "chilling-darkness crisis-of-faith holy-light moonlight-ray vampiric-feast curse-of-lost-time"),
        ("COND-1", "befuddle briny-bolt dizzying-colors grim-tendrils phantom-pain sleep goblin-pox spider-sting fungal-infestation laughing-fit sticky-fire advanced-scurvy feast-of-ashes paralyze cup-of-dust earthbind blister-bomb"),
        ("EFF-1", "guidance forbidding-ward stabilize warp-step anticipate-peril endure fleet-step mystic-armor protection soothe tailwind sure-strike resist-energy blur false-vitality oaken-resilience darkvision gecko-grip loose-times-arrow slough-skin penumbral-disguise fungal-hyphae haste heroism feet-to-fins bracing-tendrils whirling-scarves"),
        ("EFF-2", "tangle-vine agitate chilling-spray ill-omen penumbral-shroud leaden-steps albatross-curse silence frog-tongue acid-grip water-walk share-life"),
        ("AURA-1", "bless bane benediction malediction reapers-lantern focusing-hum anointed-ground angelic-halo"),
        ("SUS-1", "camel-spit spirit-link liberating-command animated-assault floating-flame spiritual-armament calm enthrall lashing-rope hypercognition"),
        ("MOVE-1", "gale-blast hydraulic-push kinetic-ram pummeling-rubble jump hippocampus-retreat telekinetic-maneuver gravity-well levitate"),
        ("ZONE-1", "scatter-scree grease mud-pit noxious-vapors gust-of-wind mist entangling-flora web expeditious-excavation hypnotize sea-of-thought safe-passage"),
        ("ZONE-2", "light darkness radiant-field revealing-light everlight antlion-trap aqueous-orb mad-monkeys rouse-skeletons shifting-sand"),
        ("WALL-1", "protector-tree shattering-gem tether steel-fortifications dividing-trench wall-of-shadow wall-of-thorns wall-of-wind"),
        ("COUNTER-1", "dispel-magic clear-mind sound-body sure-footing cleanse-affliction"),
        ("REACT-1", "air-bubble curse-of-recoil gentle-landing schadenfreude blood-vendetta helpful-reload hidebound animus-mine"),
        ("COMPEL-1", "charm command déjà-vu forced-mercy sanctuary charitable-urge paranoia phantasmal-treasure behold-the-weave croak-voice"),
        ("SUMMON-1", "summon-animal summon-construct summon-fey summon-lesser-servitor summon-plant-or-fungus summon-undead phantasmal-minion"),
        ("SUMMON-2", "summon-elemental ghostly-carrier illusory-creature final-sacrifice marvelous-mount bind-undead"),
        ("FORM-1", "pest-form animal-form enlarge shrink humanoid-form one-with-plants insect-form"),
        ("STRIKE-1", "shield infuse-vitality runic-body runic-weapon claws-of-the-otter lock-item shatter dancing-shield ghostly-weapon"),
        ("ILLU-1", "figment illusory-object invisibility see-the-unseen shared-invisibility"),
        ("EXPL-1", "bullhorn detect-magic glamorize know-the-way message prestidigitation read-aura sigil summon-instrument telekinetic-hand time-sense"),
        ("EXPL-2", "alarm ant-haul carryall cleanse-cuisine create-water disguise-magic foraging-friends illusory-disguise imprint-message invisible-item item-facade lock mending message-rune mindlink object-reading pet-cache share-lore temporary-tool thoughtful-gift vanishing-tracks ventriloquism"),
        ("EXPL-3", "animal-messenger augury create-food dismantle embed-message empty-pack environmental-endurance knock peaceful-rest shape-wood speak-with-animals spirit-sense status translate water-breathing"),
        ("EXPL-4", "animal-vision clairaudience cozy-cabin dream-message familiars-face moths-supper one-with-stone primal-chorus shadow-spy show-the-way shrink-item speak-with-plants threefold-aspect time-pocket wanderers-guide"),
        ("FOCUS-1", "tentacular-limbs barbed-spear gluttons-jaws diabolic-edict flurry-of-claws elemental-toss faerie-dust jealous-hex ancestral-memories undeaths-blessing"),
        ("FOCUS-2", "aberrant-whispers wings-of-the-valkyrie angelic-wings swamp-of-sloth embrace-the-pit dragon-breath elemental-motion fey-disappearance horrific-visage extend-blood-magic drain-life"),
        ("HEAL", "heal harm"),
        ("WIZFOCUS-1", "force-bolt protective-wards earthworks charming-push scramble-body fortify-summoning hand-of-the-apprentice friendly-push unexpected-windfall augmented-body halcyon-mists grasping-vine debilitating-terror"),
        ("WIZ-1", "warping-pull kgalaserkes-axes mental-map veil-of-privacy mind-reading echo-jump locate overwhelming-memory ibexs-harvest"),
    };

    private static Dictionary<string, string>? _laneOf;

    private static string LaneOf(string id)
    {
        if (_laneOf == null)
        {
            _laneOf = new Dictionary<string, string>();
            foreach (var (lane, ids) in LaneTable)
                foreach (string spell in ids.Split(' ', System.StringSplitOptions.RemoveEmptyEntries))
                    _laneOf[spell] = lane;
        }
        return _laneOf.TryGetValue(id, out var found) ? found : "UNASSIGNED";
    }
}
