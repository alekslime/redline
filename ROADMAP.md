# Roadmap

## Next, in the order the user agreed on 2026-12-17 (one at a time)
- [x] Race start, laps and results
- [x] Grip that depends on the surface: grass, sand, wet road
- [x] Ghost car of the best lap, best times saved per car
- [x] Track details: start line, kerbs, stretched grass beside the kerbs, dark gaps between the floodlights at night
- [x] Effects: dust and grass when leaving the road, better tyre smoke
- [x] Computer opponents:
  1. Done: a racing line inside the white lines, with the room to either side (`tools/make_line.py`, check with `tools/check_line.gd`).
  2. Done: target speed for every point, from the bend, `corner_accel` and `brake_accel` of the car, and the rain.
  3. Done: `racing_driver.gd` drives clean laps in both cars, dry and wet.
  4. Done: a full grid from `Circuit.grid_slot()`, overtaking, not driving into each other, recovery when stuck.
  5. Done: positions in the HUD and results, number and strength of opponents in the menu. Frame time with ten cars, 1080p, Quadro M3000M: about 31 ms by day, 39 ms at night.
- [x] Frame rate: track tiles, shared wheels, lower resolution per quality level
- [x] Resolution as its own setting (60 to 100 %), separate from quality
- [x] Mixed races: same car, my class (race or road) or all cars
- [ ] Ultra takes 41 ms with ten cars: its soft shadows are the costly part
- [ ] Loading a mixed grid the first time takes up to 30 s (shaders); building them while the menu is open would hide it
- [ ] Measure `lap_seconds` again when a car's engine, grip or aero change
- [x] A second circuit: Suzuka (2001 layout), chosen on the race screen
- [x] Sector times in the lap panel
- [x] Best sectors kept on disk with the best lap
- [x] Suzuka in the rain: the Porsche and the Challenger driven by the computer run wide out of the chicane before the last corner (on the grass, then back). Fixed for all cars: braking planned with the slope and less grip in the wet (2026-12-23)
- [x] Split screen for two players, gamepads (2026-12-18)
- [x] Online play: host or join by address (2026-12-18)
- [ ] Online: soft contact between cars, computer opponents, joining over the internet without opening a port
- [x] Lap times of every car per circuit and weather (`lap_targets.gd`)
- [x] A livery for every car, car selection on a stage, snow (2026-12-18)
- [ ] Snow: roofs, walls and parked things stay bare

Both cars keep their speed and brakes as they are (user, 2026-12-17).

## The big list (user, 2026-12-18: all of it, in this order)
- [x] 1. Car look: glowing brake discs, wheel blur, visible body roll and dive
- [x] 2. Trackside: marshal posts, braking boards, grass, people in the stands
- [x] 3. Championship over both circuits with points; time trial medals per car and circuit
- [ ] 4. Race depth: qualifying, penalties for cutting, tyre wear and pit stops (optional, as wear changes the feel)
- [ ] 5. Replays from trackside cameras
- [ ] 6. Online: soft contact, computer opponents, joining without opening a port
- [ ] 7. Smaller: controller vibration, changing weather, a third circuit (needs a model)

Not planned: car damage, open world.

## Visual work
In the user's priority order. One step at a time, each judged by eye.

- [x] **0. Art direction**: all three, as time-of-day presets. Midday is the default
- [x] **1. Lighting and atmosphere**: sky, sun, shadows, ambient light, fog; time-of-day presets as exported values
- [ ] **2. Post-processing, subtle** (built with motion blur, waiting to be judged): tonemapping, gentle bloom, SSAO, soft grading, light FOV push with speed
- [ ] **3. Car look** (built, waiting to be judged): clearcoat paint, reflections, headlights, tail lights, brake glow, wheel spin, suspension, body roll, paint choice
- [ ] **4. Track look** (surfaces, kerbs, start line and floodlights done; left: trackside): road and kerb materials, tidy trackside, grass and sand clearly different from asphalt
- [ ] **5. Effects, restrained** (rain done; left: dust off the grass, better smoke): tyre smoke, dust off the grass, optional rain and weather presets
- [ ] **6. HUD and menus** (menus, garage and HUD built, waiting to be judged; flat speedometer 2026-12-18; countdown and results too): minimal transitions, car select with rotating preview, start countdown, finish screen
- [ ] **7. Cameras** (seven views, look back and photo mode built, waiting to be judged): smoother chase, bonnet camera, photo mode without HUD

The graphics quality setting (low, medium, high, ultra) started with step 1 (shadows) and grows with each step.

## Seen in the first screenshots
- Step 4: grass is stretched beside some kerbs; the start line floats as a bright box.

## Support work, only when a visual step needs it or the user asks
- [x] Exhaust sound: real pops, pops on shifts, longer loops, shifts per gearbox, cockpit sound (2026-12-18)
- [ ] Sound: recordings with steady revs would make better low-rev loops than a quick rev-up
- [x] Racing line: 5.79 km now, against the real 5.89 km, and every point is on the asphalt or kerbs (`check_line.gd`, 2026-12-23)
- [x] Lap limit: races of 1, 3, 5 or 10 laps
- [x] An engine of its own for every car (2026-12-19)
- [x] Six more vehicles: Aventador, derby car, MX-5, and a lorry, a box van and a bus as a heavy class (2026-12-20)
- [x] The Scania bus model has the Sketchfab Standard licence: removed from the repository and its history (2026-12-23)
- [x] Git LFS for models, pictures, sounds and fonts (2026-12-23)
- [x] Qualifying, track limits, replays, gamepad vibration, checks before a commit (2026-12-23)
- [x] Online: soft contact between cars, and joining without opening a port by hand (UPnP; a virtual LAN when the router refuses) (2026-12-23)
- [x] Weather that changes during a race (2026-12-24)
- [x] Qualifying grid screen, track limits on the HUD, replay controls, exact replays, changing weather online, faster lap measuring, GitHub checks (2026-12-24)
- [ ] Tyre wear and pit stops (when the user says so)
- [ ] A third circuit
