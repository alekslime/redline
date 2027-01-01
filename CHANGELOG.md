# Changelog

## 2027-01-01, step 61: opponents that really pass, the school to its end, Linux
- **Opponents pass about twice as often in equal cars, without more crashes.** Ten cars, 90 seconds, averages of several races: at Monza in equal cars 5.3 clean passes instead of 2.7; at Silverstone in a mixed class 13 instead of 10, with 0.5 hard hits instead of 3.4 and nobody stuck.
  - They lifted in the slipstream: a rule for not running into the car ahead took it for one that may stop at any moment, even on an open straight. Now, where neither has a corner to brake for, only the difference in speed counts.
  - A car beside another on the inside of a corner gets the corner; the other gives way. That goes for you too.
  - Beside the car they pass they brake later, but no longer carry that speed into the bend.
  - Outside the career the grid was always sorted from fast to slow, so nobody had a reason to pass. Now everybody has good and bad days (`mix` in `rivals.gd`).
- **Slipstream for the Maserati GT3**: nearly all of its air resistance is in `air_damping`, which the slipstream left alone. It now gains about as much as the other cars. Driving alone is unchanged.
- **Fixed: "A first race" at the end of the driving school started a race in secret**, and the one you started then had every opponent on the grid twice.
- Driving school with a gamepad: the hint names the Back button instead of a key on the keyboard.
- **Linux**: tried with a ghost, ten cars, split screen, the racing line in dry, rain and snow, and two games online on one computer. `tools/check.sh` has a baseline of its own there.
- New: `tools/check_school.gd`. `tools/measure_slipstream.gd` counts clean passes.

## 2026-12-31, step 60: opponents that fight back, help for new players (in progress, see ROADMAP.md)
- **Opponents** cover the inside when you come close, brake too late now and then with a car on their bumper, and each has a character of their own (`STYLES` in `rivals.gd`). They leave room to brake and give way where there is none for two: far fewer hits between cars.
- **Racing line**: dashes on the road, green for full speed, yellow for lift, red for brake, for every car, circuit and weather. Settings > Driving: off, corners only or always.
- **Driving school** in the main menu: a first lap in a small car, one lesson after the other. At the very first start the game asks whether you are new, and switches the help on if you are.
- A **Beginner** level below Easy. Saved levels are carried over.
- Fixed: the error from `rumble.gd` when the circuit changes, and the menu camera that looked at the car's underside.

## 2026-12-30, step 59: slipstream
- **Slipstream**: behind another car there is less air to push away, up to 60 % less drag right behind its bumper and a little up to 70 metres back. SLIPSTREAM over the rev bar shows how deep you are in it, and the wind gets quieter. It works for the opponents too, for player two, and online behind the other players' cars.
- The opponents use it: on a straight they stay behind the car in front, pull out late, and keep the speed they have gained.
- Medals, the ghost and the leaderboard are not touched: they only count laps driven alone.
- **Fixed: after "Race again" the opponents drove off the road.** Their cars are kept between races, and Godot took the turned and rolled wheels they had stopped with for the new straight-ahead. In the first race too their springs were mounted lower than yours; now they are the same.
- `tools/measure_slipstream.gd` lets ten computer drivers race with and without it, or two of the same car on the longest straight.

## 2026-12-30, step 58: every car from the start
- **No car is locked any more**, neither in the garage nor in the career. Podiums and titles no longer win cars; a place in the top three of a championship still opens the next one.
- The setting "Everything unlocked" is now "All championships open".

## 2026-12-29, step 57: no more freezes in the menus, faster races
- **The car selection no longer freezes.** Every car seen for the first time stopped the game for 2 to 7 seconds; now it is under 0.2. Motion blur asked Godot for motion vectors, and with them Godot compiles each material in a second, much larger set of versions. The blur now knows the cars by their boxes (`motion_blur_mask.glsl`) and looks the same.
- The shaders of all cars are compiled at the first start, with the progress on the loading screen (`ShaderWarmup`). The first start on a computer takes about 35 seconds instead of 70, later ones 8 instead of 16. After adding a car, run `tools/list_materials.gd`.
- The engine's recordings are loaded beside the game too.
- **Races with nine opponents run at twice the frame rate**: about 28 before, 60 now (Quadro M3000M, Silverstone in the rain, automatic resolution). The opponents' cars were drawn and moved in up to 500 pieces each; now everything of one material is one mesh (`CarParts.joined()`).
- The spray behind the wheels needs less than half the clouds, and clouds too close to be seen are not drawn.
- Fixed: the game could freeze for good when it loaded a file while several cars' models were being read for dents or wheel blur. That work now runs one piece after the other.
- An opponent's dents are worked out at its first crash, and show after a second or two.

## 2026-12-29, step 56: a career, cars to win, a leaderboard
- **Career** in place of the one championship: six short ones, one for each class of car, with four races each, and the old one over six races as "Open", where a season already begun goes on. Each keeps its own place on disk, so several can be under way.
- **Cars to win**: one car of every class is yours from the start. A place on the podium of a race wins the next car, a title the rest of its class, and a place in the top three of a championship opens the next. Opponents still drive any car. Settings > Driving > "Everything unlocked" gives you everything at once.
- In a class championship the opponents drive the cars nearest to yours in pace, so a small car meets no limousine it could never follow.
- **Leaderboard**: the ten best laps for every circuit, road and class, and your own place. Online it needs a server, which is in `server/leaderboard/` and not set up yet; until then it shows the laps of this computer. Laps are sent only after you switch on "Share my laps", and can be deleted there again.
- **14 free songs** in the repository, mostly drum and bass, under CC0 or CC BY (`audio/free_music/CREDITS.md`). Your own in `audio/music` play beside them.

## 2026-12-29, step 55: music
- **Songs in the menus and races**, in a shuffled order: every song comes once before any comes again. A race begins with a song of its own, past its long intro; a restart keeps it, and the pause menu makes it quieter. It plays on while another circuit loads.
- **A credit** slides in at the left when a song begins: title and artist, in the bottom left corner in the menus and above the map in a race.
- Key N plays the next song (it can be changed), and Settings > Audio has a slider for the music.
- The songs are not in the repository, as they are other people's recordings: `tools/make_music.py` gets them ready from a folder on your computer. Recordings and pictures made by the tools have no music.
- Fixed: the medal's dot beside the lap times covered the last letter of its name.
- New README pictures of the menus and the cockpit, and a roadmap that is up to date.

## 2026-12-25, step 54: a dark garage
- **A black studio** in place of the grey one: two red stripes, leaning like the slashes of the logo, glow on the backdrop behind the car and fade out at both ends; a dark floor melts into the black.
- **Studio lighting**: little light everywhere, a soft light from above, and long bright strip lamps that draw white streaks along the paint.
- Light letters in the car selection, and new pictures of every car in every colour, taken in the dark studio (without the stripes).
- **A new app icon**: the Maserati GT3 in black, close and low from the front, in the dark studio with the red stripes top left, taken in the game by `tools/make_icon.gd`.
- Fixed: the Dodge Challenger SRT Demon failed to build one of its parts when it loaded (an extra data channel in the model).

## 2026-12-25, step 53: a new logo
- **REDLINE in very wide, heavy italic letters** under a red line that starts from two red slashes on the left and comes down to a point on the right. Drawn from the game's own Saira font (at its widest and heaviest), as outlines.
- **A square icon**: a big R under the same line, its slashes running off the edge of a black rounded square. It still reads at 32 pixels.
- The menus draw the logo from its outlines at the size they need (`scripts/ui/logo_art.gd`, written by `tools/make_logo.gd`), so it stays sharp in the corner, large on the main menu, and in dark letters in the car selection.

