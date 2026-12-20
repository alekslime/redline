#!/usr/bin/env python3
"""Makes the files of the Aventador, the derby car, the MX-5, the DAF, the box van and the bus from the downloaded models.
Their wheels, lamps and windows share a material with the rest; here each becomes a material of its own, so the wheels
can turn, the lamps can light up and the paint can change.
Usage: tools/build_cars.py <folder with the downloads> [name, name, ...]. Run it in the project folder. Needs numpy and Pillow."""
import os
import sys
import numpy as np
from PIL import Image
from model_kit import Model, outer, patch, pieces

GLASS = dict(colour=(0.10, 0.11, 0.12, 0.5), roughness=0.04, blend=True)
LENS = dict(colour=(0.8, 0.85, 0.9, 0.16), roughness=0.03, blend=True)
RUBBER = dict(colour=(0.13, 0.13, 0.135), roughness=0.9)


def lamborghini_aventador(m):
    m.stand("+x", 100, (-0.0009, 0))
    own = "Lamborghini_AventadorSVJRewardRecycled_2019"
    wheel, light = own + "_Wheel2A_3D_3DWheel2A_Material", own + "LightA_Material"
    # The rims reach 28 cm in front and 30 at the back; whatever goes further is tyre
    m.move(wheel, "Tyre", lambda q: outer(q, np.where(q.mid[:, 2] < 0, 0.319, 0.345)[0], (-1.35, 1.35)) > 0.31)
    m.move(wheel, "Rim")
    m.move("Lamborghini_AventadorLP7504Superveloce_2015CalliperGloss_Material", "Calliper")

    def bright(q):
        w, c = pieces(q), m.colours(q, 3)[:, 0]
        return np.array([c[w == i].mean() for i in range(w.max() + 1)])[w] > 0.35
    m.move(light, "Lamps_Front", lambda q: bright(q) & (q.mid[:, 2] < 0))
    m.move(light, "Lamps_Rear", bright)
    m.move(light, "Lamp_Housing")
    m.move("PLASTIC", "Exhaust", lambda q: (abs(abs(q.mid[:, 0]) - 0.285) < 0.06) & (q.mid[:, 2] > 1.97) & (abs(q.mid[:, 1] - 0.585) < 0.07))
    for old, new in (("RED_PAINT", "Paint"), ("PLASTIC", "Plastic"), ("PAINT_BLACK", "Gloss_Black"), ("RED_GLASS", "Red_Glass"),
                     ("ORANGE_GLASS", "Orange_Glass"), (own + "InteriorA_Material", "Cabin"), (own + "SeatBelt_Material", "Cabin_Belts"),
                     (own + "Window_Material", "Glass"), (own + "EngineA_Material", "Engine"), (own + "Carbon1_Material", "Carbon"),
                     (own + "Base_Material", "Underside"), (own + "BadgeA_Material", "Badges"), (own + "ManufacturerPlateA_Material", "Plate"),
                     (own + "Grille1A_Material", "Grille_1"), (own + "Grille2A_Material", "Grille_2"), (own + "Grille3A_Material", "Grille_3")):
        m.move(old, new)
    m.finish("Paint", (0.5, 0.5, 0.5), 0.0, 0.3)
    m.finish("Tyre", **RUBBER)
    m.finish("Rim", (0.30, 0.30, 0.31), 0.85, 0.32)
    m.finish("Calliper", (0.75, 0.55, 0.03), 0.1, 0.35)
    m.finish("Exhaust", (0.42, 0.40, 0.38), 0.9, 0.35)
    m.finish("Glass", **GLASS)
    m.finish("Red_Glass", (0.55, 0.01, 0.01, 0.45), 0.0, 0.05, blend=True)
    m.finish("Orange_Glass", (0.85, 0.4, 0.05, 0.5), 0.0, 0.05, blend=True)


def derby_car(m):
    m.stand("+z", 1.06, (0, 0.055), -0.0086)
    d = "Dodge_details"
    side = lambda q, a, b: (abs(q.mid[:, 0]) > a) & (abs(q.mid[:, 0]) < b)
    reach = lambda q: outer(q, 0.31, (-1.375, 1.375))
    m.move(d, "Rim", lambda q: (reach(q) < 0.21) & side(q, 0.87, 0.93))
    m.move(d, "Tyre", lambda q: (reach(q) < 0.34) & side(q, 0.68, 0.93))
    m.move(d, "Lamps_Front", lambda q: (q.mid[:, 2] < -2.02) & side(q, 0.58, 0.75) & (abs(q.mid[:, 1] - 0.63) < 0.085) & (m.colours(q, 0)[:, 1] > 0.6))
    m.move(d, "Lamps_Rear", lambda q: (q.mid[:, 2] > 2.2) & side(q, 0.365, 0.685) & (abs(q.mid[:, 1] - 0.77) < 0.035) & (m.colours(q, 0)[:, 2] < 0.42))
    m.move(d, "Details")
    m.move("Dodge", "Body")
    m.move("Dodge_inside", "Exhaust", lambda q: side(q, 0.38, 0.55) & (q.mid[:, 1] < 0.46) & (q.mid[:, 2] > 1.75))
    m.move("Dodge_inside", "Cabin")
    for name in ("Tyre", "Rim", "Lamps_Front", "Lamps_Rear"):
        m.materials[name].pop("alphaMode", None), m.materials[name].pop("alphaCutoff", None)


