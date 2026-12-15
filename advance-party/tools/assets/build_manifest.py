"""Writes manifest.json from the pick table below and (with --copy) copies picked files into the project.
Run: python -I build_manifest.py [--copy]
Reads pack files as data only."""
import sys, os, json, shutil, glob

sys.path.insert(0, r'C:\Users\Midge\AppData\Roaming\Python\Python313\site-packages')

M = r'F:\UnityNVME\Art\Models'
HERE = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.abspath(os.path.join(HERE, '..', '..'))
OZ = M + r'\Ozea_Studio_Ultimate_SciFi_Asset_Library'
KK = glob.glob(M + r'\KayKit\KayKit-Space-Base-Bits-1.0\*\addons\kaykit_space_base_bits\Assets\gltf')[0]
FAC = glob.glob(M + r'\Kenney\kenney_factory-kit\Models\GLB*')[0]
SPC = glob.glob(M + r'\Kenney\kenney_space-kit\Models\GLTF*')[0]
QU = M + r'\Quaternion\UltimateSpaceKit'


def kf(n):
    return dict(pack='Kenney Factory Kit', source_path=f'{FAC}\\{n}.glb', format='glb')


def ks(n):
    return dict(pack='Kenney Space Kit', source_path=f'{SPC}\\{n}.glb', format='glb')


def kk(n):
    return dict(pack='KayKit Space Base Bits', source_path=f'{KK}\\{n}.gltf', format='gltf')


def qu(n):
    return dict(pack='Quaternius Ultimate Space Kit', source_path=f'{QU}\\{n}.glb', format='glb')


def oz(sub, n):
    d = glob.glob(f'{OZ}\\Pack_SciFi_{sub}_*')[0]
    return dict(pack=f'Ozea {sub}', source_path=f'{d}\\02_EXPORT\\FBX\\{n}.fbx', format='fbx')


def ore(n, folder=None):
    d = glob.glob(f'{OZ}\\Pack_SciFi_I_001_*')[0]
    f = folder or n
    return dict(pack='Ozea I_001', source_path=f'{d}\\02_EXPORT\\{f}\\{n}.fbx', format='fbx')


