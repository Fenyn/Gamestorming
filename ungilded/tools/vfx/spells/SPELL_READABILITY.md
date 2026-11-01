# Spell readability

Shared parts establish a common visual theme. Each spell needs its own main shape and motion so a player can distinguish casts without reading the combat log. A family assignment alone does not meet that requirement.

Before adding a spell, identify its closest visual neighbour. Write the visible difference, then capture both at the same camera and size. A colour change or more particles is not enough. Compare the release, contact and dissipation phases, including the normal game view. Record any pair that still looks interchangeable.

Use shared shaders, mesh helpers and stock particles for secondary motion. Give each spell a separate recipe when its main shape, delivery or timing differs. A recipe can combine existing parts. Keep the catalogue data-driven and leave rules and target eligibility in Core.

Delivery must match the committed cast. A chain visits targets in selection order. Independent rays fan out from the caster. A line uses the resolved footprint, including terrain clipping and casts with no creatures in the area. Impact cues must reach every resolved recipient without creating extra targets.

## Current individual batch

These distinctions are implemented in the source recipes. Captures and review results belong in the round log; this table does not certify visual quality.

| Spell | Main shape and motion | Closest comparison |
| --- | --- | --- |
| Blazing Bolt | Straight fire rays to each recipient, followed by elongated hot strikes | Ignition's upright flames |
| Fireball | Rounded expanding detonation with ground pressure | Breathe Fire's tall plume |
| Splinter Volley | Long wooden slivers and falling chips on each target | Bone Spray's short curved barbs |
| Bone Spray | Ivory barbs spread and fall at each contact | Splinter Volley |
| Noise Blast | Compressing wave above the floor, then broken radial fronts | Haunting Hymn's upright waves |
| Lightning Bolt | One continuous line across the resolved footprint, with separate target contacts | Electric Arc's ordered chain |
| Sudden Bolt | Descending trunk, smaller branches and a brief second strike | Electric Arc's lateral delivery |
| Slow | Open bands contract, stop rotating, then release | Stupefy's disordered fragments |
| Stupefy | Uneven orbiting fragments lose alignment and fall | Slow |
| Agonizing Despair | A dark canopy descends and closes | Fear's eye |
| Blistering Invective | Tightening voice arcs ignite a small crown | Ignition |
| Holy Light | Pale burning strike opens into curling golden tongues | Divine Lance's narrow contact |
| Admonishing Ray | Short ray stops and recoils into paired arcs | Holy Light |
| Force Bolt | One compact pressure hit and recoil | Force Barrage's repeated hits |
| Crashing Wave | One broad low curl travels from caster toward recipient and collapses | Spout's paired upright crests |
| Sudden Blight | Fronds bend outward, brown and collapse | Void Warp's inward pull |
| Spirit Link | Gentle circulation curves with travelling pearls | Sacred Beasts' attacking wings |

## Older assignments

The original 91 mappings still include shared animations. Those spells have presentation coverage, but most have not passed an individual readability review. Priorities include the mental spells sharing Fear's eye, defensive spells sharing Shield, support spells sharing Guidance, and weapons or movement spells sharing Force Barrage. Each needs a suitable event and an explicit comparison before its visual work is considered complete.

Keep original Electric Arc, Ignition and Void Warp captures as reference examples. Inspect bright terrain, a second angle, walls, overlapping casts, pause and encounter reset whenever a new recipe changes those assumptions.
