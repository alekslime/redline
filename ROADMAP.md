# Roadmap

Visual work, in the user's priority order. One step at a time, each judged by eye.

- [ ] **0. Choose the art direction** (waiting for the user)
- [ ] **1. Lighting and atmosphere**: sky, sun, shadows, ambient light, fog; time-of-day presets as exported values
- [ ] **2. Post-processing, subtle**: tonemapping, gentle bloom, SSAO, soft grading, light FOV push with speed
- [ ] **3. Car look**: clearcoat paint, reflections, headlights, tail lights, brake glow, wheel spin, suspension, body roll, paint choice
- [ ] **4. Track look**: road and kerb materials, tidy trackside, grass and sand clearly different from asphalt
- [ ] **5. Effects, restrained**: tyre smoke, dust off the grass, optional rain and weather presets
- [ ] **6. HUD and menus**: minimal transitions, car select with rotating preview, start countdown, finish screen
- [ ] **7. Cameras**: smoother chase, bonnet camera, photo mode without HUD

The graphics quality setting (low, medium, high, ultra) starts with step 1 and grows with each step.

## Seen in the first screenshots
- Step 1: flat grey light, no tonemapping, an empty sky, and hard-edged shadows.
- Step 2: exhaust pops bloom into two large white blobs.
- Step 3: paint is black and reads as matte; mirrors and headlights are dead.
- Step 4: asphalt is purple-grey and smeared along the road (needs anisotropic filtering and fine detail);
  grass is stretched beside some kerbs; the start line floats as a bright box.
- Step 6: the HUD shows through the main menu; speed, gear and rpm are shown twice (top bar and gauge);
  "wheels" and "g side" are debug readouts; text sits unbacked on bright scenery; the menu hint wraps badly.

## Support work, only when a visual step needs it or the user asks
- [ ] Grass and sand grip
- [ ] Racing line: measures 6.45 km (the brief said 6.9) against the real 5.9 km, and it runs off the road in places (points 420 and 800)
- [ ] Lap limit
- [ ] AI opponents
- [ ] Git LFS for *.glb (needs git-lfs installed, see CHANGELOG)
