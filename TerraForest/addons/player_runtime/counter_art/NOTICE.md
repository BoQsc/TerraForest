# Trading post illustrations and print textures

Original TerraForest trader dialog study, 1 January 2027, created for the
project with OpenAI image generation and Codex. The project owner expressly
authorized the original illustrated sheet under CC0-1.0 in the design
conversation on 1 January 2027. The source is the transparent items.png
used in the approved “At the Counter” study. The generation prompt is below.
No outside image or font is needed.

* Source `authoring/trader_counter/items.png` SHA-256
  `5c1b042d778256143f984f1aee97d6ee51398f51846a589e5dc70d5f56cf20a0`
  is retained intact. The four service and wallet pictures and twelve goods
  are fitted to cells in `addons/player_runtime/counter_art/items.res`.
* `print.cjs` adapts the study's original Canvas drawing code, gradients,
  contours and symbols. The resulting paper, ink, brush marks and icons are
  in `addons/player_runtime/counter_art/print.res`. Both atlases are used
  only for the optional trader dialog. Other items fall back to their
  existing inventory icons. The inventory, hands, drops and world models
  keep their own bindings.
* To the extent possible under law, the project dedicates this original
  artwork and the two derived atlases to the public domain under
  [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/).
  The authoring code is 0BSD. Browser Canvas, Playwright and Godot are
  external development tools. No browser, web font or third-party code
  is included in the textures.

## Rebuild

From TerraForest run `py -3 -B authoring/trader_counter/bake.py` with
Playwright available to Node and a Chromium engine (or set PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH).
Review the two previews and the source and output pins in the asset catalog,
then run the normal asset publication and headless verification. The game
loads only registered native textures. It does no image processing at startup.

## Original sheet prompt

Produce a square transparent PNG GAME ART SPRITE SHEET of EXACTLY SIXTEEN separate beautifully hand-painted cutout objects arranged in a precise 4 column by 4 row invisible grid. Each evenly spaced object is individually fully visible, centered in its own identical square cell on a fully transparent background. Four centers horizontally and vertically at 12.5%, 37.5%, 62.5%, 87.5%. Leave 12 percent padding within EACH cell and genuine clear transparent gutters between sprites. No grid lines, no background, no base, no frames, no outlines around cells, no drop shadows and no words, letters, labels or numbers. Depict each named icon once, separate from the others.
Style: rich painterly narrative wilderness survival game inventory illustrations, rugged gouache with crisp dark inky contour lines, bold silhouettes, strong chunky color planes at small scale, scratchy highlights, golden upper left light, a little distressed, vintage outdoors printmaking. Sharp and substantial not cartoony. Pine greens, aged brass, weathered brown, cream, and pops of brick red. Three-quarter objects viewed slightly from above.
First row left to right: (1) an open honey-brown wooden trading crate overflowing with travel supplies, rolled green bedroll strapped on top and a red tin in front; (2) a tan folded paper trail map with a big red X and brass compass sitting atop a corner; (3) a vintage olive green rugged square four-wheel drive utility car with dusty wheels, facing left in three-quarter view; (4) a little pile of golden stamped trade coins with one coin propped on edge.
Second row left to right: (1) a prominent closed silver tin of baked beans with a bold vintage RED and cream label featuring a simple illustration of beans, no words; (2) a small crusty oval loaf of golden brown scored bread; (3) a handful of dried dark red berries in a little open burlap bag; (4) a ripe red apple with a single green leaf.
Third row left to right: (1) a blue green metal canteen with a gold band, black lid; (2) short bundle of three pieces of sawn firewood; (3) a coil of reddish copper wire; (4) a small pile of angular glossy black coal chunks with silver highlights.
Fourth row left to right: (1) a weathered dark brown leather survey journal with a red bookmark and leather strap; (2) a steel hatchet with a short wooden handle diagonally; (3) a cluster of flat light grey steel offcuts; (4) a little closed moss green canvas field guide book with a gold tree symbol on the cover.
All 16 equally important. Transparent between and around objects including all the way to the edges. No other objects, no typographic elements, no overt graphic design.
