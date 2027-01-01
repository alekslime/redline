# Roadmap

## In progress (2027-01-01): written, not finished
- [ ] Opponents pass twice as often in equal cars now (5 clean passes in 90 seconds at Monza), measured with the computer driving all ten: race against them yourself. Not measured in rain and snow
- [ ] Driving school: every way through it is checked by `tools/check_school.gd`, with the computer driving and a made-up gamepad. Not yet: a person driving, a real gamepad
- [ ] Racing line: seen in red in the dry, in rain at night and in snow. From behind, the car hides most of it while it is on the line. Not yet: yellow, Spa's hills; it is not made for player two
- [ ] Look at the new menu camera shot, and change the circuit with a gamepad plugged in (the `rumble.gd` fix)
- [ ] Linux: all of it runs; frame rates not measured yet (the computer was busy). Online only between two games on one computer, not over a real network

## Next (agreed with the user on 2026-12-29; each part starts when the user says so)
- [ ] **Online leaderboard: set up its server** (needs an account at Cloudflare; the steps are in `server/leaderboard/README.md`). The game's side is done
- [ ] **Help for new players**: an introduction to driving, and a line on the road that shows where to brake (the racing line and the target speeds for it exist already)
- [ ] **Closer racing**: closer fights with the opponents (the slipstream is done)

## Later, not decided yet
- [ ] A build people can download: there is no export setup, the models alone take 2.2 GB on disk, and it has to leave out `audio/music` (`audio/free_music` may go with it)
- [ ] Trying it with people who don't know it, and on weak laptops
- [ ] Steering wheels: setup and force feedback
- [ ] Tyre wear and pit stops (when the user says so, as wear changes the feel)
- [ ] Computer opponents in online races

## Known gaps
- [ ] Ultra took 41 ms a frame with ten cars (Quadro M3000M, 1080p): its soft shadows are the costly part. Not measured again since
- [ ] Loading a mixed grid the first time took up to 30 s. Cars are now prepared while the menus are open; not measured again since
- [ ] Measure `lap_seconds` again when a car's engine, grip or aero change
- [ ] Snow: roofs, walls and parked things stay bare

Not planned: open world.

## Done
**Racing**
- [x] Race start, laps, sectors and results; races of 1, 3, 5 or 10 laps
- [x] Computer opponents on a racing line of their own, with overtaking and recovery, on three levels; same car, my class or all cars
- [x] Slipstream, for you and the opponents (2026-12-30)
- [x] Career: a short championship for every class of car and an open one, with titles to win and every car free from the start (2026-12-30)
- [x] Leaderboard screen, the server for it, and your laps on this computer (2026-12-29)
- [x] Championship with points, time trial medals for every car, circuit and weather, ghost of the best lap
- [x] Qualifying with a grid screen, track limits with penalties
- [x] Replays with pause, rewind and slow motion
- [x] Split screen, with a car, colours, aids and camera for player two (2026-12-25)
- [x] Online: host or join by address, soft contact between cars, the router's port opened by itself (UPnP), changing weather

**Cars and driving**
- [x] 45 cars, each with its own engine sound, colours and livery
- [x] Grip that depends on the surface and the weather; traction limited by grip and weight (2026-12-25)
- [x] Crashes that spin, roll and tumble, and damage that dents the cars and slows them (2026-12-25)
- [x] Gamepads, with vibration in four strengths
- [x] Cars stay on the ground and inside the circuit (2026-12-28)

**Circuits and weather**
- [x] Six circuits: Silverstone, Suzuka, Spa-Francorchamps, Monza, the Nürburgring GP circuit and Redline Park
- [x] Midday, golden hour and night, each clear, overcast, in rain or in snow; weather that changes during a race
- [x] Trackside: marshal posts, braking boards, grass, people in the stands

**Look and sound**
- [x] Lighting for every time of day, motion blur, car paint, lamps, brake glow, smoke, dust, rain and skid marks
- [x] Seven cameras, photo mode
- [x] New menus and HUD, the dark garage studio, the logo and the icon (2026-12-25)
- [x] Sounds beside the engines: tyres, wind, kerbs, crashes, crowd, weather, menus
- [x] Music in the menus and races, with a credit for every song (2026-12-29)

**Speed and upkeep**
- [x] Graphics quality in four levels, and a resolution that follows what the graphics card can do (2026-12-28)
- [x] Much less graphics memory: compressed textures, and only the cars that are needed stay loaded (2026-12-28)
- [x] Git LFS, checks before a commit (`tools/check.sh`) and on GitHub
- [x] The Scania bus model has the Sketchfab Standard licence: removed from the repository and its history (2026-12-23)
