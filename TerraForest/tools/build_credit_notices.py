# SPDX-License-Identifier: 0BSD
"""Bundle the retained source notices for the offline in-game license viewer."""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets/credits/notices.json"
NOTICES = [
    ("homestead_10", "Homestead 10 dining room and serving pack", "CC0 1.0 assets / 0BSD code", "addons/structures/packs/homestead_10/ASSET_LICENSE.md",
     "Ten original dining furnishings, transparent cabinet panes, hollow tableware, cutlery, woven bread basket, fruit and linen. Includes editable geometry and matching icons; storage, trolley motion, serving and edible contents remain unimplemented."),
    ("homestead_09", "Homestead 09 bedroom and personal effects pack", "CC0 1.0 assets / 0BSD code", "addons/structures/packs/homestead_09/ASSET_LICENSE.md",
     "Ten original bedroom furnishings, padded fabrics, an angled screen, packed suitcase, clock details and jewellery. Includes editable geometry and matching icons; storage, moving parts, live mirrors and time/heat behavior remain unimplemented."),
    ("homestead_08", "Homestead 08 entryway and porch pack", "CC0 1.0 assets / 0BSD code", "addons/structures/packs/homestead_08/ASSET_LICENSE.md",
     "Ten original entryway and porch furnishings, folded umbrellas, footwear, original coir weave, solid foliage and matching icons. Includes editable geometry; storage, mail, equipment and plant care remain unimplemented."),
    ("homestead_07", "Homestead 07 living room and leisure pack", "CC0 1.0 assets / 0BSD code", "addons/structures/packs/homestead_07/ASSET_LICENSE.md",
     "Ten original living-room furnishings, rounded upholstery, detailed chess pieces, original record/newspaper artwork and matching icons. Includes editable geometry; music, storage, board play and fire behavior remain unimplemented."),
    ("homestead_06", "Homestead 06 study and communications pack", "CC0 1.0 assets / 0BSD code", "addons/structures/packs/homestead_06/ASSET_LICENSE.md",
     "Ten original study furnishings, detailed static desk equipment, original calendar artwork and matching icons. Includes editable geometry and stable identities; communications, fan motion and storage are decorative."),
    ("homestead_05", "Homestead 05 kitchen and pantry pack", "CC0 1.0 assets / 0BSD code", "addons/structures/packs/homestead_05/ASSET_LICENSE.md",
     "Ten original kitchen furnishings, copper cookware, translucent jars with authored contents, and a fabric grain sack. Includes editable geometry, matching icons and stable identities; food and appliances remain decorative."),
    ("homestead_04", "Homestead 04 workshop and repairs pack", "CC0 1.0 assets / 0BSD code", "addons/structures/packs/homestead_04/ASSET_LICENSE.md",
     "Ten original workshop props with editable geometry, continuous rope/cable meshes, matching icons and stable pack identities. Tools, storage and cart wheels are static furnishings."),
    ("homestead_03", "Homestead 03 washroom and utility pack", "CC0 1.0 assets / 0BSD code", "addons/structures/packs/homestead_03/ASSET_LICENSE.md",
     "Ten original washroom and cleaning props, with editable geometry, embedded materials, matching icons and stable identities. The mirror uses an inexpensive finish without live reflections."),
    ("homestead_02", "Homestead 02 household detail pack", "CC0 1.0 assets / 0BSD code", "addons/structures/packs/homestead_02/ASSET_LICENSE.md",
     "Ten original parametric domestic details, procedural fabrics, an original landscape picture, amber glass and matching icons. Includes editable geometry and stable pack identities."),
    ("homestead_01", "Homestead 01 household object pack", "CC0 1.0 assets / 0BSD code", "addons/structures/packs/homestead_01/ASSET_LICENSE.md",
     "Ten original parametric household models, materials and matching icons. The pack retains editable geometry, stable model/item identities and authoring provenance."),
    ("item_hold", "Original generic held-item motion", "CC0 1.0 motion / 0BSD code", "addons/characters/runtime/assets/Human.item_hold.LICENSE.txt",
     "Original held-item baseline, mount data and neutral fallback geometry. Existing character, consumable meshes and locomotion retain their separate provenance; the first version remains selected after comparison with revision 02."),
    ("torch_attack", "Original torch strike animation", "CC0 1.0 motion / 0BSD code", "addons/characters/runtime/assets/Human.torch_attack.LICENSE.txt",
     "Original torch strike motion with retained inherited rig/carry provenance. First-person integration accepted; third-person presentation remains unfinished."),
    ("stillwood", "Stillwood survival sounds", "CC0 1.0 audio / 0BSD code", "addons/stillwood/NOTICE.txt",
     "Original AI-assisted effects and environmental loops by TerraForest contributors. The listening library includes dry first-person axe cuts and the approved tree fall."),
    ("nox_audio", "NOX Essentials sound recordings", "CC0 1.0", "addons/audio_runtime/packs/nox/NOTICE.txt",
     "Selected footsteps, forest ambience and a small-fire loop by Nox_Sound_Design. The retained notice records the source, CC0 evidence, archive identity and runtime conversions."),
    ("px9_sound_trial", "Happy Soul pistol sound trial", "CC0 1.0", "addons/audio_runtime/packs/happysoul_px9_trial/SOURCE_NOTES.txt",
     "User-selected shot 2 and reload 7 from the supplied Fire Weapons Sound Effects pack. Original recordings remain selectable; archive identity and distributor license evidence are retained."),
    ("px9", "PX9 Eclipse handgun and paired motion", "CC0 1.0", "addons/characters/runtime/px9/SOURCE_NOTES.txt",
     "User-supplied revision 8, made with ChatGPT Pro Astra. Runtime art, hand-skin variant, paired motion and inherited CC0 adapters retain package provenance; host integration is 0BSD."),
    ("ranger", "Original Ranger assault rifle", "CC0 1.0 assets / 0BSD code", "addons/characters/runtime/assets/Ranger.LICENSE.txt",
     "Original rifle body, moving magazine, icons and editable geometry are dedicated under CC0. Existing character rig and reused animations retain their separate provenance."),
    ("combat", "Original combat effects and barrel", "0BSD code / CC0 1.0 assets", "addons/player_runtime/COMBAT_PROVENANCE.txt",
     "Original procedural barrel, combat icons and synthesized sound are dedicated under CC0. Existing character and carbine assets retain their separate provenance."),
    ("project", "TerraForest project code", "0BSD", "LICENSE.txt",
     "Use, copy, modify and distribute the project code, including commercially, under Zero-Clause BSD. Separately identified components retain their own terms."),
    ("building_expansion", "Original building expansion materials E2", "CC0 1.0", "addons/structures/textures/expansion_v2/ASSET_LICENSE.md",
     "Eight original image-generated materials contributed under CC0. The source manifest retains prompts, source hashes and technical preparation; existing material sets retain their own terms."),
    ("spruce", "Spruce tree assets", "CC0 1.0", "addons/vegetation/ASSET_LICENSE.md",
     "The supplied spruce model, extracted images and derived bakes retain the source's stated CC0 dedication."),
    ("characters", "Character assets", "CC0 1.0 / inherited provenance", "addons/characters/LICENSE.txt",
     "Original character work is dedicated under CC0. The retained notice explains the inherited character source and the scope of that dedication."),
    ("woven_clothes", "Original woven woodland clothing", "CC0 1.0", "addons/characters/wearables/woven/ASSET_LICENSE.md",
     "Three original parametric garments, weave materials and clothing icon/drop derivatives. Portable garment exports contain no inherited character body or rig."),
    ("trail_clothes", "Original trail clothing", "CC0 1.0", "addons/characters/wearables/trail/ASSET_LICENSE.md",
     "Original broad-brimmed hat, belted jerkin and tall boots, with editable parametric source and matching item derivatives. Character body and rig are not included in portable garment exports."),
    ("woodland", "Original woodland sample", "0BSD", "LICENSE.txt",
     "Original woodland stones, plants, grass and procedural textures are identified as 0BSD in the woodland sample's authoring notes."),
    ("vehicle", "Vehicle model and demo", "0BSD", "addons/tf_ranger/LICENSE.txt",
     "The supplied vehicle model and demo code were declared the author's own 0BSD work. Native bindings retain their separate MIT notice."),
    ("bg5", "BG5 door and furniture assets", "CC0 1.0", "addons/structures/prefabs/BG5_LICENSE.md",
     "User-supplied door, chest, chair, table and bookshelf masters and runtime derivatives, with explicit contributor CC0 authorization and retained source provenance."),
    ("terrain_textures", "Inherited terrain textures", "CC0 1.0 (scoped)", "addons/volumetric_terrain/terrain_textures/THIRD_PARTY_TEXTURES.md",
     "Sand retains the upstream Poly Haven CC0 grant. BoQsc applies CC0 to any rights they hold in the three identified ChatGPT-assisted textures."),
    ("godot_logo", "Godot logo and boot artwork", "CC BY 4.0", "assets/branding/GODOT_LOGO_LICENSE.txt",
     "Godot logo by Andrea Calabró. The original artwork is centered at native size; TerraForest adds its own footer. Attribution and the license link follow."),
    ("godot_cpp", "godot-cpp native bindings", "MIT", "addons/world_runtime/GODOT_CPP_LICENSE.md",
     "The Godot C++ bindings used by the native addons retain this MIT notice."),
    ("godot_abi", "Godot GDExtension interface", "MIT", "addons/volumetric_terrain/native/GODOT_INTERFACE_LICENSE.txt",
     "The Godot GDExtension C ABI declarations retain the engine contributors' MIT notice."),
    ("meshoptimizer", "meshoptimizer", "MIT", "addons/structures/MESHOPTIMIZER_LICENSE.txt",
     "Mesh optimization by Arseny Kapoulkine. The structures addon retains the following MIT notice."),
]