# id, kind, pick, runner_up, note
P = [
    ('lander', 'machine', kk('lander_A'), kk('lander_B'), 'Legged white and orange lander with a turret on top. lander_B has a gold dome instead.'),
    ('solar_panel', 'machine', kk('solarpanel'), qu('Solar Panel Ground'), 'Plain tilted blue panel. Ozea SM_SolarPanel_T1 (B_003) is a panel on a white base if a plinth is wanted.'),
    ('wind_turbine', 'machine', kk('windturbine_tall'), kk('windturbine_low'), 'Pole with a three-blade rotor.'),
    ('power_pole', 'machine', kf('structure-tall'), kk('lights'), 'Two poles with a crossbar, reads as an H-frame pole. Ozea SM_Pylonne (HS_001) is a heavier grey pylon.'),
    ('drill', 'machine', kk('drill_structure'), kf('crane'), 'Tripod rig with a central drum. Not a drill bit; a bit could be added from Kenney Space Kit cone-like parts. Both picks are tall.'),
    ('smelter', 'machine', kf('machine-connection-hole'), kf('machine-fortified'), 'Blue housing with an open top.'),
    ('assembler', 'machine', kf('machine-window'), kf('machine-window-bar'), 'Blue housing with a side window.'),
    ('storage_crate', 'machine', kf('box-large'), kk('cargo_B'), 'Orange box with a strap.'),
    ('conveyor_straight', 'machine', kf('conveyor-stripe-sides'), kf('conveyor-bars-stripe'), 'Belt with side rails. Runner-up is a roller bed.'),
    ('conveyor_corner', 'machine', kf('conveyor-stripe-corner'), kf('conveyor-corner'), 'Curved tray with an orange band.'),
    ('splitter', 'machine', kf('conveyor-stripe-junction-t'), kf('conveyor-stripe-sides-junction-t'), 'T-junction plate.'),
    ('inserter', 'machine', kf('robot-arm-a'), kf('crane-magnet'), 'No true inserter exists. robot-arm-a is an upright segmented arm on a round base. crane-magnet is a base with one joint. Neither bends over a belt; a grey-box arm may read better.'),
    ('research_lab', 'machine', kk('basemodule_D'), kk('basemodule_E'), 'Octagonal module with a radar on the roof. Ozea SM_BioChem_T1 (B_004) is a lab bench look.'),
    ('regolith_oven', 'machine', kf('machine-connection-pipe'), oz('B_004', 'SM_Thermal_T3'), 'Blue housing with a stack on top. Ozea SM_Thermal_T3 is taller with orange vents. A Kenney Space Kit chimney on a machine-fortified would also work.'),
    ('dust_spreader', 'machine', ks('turret_single'), oz('HS_001', 'SM_Tourelle'), 'A cannon on a swivel. No blower exists in the packs.'),
    ('air_sampler', 'machine', qu('Roof Antenna'), ks('satelliteDish_detailed'), 'Thin mast on a round base. Runner-up is a dish.'),
    ('pipe_straight', 'machine', kf('pipe-large-long'), oz('HS_001', 'SM_Tuyau_Droit'), 'Dark blue straight pipe with flanges.'),
    ('pipe_elbow', 'machine', kf('pipe-large-curve'), oz('HS_001', 'SM_Tuyau_Coude'), 'pipe-large-bend is a tighter elbow in the same set.'),
    ('pipe_tee', 'machine', kf('pipe-large-side'), oz('HS_001', 'SM_Tuyau_Tes'), 'Straight pipe with one side branch.'),
    ('pipe_cross', 'machine', kf('pipe-large-cross'), oz('HS_001', 'SM_Tuyau_Croix'), 'Four-way pipe.'),
    ('tank', 'machine', kf('piston-round'), oz('HS_001', 'SM_Tonneau_Carburant'), 'Blue cylinder with a cap. Ozea Tonneau_Carburant is a grey fuel drum.'),
    ('chemical_plant', 'machine', oz('B_004', 'SM_BioChem_T3'), oz('B_004', 'SM_BioChem_T2'), 'White base with tanks and a column. Ozea style (black, white, cyan) differs from the Kenney and KayKit pieces.'),
    ('emitter_stack', 'machine', ks('chimney_detailed'), ks('chimney'), 'Tall white stack with a banded top. Used for the greenhouse-gas emitter.'),
    ('ice_vaporiser', 'machine', oz('B_004', 'SM_Thermal_T1'), kf('hopper-round'), 'Boxy heater with orange vents. No exact match; a grey box with a hopper on top is the fallback.'),
    ('electrolyser', 'machine', oz('B_004', 'SM_Fusion_T1'), kf('piston-thin-round'), 'White base with violet tubes, reads as a cell stack.'),
    ('greenhouse', 'machine', qu('Geodesic Dome'), ks('hangar_roundGlass'), 'Dome frame. The Quaternius dome has no glass, so a transparent material may need adding.'),
    ('grow_box', 'machine', oz('G_001', 'SM_Rectangular_Floor_Planter'), oz('G_003', 'SM_Modular_PlanterLarge'), 'Low planter with plants. Plants are part of the mesh.'),
    ('water_pump', 'machine', kf('pipe-large-bump'), kf('pipe-large-valve'), 'Pipe section with a bulge.'),

    ('rock', 'world', kk('rock_A'), kk('rock_B'), 'Orange Mars rock.'),
    ('boulder', 'world', kk('rocks_B'), ks('rock_largeA'), 'Orange rock cluster. Kenney Space Kit rock is salmon pink.'),
    ('crater', 'world', ks('crater'), ks('craterLarge'), 'Flat salmon disc. KayKit terrain_mining is a terrain block with a pit.'),
    ('ore_iron', 'world', ore('Iron_Ore'), None, 'Grey rock with rust crystals. Textured FBX, needs its BaseColor PNGs.'),
    ('ore_copper', 'world', ore('Copper_Ore'), None, 'Grey rock with copper crystals.'),
    ('ore_carbonate', 'world', ore('Quartz_Ore'), ore('Titanium_Ore'), 'Pale crystals on grey rock. No limestone piece exists; Quartz_Ore is the nearest pale rock.'),
    ('ore_basalt', 'world', ore('Coal_Ore'), kk('rock_A'), 'Black rock, used as basalt.'),
    ('ore_fluorite', 'world', ore('Cristalite_Ore', 'Crystalite_Ore'), ks('rock_crystalsLargeA'), 'Violet spikes on grey rock, fits fluorite.'),
    ('ice_chunk', 'world', ore('Thorium_Ore'), ore('Titanium_Ore'), 'Cyan translucent-looking rock. No ice piece exists; retint or swap material.'),
    ('astronaut', 'world', qu('Astronaut'), ks('astronautA'), 'Full body in a T pose, rigged. No first-person suit arms exist in any pack.'),

    ('item_iron_ore', 'item', ore('Iron_Ore'), ks('rocks_smallA'), 'Same mesh as the deposit, scaled down.'),
    ('item_copper_ore', 'item', ore('Copper_Ore'), ks('rocks_smallB'), 'Same mesh as the deposit, scaled down.'),
    ('item_iron_plate', 'item', oz('I_003', 'SM_Iron_Plate'), kf('top'), 'Flat white plate.'),
    ('item_copper_plate', 'item', oz('I_003', 'SM_Copper_Bar'), kf('top'), 'Orange bar, not a plate. kf top tinted copper is the fallback.'),
    ('item_gear', 'item', kf('cog-c'), kf('cog-a'), 'Flat cog.'),
    ('item_wire_coil', 'item', None, None, 'none: grey box. Combine Kenney Space Kit pipe_ring scaled down, or a torus in Godot.'),
    ('item_circuit', 'item', oz('B_001', 'SM_Card'), qu('Pickup Key Card'), 'Flat tile with a cyan chip.'),
    ('item_frame', 'item', ks('supports_low'), kf('structure-yellow-short'), 'Small open cage. Scale down.'),
    ('item_dust_bag', 'item', None, None, 'none: grey box. Combine Kenney Factory box-small squashed flat.'),
    ('item_sample_canister', 'item', qu('Pickup Jar'), ks('barrel'), 'Grey canister with an orange label.'),
    ('item_science_pack', 'item', oz('B_001', 'SM_Cell'), kf('box-small'), 'Canister with a cap. Two colours need a material override; the pack has one colour per mesh.'),
    ('item_ration', 'item', kf('box-small'), qu('Pickup Crate'), 'Small orange box.'),
]


