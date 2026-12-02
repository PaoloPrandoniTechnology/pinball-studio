class_name Units
extends RefCounted
## Unità mostrate all'utente. I dati restano in unità del tavolo (1 = 10 cm), secondi e unità al secondo.

const FACTOR := {"mm": 100.0, "ms": 1000.0, "m/s": 0.1}
## cifre decimali per unità; le altre ne hanno due
const DECIMALS := {"mm": 1, "ms": 1, "°": 1}


static func show(value: float, unit: String) -> float:
	return value * FACTOR.get(unit, 1.0)


static func store(shown: float, unit: String) -> float:
	return shown / FACTOR.get(unit, 1.0)


## Valore del tavolo scritto per l'utente: «12,3 mm», «60,0°».
static func text(value: float, unit: String) -> String:
	return format(show(value, unit), DECIMALS.get(unit, 2), unit)


## Numero già convertito, con la virgola decimale e l'unità (staccata, tranne gradi e fattori).
static func format(shown: float, decimals: int, unit := "") -> String:
	var number := ("%.*f" % [decimals, shown]).replace(".", ",")
	if unit == "":
		return number
	return number + (unit if unit in ["°", "×"] else " " + unit)


## Il numero scritto dall'utente, con virgola o punto e con o senza unità; NAN se non è un numero.
static func parse(typed: String, unit := "") -> float:
	var clean := typed.strip_edges()
	if unit != "":
		clean = clean.trim_suffix(unit).strip_edges()
	clean = clean.replace(",", ".")
	return clean.to_float() if clean.is_valid_float() else NAN