def discovered_notices():
    """New data-only object packs bring their own adjacent notice; no host list edit."""
    entries = list(NOTICES)
    known = {row[3] for row in entries}
    for manifest in sorted((ROOT / "addons/structures/packs").glob("*/pack.json")):
        data = json.loads(manifest.read_text(encoding="utf-8-sig"))
        source = (manifest.parent / "ASSET_LICENSE.md").relative_to(ROOT).as_posix()
        if source not in known:
            entries.append((data["id"], data["name"] + " object pack", "CC0 1.0 assets / 0BSD code", source,
                            "Original object pack with editable authoring sources; see the retained notice for its scope and inputs."))
    entries.append(("homestead_manor", "Homestead Manor courtyard mansion", "CC0 1.0 arrangement / 0BSD code",
                    "addons/structures/mansion/ASSET_LICENSE.md", "Original furnished two-storey courtyard design; inherited models and materials retain their separate notices."))
    entries.append(("grand_buildings", "Foundry Court, Saint Brigid and Needle Street", "CC0 1.0 arrangements / 0BSD code",
                    "addons/structures/grand_buildings/ASSET_LICENSE.md", "Original apartment block, cathedral with crypts, and residential tower; inherited furnishings and building materials retain separate notices."))
    return entries


def bundle():
    return {"schema": 1, "notices": [
        dict(id=key, title=title, license=license_name, source=source,
             summary=summary, text=(ROOT / source).read_text(encoding="utf-8").strip())
        for key, title, license_name, source, summary in discovered_notices()
    ]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail if the offline bundle is stale")
    args = parser.parse_args()
    content = json.dumps(bundle(), ensure_ascii=False, indent=2) + "\n"
    if args.check:
        if not OUTPUT.is_file() or OUTPUT.read_text(encoding="utf-8") != content:
            parser.exit(1, "Credit notices are stale; run tools/build_credit_notices.py\n")
        print(f"PASS: all {len(discovered_notices())} offline notices match their retained source files")
    else:
        OUTPUT.parent.mkdir(parents=True, exist_ok=True)
        OUTPUT.write_text(content, encoding="utf-8")
        print(f"Created {OUTPUT}")


if __name__ == "__main__":
    main()
