class_name PointAccumulator
extends RefCounted
## Whole points out of a rate: health is counted in whole points, but a rate (80 points a second is a point and a third a step) comes in fractions. What does not make a whole point yet is
## kept and paid later, so the rate is exact over time.
##
##   var dose := PointAccumulator.new()
##   var points := dose.take(80.0 * delta)      # the whole points due now (at 60 steps a second: 1 or 2)

# ROUNDING: how short of a whole point still counts as one, so that sixty sixtieths make one.
const ROUNDING := 0.0001

var _carry := 0.0


## Add `amount` points; returns the whole points that are now due.
func take(amount: float) -> int:
	_carry += amount
	var whole := int(floor(_carry + ROUNDING))
	_carry -= float(whole)
	return whole


## Forget what is owed.
func clear() -> void:
	_carry = 0.0
