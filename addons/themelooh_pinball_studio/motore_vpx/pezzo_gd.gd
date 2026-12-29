# SPDX-License-Identifier: GPL-3.0-or-later
## Un pezzo del tavolo visto dallo script GDScript: gli stessi membri/metodi che lo script avrebbe col VBScript.
## La chiamata è f(parte, membro, modo, args) -> Array: modo 0 = leggi, 1 = scrivi, 2 = metodo.
extends RefCounted

var _chiamata: Callable
var _parte: int = 0
var _motore: WeakRef = null


func _init(chiamata: Callable, parte: int, motore = null) -> void:
	_chiamata = chiamata
	_parte = parte
	_motore = weakref(motore) if motore != null else null


func _get(proprieta):
	var p := str(proprieta)
	if p == "script" or p.begins_with("_"):
		return null
	var r: Array = _chiamata.call(_parte, p, 0, [])
	if r.is_empty() or not bool(r[0]):
		push_error("il pezzo non ha «%s»" % p)
		return null
	return r[1] if r.size() >= 2 else null


func _set(proprieta, valore) -> bool:
	var p := str(proprieta)
	if p == "script" or p.begins_with("_"):
		return true
	var r: Array = _chiamata.call(_parte, p, 1, [valore])
	if r.is_empty() or not bool(r[0]):
		push_error("il pezzo non ha «%s»" % p)
	return true


func chiama(metodo: String, args := []):
	var r: Array = _chiamata.call(_parte, metodo, 2, args)
	if r.is_empty() or not bool(r[0]):
		push_error("il pezzo non ha «%s»" % metodo)
		return null
	return r[1] if r.size() >= 2 else null


# ---- metodi veri del pezzo (gli stessi nomi del VBScript)
func RotateToEnd():
	return chiama("RotateToEnd")

func RotateToStart():
	return chiama("RotateToStart")

func PullBack():
	return chiama("PullBack")

func PullBackandRetract():
	return chiama("PullBackandRetract")

func Fire():
	return chiama("Fire")

func CreateBall():
	return chiama("CreateBall")

func CreateSizedBall(raggio):
	return chiama("CreateSizedBall", [raggio])

func CreateSizedBallWithMass(raggio, massa):
	return chiama("CreateSizedBallWithMass", [raggio, massa])

func Kick(angolo, velocita, inclinazione := 0.0):
	return chiama("Kick", [angolo, velocita, inclinazione])

func KickZ(a, v, i, z):
	return chiama("KickZ", [a, v, i, z])

func KickXYZ(a, v, i, x, y, z):
	return chiama("KickXYZ", [a, v, i, x, y, z])

func DestroyBall():
	return chiama("DestroyBall")

func BallCntOver():
	return chiama("BallCntOver")

func PlayHit():
	return chiama("PlayHit")

func Play(effetto, coda := 0, ripeti := 1, pausa := 0):
	return chiama("Play", [effetto, coda, ripeti, pausa])

func StopPlay():
	return chiama("StopPlay")

func Move():
	return chiama("Move")

func AddValue(v):
	return chiama("AddValue", [v])

func SetValue(v):
	return chiama("SetValue", [v])

func ResetToZero():
	return chiama("ResetToZero")

func Duration(s1, ms, s2):
	return chiama("Duration", [s1, ms, s2])

func PlayAnim(da, vel):
	return chiama("PlayAnim", [da, vel])

func PlayAnimEndless(vel):
	return chiama("PlayAnimEndless", [vel])

func StopAnim():
	return chiama("StopAnim")

func ContinueAnim():
	return chiama("ContinueAnim")

func ShowFrame(f):
	return chiama("ShowFrame", [f])


func GetInPlayState():
	return chiama("GetInPlayState")

func GetInPlayStateBool():
	return chiama("GetInPlayStateBool")

func GetInPlayIntensity():
	return chiama("GetInPlayIntensity")

func SpinReel(rullo, passi):
	return chiama("SpinReel", [rullo, passi])

func PlaySlingshotHit():
	return chiama("PlaySlingshotHit")

# ---- raccolte: for x in Raccolta
func quanti() -> int:
	var r: Array = _chiamata.call(_parte, "count", 0, [])
	if r.is_empty() or not bool(r[0]) or r.size() < 2:
		return 0
	return int(r[1])


func elemento(i: int):
	var r: Array = _chiamata.call(_parte, "_valore", 2, [i])
	if r.is_empty() or not bool(r[0]):
		push_error("il pezzo non ha «_valore»")
		return null
	return r[1] if r.size() >= 2 else null


func _iter_init(stato) -> bool:
	stato[0] = 0
	return quanti() > 0

func _iter_next(stato) -> bool:
	stato[0] = int(stato[0]) + 1
	return int(stato[0]) < quanti()

func _iter_get(indice) -> Variant:
	return elemento(int(indice))
