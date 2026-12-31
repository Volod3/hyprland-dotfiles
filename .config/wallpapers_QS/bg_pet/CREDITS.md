# Pet characters: credits

The pet's frames are **not** stored in this repository. `tools/pet-build` renders them on your PC from the 3D models in `make/models/` (the installer runs it for you).

## Hatsune Miku
- Model: "hatsune miku" by **Project World** on Sketchfab, licensed **CC BY 4.0**, based on the Tda-style Miku. Textures are recompressed to WebP. In `make/miku.js` the materials are rebuilt as toon shading, the body is resized into chibi proportions, and closed eyes and mouths are added as overlays.
- Character: Hatsune Miku © Crypton Future Media, INC. www.piapro.net. Used as a non-commercial fan work under the Piapro Character License.
- Voice (`voices/miku/`): short clips cut from the video "Project Diva X Voice Clips - Miku" (YouTube, hyperr). The game is © SEGA and the voice is © Crypton Future Media.

## Mambo (Matikanetannhauser)
- Model: "Mambo 3d model" by **MichelezRose** on DeviantArt, licensed **CC BY-NC 3.0** (non-commercial; editing allowed). It was extracted from *Umamusume: Pretty Derby*. It was exported from Blender to GLB without its rigid bodies, and its materials were rebuilt.
- Character and voice: *Umamusume: Pretty Derby* © Cygames, Inc.
- Voice (`voices/mambo/`): short clips cut from the YouTube compilations "Just Mambo Noises" and 「マチカネタンホイザのえいえいむん詰め合わせ」.

These characters belong to their owners. They are included for personal, non-commercial use only, and this part of Voltix must not be sold. To remove them, delete `make/models/<name>`, `voices/<name>`, and the entry in `make/cast.json`.
