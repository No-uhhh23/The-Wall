class_name CarvedDoorway
extends Node3D
## Where a shaft's gate stands in the caves (WallCavern): only the place and its
## measures. The gate itself, its worn band with the name of the land it leads to,
## its passage and what one bumps into are part of the cave's own rock, made by
## tools/cave/gates.py and baked with it (Noah, Dec 31: carved into the stone).
##
## Local frame (same as ShaftGate, so GateSeal and ShaftEntrance fit): the
## opening is x in [-HW, HW], y in [0, height]; +z out into the cavern, the
## passage runs to -z.

const HW := 2.3          ## opening half width
const SPRING := 3.7      ## where the round head starts
const DEPTH := 11.0      ## passage length

var height := SPRING + HW