## 2026-12-25, step 52: player two
- **Their own car and colour**: PLAYER TWO on the race screen opens the garage for player two, with their car on the stage and colours of their own for every car. Only when both drive the same car in the same colour does player two get the next one.
- **Their own settings**: aids, gearbox, camera and gamepad vibration for player two, in a part of their own on the Driving page (which now scrolls). The camera player two last used is kept.
- **Aids during a race**: numpad 1, 2 and 3 for player two, like 1, 2 and 3 for player one; on a gamepad d-pad up for traction control and down for ABS, for both.
- **Side by side**: the screen can be shared left and right as well as top and bottom. Each half gets a view that fits its shape: as much picture as the full screen, so a wide, flat half no longer shows a small car in a lot of sky and road.

## 2026-12-25, step 51: reversing, deeper dents and an engine you feel
- **Reversing works**: holding the brake to reverse also held the wheel brakes on, so a car hardly moved backwards (1 or 2 km/h). Now it reverses up to about 25 km/h, steers, and the accelerator stops a car that rolls backwards. The stability aids keep out while you reverse, instead of shoving the car as if it slid sideways.
- **Damage shows much more**: dents start at smaller knocks, go deeper (42 cm at once, 60 cm in all) and wider (up to 1.4 m), and fold in uneven creases instead of a smooth bowl. The light never bends so far that a dent turns black.
- **Engine vibration**: only a faint hum at idle that builds toward the redline, with a deep shake near the top under throttle.

