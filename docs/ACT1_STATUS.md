# Act 1: status (template for Acts 2 to 5)

Done
- 14 rooms rebuilt from the original screens in the Lucasfilm style (organic / artificial / worn artificial), docs/ART_PRINCIPLES.md
- Room map, puzzles, timers and deaths on the original layout (docs/ACT1_PLAN.md); full-route test = exactly 145 points
- Pictures stay as the originals (no state variants: patching erased objects looked wrong; the ladder at the tube entrance is painted in code)
- Cutscene (takeoff, blast, escape) from the original frames; the ship's computer in the original screen layout (flight screen, weapons screen)
- Roger: original outfit, side / front / back, pick-up gesture; rats' eyes and the conveyor belt animated
- Sound (synthesised): points, pickup, click, lift, takeoff, blast, death jingle, squeak, steal
- Painted death pictures (6), PDFs: act1_walkthrough.pdf, room_gallery.pdf

Open (in the order planned)
1. Playtest corrections (hotspots, timers) once the owner has played it
2. Roger climbing, falling, talking; animated deaths; the shredder and the rat in motion (needs the owner's samples, items 3 and 4)
3. Text pass for tone over every Act 1 line (descriptions, deaths, dialogue)
4. Music loops; sound taste to be confirmed (period beeps vs richer)
5. The guesses listed in ACT1_PLAN.md (rail connections, one-view claw)

How to repeat for the next act: copy build_act1.py (zones), make_act1_rooms.py (rooms and hotspots), act1.gd (puzzles), extend selftest with a full-route test, build the original | redo | classification overview, then the walkthrough PDF.

Roger removed from backgrounds with second screenshots (combine.py): 10 rooms done. Still open: lift tower (s016, the new screenshot has a different, darker look with Roger at the same spot, so a screenshot with Roger elsewhere is needed).

## Original game data (from the user's own copy; the data itself is NOT in the repository)
- tools/sci/sci_res.py unpacks RESOURCE.MAP/.00x (SCI0: LZW and Huffman), sci_pic.py renders the pictures (visual, priority, control),
  sci_view.py decodes the sprites, make_refs.py writes the reference screens for tools/paint/build_act1.py, make_walk.py exports
  the walk masks (control layer) and depth maps (priority layer) that the engine now uses (pathfinding, Roger behind objects).
- Act 1 backgrounds are rebuilt from the original pictures: no Roger, no patches (the screenshot merging is no longer needed).
- Room number = picture number = text resource number (2 crash site, 3 junk field, 4 lift tower, 5 tube entrance, 6 tube,
  7 robot head, 8 yard, 10 conveyor, 11 rail tower, 12 rail west, 13 rail window, 14 cockpit, 15 dark room).
- View 0 is Roger (side/front/back cycles); views 10, 11, 14, 15, 17 hold his action poses, deaths and the SPLAT.

## Tests
- `godot --headless --path . -- --selftest`: game logic (score 738 list, scoring, save/restore, deaths, world graph, the full Act 1 route).
- `godot --headless --path . -- --playtest`: Act 1 smoke test of walking: every entry, every hotspot approach point (reachable, Roger on the
  floor and not hidden behind scenery) and random floor walks, in all 13 rooms.
- `--route` / `--clips` / `--walkdemo` record videos (see the comments in tests/shot_*.gd).
