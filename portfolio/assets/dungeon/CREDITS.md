# Dungeon art credits

Everything in `sprites/`, `props/`, `relics/` and `env/` was rendered in Blender from
the sources below with the scripts in `tools/`. Only the rendered pictures
are kept here, not the source models.

## Characters and animation (`sprites/`)

Characters and motion capture from [Mixamo](https://www.mixamo.com) by
Adobe, used under the Mixamo terms, which allow them in games and other
projects royalty-free. The raw Mixamo files are not redistributed.

| Sheet | Mixamo character |
| --- | --- |
| vanguard | Paladin W/Prop J Nordstrom |
| arcanist | Ganfaul M Aure |
| shadow | Nightshade J Friedrich (blades added in Blender) |
| ghoul | Skeletonzombie T Avelange |
| warlock | Vampire A Lusth |
| brute | Mutant |
| warlord | Warrok W Kurniawan |
| maw | Maw J Laygo |
| demon | Demon T Wiezzorek |
| heraklios | Heraklios By A. Dizon |
| parasite | Parasite L Starkie |
| warzombie | Warzombie F Pedroso |
| goblin | Goblin D Shareyko |
| archivist | Dreyar by M. Aure |

## Props (`props/`)

From [Poly Haven](https://polyhaven.com), released under CC0:
Treasure Chest (Rico Cilliers), Wine Barrel 01 and Wooden Crate 01
(James Ray Cock), Wooden Candlestick (Josh Dean), Rock Moss Set 01
(Kless Gyzen). The pillar, brazier and training dummy were modelled in
Blender for this project, as were the gate spikes and the portal arch; the
pillar wears Poly Haven's Large Sandstone Blocks, the spikes its Metal Plate
and the arch its Castle Wall Slates (Rob Tuytel).

The realm furniture (columns, the server monolith, spruces, inukshuk, stele,
urns, books, jars, embers and the portal gate) was modelled and rendered for
this project with three.js, by `tools/realm_props/`. Its stone wears the same
textures as the floors.

## Effects (`vfx/`)

Sword streaks, rings, runes, flames, blood and soot, made from noise for
this project by `tools/make_vfx.py`.

## Relics (`relics/`)

The item each realm drops, from [Poly Haven](https://polyhaven.com),
released under CC0: Brass Diya Lantern (Bhargav Kubal), Book Encyclopedia
Set 01 (John Malcolm), Seadog's Compass (Benny Weimer) and Brass
Candleholders (Tina).

## Stone (`env/`)

Scanned materials from [Poly Haven](https://polyhaven.com), released under
CC0, lit and baked in Blender: Monastery Stone Floor (Amal Kumar),
Patterned Slate Tiles and Rustic Stone Wall (Dimitrios Savva), Large
Sandstone Blocks, Large Sandstone Blocks 01, Castle Wall Slates, Rocks
Ground 02 and Rock Ground (Rob Tuytel), Stone Tiles 02 and Old Stone Wall
(Charlotte Baglioni).

The relief maps beside each texture (`*_h.webp`) are derived from it by
`tools/make_heights.py`; `vfx/noise.webp` comes from `tools/make_noise.py`.
