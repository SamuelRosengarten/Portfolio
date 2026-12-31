# Pixel art

Every sprite, tile and icon in the game is drawn by these scripts and written
to `assets/pixel/`. Nothing is hand-edited afterwards, so change the script and
run it again. Needs Python with Pillow and NumPy.

| Script | Draws |
| --- | --- |
| `kit.py` | The shared palette and drawing tools. Not run on its own |
| `heroes.py` | The three heroes and the Archivist |
| `monsters.py` | The Shade, the wisp, the sentinel, the Hollow Archivist, the beetle |
| `dungeon.py` | Floors, walls, portals and furniture |
| `canada.py` | The race across Canada |
| `synapse.py` | The Synapse OS tower defence |
| `centuries.py` | The Shared Centuries platformer |
| `icons.py` | HUD icons |
| `relics.py` | Relics and the Archivist's portrait |
| `tables.py` | The colour tables each scene is graded with |

    python tools/pixel/dungeon.py              # write the atlas
    python tools/pixel/dungeon.py sheet.png    # only a sheet to look at

Each picture is saved with its surface under it (which way every pixel faces,
and how glossy or bright it is), worked out in `kit.relief`. That is what
`shaders/pixel_light.frag` lights; `shaders/pixel_lens.frag` then films the
result at the screen's size.