## 2026-12-25, step 50: damage, traction and a gamepad you can feel
- **Damage**: a crash dents and crumples the car where it was hit. Every outside part bends the same way, so the bonnet, bumpers, grille and lamps fold in together and nothing pokes through, and the light bends with the metal. A harder hit dents deeper (up to 26 cm at once, 40 cm in all) and wider. The parts are read once per kind of car on another thread and the metal folds over a few frames within a small time budget, so a crash never stops the game (at most 7 ms a frame, even on the 750,000-point Hellcat). On **Full** a damaged car also loses up to 35 % of its power, pulls to one side with a front wheel knocked out of line and smokes, grey and then black; **Looks only** keeps the dents alone, **Off** neither. It all stays until the race restarts.
- **Traction**: the driven tyres can only put down what their grip (the car's own cornering grip, with the wings at speed) and the weight on them allow, and under power weight moves onto the rear wheels. Without traction control too much throttle spins them, and a spinning tyre has little grip left sideways, so the tail steps out. The aid that stopped spins now helps you only a fifth as much, so a car you drive can spin. The computer drivers keep to the limit and lap as before.
- **Gamepad vibration** in four strengths (Off, Light, Normal, Strong), with much more to feel: the engine's hum with revs and throttle, the limiter, a kick on every gear change, the grain of the road at speed, kerb stripes as pulses at the pace you cross them, gravel and grass, sliding, spinning and locking tyres, ABS pulses, landings after a jump, scraping along a wall, a misfiring wrecked engine, and crashes strongest of all.

## 2026-12-25, step 49: engine-sim engines, crashes and a calmer camera
- **Engine sounds**: the newer cars, which borrowed an engine sound from a car like them, now have their own, recorded from engine-sim by Ange Yaghi (MIT): the F40 a Ferrari F136 flat-plane V8, the Enzo a Ferrari V12, the S65 AMG the same V12 through a road car's silencer, the Hellcat and the Demon a big-block V8, the Viper a V10, the AMG GT3 a 6-litre cross-plane V8, the Evo IX a rally car's four and the Corolla Honda's high-revving 1.8 four. The Veyron (W16) and the RX-7 (rotary) keep theirs: engine-sim has no such engines.
- `tools/make_engine_sim_sounds.py` fetches engine-sim at a fixed commit, builds a small recorder without its window (`tools/engine_sim/record.cpp`) and runs each engine on its dyno: loops at held engine speeds with and without throttle, all from the same crankshaft angle, and whole gear changes through the car's own gears. Their loudness is set like the other engines'. `tools/make_engine_sounds.js` keeps these engines when it runs.
- **Crashes**: a car was held upright whatever happened. Now a hard hit spins it, and a big one (11 m/s lost at once) leaves it to the physics: it can roll over and tumble until it lies still, and after 2.5 seconds on its side or roof it is put back on its wheels. A car sliding sideways into gravel faster than 9 m/s (16 m/s on grass) digs in and rolls. The crumpling nose takes most of a head-on hit, so cars seldom go end over end. A tall Evoque rolls sooner than the Maserati, the DAF lorry hardly at all. The computer drivers drive as before.
- **Camera**: the chase views turn with the car instead of trailing it, follow the direction of travel only in a real slide, and look into corners less, so small turns at speed no longer swing the car sideways on the screen (40 % less on average with key steering at over 140 km/h). Your steering also turns a little slower at high speed, as keys steer all or nothing.

## 2026-12-25, step 48: Spa-Francorchamps
- **A third circuit**: Spa-Francorchamps in its 2022 layout, 7 km through the Ardennes with more than 100 m between its lowest and highest point: La Source, Eau Rouge and the climb to Raidillon, the Kemmel straight, Les Combes, Pouhon, Blanchimont and the Bus Stop chicane. It has every time and weather, medal times for every car in the dry, wet and snow, and works online and in split screen. It is also round 3 of the championship, which now has six races.
- The model's sponsor boards and flags are painted over with the game's name, like Suzuka's (`tools/spa_boards.py`, called by `tools/fix_spa.py`).
- **Racing line**: `tools/make_line_spa.py` walks between the edges of the asphalt like the Suzuka tool. Spa's model draws the rubber of the racing line all the way round, so a quick walk along that rubber guides it past the run-offs and the pit lane. Only two points round La Source had to be given by hand. The computer drivers go round without leaving the road in the dry and the wet. In the snow the Ford Raptor, S65 AMG and Evo IX slide out of La Source, which drops steeply downhill, and their snow medal times were measured with traction control on.
- **Surfaces**: the grid, pit lanes and service roads are asphalt; the painted run-offs and lines are a new hard surface, "paint", with a little less grip, which turns shiny in the rain. The gravel, the grass and the armco barriers are solid. Trees and bushes are drawn cut out and frost over in the snow, grass blades grow on its grass, and spectators fill the Raidillon grandstand and the main stand.
- Spa's three README pictures: up Eau Rouge in an F40, a Veyron through Raidillon, and the AMG GT3 in the rain on the Kemmel straight.

## 2026-12-25, step 47: smoother, and a seamless studio
- **HUD**: Godot's draw_circle, draw_arc and draw_colored_polygon each cost 50 to 90 microseconds of CPU time, and the speedometer and minimap used dozens of them every frame (2.6 and 1.8 ms). Dots and rings are now drawn from a small picture and the rev bar from single primitives (`UiStyle.disc`, `ring`, `shape`), about 1 microsecond each. In a ten-car race on a laptop CPU the frame went from 17.3 to 13.7 ms when the graphics card is not the limit.
- **Track**: Silverstone's trees, stands and fences, and Suzuka's hard-edged see-through parts, are drawn cut out instead of blended (0.6 to 1.5 ms less graphics time at 1080p). The tyre walls, which are wholly clear and only there to be driven into, are no longer drawn at all.
- **Car selection**: the background is a soft gradient, darker high up and lightest behind the car, and the floor melts into it with no line. The floor no longer mirrors the studio lamps, which had lit its far edge and shown where it ended. Every car picture was taken again.

## 2026-12-25, step 46: nine more cars
- **Race cars**: Mercedes-AMG GT3 in its Red Bull livery (or six plain colours), Bugatti Veyron Super Sport (all-wheel drive, black top over the colour you choose, orange first), Dodge Viper GTS Patrol (the police car, or six colours).
- **Road cars**: Dodge Challenger SRT Demon, Dodge Charger SRT Hellcat, Mercedes S65 AMG Coupe, Mitsubishi Lancer Evo IX (all-wheel drive, turbo), Mazda RX-7 VeilSide Fortune in Tokyo orange, and a Toyota Corolla RunX.
- Each has seven colours, its weight, power and gearbox from the real car, an engine sound borrowed from a car like it, and its laps measured on both circuits in the dry, wet and snow. 32 cars in all.
- `tools/prepare_cars.py` can turn a model that lies along the wrong axis, removes bones and animations a car does not need, and centres a model sideways on its wheels (the Corolla stood 1 m to one side, and the game took all its wheels for right ones).

## 2026-12-25, step 45: Ferrari F40 and Ferrari Enzo
- Two new race cars. The **F40** (twin-turbo V8, about 470 hp, 1,250 kg, five gears) comes in six colours, Rosso Corsa first, and two versions of its own: **LB-Works**, the widebody with its Japanese livery, and **Patrol**, a police F40 with its light bar, which is a whole other model. The **Enzo** (V12, about 650 hp, 1,365 kg, six gears) comes in Rosso Corsa and six more colours.
- A livery can now be another car file (`cars/*.tres`): choosing it builds the car again around that model. The car keeps its place in the list, its records and its rivals (`Car.base_spec`); the version only changes the looks and drives the same. The versions are prepared in the background with the other cars.
- `tools/prepare_cars.py` makes both Ferraris and the police car at real size from the downloads, and can now make only the cars you name.
- The F40 borrows the Maserati's twin-turbo sound, the Enzo the Aventador's V12.

## 2026-12-25, step 44: new menus and the grey studio
- Every menu in the new style: upright narrow letters, no boxes, the yellow mark on what is chosen, and the keys at the bottom right. The chosen line of a list grows and says what it does under it.
- The race screen shows the circuit's map with its length and your best lap with this car, the settings have pages (Driving, Controls, Audio, Video) with a short help beside each line, and time and weather are chosen from a strip of pictures along the bottom.
- The pause menu blurs the race behind it.
- The menus behind the main screens show the parked car in still shots from odd angles (from the ground, along the flank, from far away through a long lens), each drifting slowly before it cuts to the next.
- **Car selection in a grey studio**: endless grey, a soft light from above and a soft shadow. The car stands on the right through a long lens and turns slowly; its name, numbers and paints are top left, all cars along the bottom. Left alone for 9 seconds the menu fades and the camera shows close-ups of the car (a wheel, the nose, a lamp, the wing); any key brings the menu back.
- The pictures of every car and paint were taken again in the studio.

## 2026-12-24, step 43: changing weather online
- Online the host's race screen now shows the "Weather changes" card (the opponent cards stay hidden). When the host starts the race, the host's computer decides how many seconds after lights out the weather turns, and sends that with the circuit, the weather and the laps. Every computer starts the same change at its own lights out, so the grip changes for everybody together.
- Online needs the same version on every computer again (what is sent changed).
- A driver who joins after the start begins the change from their own late start, so for them it comes a little later.
- Checked with two copies of the game on one computer (127.0.0.1, without asking the router for a port): both got the same moment, began within 0.6 s of each other and got wet step by step together; with the card off neither changed.

## 2026-12-24, step 42: exact replays
- Replay cars used to be pulled towards their recorded places like online cars, and could drift up to 1.75 m from where they really were. Now each car is put exactly where it was, between the two recorded moments around the replay's clock; the pedals and wheel still come from the recording, so engines, lights and smoke behave as before.
- The replay's clock moves on before any car is placed, and each car is placed one physics step back, so the step itself carries it to the right spot. Before, cars placed after the clock were one step ahead (their speed times 1/60 s, 0.7 m at 150 km/h).
- Checked over a whole race of 4 cars: every car within 5 cm of its recording, 4 mm on average. Pause, 5 s back, half speed and the end still work.

## 2026-12-24, step 41: the qualifying grid, track limits on the HUD, replay controls, faster lap measuring
- After qualifying a screen shows the grid in order, everybody's lap and car, with your row marked, and START RACE. The opponents' laps are handed out fastest first, so the table is the order you start in.
- Track limits on the HUD: after your first cut a LIMITS row under the lap times says "warning 1 / 2", and turns red with "+5 s" once cuts cost time. Only in a race.
- Replay controls: Space pauses (the cars stand still, the camera goes on), the arrows left and right jump 5 seconds, up and down change the speed (a quarter, half, normal, double), C changes the camera and B asks for another shot as before. A bar along the bottom shows the time, the speed and the keys.
- `tools/measure_all.py` measures the laps of every car, circuit and weather on all cores at once and writes them into the game; one car took 2 minutes instead of 9.5. GitHub now checks on every push that every script compiles with Godot 4.8, without downloading the LFS files.
- Checked: qualifying with the computer driving to P1, the screen in order, START RACE to the lights from the right place; a replay paused, sent back 5 s, at half speed and to the end, after which the speed and the cars were as before.

## 2026-12-24, step 40: weather that changes during a race
- **Weather changes**, a card on the race screen: in a race the weather can turn, some time between a fifth and half of the way. A dry sky (clear or overcast) clouds over in about 70 s, then it rains, and the road gets wet over 150 s. Rain stops in about 35 s, and the road dries over 5 minutes. The time of day stays; snow stays snow. Grip, spray, sounds, the road's shine and the headlights follow, for every car, and the computer drivers plan their speeds again as the road changes. "Rain is coming", "Full wet", "The rain is stopping" and "The track is dry" are announced. A lap that goes from a dry road to a wet one is no record. Starting again, or going back to the menus, brings back the weather you chose. Not in practice or the time trial (they keep their weather for the records), and not online, where two computers would disagree on the grip. Amounts are exported in `weather_change.gd`.
- Checked: dry to rain and rain to dry in a race with three opponents, the computer driving your car: the road went from dry to fully wet and back in steps, your car and the opponents followed, nobody left the road because of it, and starting again brought the chosen weather back.

## 2026-12-24, step 39: the game quits without crashing
- Godot crashed every time the game quit (exit code 139), and the tools that run the game had to be judged by what they printed. The cause: a lambda connected to `Input.joy_connection_changed`. `Input` outlives every script, so the lambda was still there when the scripts were freed. It is a method now, which Godot disconnects by itself.
- The cars prepared in the background (`car_parts.gd`) made Godot hang or crash when it shut down in the middle of one. Closing the window or choosing Quit now asks that work to stop, lets frames run until it has, then quits. Tools that run the game skip the preparation; `grid_time.gd` starts it itself.
- Godot 4.8 (stable since 2026-12-10) is the version of the project again, everywhere. An editor of 4.7.2 had rewritten 262 import files and `project.godot`; that is undone, and 4.8 only adds three default settings to the import files of the newer cars. The physics baseline is made with 4.8: after 15 s the cars stood at most 10 cm from where 4.7.2 left them, at the same speed, so the lap times stand. Checked with 4.8: all scripts, the physics twice, and four cars in the rain on both circuits, not once off the road.
- `tools/measure_brakes.gd` measures how hard each car really stops when the computer brakes fully, from 80 to 30 km/h on Silverstone's longest straight, dry and wet, and sets `driver_brake` where that is less than the computer planned with. Nine cars stop shorter than their `brake_accel`: Maserati 3.7, S 500 3.4, Porsche 3.3, C DTM 3.7, Astra DTM 3.9, M3 3.4, Hoonicorn 3.3, Aventador 3.3, and the Challenger keeps 3.0. The garage still shows `brake_accel`. The other twelve, the heavy ones too, stop harder than planned and need nothing.
- `tools/check.sh` now wants a clean exit as well as the verdict. Checked: the game, `check_scripts.gd`, `physics_check.gd`, `off_road.gd` and `check_line.gd` all exit with 0; closing while cars are being prepared too, three times each.

## 2026-12-23, step 38: qualifying, track limits, replays, vibration, and a cleaner repository
- **Qualifying**: a card on the race screen. Before a race with opponents you drive three laps alone (the first from the grid). Your best lap without a cut is put among the laps the opponents would set: their measured lap on this circuit in this weather, slower by their skill, and a little luck. That decides your place on the grid. One player only, and not online.
- **Track limits** (`track_limits.gd`): a cut is all four wheels off the asphalt and kerbs for 0.3 s above 36 km/h, but not after a crash. A lap with a cut never counts as a best lap. In a race the first two cuts are warnings, and every cut after them adds 5 s at the finish, shown in the results. Only people are judged: the computer's trips off the road are mistakes, not cuts.
- **Replays** (`replay.gd`): every car of a race is recorded from lights out to the flag, 30 times a second. REPLAY on the results screen plays it back with the cinematic camera and no HUD. Esc stops it and the results come back. Checked: a 147 s race played back with your car never more than 1.75 m from where it really was.
- **Online**: hosting asks the router to open UDP port 24680 by itself (UPnP), and the lobby shows the address for friends on the internet. If the router won't, it says so and names the other ways. Online cars no longer drive through each other: each computer pushes its own car out of the others, softly (`contact_spring`, `contact_damping` in `rivals.gd`). Checked: driving into a car standing on the road at 50 km/h moved the car aside and kept it upright, and never jolted it harder than 7 g.
- **Suzuka's last chicane in the rain**: 18 of the 21 cars driven by the computer left the road there (40 times in one lap each). The braking zone goes over a crest and down a 3 to 5 % slope, and the computer planned its braking as if the road were flat. It now counts the slope (later uphill, earlier downhill), and on a wet road it plans with 85 % of its braking, as cars stop shorter in the wet than their cornering grip says. The racing line there follows the real edges of the asphalt (`make_line_suzuka.py`). The Challenger and Porsche get a braking value of their own for the computer (`driver_brake`), as they really stop shorter than their numbers say; the garage keeps showing their brakes as before. Checked: all 21 cars, one lap each, Suzuka dry and rain and Silverstone rain, not once off the road.
- **Gamepad vibration** (`rumble.gd`, a setting under Driving): a jolt in crashes, a buzz on kerbs, a shake off the road and a flutter when the tyres slide.
- **Faster start**: the opponents' cars are taken apart while you are in the menus, on another thread, and a second car of the same kind takes 10 to 50 ms instead of a full build (`car_parts.gd`). It pauses while you press keys, so the menus do not stutter. The first grid with nine opponents went from 18 to 19 s to about 6 s after a short wait in the menus.
- Ultra shadows use the medium soft filter: 35.6 instead of 43.8 ms a frame at midday on a slow card, and hardly different to look at (`tools/profile_shadows.gd`).
- The Scania bus model has a licence that does not allow a public copy, so it is no longer in the repository, nor in its history. Cars whose model is missing are hidden in the garage. Opponents and online players with that car are shown as another car of the same class. The README says how to build the bus yourself.
- Models, pictures, sounds and fonts are stored with Git LFS. A clone needs Git LFS installed.
- Names: the project is called REDLINE everywhere. The main scene is `game.tscn` and its script `game.gd` (were `node_3d.tscn` and `test_track.gd`). Settings, records and photos from the old save folder are copied over once.
- `tools/check.sh` runs before a commit: every script must compile (`check_scripts.gd`), and four cars driven for 15 s in dry, wet and snow must end up within 1 mm of `physics_baseline.json` (`physics_check.gd`). New tools: `off_road.gd` (where the computer leaves the road), `grid_time.gd` (how long the grid takes to load). `check_line.gd` works again with the new ground materials.

## 2026-12-22, step 37: a camera crew, sound with distance, and less stutter
- The Trackside camera is now Cinematic (`film_director.gd`) and has eight kinds of shot instead of one: tripod with a long lens, low at the kerb, crane, a rail beside the road, helicopter, a car alongside, a circling drone and a camera at the wheels. It never takes the same twice in a row and likes other shots in corners than on straights. B asks for another shot. When an opponent is where a travelling camera should be, it cuts to another one.
- In that view the car is heard from where the camera is (`hearing.gd`): quieter and duller with distance, from the left or right, louder from behind, and its pitch falls as it goes past (Doppler). Each player's car has two sound buses of its own for this. Opponents had the Doppler effect already, but as if your camera stood still; now its speed counts too.
- Birds and crickets (`nature_sounds.gd`) sit in places beside the road, sing for a while from different parts of the recording and rest. Wind and engine drown them: nothing is heard of them at speed, and they return slowly when it is quiet. The crowd is quieter at speed too.
- Fixed: the loops for road, wind, kerbs, spray, grass, gear whine and turbo, and the tyre squeal, were cut off early, as their end was worked out for uncompressed files.
- `car.gd` (1118 lines) is now the driving only (672); how a car looks is in `car_body.gd`, taking its model apart in `car_parts.gd`. `menu_system.gd` (1296 lines) is now the way through the menus (654); its large screens are `race_setup.gd`, `weather_picker.gd`, `garage_panel.gd`, `season_panel.gd`, `online_panel.gd` and `settings_panel.gd`.
- Less stutter: the grass blades came all in one frame some seconds into the first race and now come 25 blocks at a time; the recordings of gear changes stay in memory. Less work in every frame: hidden menu cards, the road on the minimap, silent engine loops, and the grip under each wheel, which is only looked up when the ground or the weather changes.
- Checked: four cars in three kinds of weather end up in exactly the same place as before after 15 seconds each. Ten cars, High, 1080p, by day, old and new in turn on a busy computer: the slowest 1 % of frames went from 72 and 111 ms to 48 and 46 ms.

## 2026-12-21, step 36: everything beside the engines makes a sound
- Tyres on each ground, heard wheel by wheel: road roar that grows with speed, a kerb rumble whose knocks come faster the faster you go, grass, gravel and snow. Wind from about 100 km/h, spray in the wet. From the cockpit the wind and spray are muffled and the gearbox is near.
- Race cars whine with straight-cut gears. Cars with a turbo (Hoonicorn, Raptor, Evoque, Tucson, Smart, DAF, LCT, bus: `turbo` in `car_spec.gd`) whistle with boost and blow off when you lift. Gear changes clunk, the handbrake ratchets, the springs thump on landing, and the lorry and bus hiss when their air brakes let go (`air_brakes`).
- Crashes are real recordings now, hard, middle or a light bump by how hard the hit is, and the body grinds when it slides along a wall or another car.
- A crowd in the grandstands, heard where the people really sit, that cheers at lights out and at the flag. Birds by day, crickets at night, both quieter in rain and snow. Rain is a recording too, muffled through the roof in the cockpit, with thunder now and then in heavy rain.
- Menus tick when you move, click when you choose and go back, and option rows tick when changed. A lap rings a bell, a best lap three, the finish four. The start lights use the same files.
- Four volume sliders under Audio: engines; tyres, road and crashes; crowd, weather and nature; menus and signals. Each is a sound bus of its own.
- `tools/make_sounds.py` makes them all into `audio/fx/`: what is mostly physics or a plain tone is made from nothing, the rest is cut from 19 CC0 recordings on freesound.org, which it downloads into `sources/sounds/` (not in the repository). The README lists them.

## 2026-12-21, step 35: a tidy folder, cinematic pictures and a new README
- The project folder had 1500 files at the top. Scripts are now in `scripts/` (car, sound, race, track, effects, ui), shaders in `shaders/`, and every model with its textures in `models/cars/<car>/` or `models/tracks/<track>/`. All paths in the game and the tools point to the new places. Two old tyre sounds nothing played are kept in `sources/`.
- `tools/cinematic.gd` takes pictures of the real game: computer drivers race and a camera rides along, pans from the trackside or waits on the grid, with the game's own motion blur. 33 of them are in `screenshots/cinematic/`, both circuits, all 21 cars and all twelve looks.
- The README starts with those pictures, says what the game has and how to play it, lists all 21 cars with their weight and lap, and explains the tools.

## 2026-12-20, step 34: six new vehicles, three of them heavy
- Lamborghini Aventador SVJ, race class, 1650 kg, four-wheel drive, 770 hp.
- Derby Car, road class, 1550 kg: a rusty muscle car with flames. Five more bodies (Toxic, Ghost, Wasp, Blood, Blue devil) keep its rust.
- Mazda MX-5 NA, road class, 960 kg, tuned to 135 hp. Its pop-up headlamps open when the lights go on (`popup_degrees` in `car_spec.gd`).
- A new class, heavy vehicles: DAF CF 75 lorry (6200 kg), LCT 3000 box van (3000 kg) and Scania city bus (9500 kg, right-hand drive, with its windows, seats and destination sign). All three have about twice their real power so a lap does not take for ever.
- `tools/build_cars.py` (with `tools/model_kit.py`) makes their files: real size, nose forward, and the wheels, lamps, exhaust and glass that shared one material with the body made parts of their own.
- Race liveries for the Aventador, MX-5, lorry and van (`tools/make_wraps.py`; a wrap can now cover a larger vehicle, `wrap_scale`). Recoloured bodies for the derby car and the bus (`tools/make_liveries.py`).
- Engines from the simulator: the Aventador's V12 and the MX-5's 1.6 as they are, a worn-out big block for the derby car, and diesels for the lorry (Cat C15), van (Cummins 6.7) and bus (Scania V8). The fifteen engines before are unchanged. `tools/make_engine_sounds.js` can now make only the engines named, and runs on Windows with Node (`tools/gjs_for_node.mjs`).
- Long and wide vehicles: chase cameras stay further back (`chase_back`), the garage stage grows and the camera rises for them, and computer drivers keep room for each other's length and width. With normal cars alone the gaps are as before.
- Measured laps, Silverstone, dry / wet / snow: Aventador 137.3 / 152.3 / 175.2, Derby 161.7 / 179.3 / 207.9, MX-5 166.4 / 181.6 / 203.9, DAF 187.7 / 205.5 / 231.8, LCT 192.5 / 208.8 / 232.4, bus 198.4 / 216.8 / 244.5. Suzuka: Aventador 137.8 / 156.9 / 180.4, Derby 162.5 / 184.2 / 214.2, MX-5 168.2 / 183.1 / 209.2, DAF 189.5 / 208.3 / 240.5, LCT 194.7 / 211.5 / 240.5, bus 201.5 / 223.7 / 254.7. Medals exist for all six. None of them leaned past the limit.
- The computer drove the Aventador into the snow at Suzuka's last chicane and stayed there; it now plans its braking with 3.8 m/s² instead of 4.0. `tools/measure_laps.gd` takes `to=` beside `from=`.
- A race of the bus against nine heavy vehicles: all on the road and upright after 90 seconds.
- Online needs the same version on every computer again (more cars).

## 2026-12-19, step 33: every car has an engine of its own
- All 15 cars play engines computed with the simulator, unfiltered and with real gear changes up and down through every gear. Before, 15 cars shared three recordings.
- As the simulator has them, with the car's own gears and redline: Challenger (Shelby Cobra 427), Raptor R (Hellcat 6.2 supercharged), Porsche (911 GT3), Hoonicorn (Mustang 427), C DTM (NASCAR V8).
- Built from the nearest one: M3 GTR and Astra DTM (high-revving race V8s with straight-cut gears), Maserati (twin-turbo V6), S 500 (quiet V8), Evoque and Tucson (turbo fours), Golf, Zafira and Twingo (free-breathing fours), Smart (turbo triple).
- Opponents play the engine of their own car too.
- The player of the old recordings, its filter and its loops are gone. The cracks on lift-off are still the recorded ones.
- Settings per engine: `ENGINES` in `tools/make_engine_sounds.js`. It needs about seven minutes for all of them.

## 2026-12-19, step 32: the Hoonicorn sounds like the simulator
- Its first computed sound was too far from the original: overdrive, echo and stereo were gone, the exhaust was changed, and the game's own filter lay on top.
- Now the engine and the mixer stand as on the simulator's page, and nothing is filtered afterwards (`sim_engine.gd`). Only the wind is left out, the game has its own.
- 35 loops instead of 19. All begin at the same place of the crankshaft and run in step, so going from one to the next does not smear.
- Real gear changes: 20 recordings, up and down through every gear, with the throttle closing, the clutch biting and the jolt after it.
- Compared with a pull on the simulator's own engine: the same balance from bass to hiss within about 1 dB.

## 2026-12-19, step 31: the Hoonicorn's own engine
- The Hoonicorn no longer shares the V8 recording. Its 19 loops are computed with the engine simulator by @probabletrain (with permission): a 427 stroker V8, opened up and revving to 7600, at nine exact engine speeds with and without throttle.
- `tools/make_engine_sounds.js` makes them, and can make any other engine from its cylinders, layout and exhaust.

## 2026-12-19, step 30: five new cars and a new stage
- The garage is a dark hall now: a pleated black curtain, polished black tiles and long soft lamps that the lacquer mirrors (`showroom.gd`, `curtain.gdshader`, `stage_floor.gdshader`, `stage_lamps.gdshader`). Name and numbers stand on the left without a box. All car cards were made again.
- BMW M3 GTR, race class, 1250 kg. Comes with two liveries taken from two other models of the same car and laid around this one.
- Hoonicorn, race class, 1360 kg, four-wheel drive.
- Ford F-150 Raptor R, road class, 2710 kg, four-wheel drive. The engine under its closed bonnet was left out (52,000 triangles).
- Smart Fortwo and Renault Twingo, road class, both tuned to about 100 hp so a lap does not take for ever.
- The Twingo's model was very plain. `tools/detail_twingo.py` gives it see-through windows with a coloured cabin, tyres with tread, metal rims, drawn lamps under clear lenses, readable plates, fog lamps, side indicators, a high brake light and an exhaust.
- New race liveries for the Raptor, Smart and Twingo.
- Measured laps, dry, Silverstone: Hoonicorn 137.6, M3 139.3, Raptor 164.4, Twingo 173.0, Smart 176.3. Medals exist for all five on both circuits in dry, rain and snow.
- Wild runs: none of the five rolled over (most tilt 34 degrees). The physics of the other cars did not change.
- `tools/prepare_cars.py` turns the downloaded models into the game's files.
- Online needs the same version on every computer again (more cars). A championship that is already running gets a different mix of opponents' cars.

## 2026-12-18, step 29: championship, medals, showroom, liveries, snow
- Championship: five races over both circuits (midday, golden hour, rain, night, snow) against the same nine drivers. Points 25-18-15-12-10-8-6-4-2-1. Saved after every race; difficulty, cars and race length are chosen before the first one.
- Time trial: gold, silver and bronze times for every car, circuit and kind of road. Gold is the computer's lap at full skill (measured with `tools/measure_laps.gd`), silver 3 % and bronze 8 % slower. The next medal stands beside the lap times, in practice too.
- Car selection: the car turns on a dark stage with a ring of light and a mirror floor, the cars stand below with a picture each, in the colour you chose. Bars compare pace, power, corners and brakes.
- A race livery for the seven cars that had none, drawn by `tools/make_wraps.py` and laid around the body by `car_wrap.gdshader`.
- One screen for time and weather: midday, golden hour or night, each clear, overcast, in rain or in snow.
- Snow: white ground and frosted trees, flakes, powder behind the wheels, tracks that stay. Grip on snow, as a share of dry asphalt: road 0.52 (rain 0.74), kerbs 0.42 (0.62), grass 0.30 (0.36), sand 0.36 (0.42). Dry and wet are unchanged: the test lap is still 137.40. A lap in the snow takes about 20 to 35 % longer than a dry one. Best laps in snow are kept apart.
- Wild runs in the snow with all ten cars: none rolled over.
- Fixed: online play did not connect when the game was started normally.
- Online needs the same version on every computer again (more weather to choose from).

## 2026-12-18, step 28: life beside the track
- People in the grandstands, up to 26,000 at Silverstone and 20,000 at Suzuka. Everyone sits on a real seat or step of the model, some blocks are full and others nearly empty. Fewer come in the rain.
- Braking boards, 200, 100 and 50 metres before the corners that need real braking. They fall over when hit and are put up again once everybody has gone.
- Marshal posts behind the barriers, about every 290 m. Their light panels work: they flash yellow when a car has stopped or crawls on the stretch ahead, then show green for five seconds.
- Blades of grass along the road, in the colour of the ground below them. Off at low quality; seen further away at high and ultra.
- Driving is untouched: the test lap is the same to the millisecond.
- Amounts are exported in `crowd.gd`, `braking_boards.gd`, `marshal_posts.gd` and `grass_blades.gd`.

## 2026-12-18, step 27: the car comes alive
- Brake discs heat up with the energy the brakes take out and glow from dark red to orange, the front ones more, then cool in the wind. The Challenger has drums, so nothing shows.
- The spokes smear into a disc from 25 km/h on, fully from 85 km/h. Each car's smear is measured from its own rim: how much of every ring is metal, its colour and how far out it lies.
- The body leans out of corners, dives under braking and squats under power: race cars a little, road cars clearly. The roof, bonnet and cockpit cameras move with it.
- Only looks: lap times are the same to the millisecond, and frame times did not change.
- All amounts are exported in `car_motion.gd`: Body, Brake discs, Wheel blur.

## 2026-12-18, step 26: online play
- Main menu > Online: host a race, or join one by the address the host sees in the lobby. Up to eight players, each with their own car and colour.
- The host chooses circuit, conditions and laps. Everybody loads them, and the start lights wait until the last one is ready (60 seconds at most).
- Every computer drives its own car and sends it 30 times a second. The others are real cars on your track (wheels, lights, smoke, engine) but there is no contact with them, and no computer opponents.
- The race goes on while a menu is open. Results fill in as the others finish.
- It uses UDP port 24680. On a home network nothing needs setting up; over the internet the host has to forward that port on the router.
- Measured with three copies on one computer: lights out within 4 ms, other cars usually within half a metre. With 60 ms delay each way and 3 % lost packets: about 2.5 m behind, 0.16 m sideways at most in 98 % of samples.
- Set in `net.gd` (port, players, how often it sends) and `remote_driver.gd` (how firmly a car is pulled to its place).
- Screenshots: `tools/capture.sh` no longer stalls (NVIDIA driver and headless compositor waited for each other).

## 2026-12-18, step 25: split screen and gamepads
- Main menu > Split screen: two players, player one in the top half and player two in the bottom half. Each has a camera, HUD, lap times and car of their own; player two's car is chosen at the top of the race screen. Up to nine opponents can join.
- Player one drives with W A S D, player two with the arrow keys and Enter for the handbrake. All of it can be changed on the controls page.
- Gamepads work, alone and in split screen: triggers, left stick, A handbrake, bumpers to shift, Y camera, right stick pressed to look back, X flip, Back to the track, Start pause. With one gamepad player two has it; with two, each player has one.
- Once one player has finished, the other has 45 seconds left (`finish_grace` in `race.gd`). The results name the player who won.
- In split screen the standings list the three cars around you, motion blur is off and there is no ghost.
- Frame time on the Quadro M3000M, High, 1080p, 11 cars: 22 to 29 ms by day, 32 to 38 ms at night and in rain.
- Set in `split_screen.gd`: HUD size in a half, width and colour of the line between them.

## 2026-12-18, step 24: photo mode
- Pause menu > Photo mode: the HUD goes away and a free camera circles the frozen car. Drag the mouse or use the arrows to go round and up, W / S (or the wheel) for closer and further, Z / X for a longer or wider lens, H hides the help line.
- Enter saves the picture as a PNG in the user folder (`photos/`), with a short white flash and the path shown for three seconds. The help line is not in the picture.
- The camera never goes below the road. Esc goes back to the pause menu.
- All amounts are exported in `photo_mode.gd`: distances, lens range, turning speeds, smoothing, folder.

## 2026-12-18, step 23: sector times
- Every lap falls into three sectors of about the same length. Three thin bars under the running time fill as you drive: white for a sector faster than your best, red for a slower one. For four seconds after each one the difference shows at the top right ("S2 +0.214"); the first time round it shows the sector time itself.
- Best sectors are kept from the laps that count, per car, weather and circuit like the best lap, and saved beside it (`.sectors` files in `best_laps/`).
- Checked on both circuits: the three sectors add up to the lap time to the thousandth.
- Set in `lap_panel.gd` under Sectors: how long the difference stays, the height of the bars and the gap between them.

## 2026-12-18, step 22: Suzuka
- A second circuit: Suzuka, 2001 layout, figure of eight with the bridge. Choose it at the top of the race screen; the game builds the world again behind the black screen and comes back to the race screen. The choice is saved.
- Its racing line is 5,804 m long (the real lap is 5,807 m), made from the road itself by `tools/make_line_suzuka.py`. The model had holes in the asphalt on three straights; `tools/fix_suzuka.py` fills them.
- Grass, sand, kerbs, walls and rain work as at Silverstone: the model's numbered materials are mapped onto the same surfaces. The car is never placed on the bridge when it should be under it.
- Best laps and ghosts are kept per circuit. Silverstone's saved laps keep working.
- Its trees are drawn cut out and dull, so they stay green in the distance instead of turning pale blue at night and in the rain.
- The weather cards on the race screen show the chosen circuit.
- The model's sponsor boards (real brands, one for cigarettes) now carry the game's name in the HUD's red, black and white.
- The pit wall, the walls beside the road under the bridge and the grass inside the last chicane were not solid; now they are.
- The grid stands straight inside the white lines and the start line runs square across the road (the pit exit beside Suzuka's grid had thrown both off).
- Fixed: at Suzuka every car fell through the road after the editor imported the model again. The import step read `circuit.gd`, which needs the rest of the game and did not load there, so the model was saved without collision. The surface tables now live in `track_surfaces.gd`, which needs nothing else, and the game reports an error if a circuit has no collision.
- Checked: computer laps dry and wet in six cars (dry: Maserati 2:17.5, Porsche 2:20.6, Golf 2:51.5), 800 wild runs without a roll-over or a fall, a race with nine mixed opponents, all five looks. Frame time at High, 1080p: about 25 ms by day, 31 ms at night.
- Silverstone is unchanged: the same lap times to a tenth.
- Fixed: an error every frame for opponents whose car has no exhaust crackle.

## 2026-12-18, step 21: exhaust sound
- Real pops: 16 cracks cut from the flat six recording (12 small, 4 loud bangs) replace the made-up ones. Pitch varies by only 12 %, so they still sound real.
- A crack on 9 of 10 upshifts as the ignition cuts, a burble after most downshifts under braking, and a burst after almost every lift-off above 3,500 rpm.
- The flat six's and the V8's low-rev loops last half a second instead of 0.2 s; the short ones buzzed. Four loops now cover 3,700 to 6,900 rpm on the flat six.
- Gear changes take as long as the car's own gearbox: a short, shallow cut in race cars, a slower clutch dip in road cars. No clumsy shifts in race cars.
- Opponents crackle on lift-off and upshifts, heard from where their car is.
- From the cockpit the engine and pops are duller and a little quieter; the bonnet camera is in between.
- All loops were checked for clicks where they start over: none.

## 2026-12-18, step 20: new speedometer
- No round dial any more: a flat panel in the style of the lap times, bottom right.
- A straight rev bar on top fills to the right, turns red 1,000 rpm before the redline and blinks at the limiter; thin cuts mark every 1,000 rpm.
- The gear sits on a red tab that flashes white when it is time to shift, and grows for a moment at each change.
- Speed is the big number, in digits of equal width with faint zeros in front, so it does not wobble while counting.
- Two leaning bars at the right show brake (red) and throttle (white).
- All of it is set in exported values in `speedometer.gd`.

## 2026-12-17, step 19: mixed races and a resolution setting
- On the race screen: opponents in the "Same car", cars of "My class", or "All cars".
- Two classes: race cars (both DTM cars, Maserati, Porsche) and road cars (the other six). Each car says which (`race_class`) and how fast the computer laps in it (`lap_seconds`, measured).
- Every model comes once before any comes twice; the fastest start at the front.
- In "My class" faster cars are driven with more care, so each car can win against its class. In "All cars" everybody drives flat out: a Golf among DTM cars finishes far back.
- The results show which car everybody drove when they differ. Engines of quiet cars are quieter.
- The black screen says "Getting the cars ready" while other models load. The first time takes up to half a minute (shaders are built once), then a few seconds.
- Settings > Video > Resolution: 60 to 100 % of the screen, on its own. 100 % is the default; quality no longer lowers it. 80 % saves about 5 ms a frame.
- Frame time with ten mixed cars, High, 100 %, 1080p: about 25 ms by day, 31 ms at night.

## 2026-12-17, step 18: four more cars
- Mercedes C-Class DTM (2011): 4.0 V8, 480 hp, 1,120 kg. 0-100 in 2.6 s, computer lap 2:11.
- Opel Astra V8 DTM (2003): 4.0 V8, 450 hp, 1,080 kg. 0-100 in 2.7 s, computer lap 2:13.
- VW Golf GTI Mk2 (1992): 1.8 16V, 139 hp, front-wheel drive. 0-100 in 8.0 s, computer lap 2:50.
- Hyundai Tucson L (2022): 1.5 turbo, 200 hp, front-wheel drive. 0-100 in 8.2 s, computer lap 2:55.
- The DTM cars come in their team livery and four recoloured ones (`tools/make_liveries.py`); opponents use them all.
- The garage shows the cars in rows of five.
- Material names in a car's file can be exact (`$` at the end), and lamps can light up through their own picture.
- The Golf's and Tucson's models may not be used commercially (CC BY-NC-SA 4.0).

## 2026-12-17, step 17: Range Rover Evoque
- Sixth car: the 2011 three-door Evoque. 2.0 turbo, 340 Nm, 240 hp, 6 gears, 1,640 kg. 0-100 in 6.8 s, dry and wet alike.
- Four-wheel drive (`four_wheel_drive` in `car_spec.gd`): each wheel gets a quarter of the push. Nothing changes for the other cars.
- Colours: Firenze red, Fuji white, Colima lime, Mauritius blue, Ipanema sand, Orkney grey, Santorini black.
- Lamps painted on a picture behind clear glass can light up (`tail_picture_material`).
- The car names in the garage share the width of the screen, so six fit.
- Its model may not be used commercially (CC BY-NC-SA 4.0).

## 2026-12-17, step 16: Porsche 911 GT3 RS
- Fifth car: the 992 GT3 RS with a full cockpit. 4.0 flat six, 465 Nm, 525 hp, 7 gears, red line at 9,000 rpm, 1,450 kg, rear-wheel drive. 0-100 in 2.9 s, computer lap 2:20.
- Its own sound: 14 loops cut from a recording of a flat six.
- Colours: Guards red, Racing yellow, Lizard green, Shark blue, Ruby star, Arctic grey, Jet black.
- The rev counter goes to 10 for cars that rev past 8,500. The other cars keep their scale.
- Each car says which materials are its cabin (`cabin_materials`), so more of it is simplified from outside. Ten Porsches cost about as much as ten Maseratis.

## 2026-12-17, step 15: Mercedes S 500
- Fourth car: the W140 S-Class with a full cockpit. 5.0 V8, 470 Nm, 5 gears, 1,990 kg, rear-wheel drive. 0-100 in 6.4 s. It uses the V8 recording, deeper and muffled.
- It has colours of its own: Obsidian black, Brilliant silver, Smoke silver, Almandine red, Azurite blue, Malachite green, Bornite. Its opponents wear them too.
- Any car can now bring its own colours (`own_paints` in `car_spec.gd`). Long names on the cards get smaller instead of being cut off.

## 2026-12-17, step 14: resolution per quality level
- The 3D view is drawn at 60 / 70 / 80 / 100 % for Low / Medium / High / Ultra (was 67 / 80 / 100 / 100) and sharpened. HUD and menus stay at full resolution.
- Ten cars at 1080p on High: 22.4 -> 17.8 ms by day, 27.5 -> 21.1 ms at night, 28.9 -> 22.6 ms in the rain.

## 2026-12-17, step 13: Dodge Challenger
- Third car: a 1970 Challenger with its own V8 sound. Rear-wheel drive, 4 gears, 540 Nm, 1,700 kg. 0-100 in 4.3 s, about 212 km/h on the track.
- Cars can have their own recording (`sound_set`, `EngineSound.SETS`). `tools/make_engine_loops.py` cuts seamless loops out of a recording.
- Opponents sound like the car they drive.
- Cars of one kind share their wheels, which get simpler further away: 4.45 -> 3.55 million triangles with ten Maseratis.
- The other two cars drive exactly as before (same lap times).

## 2026-12-17, step 12: frame rate (in progress)
- The track is cut into 150 m tiles when it is imported, and the ground needs fewer texture lookups. The cabin is simpler from behind.
- Ten cars at 1080p: 25.1 -> 23.7 ms by day, 32.3 -> 30.3 ms in the rain, unchanged at night (28.3 ms).
- `tools/profile.gd` measures what each part of the picture costs.
- Fixed: motion blur did nothing but print errors when anti-aliasing was off.
- Fixed: crash sparks turned into big orange squares in the motion blur.

## 2026-12-17, step 11: a full grid
- Up to nine opponents in your car model, each with its own colour and name. You start last. Choose how many and how good in the RACE menu; practice is alone.
- They overtake, defend nothing, and take risks: late braking and squeezing past. Stuck cars turn round or are put back on the road.
- Crashes: sparks, dust and a crunch. At high speed a touch can spin both cars.
- Your place, the order and the gaps are top left; opponents are on the minimap; the results show the finishing order. No ghost in these races.
- Feel: after a hard hit by another car, rear grip drops by up to half and the spin guard is off, for at most 1.6 s. Otherwise unchanged (30 test manoeuvres identical).
- Night: the moon casts no shadows and floodlights reach less far. With ten cars on the grid a frame went from 50 to 37 ms.

## 2026-12-17, step 10b: a computer driver
- `racing_driver.gd` drives a car with the same pedals, steering and grip as the player. Not visible in the game yet.
- Flying laps, without leaving the road: Maserati 2:17 dry, 2:34 wet; Zafira 2:58 dry, 3:13 wet.
- New numbers per car, `corner_accel` and `brake_accel`, are only used by the computer to plan its speed.
- `car.gd` takes its inputs from `driver` if there is one. How the cars drive is unchanged.

## 2026-12-17, step 10a: a real racing line
- The old line ran through run-off areas and made a U-turn near the pit entry: 136 of 1387 points were off the asphalt.
- The new one is computed from the white lines of the road: 5,894 m around (the real circuit: 5,891 m), no point off the asphalt.
- It also stores the room to the white line on both sides, for the computer drivers.
- The minimap, lap gates, floodlights and "put back on track" follow the new line. The grid is centred on the road.

## 2026-12-17, step 9: effects
- Smoke, dust and spray share one ragged cloud (`puff.gd`, `puff.gdshader`). It is lit from above, follows the car for a moment, and fades close to the camera.
- Tyre smoke gets thicker the harder the car slides.
- Grass and gravel throw up dust and small bits, each in its own colour. In the rain only dark bits fly.
- Every wheel leaves a track in grass and gravel.
- In the rain all four wheels throw spray, the rear ones most.
- Exhaust pops are orange flames instead of two white blobs.
- No change to how the cars drive.

## 2026-12-17, step 8: track details
- Start line and ten grid boxes are painted onto the road and follow it; the old line floated. The race starts from pole position, left of the middle.
- Grass and gravel are laid out in real metres, so they are no longer stretched. Kerbs got grain.
- The strip along the road is grey concrete instead of sand-coloured.
- Grip: that strip counted as gravel. It now has the numbers of a kerb: grip 0.45 -> 1.0 dry, 0.42 -> 0.62 wet, no more drag.
- Guard rails and other outdoor metal are dull, so the sun no longer flashes on them in white blobs.
- Night: nearly half of the lap had almost no floodlight. Masts now stand every 45 m all the way round, and are balanced so the road is evenly bright.

## 2026-12-17, step 7: ghost car and saved best laps
- The best lap of every car is saved (user://best_laps), separately for dry and wet, and survives closing the game.
- A see-through car drives that lap again beside you. It fades out when it is closer than 11 m, so it never hides the road.
- The HUD shows the gap to it at your place on the track: + (with a red mark) is behind, - is ahead.
- Settings > Driving > "Ghost of your best lap" switches it off.
- A lap in which the weather changed between dry and wet can't become the best one.
- Motion blur can keep two cars sharp.

## 2026-12-17, step 6: grip depends on the surface
- Every wheel reads the ground under it. Share of the car's dry-asphalt grip, in `Circuit.FEEL`:
  asphalt 1.0 dry / 0.74 wet, kerb 1.0 / 0.62, grass 0.50 / 0.36, sand 0.45 / 0.42.
- Grass and sand also slow the car: 0.8 + 0.05 per m/s, and 1.5 + 0.16 per m/s (m/s²).
- Slippery ground limits acceleration and braking. Without TC 15 % of the remaining traction is lost to wheelspin,
  without ABS up to 20 % of the braking to locked wheels, so the aids are useful there.
- No squeal, smoke or rubber marks on grass and sand; little squeal on a wet road.
- On dry asphalt nothing changed (30 test manoeuvres with the Maserati, identical numbers).
- Measured, Maserati / Zafira: 0-100 wet 4.6 / 10.1 s (dry 1.9 / 10.1); 100-0 wet 116 / 139 m (dry 93 / 94).
- 1600 wild test runs, both cars, dry and rain: no roll-overs.

## 2026-12-17, step 5: a race with a start and an end
- Five red start lights with tones. They go out after a random wait; the car is held until then, but the engine revs.
- Race length: practice, 1, 3 (default), 5 or 10 laps, chosen above the conditions and saved.
- The HUD shows LAP 1 / 3 and announces the final lap and the finish.
- Results: every lap time, the fastest in red, and the total from lights out to the flag.
- Restarting waits behind the logo until the car stands on its wheels, so it no longer drops onto the grid in view.
- Driving physics unchanged.

## 2026-12-17, step 4: a second car, the 2002 Opel Zafira
- The garage has a row of cars above the paint. Each car keeps its own colour; the choice is saved.
- Everything that belongs to one car is now in `cars/*.tres` (`car_spec.gd`): model, size, engine, grip, lamps, cameras, sound.
- Opel Zafira 1.8: front-wheel drive, 125 hp, 5 gears. Measured: 0-100 in 10.1 s, 190 km/h, brakes from 100 in 94 m.
  400 wild test runs on the track: no roll-overs.
- Its model came with grey lamps and black glass; repaired in `finishes`. The badges share the rims' material and stay on the body.
- It borrows the Maserati's engine recording, deeper, quieter and more muffled. No flames or pops.
- The Maserati drives exactly as before (30 test manoeuvres, identical numbers).
- Found: Godot's standard air damping (0.1) is what holds the Maserati to 205 km/h. Unchanged, but now visible as `air_damping`.
- The best lap is cleared when another car is shown.

## 2026-12-17, step 3: cameras, race livery, deeper shadows, a car that stays on its wheels
- Seven cameras (C): chase, close, far, roof, bonnet, cockpit, trackside. B looks back. The last one used is saved.
- The chase cameras fall back under power, close in under braking, lean and look into corners, and stay out of walls.
- Motion blur: Off, Light or Strong (new default, a bit over twice as strong as before).
- A soft shadow under the car, stronger contact shadows everywhere, darker and less blue shade by day.
- The model's own race livery is in the garage. Its texture coordinates needed a correction the import drops.
- Physics, so the car no longer rolls over (400 wild test runs on the track: 14 roll-overs before, 0 now):
  - `suspension_max_force` 9000 -> 20000 N per wheel. The outer side used to sink until the car leaned on its floor.
  - `body_friction` 1.0 -> 0.15, and the collision box has cut edges: the car slides along walls instead of climbing them.
  - New upright help. Acts only beyond 7 degrees of roll or 14 of pitch; normal driving stays below 5.
  - `downforce_rear` 0 -> 0.3 m: downforce acts slightly behind the middle. Calmer tail above about 150 km/h.
  - Engine, brakes, steering, tyre grip and the handbrake drift are unchanged.
- `fall_limit` 40 -> 8 m: falling off the map puts the car back sooner.

## 2026-12-17, step 2: night, rain, motion blur, new interface, logo
- Two more looks: night (floodlights, headlights, stars) and rain (streaks, spray, wet road with puddles, sound).
  Rain is only visual: grip is unchanged.
- Motion blur on the surroundings while the car stays sharp. Settings > Video switches it off.
- Deeper shadows: contact shading (SSAO, from Medium up) and more contrast at midday.
- New asphalt, grass and sand surface. Glossy car paint, six colours to choose from.
- New menus in dark red, black and white: main menu around the car, conditions, garage, settings, pause.
- HUD in the same colours. The row of test numbers is now hidden behind F3.
- Restart and main menu no longer reload the whole game. The best time stays until you quit.
- Logo and app icon (`logo/`, made by `tools/make_logo.gd`); screenshots (`tools/make_pictures.gd`).
- Motion is now smoothed between physics steps (physics interpolation). No physics numbers changed.
- Low and Medium draw the 3D view at 67% and 80% resolution and scale it up.
- Frame times at 1080p, 2x MSAA, Quadro M3000M: High about 21 to 27 ms by day, 24 to 31 at night, 28 to 35 in rain.
  Medium is about 20 to 30% faster. Before this step High was 20 to 21 ms.

## 2026-12-17, step 1: lighting and atmosphere
- Three looks: midday, golden hour and overcast. Switch them in Settings > Video; values are in `looks/*.tres`.
- New sky with soft clouds and a sun disc, filmic (AgX) tonemapping, light haze, softer shadows.
- Graphics quality setting (low, medium, high, ultra). For now it controls shadows.
- High costs about the same as before (20 to 21 ms a frame at 1080p, 2x MSAA, Quadro M3000M). Ultra is much heavier.

## 2026-12-17
- First real run in Godot 4.8. All 17 scripts parse.
- Fixed: the main menu opened with the camera at the world origin, half under the road. It now starts behind the car.
- Fixed: key names caused an engine error on every menu refresh in headless runs.
- Added `tools/capture.sh` for screenshots without opening a window.
- Added ROADMAP.md, this file, and model credits in the README.
- No physics numbers changed.
- Not done: Git LFS. `git-lfs` is not installed, and both models are already in the pushed history.
