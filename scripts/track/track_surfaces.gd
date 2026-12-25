extends RefCounted
## Material names of the circuit models: what each surface is, and which get collision.
## Used by circuit.gd and by tools/split_track.gd during import. It must not use any other script, class
## name or autoload: if it fails to load while Godot imports a model, the model is saved without collision
## and every car falls through the road. Import the models again after changing it.

## Material names of other models that mean the same as a Silverstone one, so the tables in circuit.gd serve every circuit.
## Suzuka's materials are only numbered; what each is was found from its picture and where it lies.
const ALIASES := {
	"282_69": "asphalt", "282_64": "asphalt", "road_patch": "asphalt",
	"282_63": "asph_pitlane", "282_65": "asph_pitlane", "282_66": "asph_pitlane", "282_67": "asph_pitlane", "282_68": "asph_pitlane",
	"282_56": "grass", "282_57": "grass", "282_58": "grass", "282_60": "grass", "282_61": "grass", "282_62": "grass",
	"282_9": "grass", "282_59": "sand", "282_10": "curb_new", "282_7": "curb",     # 282_9: the green inside the chicane
	"282_1": "walls2", "282_2": "walls2", "282_5": "walls2", "282_27": "walls2", "282_52": "walls2", "282_53": "walls2",
	"282_38": "walls2", "282_90": "walls2",     # the bridge's side walls on the road below, the pit wall
	"282_8": "barriers1", "282_6": "tyreswall",
	# Spa. Its grass at the edges and its gravel run-offs are pictures laid along the road, so they keep their own
	# layout (grass_nm); only the plain grass and gravel are laid out evenly. "paint" is the painted run-off and lines.
	"asph.001": "asphalt", "asph_new.001": "asphalt",     # asph-grv: the grid
	"asph-pitlane-old.001": "asph_pitlane", "asph_pitlane_old.001": "asph_pitlane", "asph-pitlane-old-red.001": "asph_pitlane",
	"asph-grv.001": "asphalt", "road-ext-tile.001": "asph_pitlane", "parking.001": "asph_pitlane",
	"grass.001": "grass", "grass-ext-shad.001": "grass", "grass-side1.001": "grass_nm", "grass-side1b.001": "grass_nm",
	"grass-side2.001": "grass_nm", "grass-side4.001": "grass_nm", "sbancamento_d.001": "grass_nm", "top-ext.001": "top2",
	"sand_new.001": "sand", "sand.001": "paint", "construction_dirt.001": "grass_nm",
	"carpet.001": "paint", "carpet-full.001": "paint", "carpet-blue.001": "paint", "line.001": "paint",
	"doted_line.001": "paint", "diss2.001": "paint",
	"kerb_new.001": "curb", "curb_b.001": "curb",
	"walls.001": "walls2", "concrete-barrie-raw.001": "walls2", "concrete-barrie-red.001": "walls2",
	"jersey.001": "jersey", "barriers.001": "barriers1", "grails.001": "barriers1",
}

## The name circuit.gd's tables know a material by.
static func surface(material_name: String) -> String:
	var n := material_name.to_lower()
	return ALIASES.get(n, n)


# Surfaces that get collision, matched against the start of the material name (by tools/split_track.gd, so
# import the models again after a change).
const SOLID := ["asphalt", "asph_pitlane", "curb", "grass", "sand", "top2", "barriers1", "tyreswall", "walls2", "jersey", "paint"]
const NOT_SOLID := ["top2_refl"]
