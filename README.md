# redline
<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="logo/redline_light.svg">
    <img src="logo/redline_dark.svg" alt="REDLINE" width="520">
  </picture>
</p>

A racing game at Silverstone and Suzuka, made with Godot 4.8.

![Golden hour](screenshots/golden_hour.jpg)

| | |
|---|---|
| ![Midday](screenshots/midday.jpg) | ![Rain](screenshots/rain.jpg) |
| ![Night](screenshots/night_front.jpg) | ![Overcast](screenshots/overcast.jpg) |
| ![Cockpit](screenshots/cockpit.jpg) | ![Trackside](screenshots/trackside.jpg) |
| ![Opel Zafira](screenshots/zafira.jpg) | ![Opel Zafira on track](screenshots/zafira_race.jpg) |
| ![Suzuka](screenshots/suzuka.jpg) | ![Suzuka, under the bridge](screenshots/suzuka_bridge.jpg) |
| ![Snow](screenshots/snow.jpg) | ![Snow at night](screenshots/snow_night.jpg) |
| ![Main menu](screenshots/menu_main.jpg) | ![Car selection](screenshots/menu_garage.jpg) |
| ![Championship](screenshots/menu_championship.jpg) | ![Time and weather](screenshots/menu_weather.jpg) |

## Circuits
Choose one at the top of the race screen: Silverstone (2024 layout) or Suzuka (2001 layout, with its bridge where the track crosses itself).

To add a circuit, copy a file in `tracks/`, point it at the model and a racing line (see `tools/make_line_suzuka.py`), map the model's material names onto the known surfaces in `Circuit.ALIASES`, and add it to `TRACKS` in `game_settings.gd`.

## Cars
Choose one in the garage (up and down switch between cars and paint). Every car has a race livery.

| | Drive | Power | Top speed |
|---|---|---|---|
| Maserati GT3 | rear wheels | race engine | 205 km/h |
| Mercedes C-Class DTM (2011) | rear wheels | 480 hp | 240 km/h on this track |
| Opel Astra V8 DTM (2003) | rear wheels | 450 hp | 238 km/h on this track |
| VW Golf GTI Mk2 (1992) | front wheels | 139 hp | 177 km/h on this track |
| Hyundai Tucson L (2022) | front wheels | 200 hp | 176 km/h on this track |
| Range Rover Evoque (2011) | all four wheels | 240 hp | 185 km/h on this track |
| Opel Zafira 1.8 (2002) | front wheels | 125 hp | 190 km/h |
| Porsche 911 GT3 RS (992) | rear wheels | 525 hp | 234 km/h on this track |
| Mercedes S 500 (W140) | rear wheels | 320 hp | 196 km/h on this track |
| Dodge Challenger (1970) | rear wheels | 380 hp | 212 km/h |

Also in the garage: Lamborghini Aventador, Derby Car, Mazda MX-5 NA, and three heavy vehicles: a DAF CF lorry, an LCT 3000 box van and a Scania city bus.

On the race screen opponents drive your car, cars of your class (race cars, road cars or heavy vehicles), or all cars.

To add a car, copy a file in `cars/`, fill in its numbers (explained in `car_spec.gd`, measure `lap_seconds` with a computer lap) and add it to `CARS` in `game_settings.gd`.

## Best laps
The game saves the best lap of every car, dry, wet and in snow, and shows it as a see-through ghost to race against.

## Controls
All keys can be changed in Settings > Controls.

| Key | |
|---|---|
| W A S D or arrows | drive |
| Space | handbrake |
| Q / E | shift down / up (manual gearbox) |
| 1 / 2 / 3 | traction control / ABS / stability control |
| M | automatic / manual |
| C | next camera (chase, close, far, roof, bonnet, cockpit, trackside) |
| B | look back (hold) |
| T / R | back to the track / flip the car |
| F3 | test numbers |
| Esc | pause |

Split screen is on the main menu: player one drives with W A S D, player two with the arrow keys and Enter for the handbrake. Gamepads work too: triggers, left stick, A handbrake, bumpers to shift. With one gamepad player two has it, with two each player has one.

Online is on the main menu: one player hosts and gives the others the address shown in the lobby. It uses UDP port 24680, which the host has to forward on the router to play over the internet. There is no contact between cars online.

Photo mode is in the pause menu: drag the mouse or use the arrows to go round the car, W / S to come closer or go further, Z / X for the lens, Enter to save the picture (in the game's user folder, `photos/`), H to hide the help line.

## Credits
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
- Engine sounds: computed with the engine simulator at https://keir.is/revving by @probabletrain, used with permission (`tools/make_engine_sounds.js`). The exhaust cracks are cut from a recording of it
- Track: "Silverstone Circuit 2024 layout" by Dave Love SketchFab, https://sketchfab.com/3d-models/silverstone-circuit-2024-layout-bbaf4b12d5244c76998fd44f771fc0b3, CC BY 4.0
- Track: "Suzuka Circuit 2001 layout" by Dave Bored SketchFab, https://sketchfab.com/3d-models/suzuka-circuit-2001-layout-0b1085d93dfa4e81aab2c83c26bf185b, CC BY 4.0. Changed: holes in the road filled (`tools/fix_suzuka.py`), sponsor boards repainted with the game's name (`tools/suzuka_boards.py`), trees drawn cut out
- Font: Saira, SIL Open Font License (fonts/Saira-OFL.txt)
