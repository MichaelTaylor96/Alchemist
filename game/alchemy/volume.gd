class_name Volume
## Helpers for ingredient volumes, which are always in millilitres.


## Formats a volume like "37.5 mL", dropping ".0" on whole numbers.
static func format(ml: float) -> String:
	if is_equal_approx(ml, roundf(ml)):
		return "%d mL" % roundi(ml)
	return "%.1f mL" % ml