def mazda_mx5(m):
    m.stand("+z", 0.014594, (161.11, 95.18), 44.831)
    lamps = "Material.012"
    m.move(lamps, "Lamps_Rear", lambda q: q.mid[:, 2] > 1.645)
    m.move(lamps, "Side_Lamps")
    for old, new in (("002", "Paint"), ("001", "Trim"), ("013", "Chrome"), ("010", "Glass"), ("004", "Glass"), ("005", "Opening"),
                     ("008", "Lens"), ("009", "Lamps_Front"), ("014", "Tyre"), ("015", "Rim"), ("017", "Rim_Dark")):
        m.move("Material." + old, new)
    m.move("Trim", "Cabin", lambda q: (abs(q.mid[:, 0]) < 0.72) & (q.mid[:, 2] > -0.45) & (q.mid[:, 2] < 1.0) & (q.mid[:, 1] > 0.3))
    # The lids with the headlamps swing up about the hinge behind them when the lights go on (CarSpec.popup_degrees)
    for q in m.parts:
        if q.node.startswith("Cube.007"):
            q.hinge = ("Popup_Lamps", (0.0, 0.697, -1.447))
    m.finish("Paint", (0.5, 0.5, 0.5), 0.0, 0.3)
    m.finish("Trim", (0.17, 0.17, 0.175), 0.0, 0.7)
    m.finish("Cabin", (0.17, 0.17, 0.175), 0.0, 0.7)
    m.finish("Chrome", (0.85, 0.86, 0.88), 1.0, 0.12)
    m.finish("Glass", **GLASS)
    m.finish("Opening", (0.03, 0.03, 0.03), 0.0, 0.9)
    m.finish("Lens", **LENS)
    m.finish("Lamps_Front", (0.82, 0.84, 0.86), 0.6, 0.15)
    m.finish("Tyre", **RUBBER)
    m.finish("Rim", (0.62, 0.63, 0.65), 0.85, 0.3)
    m.finish("Rim_Dark", (0.06, 0.06, 0.065), 0.3, 0.6)


def daf_cf(m):
    m.stand("+z", 0.7, (0, -0.2655), -1.4251 - 0.7486)
    m.move("Phare", "Lamps_Front", lambda q: q.mid[:, 2] < 0)
    m.move("Phare", "Lamps_Rear")
    # The white panels of the cab take the paint; steps, bumper and grille keep their own colour
    m.move("Cr_Exterieur", "Paint", lambda q: m.colours(q, 15)[:, :3].mean(1) > 0.62)
    for old, new in (("Cr_Exterieur", "Cab_Trim"), ("Pneu", "Tyre"), ("Jante", "Rim_Front"), ("Jante_2", "Rim_Rear"), ("Vitre", "Glass"),
                     ("Cr_Interieur", "Cabin_Walls"), ("Interieur_2", "Cabin_Dash"), ("Interieur_3", "Cabin_Panel"),
                     ("Interieur_4", "Cabin_Roof"), ("Sige", "Cabin_Seats"), ("Retro", "Mirrors"), ("Cordon", "Air_Lines"),
                     ("Par_boue", "Mudguards"), ("Barre", "Fittings")):
        m.move(old, new)
    m.finish("Paint", (0.5, 0.5, 0.5), 0.0, 0.3)
    m.finish("Glass", **GLASS)


def lct_3000(m):
    m.stand("+x", 1, (0.2001, 0.005))
    tyre, lamp, glass = "RB1c_Tire_1k", "UCB_Lights_and_Glass", "UCB_Lights_and_Glass_Transperent"
    m.move(tyre, "Tyre", lambda q: outer(q, 0.356, (-1.6724, 1.6724)) > 0.3)
    m.move(tyre, "Rim")
    m.move(lamp, "Lamps_Front", lambda q: (q.mid[:, 2] < 0) & (q.mid[:, 1] > 0.79))
    m.move(lamp, "Lamps_Rear", lambda q: (q.mid[:, 2] > 0) & (m.colours(q, 3)[:, 1] < 0.03))
    m.move(lamp, "Lamps_Other")
    m.move(glass, "Lens", lambda q: (q.mid[:, 2] < -2.5) & (q.mid[:, 1] < 1.05) | (q.mid[:, 2] > 2.9))
    for old, new in ((glass, "Glass"), ("UCB_BOTTOM", "Chassis"), ("UCB_Interiors_2", "Cabin"), ("LCT13_07_Bodymat", "Paint"),
                     ("Numberplates_Misk_U", "Plates"), ("Carbadges_misc_U", "Badges")):
        m.move(old, new)
    m.finish("Paint", (0.5, 0.5, 0.5), 0.0, 0.35)
    m.finish("Glass", (0.05, 0.055, 0.06, 0.62), 0.0, 0.04, blend=True)
    m.finish("Lens", **LENS)
    m.materials["Rim"]["pbrMetallicRoughness"]["metallicFactor"] = 0.5


