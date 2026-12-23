# Where the sounds come from

Everything here may be used, changed and sold as part of the game. One notice has to stay with it: the engine-sim one below.

- Engines (V8, V6, 4 cylinder, straight six, diesel): made for this game by tools/sound/engine.py, a small physical model. No recordings of engines.
- V8 B, V8 C (the one in the game), V6 C and 4 cylinder C also pass through a short "pipe" sound (an impulse response) from engine-sim, github.com/ange-yaghi/engine-sim, files es/sound-library/new/mild_exhaust.wav and minimal_muffling_02.wav. MIT licence, notice at the bottom.
- Mud, water, wood, metal and chain: mixed by tools/sound/sounds.py from CC0 (public domain) recordings by rubberduck on opengameart.org, taken from the collection github.com/lavenderdotpet/CC0-Public-Domain-Sounds. Packs used: 25 CC0 mud SFX, 40 CC0 water / splash / slime SFX, 100 CC0 SFX #2, 100 CC0 metal and wood SFX, 75 CC0 breaking / falling / hit SFX, 80 CC0 RPG SFX.
- Tires: made in code. The rock rolling sound also has pieces of falling stones from the packs above. Gravel and grass also have pieces of footsteps on snow and grass from Impact Sounds by Kenney (www.kenney.nl), CC0, from the same collection.
- Wind, rain, birds, winch: made in code, some with pieces of the packs above.
- chime, click, fanfare, radio, shutter: made for this game.

To hear and choose between versions: data/sounds.json. To make them again: tools/sound/build.py (set CC0_DIR to a copy of that collection).

## engine-sim
Copyright 2022 AngeTheGreat (Ange Yaghi)

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
