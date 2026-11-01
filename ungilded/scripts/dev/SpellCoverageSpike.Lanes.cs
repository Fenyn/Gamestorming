using System.Collections.Generic;

namespace Ungilded.Dev;

/// <summary>Batch of each in-scope spell id, from section 3 of engineering/spell-coverage-plan.md.</summary>
public partial class SpellCoverageSpike
{
    private static readonly (string Lane, string Ids)[] LaneTable =
    {
        ("CANTRIP-1", "bramble-bush elemental-counter"),
        ("DMG-1", "caustic-blast daze divine-lance electric-arc frostbite haunting-hymn ignition needle-darts telekinetic-projectile timber void-warp vitality-lash live-wire phase-bolt slashing-gust gouging-claw puff-of-poison spout"),
        ("DMG-2", "acidic-burst breathe-fire concordant-choir force-barrage sacred-beasts thunderstrike enfeeble fear shockwave signal-skyrocket blazing-bolt splinter-volley noise-blast sudden-blight vomit-swarm blistering-invective deafness fear-the-sun ghoulish-cravings stupefy crashing-wave fireball lightning-bolt blindness slow"),
        ("DMG-3", "exploding-earth chilling-darkness crisis-of-faith holy-light magnetic-acceleration moonlight-ray noxious-metals vampiric-feast curse-of-lost-time elemental-annihilation-wave"),
        ("COND-1", "befuddle briny-bolt dehydrate dizzying-colors flourishing-flora grim-tendrils phantom-pain sleep goblin-pox spider-sting fungal-infestation laughing-fit sticky-fire advanced-scurvy feast-of-ashes coral-scourge paralyze cup-of-dust earthbind blister-bomb"),
        ("EFF-1", "guidance forbidding-ward rousing-splash stabilize take-root warp-step anticipate-peril endure fleet-step mystic-armor protection soothe tailwind sure-strike resist-energy blur false-vitality oaken-resilience darkvision tremorsense gecko-grip loose-times-arrow slough-skin penumbral-disguise cauterize-wounds fungal-hyphae haste heroism sand-form feet-to-fins bracing-tendrils whirling-scarves"),
        ("EFF-2", "tangle-vine agitate chilling-spray ill-omen penumbral-shroud weaken-earth leaden-steps albatross-curse magnetic-repulsion silence frog-tongue acid-grip water-walk share-life"),
        ("AURA-1", "bless bane benediction malediction reapers-lantern focusing-hum tempest-cloak anointed-ground angelic-halo"),
        ("SUS-1", "camel-spit spirit-link liberating-command animated-assault floating-flame spiritual-armament calm enthrall lashing-rope hypercognition elemental-absorption"),
        ("MOVE-1", "gale-blast hydraulic-push kinetic-ram pummeling-rubble jump hippocampus-retreat telekinetic-maneuver gravity-well dive-and-breach levitate"),
        ("ZONE-1", "scatter-scree grease mud-pit noxious-vapors gust-of-wind mist entangling-flora web burrow-ward elemental-zone pave-ground rubble-step expeditious-excavation gentle-breeze cleanse-air helpful-wood-spirits cave-fangs hypnotize sea-of-thought pillar-of-water soothing-blossoms safe-passage lotus-walk"),
        ("ZONE-2", "light darkness radiant-field revealing-light everlight antlion-trap aqueous-orb mad-monkeys rouse-skeletons shifting-sand"),
        ("WALL-1", "protector-tree shattering-gem tether wall-of-shrubs interposing-earth steel-fortifications dividing-trench wall-of-shadow wall-of-thorns wall-of-wind"),
        ("COUNTER-1", "dispel-magic clear-mind sound-body sure-footing cleanse-affliction"),
        ("REACT-1", "eat-fire air-bubble curse-of-recoil gentle-landing schadenfreude blood-vendetta brine-dragon-bile helpful-reload hidebound propulsive-breeze animus-mine instant-armor blastback cloud-dragons-cloak wooden-double"),
        ("COMPEL-1", "charm command déjà-vu forced-mercy sanctuary charitable-urge paranoia phantasmal-treasure behold-the-weave croak-voice"),
        ("SUMMON-1", "summon-animal summon-construct summon-fey summon-lesser-servitor summon-plant-or-fungus summon-undead phantasmal-minion"),
        ("SUMMON-2", "summon-elemental ghostly-carrier illusory-creature final-sacrifice marvelous-mount bind-undead"),
        ("FORM-1", "pest-form animal-form enlarge shrink humanoid-form one-with-plants insect-form"),
        ("STRIKE-1", "shield glass-shield conductive-weapon infuse-vitality runic-body runic-weapon wooden-fists shielded-arm blazing-armory clad-in-metal claws-of-the-otter lock-item magnetic-attraction shatter dancing-shield ghostly-weapon"),
        ("ILLU-1", "figment illusory-object invisibility see-the-unseen shared-invisibility"),
        ("EXPL-1", "bullhorn deep-breath detect-magic detect-metal draw-moisture glamorize illuminate know-the-way message prestidigitation read-aura root-reading sigil summon-instrument telekinetic-hand time-sense tremor-signs"),
        ("EXPL-2", "alarm ant-haul buoyant-bubbles carryall cleanse-cuisine create-water disguise-magic fold-metal foraging-friends illusory-disguise imprint-message instant-pottery invisible-item item-facade lock mending message-rune mindlink object-reading pet-cache share-lore temporary-tool thoughtful-gift vanishing-tracks ventriloquism weave-wood"),
        ("EXPL-3", "animal-messenger augury create-food dismantle embed-message empty-pack environmental-endurance falsify-heat fireproof knock peaceful-rest shape-wood speak-with-animals spirit-sense status thermal-remedy translate voice-on-the-breeze water-breathing waterproof"),
        ("EXPL-4", "animal-vision clairaudience cozy-cabin dream-message familiars-face moths-supper one-with-stone primal-chorus scrying-ripples shadow-spy show-the-way shrink-item speak-with-plants threefold-aspect time-pocket wanderers-guide"),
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