def scania_bus(m):
    m.stand("+x", 0.9, (0.3225, 0), 0.0103)
    body, inside = "Scania_L94UB", "Scania_L94UB_interior"
    picture, cabin = m.picture(0).convert("RGBA"), m.picture(5).convert("RGBA")
    holes = picture.getchannel("A").point(lambda a: 255 if a > 190 else 0)
    solid = picture.copy()
    solid.putalpha(holes)
    glass = Image.new("RGBA", picture.size, (14, 16, 18, 0))
    glass.putalpha(holes.point(lambda a: 0 if a else 150))
    cabin.putalpha(cabin.getchannel("A").point(lambda a: 255 if a > 190 else 0))
    glow = m.picture(2).convert("RGB")
    sign = Image.new("RGBA", glow.size)
    r, g, b = glow.split()
    sign.paste(glow, (0, 0), Image.merge("RGB", (r, g, b)).convert("L").point(lambda x: 255 if x > 40 else 0))

    m.move(body, "Wheels", lambda q: np.full(len(q), q.node == "Wheels_0"))
    reach = lambda q: np.hypot(q.p[..., 1] - 0.505, q.p[..., 2] - np.where(q.mid[:, 2] < 0, -3.096, 3.096)[:, None]).max(1)
    m.move("Wheels", "Rim", lambda q: reach(q) < 0.36)
    m.move("Wheels", "Tyre")
    m.move(inside, "Cabin")
    m.move(body, "Body")
    shell = next(q for q in m.parts if q.node == "Exterior_0")

    def sheet(name, boxes, **more):
        for box in boxes:
            q = patch(shell, box, 2048, **more)
            q.material = name
            m.parts.append(q)
    sheet("Lamps_Front", [(56, 1503, 105, 1536), (463, 1503, 512, 1536)], across=3, down=2)
    sheet("Lamps_Rear", [(1553, 1644, 1574, 1678), (2009, 1644, 2030, 1678), (1553, 1975, 1574, 2009), (2009, 1975, 2030, 2009)])
    sheet("Sign", [(155, 1675, 555, 1770)], across=10, down=3)
    for q in [q for q in m.parts if q.material == "Body"]:
        m.parts.append(q.take(np.ones(len(q), bool), "Window"))
    m.finish("Body", metallic=0.0, roughness=0.35, picture=solid, mask=True)
    m.materials["Body"]["normalTexture"] = {"index": 3}
    m.finish("Cabin", metallic=0.0, roughness=0.8, picture=cabin, mask=True)
    m.finish("Window", metallic=0.0, roughness=0.05, picture=glass, blend=True)
    m.finish("Sign", metallic=0.0, roughness=0.5, picture=sign, mask=True)
    m.added["Sign_Glow"] = glow
    m.materials["Sign"].update(emissiveTexture={"index": "Sign_Glow"}, emissiveFactor=[1, 1, 1])
    for name, rough in (("Tyre", 0.9), ("Rim", 0.45), ("Lamps_Front", 0.1), ("Lamps_Rear", 0.15)):
        m.finish(name, metallic=0.0, roughness=rough, picture=picture.convert("RGB"))
        m.materials[name]["pbrMetallicRoughness"]["baseColorTexture"]["index"] = "Plain"
    m.added["Plain"] = picture.convert("RGB")


SOURCES = {"lamborghini_aventador": lamborghini_aventador, "derby_car._free": derby_car, "mazda_miata_mx-5_na": mazda_mx5,
           "truck_daf_cf_75.310": daf_cf, "lct_3000_07-_low_poly_model": lct_3000, "brisbane_city_scania_l94ub_bus_rhd_free": scania_bus}

if __name__ == "__main__":
    for file, build in SOURCES.items():
        if len(sys.argv) < 3 or build.__name__ in sys.argv[2:]:
            model = Model(f"{sys.argv[1]}/{file}.glb")
            build(model)
            os.makedirs(f"models/cars/{build.__name__}", exist_ok=True)
            model.save(f"models/cars/{build.__name__}/{build.__name__}.glb")
            for part in sorted({q.material for q in model.parts}):
                p = np.concatenate([q.p.reshape(-1, 3) for q in model.parts if q.material == part])
                print("  %-14s %6d" % (part, len(p) // 3), p.min(0).round(2), p.max(0).round(2))
