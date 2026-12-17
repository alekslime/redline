# Roadmap

Visual work, in the user's priority order. One step at a time, each judged by eye.

- [x] **0. Art direction**: all three, as time-of-day presets. Midday is the default
- [x] **1. Lighting and atmosphere**: sky, sun, shadows, ambient light, fog; time-of-day presets as exported values
- [ ] **2. Post-processing, subtle** (built with motion blur, waiting to be judged): tonemapping, gentle bloom, SSAO, soft grading, light FOV push with speed
- [ ] **3. Car look** (paint, colours and lights done; left: brake discs, body roll, wheel blur): clearcoat paint, reflections, headlights, tail lights, brake glow, wheel spin, suspension, body roll, paint choice
- [ ] **4. Track look** (road, grass and sand surfaces done; left: kerbs, trackside, start line): road and kerb materials, tidy trackside, grass and sand clearly different from asphalt
- [ ] **5. Effects, restrained** (rain done; left: dust off the grass, better smoke): tyre smoke, dust off the grass, optional rain and weather presets
- [ ] **6. HUD and menus** (menus, garage and HUD built, waiting to be judged; left: countdown, finish screen): minimal transitions, car select with rotating preview, start countdown, finish screen
- [ ] **7. Cameras** (seven views and look back built, waiting to be judged; left: photo mode): smoother chase, bonnet camera, photo mode without HUD

The graphics quality setting (low, medium, high, ultra) started with step 1 (shadows) and grows with each step.

## Seen in the first screenshots
- Step 2: exhaust pops bloom into two large white blobs.
- Step 4: grass is stretched beside some kerbs; the start line floats as a bright box.

## Support work, only when a visual step needs it or the user asks
- [ ] Grass and sand grip
- [ ] Racing line: measures 6.45 km (the brief said 6.9) against the real 5.9 km, and it runs off the road in places (points 420 and 800)
- [ ] Lap limit
- [ ] AI opponents
- [ ] Maserati: higher top speed (`air_damping`) and stronger brakes (93 m from 100 km/h), if the user wants them
- [ ] Zafira: an engine recording of its own
- [ ] Git LFS for *.glb (needs git-lfs installed, see CHANGELOG)
