# Farm Tycoon art pipeline

Status: **phase 1 delivered** (2.5D cartoon vector pass, see bottom). The AI sprite
kit route is on hold until an image model is usable (the OpenCode image models need
API balance; the Go plan currently exposes no image model). Alternative: licensed /
CC0 isometric farm asset pack through the same swap layer.

Goal: bring the farm prototype close to the look of casual mobile farm ads
(3/4 isometric, lush, warm light, soft baked shadows, chunky readable characters,
UI embedded in the world) while keeping the deterministic in-world layout and the
existing game logic.

## Route

Hybrid replacement, no layout rewrite:

1. **Style bible**: one generated reference scene fixes palette, lighting,
   camera angle and rendering style. Every asset prompt references it.
2. **Sprite kit** (AI-generated, chroma-keyed to RGBA PNG): one texture per object
   on the existing world coordinates so gameplay alignment and hit zones do not
   change.
3. **In-engine swap, asset by asset** behind `farm_art.gd` (a texture loader with
   `use_art` flag): vector view stays as fallback until the sprite version looks
   better in previews.
4. **Procedural juice stays** (idle bob, lay hop, pad pulse, egg arc, customer
   walk): the sprites are single frames animated with tweens/scales, like the
   current vector nodes.
5. Pads and price labels stay vector at first (they already read well), restyled
   later if needed.

Fallback if AI consistency is not good enough: free/paid isometric 2D farm packs
(CC0 or licensed) using the same `farm_art.gd` swap layer.

## Pipeline for each asset

- Generate at 1K/2K, square, object centered, on a flat chroma background
  (`#00FF00`), no ground shadow drawn in the sprite (shadows are drawn in-engine
  as soft ellipses so they sit on any ground).
- Cut out with PIL: colour-distance chroma key + despill + flood-fill cleanup,
  crop to content with 8 px padding, save as RGBA PNG into
  `games/farm/assets/<name>.png`.
- Record the tight content rect and anchor (feet / bottom-center) so layout code
  places sprites by feet.
- Keep a contact sheet of all cutouts (`tools/build_art_contact_sheet.py`) to
  check style consistency at a glance.

## Asset list (first slice marked *)

| Asset | Size target | Notes |
|---|---:|---|
| `chicken`* | 100 px | white hen, 3/4 front-right, single frame |
| `farmer`* | 130 px | straw hat, overalls, back/3-4 view, for player + worker recolours |
| `barn`* | 360x330 | main barn with open door, no wings |
| `barn_wing`* | 170x230 | annexe for coop level 1/2 (drawn at next wing spot) |
| `stall` | 320x260 | striped awning market stall with counter and crates |
| `trough` | 220x140 | wooden feed bin with grain heap |
| `nest` | 120x74 | straw nest socket |
| `egg` | 48 px | glossy white egg |
| `wheat_ripe` | 120 px | golden wheat cluster |
| `wheat_grow` | 100 px | green sprouts |
| `tree` | 150 px | apple tree decor |
| `fence` | 100 px tile | white fence segment |
| `customer_a/b/c` | 100 px | three villager variants for the queue |
| `seller` | 110 px | vendor bust behind the counter |
| `pad` | 150x90 | blue purchase pad base (arrow/label stay vector) |

## Ground and decor

- Grass: generated tileable grass texture (or improved procedural gradient +
  tufts + patches) with soft vignette.
- Dirt path: wider, soft-edged path connecting barn, trough, field, stall.
- Decor sprites (trees, fence, flowers, hay bales, crates) placed behind gameplay
  layers to add density without touching hit zones.

## Phase 1 delivered (2.5D vector pass)

All still drawn in-engine (no external assets), gameplay coordinates and tests
unchanged:

- Playfield: layered painted lawn (light/shade patches), 16 grass tufts, wildflowers,
  wide soft dirt path with lighter centre and pebbles, white back fence, apple tree,
  hay bale, bushes.
- Barn: extruded 3/4 volume (front gable wall, shaded side wall, receding roof slabs
  with ridge highlight, white gable trim and corner boards, open door with hay and an
  egg inside); coop wings rebuilt as extruded gables with roof bands and lit window.
- Trough: wooden bin with legs, plank shading, open rim and grain heap scaled by feed.
- Nests: layered straw ring, deep hollow, rim strands.
- Field: textured soil plots, outlined two-tone wheat stalks with leaves and grain
  heads (ripe) / outlined sprouts scaled by regrowth (growing).
- Market stall: scalloped striped awning with gloss, eggs visible in counter crates,
  thick counter with top surface, vendor bust (apron, hair, smiling face) behind the
  counter when hired.
- Purchase pads: thicker 3D slab with darker base edge, bright/dim blue states, halo
  and arrow.
- Customers: bigger (0.95 scale) with a white speech-bubble demand card (egg icon)
  above the head while waiting; the egg appears in their hands once served.
- Characters: player 114 px, helpers 96 px (green farmhand, orange collector),
  chickens 90 px.

Next candidates (phase 2): richer characters (shaded hats/clothes, carry props),
pad icons, HUD restyle, then replace vector views with AI sprite kit or an isometric
asset pack if/when available.