def pack_license(src):
    """folder of the licence file belonging to the pack of this source file"""
    s = src.replace('/', '\\')
    for key, lic in [
        ('kenney_factory-kit', M + r'\Kenney\kenney_factory-kit\License.txt'),
        ('kenney_space-kit', M + r'\Kenney\kenney_space-kit\License.txt'),
    ]:
        if key in s:
            return lic
    if 'KayKit' in s:
        return os.path.join(os.path.dirname(KK), 'LICENSE.txt')
    if 'Ozea' in s:
        return os.path.join(s.split('02_EXPORT')[0], '04_DOCS', 'LICENSE.txt')
    return None


def dest_for(pack, src):
    a = os.path.join(PROJ, 'assets', 'models')
    if pack.startswith('Kenney Factory'):
        return os.path.join(a, 'kenney', 'factory-kit')
    if pack.startswith('Kenney Space'):
        return os.path.join(a, 'kenney', 'space-kit')
    if pack.startswith('KayKit'):
        return os.path.join(a, 'kaykit')
    if pack.startswith('Quaternius'):
        return os.path.join(a, 'quaternius')
    return os.path.join(a, 'ozea')


def companions(entry):
    """extra files the model needs, as (src, relative dest under pack dest)"""
    src = entry['source_path']
    out = []
    if entry['pack'].startswith('Kenney Factory'):
        out.append((os.path.join(os.path.dirname(src), 'Textures', 'colormap.png'), os.path.join('Textures', 'colormap.png')))
    if entry['pack'].startswith('KayKit'):
        stem = os.path.splitext(src)[0]
        out.append((stem + '.bin', os.path.basename(stem) + '.bin'))
        out.append((os.path.join(os.path.dirname(src), 'spacebits_texture.png'), 'spacebits_texture.png'))
    if entry['pack'] == 'Ozea I_001':
        d = os.path.dirname(src)
        for f in os.listdir(d):
            if f.lower().endswith('.png'):
                out.append((os.path.join(d, f), f))
    return out


def main(copy):
    manifest = []
    missing = []
    for (i, kind, pick, ru, note) in P:
        for e in (pick, ru):
            if e and not os.path.exists(e['source_path']):
                missing.append(e['source_path'])
        manifest.append(dict(id=i, kind=kind, pick=pick, runner_up=ru, note=note))
    if missing:
        print('MISSING'); [print(' ', m) for m in missing]
        sys.exit(1)
    json.dump(manifest, open(os.path.join(HERE, 'manifest.json'), 'w', encoding='utf8'), indent=2)
    print('manifest entries', len(manifest))
    if not copy:
        return
    done = set()
    for m in manifest:
        e = m['pick']
        if not e:
            continue
        dst = dest_for(e['pack'], e['source_path'])
        os.makedirs(dst, exist_ok=True)
        items = [(e['source_path'], os.path.basename(e['source_path']))] + companions(e)
        for s, rel in items:
            t = os.path.join(dst, rel)
            os.makedirs(os.path.dirname(t), exist_ok=True)
            if t not in done:
                shutil.copy2(s, t); done.add(t)
        lic = pack_license(e['source_path'])
        if lic and os.path.exists(lic):
            t = os.path.join(dst, 'LICENSE.txt') if not e['pack'].startswith('Ozea') else os.path.join(dst, 'LICENSE_' + e['pack'].split()[1] + '.txt')
            if t not in done:
                shutil.copy2(lic, t); done.add(t)
        elif e['pack'].startswith('Quaternius'):
            t = os.path.join(dst, 'LICENSE.txt')
            if t not in done:
                open(t, 'w', encoding='utf8').write(
                    'Ultimate Space Kit by Quaternius. License: CC0 1.0 Universal (https://creativecommons.org/publicdomain/zero/1.0/).\n'
                    'The downloaded archive had no licence file. CC0 is the licence shown on the OpenGameArt page '
                    '(https://opengameart.org/content/ultimate-space-kit-by-quaternius) and on quaternius.com/packs/ultimatespacekit.html.\n')
                done.add(t)
    oz = os.path.join(PROJ, 'assets', 'models', 'ozea')
    if os.path.isdir(oz):
        open(os.path.join(oz, 'README.txt'), 'w', encoding='utf8').write(
            'These files come from the Ozea Studio Ultimate SciFi Asset Library. They are not CC0 and must not be redistributed.\n')
    print('copied', len(done), 'files')


main('--copy' in sys.argv)
