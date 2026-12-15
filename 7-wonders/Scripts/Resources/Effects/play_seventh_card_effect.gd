class_name PlaySeventhCardEffect
extends CardEffect

## Lets the player play their 7th card of an age instead of discarding it.
## Base game uses this once: Babylon side B, stage 2.
##
## This is the only base-game effect that changes the TURN STRUCTURE — on the
## 6th turn that player resolves two cards rather than one. The turn loop must
## never assume one card per player per turn. The stage may also be built ON
## the 6th turn and used immediately. See docs/04.
