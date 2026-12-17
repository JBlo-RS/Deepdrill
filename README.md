# Deepdrill

An incremental mining game for Android, made with Godot 4.8.

The ground under the colony of Haldane's Reach is going cold. You are BIT, an old mining drill, and you have to reach the planet's heart to wake it up. Steer the drill over rocks to break them before your battery runs out. Spend what you mine on upgrades, then dig deeper.

## What's in the game

- **17 cave layers in two acts.** Act I: The Crust, Rustveins, Crystal Grotto, Magma Vents, Frozen Aquifer, Fungal Hollows, Sunken Ruins and The Heart. Act II: Starfall Caverns, Clockwork Depths, Void Garden, Storm Sea, Bone Halls, Prism Spire, Gravity Well and The First Forge. Then the endless Abyss.
- **Rock mechanics**: armoured ice and cogs, exploding magma and pulsars, puffballs and blossoms that burst, healing statues and skulls, drifting comets, springs, eels and gravity orbs, void pods that jump away, thorns that drain the battery, battery cells, power-up capsules and golden Jackpot rocks.
- **17 bosses**, each with its own fight: plates to break, teleporting, blast rings to dodge, healing, spore shields, a rotating shield, armour that only opens now and then, thorn and bone summoners, a sea serpent that calls lightning, a mirror that reflects your drill, a black hole that pulls you in, a boss that comes back to life, and the three-phase First Kindler. Abyss bosses roll two mechanics from the whole game.
- **A 94-node upgrade tree** with damage, economy, battery and drone branches, plus 18 modules, 16 masteries and 16 permanent Reactor upgrades.
- **Abilities**: Seismic Charge, Overdrive and Ion Storm.
- **10 power-ups**: Overclock, Mega Bit, Gold Rush, Time Warp, Shockwave, Swarm, Nova, Thunderhead, Prismatic and Black Hole.
- **The Workshop**: 96 upgrades, six for every resource, that never max out. Most double their effect every 25 levels.
- **Depth stars**: beat 1, 3, 6, 10 and 15 bosses in a single dig on a layer for up to 5 stars each (85 in all). Stars add permanent damage and resources, and Act II layers need stars to open. Every boss you beat in a dig makes the next one tougher, and repeat bosses become Enraged with extra mechanics.
- **The Vault**: 33 artifacts in four rarities that bosses drop, each upgradable to 5 stars; rotating contracts from Ada; and a Rig Level that rises forever as you break rocks.
- **Old resources stay useful**: every resource has an infinite Mastery upgrade, the Refinery turns old resources into new ones, modules cost a mix of resources and level up forever, and every resource counts toward prestige.
- **The Reactor (prestige)**: reforge the rig for Echoes and spend them on permanent upgrades.
- **Battery balance**: drain speeds up the longer a dig lasts, cells give less each time and are capped per dig, and you can end a dig early from the pause menu.
- **Story**: 22 chapters told by Foreman Ada and BIT, replayable from the Journal.
- **48 feats**, an Auto-Miner for offline earnings, procedural sound and music.

## Project layout

| Path | What it is |
|---|---|
| `scripts/data.gd` | All content: resources, layers, rocks, bosses, upgrades, modules, story, feats |
| `scripts/game.gd` | Save data, economy, stats and prestige (autoload `Game`) |
| `scripts/dig.gd` | The dig itself: rocks, drill, bosses, effects, HUD |
| `scripts/hub.gd` | The base screen: tree, forge, reactor, journal, settings |
| `scripts/tree_view.gd` | The pannable upgrade tree |
| `scripts/sfx.gd` | Procedural sound effects and music (autoload `Sfx`) |
| `tests/smoke.tscn` | Automated test that plays every layer and menu |
| `tests/shots.tscn` | Renders screenshots of key screens into `build/shots/` |
| `tools/bake.tscn` | Renders the 3D rocks, bosses, gems and drill into the sprites in `art/` |
| `scripts/icons_data.gd` | Line icons (Lucide, ISC licence) drawn as SVG at runtime |
| `assets/fonts/` | Outfit and Unbounded (SIL Open Font Licence), licences in `assets/licenses/` |

## Art

Rocks, bosses, resource gems and the drill are real 3D models: procedural low-poly meshes with custom shaders, lit and rendered once into transparent PNGs by `tools/bake.tscn`. Rendering them ahead of time keeps the game fast on phones. To change a model, edit `tools/bake.gd` and bake again (it needs a GPU, so don't use `--headless`):

```
godot --rendering-method forward_plus --path . res://tools/bake.tscn
```

Add `-- only=rocks/magma` to bake only the images whose path starts with that text. A contact sheet of every image is written to `build/art_sheet.png`.

## Building

Every push to `main` builds a debug APK with GitHub Actions. Download it from the run's **Artifacts** section on the Actions tab.

The workflow makes a new signing key on each run unless you add one. Android refuses to update an app signed with a different key, so to install new builds over old ones without losing your save, add a repository secret named `DEBUG_KEYSTORE_BASE64` that holds a base64-encoded keystore (store and key password `android`, alias `androiddebugkey`).

To build locally, open the project in Godot 4.8, install the Android export templates, set the Android SDK and Java paths in Editor Settings, and use **Project > Export**.

To run the tests:

```
godot --headless --path . res://tests/smoke.tscn
```

## Before publishing on Google Play

- Google Play needs an Android App Bundle (`.aab`), not an APK. Enable **Use Gradle Build** in the Android export preset and set the export format to AAB.
- Create a release keystore and keep it safe. You can never change it after the first upload.
- The package name is `com.jblo.deepdrill`. Change it in `export_presets.cfg` before your first upload if you want a different one.
- You'll also need a store listing: screenshots, a feature graphic, a description and a privacy policy. The game collects no data.
