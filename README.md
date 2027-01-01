<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="logo/redline_light.svg">
    <img src="logo/redline_dark.svg" alt="REDLINE" width="520">
  </picture>
</p>

<p align="center"><b>A racing game at Silverstone, Suzuka, Spa-Francorchamps, Monza and the Nürburgring, made with Godot.</b><br>
45 cars, six circuits, twelve kinds of time and weather, opponents, a championship, split screen and online.</p>

![Opel Astra V8 DTM at Suzuka in the rain](screenshots/cinematic/suzuka_rain_astra.jpg)

## What is in it
- **Six circuits**: Silverstone (2024 layout), Suzuka (2001 layout, with the bridge where the track crosses itself), Spa-Francorchamps (2022 layout, with Eau Rouge and the climb to Raidillon), Monza (2020 layout, with the road under the old banking), the Nürburgring GP circuit (2016 layout) and Redline Park, a hilly circuit of the game's own.
- **45 cars** in three classes, from DTM and GT3 cars, Ferraris, a Zonda and a Veyron to an electric Xiaomi, a 1930 Bentley, a Smart, a Twingo, a lorry and a city bus. Each has its own engine sound, colours and a race livery; the wrapped ones carry made-up firms, from GHL Express on the lorry to Pizza Pronto on the Golf.
- **Crashes** with weight: a hard hit spins the car, a car sliding sideways into gravel digs in and rolls over, and a big one tumbles until it lies still, then it is put back on its wheels.
- **Damage**: crashes dent and crumple the bodywork where the car was hit, bonnet, bumpers, lamps and all, and a damaged car loses power, pulls to one side and smokes until the race restarts. Off, looks only or full in the settings.
- **Traction**: the tyres can only put down as much as their grip and the weight on them allow. Without traction control too much throttle spins the driven wheels and slides the tail out, and you can spin the car.
- **Time and weather**: midday, golden hour and night, each clear, overcast, in rain or in snow. Wet and snowy roads have less grip, rain throws spray, and at night the floodlights and headlamps come on. In a race the weather can change: rain comes and the road gets wet, or it stops and the road dries.
- **For new players**: a driving school, a line on the road that shows where to brake, and a Beginner level.
- **Opponents** on four levels, in your car, your class or all cars, and a **slipstream** behind every car that you and they can use to pass.
- **Career**: a short championship for every class of car, where a place in the top three opens the next one. Every car is yours to drive from the start.
- **Leaderboard** of the best laps for every circuit, road and class: on this computer, and online once somebody [sets up its server](server/leaderboard/README.md).
- **Time trial** with medals for every car, track and weather, and a ghost of your best lap.
- **Qualifying** for your place on the grid, **track limits** with warnings and time penalties, and **replays** of every race from the cinematic camera, with pause, rewind and slow motion.
- **Split screen** for two on one computer, with keyboard or gamepads, top and bottom or side by side, each player with their own car, colour, aids, camera and vibration; and **online** races over the network.
- **Sound** beside the engines: tyres on asphalt, kerbs, grass, gravel and snow, wind, spray, turbos and gearboxes, recorded crashes, a crowd in the grandstands, rain, thunder, birds and crickets. A volume slider for each kind.
- **Music** in the menus and races, in a shuffled order, with the title and artist on the screen when a song begins. 14 free drum and bass songs come with the game, and it plays your own too: see [Music](#music).
- **Photo mode** in the pause menu, and **gamepad vibration** in four strengths: the engine, gear changes, the road, kerb stripes, gravel, sliding and locking tyres, ABS, landings, scrapes and crashes.
- Driver aids (traction control, ABS, stability control), manual or automatic gears, seven cameras including the cockpit and a **cinematic** one that films you like television: from beside the road, a crane, a helicopter, a car alongside.

## Pictures
| | | |
|---|---|---|
| ![Dodge Challenger, Silverstone, night and rain](screenshots/cinematic/silverstone_night_rain_challenger.jpg) | ![BMW M3 GTR through 130R](screenshots/cinematic/suzuka_130r_m3.jpg) | ![Maserati GT3, Silverstone](screenshots/cinematic/silverstone_gt3_low_front.jpg) |
| ![Porsches side by side into Suzuka's first corner](screenshots/cinematic/suzuka_battle.jpg) | ![BMW M3 GTR at golden hour](screenshots/cinematic/silverstone_golden_m3.jpg) | ![Maserati GT3, Suzuka at night](screenshots/cinematic/suzuka_night_maserati.jpg) |
| ![VW Golf GTI, a panning shot](screenshots/cinematic/silverstone_side_pan_golf.jpg) | ![Ford Raptor R, night and snow](screenshots/cinematic/suzuka_night_snow_raptor.jpg) | ![Range Rover Evoque, golden hour in the rain](screenshots/cinematic/suzuka_golden_rain_evoque.jpg) |
| ![The grid at night](screenshots/cinematic/silverstone_night_grid.jpg) | ![Mercedes C DTM at the chicane](screenshots/cinematic/suzuka_chicane_dtm.jpg) | ![Scania city bus at Silverstone](screenshots/cinematic/silverstone_bus.jpg) |
| ![Lamborghini Aventador at the hairpin](screenshots/cinematic/suzuka_hairpin_aventador.jpg) | ![From above](screenshots/cinematic/silverstone_above_c63.jpg) | ![The garage](screenshots/cinematic/garage_aventador.jpg) |
| ![Ferrari F40 into Eau Rouge](screenshots/cinematic/spa_eau_rouge_f40.jpg) | ![Bugatti Veyron through Raidillon](screenshots/cinematic/spa_raidillon_pan_veyron.jpg) | ![Mercedes-AMG GT3 in the rain at Spa](screenshots/cinematic/spa_rain_amg.jpg) |

More in [`screenshots/cinematic`](screenshots/cinematic). They are made in the game by `tools/cinematic.gd`.

### Long lens
From far away with a long lens, the way racing is filmed on television: the background is pulled close and the cars stack up.

| | | |
|---|---|---|
| ![The pack at the start, Silverstone](screenshots/telephoto/silverstone_race_pack.jpg) | ![Porsches into Suzuka's first corner, head on](screenshots/telephoto/suzuka_race_headon.jpg) | ![Ferrari F40 up Raidillon](screenshots/telephoto/spa_raidillon_headon_f40.jpg) |
| ![Dodge Challenger, the tail light](screenshots/telephoto/detail_taillight_challenger.jpg) | ![Ferrari F40, the front wheel at speed](screenshots/telephoto/detail_wheel_f40.jpg) | ![Dodge Challenger Demon, a panning shot](screenshots/telephoto/silverstone_side_pan_demon.jpg) |
| ![Mazda RX-7 VeilSide at night](screenshots/telephoto/suzuka_night_headon_rx7.jpg) | ![Mercedes-AMG GT3 in the rain at Spa](screenshots/telephoto/spa_rain_headon_amg.jpg) | ![Bugatti Veyron, the grille](screenshots/telephoto/detail_grille_veyron.jpg) |
| ![Ferrari Enzo, the headlight](screenshots/telephoto/detail_light_enzo.jpg) | ![Ferrari Enzo onto the Kemmel straight](screenshots/telephoto/spa_kemmel_follow_enzo.jpg) | ![Porsche 911 GT3 RS at golden hour](screenshots/telephoto/silverstone_golden_headon_porsche.jpg) |
| ![Mazda RX-7 VeilSide, a slow pan at night](screenshots/telephoto/silverstone_night_pan_rx7.jpg) | ![Bugatti Veyron from road level](screenshots/telephoto/silverstone_low_veyron.jpg) | ![The pack in the rain at Spa](screenshots/telephoto/spa_rain_pack.jpg) |
| ![Ferrari F40 from straight above, in the snow](screenshots/telephoto/spa_top_snow_f40.jpg) | ![A DAF truck up Raidillon](screenshots/telephoto/spa_raidillon_daf.jpg) | ![Lamborghini Aventador, golden hour in the rain](screenshots/telephoto/suzuka_golden_rain_aventador.jpg) |

<details>
<summary>Menus and the race screen</summary>

| | |
|---|---|
| ![Main menu](screenshots/menu_main.jpg) | ![Car selection](screenshots/menu_garage.jpg) |
| ![Career](screenshots/menu_championship.jpg) | ![Time and weather](screenshots/menu_weather.jpg) |
| ![Cockpit](screenshots/cockpit.jpg) | ![Cinematic camera](screenshots/trackside.jpg) |
| ![Golden hour](screenshots/golden_hour.jpg) | ![Snow at night](screenshots/snow_night.jpg) |

</details>

## Playing it
1. Install [Godot](https://godotengine.org/download) 4.8 (the standard version; .NET is not needed). The project is made with 4.8. An older Godot such as 4.7 runs it too, but rewrites hundreds of import files and stores some car textures differently: don't commit those changes.
   Clone with [Git LFS](https://git-lfs.com) installed (`git lfs install` once): models, pictures and sounds are stored with it.
2. Open Godot, choose **Import**, and pick `project.godot` in this folder.
3. Press **F5**, or the play button at the top right.

The first time Godot imports the models and pictures, which takes a few minutes. The game uses the Forward+ renderer and wants a graphics card that does Vulkan or Direct3D 12.

## Controls
All keys can be changed in Settings > Controls.

| Key | |
|---|---|
| W A S D or arrows | drive |
| Space | handbrake |
| Q / E | shift down / up (manual gearbox) |
| M | automatic / manual |
| 1 / 2 / 3 | traction control / ABS / stability control |
| C | next camera (chase, close, far, roof, bonnet, cockpit, cinematic) |
| B | look back (hold); in the cinematic camera: another shot |
| T / R | back to the track / flip the car |
| N | next song |
| F3 | test numbers |
| Esc | pause |

**Gamepad**: triggers for throttle and brake, left stick to steer, A for the handbrake, bumpers to shift, d-pad up / down for traction control / ABS.

**Split screen** (main menu): player one drives with W A S D, player two with the arrows, Enter for the handbrake and numpad 1 / 2 / 3 for their aids. With one gamepad player two has it, with two each player has one. Player two chooses their own car and colour (PLAYER TWO on the race screen opens the garage for them) and has their own aids, gearbox, camera and vibration in Settings > Driving, where the screen can also be shared top and bottom or side by side.

**Online** (main menu): one player hosts and gives the others the address shown in the lobby. It uses UDP port 24680. At home nothing needs setting up. Over the internet the host's game asks the router to open that port by itself (UPnP), and the lobby then shows the address on the internet. When the router does not do that, the host forwards the port by hand, or everybody joins a free virtual LAN such as Tailscale or ZeroTier and uses the address it gives. Online cars touch softly: they push each other apart like rubber, without the hard hits two computers could never agree on.

**Photo mode** (pause menu): drag the mouse or use the arrows to go round the car, W / S to come closer or go further, Z / X for the lens, Enter to save the picture in the game's user folder (`photos/`), H to hide the help line.

## Cars
Choose one in the garage: left and right change the car, up and down switch between the cars and their colours. The time is the computer's best lap at Silverstone in the dry. Your best laps are saved for every car, dry, wet and in snow.

| Car | Drive | Weight | Lap |
|---|---|---|---|
| **Race cars** | | | |
| Ferrari 296 Challenge | rear | 1,300 kg | 2:04.6 |
| Ligier JS2 R | rear | 960 kg | 2:09.5 |
| Mercedes C DTM | rear | 1,120 kg | 2:11.4 |
| Opel Astra V8 DTM | rear | 1,080 kg | 2:13.0 |
| Mercedes-AMG GT3 | rear | 1,285 kg | 2:13.4 |
| Xiaomi SU7 Ultra | all four | 2,360 kg | 2:16.5 |
| Bugatti Veyron Super Sport | all four | 1,838 kg | 2:17.2 |
| Lamborghini Aventador | all four | 1,650 kg | 2:17.3 |
| Lamborghini Countach LPI 800-4 | all four | 1,595 kg | 2:17.3 |
| Maserati GT3 | rear | 1,800 kg | 2:17.4 |
| Hoonicorn | all four | 1,360 kg | 2:17.6 |
| Infiniti Q50 BTCC | rear | 1,270 kg | 2:19.0 |
| BMW M3 GTR | rear | 1,250 kg | 2:19.3 |
| Pagani Zonda C12 | rear | 1,250 kg | 2:20.0 |
| Porsche 911 GT3 RS | rear | 1,450 kg | 2:20.2 |
| Ferrari Enzo | rear | 1,365 kg | 2:20.3 |
| Ferrari F40 | rear | 1,250 kg | 2:24.6 |
| Dodge Viper GTS Patrol | rear | 1,530 kg | 2:25.0 |
| **Road cars** | | | |
| Dodge Challenger SRT Demon | rear | 1,940 kg | 2:28.3 |
| Mazda RX-7 VeilSide Fortune | rear | 1,280 kg | 2:31.1 |
| Mercedes S65 AMG Coupe | rear | 2,150 kg | 2:31.4 |
| Dodge Charger SRT Hellcat | rear | 2,075 kg | 2:32.4 |
| Mitsubishi Lancer Evo IX | all four | 1,400 kg | 2:35.2 |
| Dodge Challenger | rear | 1,700 kg | 2:36.5 |
| Nissan Skyline GT-R (R34) | all four | 1,560 kg | 2:36.7 |
| Nissan 350Z (Rachel) | rear | 1,450 kg | 2:38.4 |
| Porsche 911 Turbo (930) | rear | 1,140 kg | 2:39.5 |
| Lancia Delta HF Integrale Evo 2 | all four | 1,340 kg | 2:40.8 |
| Derby Car | rear | 1,550 kg | 2:41.7 |
| Ford F-150 Raptor R | all four | 2,710 kg | 2:44.4 |
| BMW M3 (E30) | rear | 1,200 kg | 2:45.1 |
| Mercedes S 500 | rear | 1,990 kg | 2:46.0 |
| Mazda MX-5 NA | rear | 960 kg | 2:46.4 |
| Range Rover Evoque | all four | 1,640 kg | 2:48.9 |
| VW Golf GTI Mk2 | front | 1,035 kg | 2:49.9 |
| Renault Twingo | front | 820 kg | 2:53.0 |
| Toyota Corolla RunX | front | 1,150 kg | 2:53.7 |
| Hyundai Tucson L | front | 1,550 kg | 2:54.5 |
| Smart Fortwo | rear | 750 kg | 2:56.3 |
| Opel Zafira | front | 1,450 kg | 2:57.5 |
| Chevrolet Corvette (1953) | rear | 1,300 kg | 3:06.3 |
| Bentley Speed Six "Blue Train" | rear | 2,100 kg | 3:11.4 |
| **Heavy vehicles** | | | |
| DAF CF 75 | rear | 6,200 kg | 3:07.7 |
| LCT 3000 Box Van | rear | 3,000 kg | 3:12.5 |
| Scania City Bus | rear | 9,500 kg | 3:18.4 |

**The bus is not in the repository.** Its model's licence (Sketchfab Standard) does not allow passing it on, so a fresh copy of the game has 43 cars (no bus and no Bentley, below), and the bus appears only once you build it yourself:
1. Download "Brisbane City Scania L94UB Bus (RHD) [Free]" from Sketchfab (link in the credits) as glTF binary (`.glb`), and put it in a folder of its own, named `brisbane_city_scania_l94ub_bus_rhd_free.glb`.
2. In the project folder: `python tools/build_cars.py <that folder> scania_bus`, then `python tools/make_liveries.py bus`.
3. Open the project in Godot once, so it imports the new files.

`models/cars/scania_bus/` and `liveries/bus_*.webp` are in `.gitignore`, so they stay on your computer. Online, a player without the bus sees one who drives it in the lorry.

**The Bentley "Blue Train" is not in the repository either**, for the same reason. Download "Vehicle "Blue Train" Bentley" from Sketchfab (link in the credits) as `.glb` into a folder of its own, named `vehicle_blue_train_bentley.glb`, then run `python tools/prepare_cars.py <that folder> bentley_blue_train` and open the project in Godot once. `models/cars/bentley_blue_train/` is in `.gitignore`.

On the race screen opponents drive your car, cars of your class, or all cars.

## Music
The game plays every `.ogg` and `.mp3` in two folders:
- `audio/free_music/`: 14 songs, mostly drum and bass, that their artists have put under CC0 or CC BY. They may be passed on with the game, together with [their credits](audio/free_music/CREDITS.md).
- `audio/music/`: your own songs. This folder is in `.gitignore`, as other people's recordings must not be passed on, neither here nor in a build of the game.

Put songs of your own there and open the project in Godot once, so it imports them. The credit on the screen comes from their `title` and `artist` tags; an optional tag `racestart` says how many seconds of intro a race skips. `python tools/make_music.py <your music folder>` does this for the songs listed in it: equally loud, with their tags.

## Making things
The tools in `tools/` make what the game loads from the downloaded models and from the game itself. Run them from the project folder. Godot scripts run as `godot --path . -s tools/<script>.gd -- <arguments>`, Python ones need Pillow and numpy.

| Tool | What it does |
|---|---|
| `prepare_cars.py`, `build_cars.py` (with `model_kit.py`) | turn downloaded car models into the game's: real size, nose forward, wheels, lamps and glass as separate parts |
| `make_wraps.py`, `make_liveries.py` | draw the race liveries and recolour the cars that have painted bodies |
| `make_sounds.py` | every other sound: tyres on each ground, wind, kerbs, turbo, gearbox, crashes, crowd, weather, menus. Makes some from nothing and cuts the rest from CC0 recordings it downloads (needs scipy and ffmpeg) |
| `make_engine_sounds.js` | computes most engines' sound with the simulator (with gjs, or Node: `node --import ./tools/gjs_for_node.mjs tools/make_engine_sounds.js`) |
| `make_engine_sim_sounds.py`, `engine_sim/record.cpp` | records eight of the cars' engines with engine-sim: fetches it, builds a recorder without its window and keeps only the sound (Windows, needs CMake and Visual Studio) |
| `make_free_music.py` | downloads the free songs and gets them ready, with their credits (needs ffmpeg) |
| `make_boards.py` | tells the leaderboard's server which cars and circuits there are, and which times are impossible |
| `make_music.py` | gets the songs listed in it ready for the game from a folder of your own music (needs ffmpeg) |
| `make_ev_sounds.py` | the electric car's sound: motor and gear whine and the inverter's tone, rising with the motor's speed |
| `make_line.py`, `make_line_suzuka.py`, `make_line_spa.py`, `make_line_monza.py`, `make_line_nurburgring.py`, `check_line.gd` | the racing lines the computer drivers follow, and a check that they stay on the asphalt |
| `fix_suzuka.py`, `suzuka_boards.py`, `fix_spa.py`, `spa_boards.py`, `clean_tracks.py`, `split_track.gd` | prepare the Suzuka, Spa, Monza and Nürburgring models; cut a circuit into pieces when Godot imports it |
| `make_redline_park.py` | builds Redline Park, the game's own circuit, and its racing line, from a list of points: road, kerbs, gravel, grass, walls and hills |
| `measure_laps.gd`, `measure_all.py` | lets the computer drive every car in the dry, wet and snow, for the medal times. `python tools/measure_all.py --godot <godot> --write` does every car, circuit and weather on all cores at once (about half an hour) and writes the times into the game |
| `measure_brakes.gd` | how hard each car really stops when the computer brakes, dry and wet; with `-- write` it sets `driver_brake` in the car's file where the car stops shorter than its numbers say. Run it for a new car |
| `off_road.gd` | where the computer drivers leave the road, car by car (`track= look= cars= laps=`) |
| `check.sh` (with `check_scripts.gd`, `physics_check.gd`) | run before a commit: every script compiles, and driving is the same as in `physics_baseline.json` (on Linux `physics_baseline_linux.json`, as the two systems end up to 2.3 cm apart). `-- save` writes a new baseline after a deliberate change to the driving; do it on both |
| `check_school.gd` | plays through the driving school with the computer at the wheel, and checks every way out of it (`-- welcome way=race`, `on`, `esc`, `leave`, `again` or `pad`) |
| `measure_slipstream.gd` | ten computer drivers race: how often they pass, how many passes are clean, hits and cars stuck; `duel=1` lets two cars race down the longest straight |
| `grid_time.gd`, `profile_shadows.gd` | how long the grid takes to load; what each shadow setting costs |
| `make_pictures.gd` | the car pictures in the garage |
| `cinematic.gd` | the pictures above: computer drivers race and a camera follows, pans or waits at the trackside. Each shot is a line at the top of the file. Needs a window: `godot --path . --resolution 1920x1080 -s tools/cinematic.gd -- track=0 out=<folder>`; add `scale=200` for sharper pictures and `shots=<name>,<name>` for some of them |
| `capture.gd`, `capture.sh`, `profile.gd` | screenshots and timing for checking work (`capture.sh` is for Linux) |
| `make_logo.gd` | the logo |

**A new car**: copy a file in `cars/`, fill in its numbers (each is explained in `scripts/car/car_spec.gd`), add it to `CARS` in `scripts/race/game_settings.gd`, then run `measure_brakes.gd -- cars=<its number> write` and measure its laps with `python tools/measure_all.py --godot <godot> --cars <its number> --write`.

**A new circuit**: copy a file in `tracks/`, point it at the model and a racing line (see `tools/make_line_suzuka.py`, or `tools/make_line_spa.py` for a model with rubber drawn on the racing line), map the model's material names onto the known surfaces in `ALIASES` in `scripts/track/track_surfaces.gd`, add it to `TRACKS` in `scripts/race/game_settings.gd` and an empty block for it to `TIMES` in `scripts/race/lap_targets.gd`, then measure its laps with `python tools/measure_all.py --godot <godot> --tracks <its number> --write`.

## Project layout

| Folder | What is in it |
|---|---|
| `scripts/car` | the car: physics, specs, driver aids, crashes and damage, vibration, ghost car |
| `scripts/sound` | engines, tyres and everything else a car sounds like, and the music |
| `scripts/race` | the game itself (`game.gd`), races, opponents and their drivers, laps and medals, settings, online, split screen, camera |
| `scripts/track` | circuits, racing lines and everything at the trackside |
| `scripts/effects` | weather, looks, smoke, dust, skid marks, motion blur, the sound of the crowd and nature |
| `scripts/ui` | menus, the garage, the race screen |
| `shaders` | every shader |
| `models/cars/<car>`, `models/tracks/<track>` | each model with the textures Godot takes out of it |
| `cars`, `tracks`, `looks` | the numbers of each car, circuit and look |
| `audio`, `fonts`, `liveries`, `logo`, `ui`, `screenshots` | sounds, type, paint, the logo, car pictures, screenshots |
| `sources` | raw material the game does not load (Godot skips it) |
| `tools` | see above |

What changed and when is in [CHANGELOG.md](CHANGELOG.md), what may come in [ROADMAP.md](ROADMAP.md).

## Credits and licences
The songs in `audio/free_music/` and their artists are listed in [its CREDITS.md](audio/free_music/CREDITS.md).

The cars and circuits are other people's models from Sketchfab, under their own licences. Several are **not for commercial use** (CC BY-NC or CC BY-NC-SA), so the game as a whole is not either. The Scania bus has the **Sketchfab Standard licence**, which does not allow passing the model itself on.

- Car: "maserati gt3" by Kevin Love SketchFab, https://sketchfab.com/3d-models/maserati-gt3-30076882b252493cb03fc461df26af27, CC BY 4.0
- Car: "2002 Opel Zafira" by tonielpro520, https://sketchfab.com/3d-models/2002-opel-zafira-04d9c63c3b364688b192077fc23d8a2c, CC BY 4.0. Changed: lamp, glass, wheel and plastic materials, paint colours
- Car: "Dodge Challenger 1970" by Artem P, https://sketchfab.com/3d-models/dodge-challenger-1970-915d29c2e6af4ef8a48a93337835f3c8, CC BY 4.0. Changed: size, tyre and tail light materials, paint colours
- Car: "Mercedes S-Class" by dmas, https://sketchfab.com/3d-models/mercedes-s-class-581e6ce2ba48448a96dc3512d9385bc2, CC BY 4.0. Changed: paint colours, tail light glow
- Car: "Porsche 911 GT3 RS Weissach" by VTDAT23, https://sketchfab.com/3d-models/porsche-911-gt3-rs-weissach-549c25c48c474274be5373f1f2fe20a8, CC BY 4.0. Changed: paint colours, lights
- Car: "2011 Land Rover Range Rover Evoque" by Ddiaz Design, https://sketchfab.com/3d-models/2011-land-rover-range-rover-evoque-3454824aab8545578f6a155d64dea273, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, tyre material, paint colours, lights
- Car: "al_mercedes_benz_c-klasse_dtm_w204_2011" by Dave Love SketchFab, https://sketchfab.com/3d-models/al-mercedes-benz-c-klasse-dtm-w204-2011-f6ac6cdcad6341c987fb07f512eec8aa, CC BY 4.0. Changed: lights, recoloured liveries
- Car: "2003 Opel Astra V8 Coupe DTM" by Dave Love SketchFab, https://sketchfab.com/3d-models/2003-opel-astra-v8-coupe-dtm-45215e62b31343b58db7213b28cfacf6, CC BY 4.0. Changed: size, lights, recoloured liveries
- Car: "1992 Volkswagen Golf GTI Mk2" by Ddiaz Design, https://sketchfab.com/3d-models/1992-volkswagen-golf-gti-mk2-1fb8f26b105445fbaa98ca2577f7067e, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, paint colours, lights
- Car: "2022 Hyundai Tucson L 270T" by Ddiaz Design, https://sketchfab.com/3d-models/2022-hyundai-tucson-l-270t-6e69767042b2453ea91d533076821636, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: paint colours, lights
- Car: "BMW M3 GTR E46 Street ACschnitzer BlackEdition" by Alex.Ka., https://sketchfab.com/3d-models/bmw-m3-gtr-e46-street-acschnitzer-blackedition-7f060f9d44b74c34a5184399a6cfc6d7, **CC BY-NC 4.0: not for commercial use**. Changed: size, its stage removed, paint colours, lights
- Livery "Silver and blue" of that car: taken from "2005 BMW M3 E46 GTR - NFS Most Wanted" by Ddiaz Design, https://sketchfab.com/3d-models/2005-bmw-m3-e46-gtr-nfs-most-wanted-2999936a393340c0a389c6bd31961a63, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence
- Livery "Endurance 22" of that car: taken from "BMW M3 GTR GT2" by Dave Love SketchFab, https://sketchfab.com/3d-models/bmw-m3-gtr-gt2-b6b0370337a04499973e435a66b22d5b, CC BY 4.0
- Car: "Hoonicorn Ken Block" by VTX, https://sketchfab.com/3d-models/hoonicorn-ken-block-6a14e85548de4e43af9f58bb3cd78627, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, paint colours, lights
- Car: "2024 Ford F-150 Raptor R" by VTX, https://sketchfab.com/3d-models/2024-ford-f-150-raptor-r-9fbd01c5acfb45e7a7bbdf4c8e2c4aa8, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, engine removed, paint colours, lights
- Car: "mini car low-poly" by Unity (shehab house), https://sketchfab.com/3d-models/mini-car-low-poly-e44fb76110e24a1ea6bfc3ae2298a44f, CC BY 4.0. Changed: size, materials, paint colours
- Car: "Renault Twingo" by GraveDiggerMonsterTruck, https://sketchfab.com/3d-models/renault-twingo-a96fb412e30f450c864f74e2124ac2de, CC BY 4.0. Changed: size, all materials, new tyres, lamps, plates and small parts (`tools/detail_twingo.py`)
- Car: "Lamborghini Aventador" by Outlaw Games, https://sketchfab.com/3d-models/lamborghini-aventador-e328d9f5dcfd48bdbe8c73324b52ece3, **CC BY-NC 4.0: not for commercial use**. Changed: size, wheels, lamps and exhaust made separate parts, paint colours (`tools/build_cars.py`)
- Car: "Derby car. Free" by FelikinRuslan, https://sketchfab.com/3d-models/derby-car-free-30331d8e1355492f8be6ec7bb5b556bc, CC BY 4.0. Changed: size, wheels, lamps and exhaust made separate parts, recoloured bodies (`tools/make_liveries.py`)
- Car: "Mazda Miata MX-5 NA" by Lexyc16, https://sketchfab.com/3d-models/mazda-miata-mx-5-na-d51fcd44b74f4daf8012c41e0400c041, CC BY 4.0. Changed: size, materials, pop-up lamps that open, paint colours
- Lorry: "Truck DAF CF 75.310" by Max, https://sketchfab.com/3d-models/truck-daf-cf-75310-2f2ced3e54f24b4f8bee695e3261bd30, CC BY 4.0. Changed: size, the cab's white panels made paintable, lamps, paint colours
- Van: "LCT 3000 '07- Low poly model" by Daniel Zhabotinsky, https://sketchfab.com/3d-models/lct-3000-07-low-poly-model-3be03b6a43aa41898c9ca806b8787052, CC BY 4.0. Changed: wheels and lamps made separate parts, glass, paint colours
- Bus: "Brisbane City Scania L94UB Bus (RHD) [Free]" by Jotrain Models, https://sketchfab.com/3d-models/brisbane-city-scania-l94ub-bus-rhd-free-8f41b49ba5344d3a8391a4c0d144d8e8, **Sketchfab Standard licence**: it may be used in a game, but the model itself may not be passed on, so keep it out of a public repository. Changed: size, windows, wheels and lamps made separate parts, recoloured bodies
- Car: "LB-WORKS Ferrari F40 - FREE" by bohmerang, https://sketchfab.com/3d-models/lb-works-ferrari-f40-free-44e64fd0ed6d45188512e8ab08c89272, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, glass, paint colours
- Livery "Patrol" of that car, a model of its own: "1987 Ferrari F40 - Patrol" by Ddiaz Design, https://sketchfab.com/3d-models/1987-ferrari-f40-patrol-f0f9c39aafd24e6bb36e225ed10688a4, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, lights
- Car: "2002 Ferrari Enzo" by Ddiaz Design, https://sketchfab.com/3d-models/2002-ferrari-enzo-9e790860a49d4594a6eef87cab190bba, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, paint colours, lights
- Car: "2018 Dodge Challenger SRT Demon" by VTX, https://sketchfab.com/3d-models/2018-dodge-challenger-srt-demon-a3ac2fa2d4b84bdc90e32b383c46ecb8, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, paint colours, lights
- Car: "2015 Mercedes-Benz S65 AMG Coupe" by Ddiaz Design, https://sketchfab.com/3d-models/2015-mercedes-benz-s65-amg-coupe-a9a2e24df28049ce83e9c35cc1a2b3fa, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, its bones removed, paint colours, lights
- Car: "Mercedes-AMG GT3 Red Bull Racing" by VTX, https://sketchfab.com/3d-models/mercedes-amg-gt3-red-bull-racing-035f061cb6624effbc483d5f9b5ecaba, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: turned, a test material removed, paint colours, lights
- Car: "Dodge Charger SRT Hellcat | High Quality" by takeover, https://sketchfab.com/3d-models/dodge-charger-srt-hellcat-high-quality-b222b6cb1d2c485293546b4157f48ecf, CC BY 4.0. Changed: size, paint colours, lights
- Car: "2001 Toyota Corolla RunX" by OUTPISTON, https://sketchfab.com/3d-models/2001-toyota-corolla-runx-44614da6a9ab49d2814a31f754f6685c, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, paint colours, lights
- Car: "2011 Bugatti Veyron 16.4 Super Sport" by OUTPISTON, https://sketchfab.com/3d-models/2011-bugatti-veyron-164-super-sport-a05711401f484a749674c1314bf7ef20, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: paint colours, lights
- Car: "Mitsubishi Lancer Evo IX | www.vecarz.com" by vecarz, https://sketchfab.com/3d-models/mitsubishi-lancer-evo-ix-wwwvecarzcom-a2b8c329bb76426ab0081f77ba852c0f, **CC BY-NC 4.0: not for commercial use**. Changed: paint colours, lights
- Car: "2013 Dodge SRT Viper GTS - Patrol" by Ddiaz Design, https://sketchfab.com/3d-models/2013-dodge-srt-viper-gts-patrol-5038af7f107d48258156de1c70476269, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, paint colours, lights
- Car: "1997 VeilSide Fortune Mazda RX-7 FD Tokyo Drift" by VTDAT23, https://sketchfab.com/3d-models/1997-veilside-fortune-mazda-rx-7-fd-tokyo-drift-25c8f83edab0404db891436c537d7087, CC BY 4.0. Changed: size, paint colours, lights
- Car: "2025 Xiaomi SU7 Ultra" by Ddiaz Design, https://sketchfab.com/3d-models/2025-xiaomi-su7-ultra-5fd4113db0a846a4884f575de60b298e, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, paint colours, lights
- Car: "Vehicle "Blue Train" Bentley" by Anton Sereda, https://sketchfab.com/3d-models/vehicle-blue-train-bentley-dccbd60ca5954cc09040f0554d9212cc, **Sketchfab Standard licence**: it may be used in a game, but the model itself may not be passed on, so it is kept out of the repository. Changed: size, turned upright, spare wheels made separate parts, paint colours
- Car: "1999 Pagani Zonda C12" by Dave Love (Tyler_Dave), https://sketchfab.com/3d-models/1999-pagani-zonda-c12-f43e61098c4646d9941be59729ac6fa8, CC BY 4.0. Changed: paint colours, lights
- Car: "Ferrari 296 Challenge 2024 | www.vecarz.com" by vecarz, https://sketchfab.com/3d-models/ferrari-296-challenge-2024-wwwvecarzcom-e8b773361bc2473d8160a77c611b4620, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, lights
- Car: "Lamborghini Countach LPI 800-4" by VTX, https://sketchfab.com/3d-models/lamborghini-countach-lpi-800-4-c2e38c488f02448e91bdf2c507ecf78a, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, paint colours, lights, tyre materials renamed
- Car: "Porsche 911(930) Turbo 1975 | www.vecarz.com" by vecarz, https://sketchfab.com/3d-models/porsche-911930-turbo-1975-wwwvecarzcom-1b576d8b56e445fe8595e1b3fc07bcfe, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, paint colours, lights
- Car: "Ligier JS2 R | www.vecarz.com" by vecarz, https://sketchfab.com/3d-models/ligier-js2-r-wwwvecarzcom-68e8c9eab9734b76beabc452ac7d27b1, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, lights
- Car: "Infiniti Q50 BTCC | www.vecarz.com" by vecarz, https://sketchfab.com/3d-models/infiniti-q50-btcc-wwwvecarzcom-7e452d1dfcce4593b84aad33acae18bf, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, lights, tyre material renamed
- Car: "1953 Chevrolet Corvette" by OUTPISTON, https://sketchfab.com/3d-models/1953-chevrolet-corvette-917e837a6af34d379b037b77c960c73c, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: paint colours, lights
- Car: "Rachel's Nissan 350z NFS Underground 2" by Ddiaz Design, https://sketchfab.com/3d-models/rachels-nissan-350z-nfs-underground-2-5b41f9a218624deaa1202efb6ff5a779, **CC BY-NC-SA 4.0: not for commercial use**, and changed versions keep this licence. Changed: size, lights
- Car: "FREE Lancia Delta HF Integrale evo 2" by TARANTULA, https://sketchfab.com/3d-models/free-lancia-delta-hf-integrale-evo-2-85614131e0dc4613a948472aaa935fc7, CC BY 4.0. Changed: paint colours, lights
- Car: "[FREE] BMW M3 E30" by Martin Trafas, https://sketchfab.com/3d-models/free-bmw-m3-e30-ac3c7013434e403e8faff87948caf422, CC BY 4.0. Changed: size, paint colours, lights
- Car: "Nissan Skyline R34 GT-R" by Lexyc16, https://sketchfab.com/3d-models/nissan-skyline-r34-gt-r-ff8fb2251dfa4bb9979e7022c5a6666c, CC BY 4.0. Changed: size, paint colours, lights, materials renamed
- Engine sounds: computed with the engine simulator at https://keir.is/revving by @probabletrain, used with permission (`tools/make_engine_sounds.js`). The exhaust cracks are cut from a recording of it
- Engine sounds of the F40, Enzo, S65 AMG, Hellcat and Demon, Viper, AMG GT3, Evo IX and Corolla: recorded from "engine-sim" by Ange Yaghi (AngeTheGreat), https://github.com/ange-yaghi/engine-sim, MIT licence, with its engines (Ferrari F136 V8, Ferrari 412 T2 V12, Chevrolet 454, Lexus 1LR-GUE V10, GM LS, Subaru EJ25, Honda B18C). Changed: rev limits moved to the cars' redlines, some exhausts swapped (`tools/make_engine_sim_sounds.py`). The cars added after them (Skyline R34, M3 E30, Delta Integrale, Q50 BTCC, 930 Turbo, 296 Challenge, 350Z, JS2 R, Corvette, Bentley, Countach, Zonda) use the keir.is engines above
- The Xiaomi's electric drive: made from nothing by `tools/make_ev_sounds.py`
- Sounds beside the engines: made from nothing by `tools/make_sounds.py` (tyre roar, wind, kerbs, spray, grass, gear whine, turbo, shifts, handbrake, air brakes, menus and signals), or cut from these recordings on freesound.org, all **CC0 1.0** (public domain, credit not required but given):
  - "Car Crash" by squareal, https://freesound.org/s/237375/
  - "Car Crash (with Glass)" by magnuswaker, https://freesound.org/s/592388/
  - "Clank Car Crash Collision" by qubodup, https://freesound.org/s/151624/
  - "Fast Collision" by qubodup, https://freesound.org/s/332056/
  - "Collision" by qubodup, https://freesound.org/s/332058/
  - "Hood Impact" by LPA134, https://freesound.org/s/329516/
  - "Metal Hit 2" by dslrguide, https://freesound.org/s/321482/
  - "Car_Door_Hit.wav" by mickyman5000, https://freesound.org/s/340539/
  - "Metal Scraping on Concrete" by deleted_user_7146007, https://freesound.org/s/383794/
  - "Tires on Gravel Road 2" by OBXJohn, https://freesound.org/s/251662/
  - "tires_snow_ice_slow.wav" by dunebuggy, https://freesound.org/s/71099/
  - "College Football Game.wav" by timmyg62, https://freesound.org/s/328623/
  - "Crowd Cheer" by FoolBoyMedia, https://freesound.org/s/397434/
  - "Countryside Ambience Spring" by Kinoton, https://freesound.org/s/514550/
  - "AMBIENCE NIGHT FIELD CRICKET 01.wav" by sengjinn, https://freesound.org/s/175020/
  - "Thunder Clap OWB KY 441x16.wav" by Dave Welsh, https://freesound.org/s/194364/
  - "Thunder.ogg" by lennyboy, https://freesound.org/s/244053/
  - "sfx_thunder blast.wav" by bajko, https://freesound.org/s/399656/
  - "Rain_06.wav" by Q.K., https://freesound.org/s/56311/
- Track: "Silverstone Circuit 2024 layout" by Dave Love SketchFab, https://sketchfab.com/3d-models/silverstone-circuit-2024-layout-bbaf4b12d5244c76998fd44f771fc0b3, CC BY 4.0
- Track: "Suzuka Circuit 2001 layout" by Dave Bored SketchFab, https://sketchfab.com/3d-models/suzuka-circuit-2001-layout-0b1085d93dfa4e81aab2c83c26bf185b, CC BY 4.0. Changed: holes in the road filled (`tools/fix_suzuka.py`), sponsor boards repainted with the game's name (`tools/suzuka_boards.py`), trees drawn cut out
- Track: "Circuit de Spa-Francorchamps 2022 layout" by Dave Love SketchFab, https://sketchfab.com/3d-models/circuit-de-spa-francorchamps-2022-layout-ac681fbf548144498c130c3aa0adeb54, CC BY 4.0. Changed: sponsor boards and flags repainted with the game's name (`tools/spa_boards.py`), trees drawn cut out
- Track: "Autodromo Nazionale Monza Circuit 2020 layout" by Dave Love SketchFab, https://sketchfab.com/3d-models/autodromo-nazionale-monza-circuit-2020-layout-25ed955115094de382935aa6d1a1e9c6, CC BY 4.0. Changed: two stray boxes taken out of the road (`tools/clean_tracks.py`)
- Track: "Nürburgring GP 2016 layout" by Dave Love SketchFab, https://sketchfab.com/3d-models/nurburgring-gp-2016-layout-5993aa0140764b4ea23bb285d23aa57e, CC BY 4.0. Changed: a stray box taken out of the road (`tools/clean_tracks.py`)
- Track: "Redline Park", made for this game by `tools/make_redline_park.py`
- Font: Saira, SIL Open Font License (fonts/Saira-OFL.txt)
