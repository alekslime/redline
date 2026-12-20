class_name Racer
extends RefCounted
## One car in the race, yours or the computer's: where it is and how far it has come. rivals.gd keeps them up to date.

var car: Car
var name := ""
var driver: RacingDriver          ## null = a person drives it
var player := -1                  ## 0 = player one, 1 = player two; -1 = the computer
var remote := false               ## driven on another computer (online)
var index := 0                    ## point of the racing line it is at
var beside := 0.0                 ## metres right of the racing line
var speed := 0.0                  ## along the road, m/s
var lap := -1                     ## -1 until it crosses the start line
var metres := 0.0                 ## driven since the start line; the order of the race
var finish_time := -1.0           ## -1 = still racing


## A person drives it, on this screen.
func is_you() -> bool:
	return player >= 0
