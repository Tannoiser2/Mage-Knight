extends SceneTree
## Prova dei gesti con le dita sulla telecamera del tavolo 3D:
## la rotazione segue le dita, due dita inclinano la vista, la mappa non salta quando si staccano le dita.
## godot --headless --path . -s tests/prova_tocco.gd
var METODO := "handle_input"
# funzioni comuni della prova (incollate in testa a ogni tests/prova_tocco.gd)
var errori := 0
var verifiche := 0

func controlla(ok: bool, cosa: String) -> void:
	verifiche += 1
	print(("OK    " if ok else "ERRORE ") + cosa)
	if not ok:
		errori += 1

func tocca(n: Object, i: int, p: Vector2, giu: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = giu
	n.call(METODO, e)

func trascina(n: Object, i: int, da: Vector2, a: Vector2) -> void:
	var passi := 10
	for k in passi:
		var e := InputEventScreenDrag.new()
		e.index = i
		var p0 := da.lerp(a, float(k) / passi)
		var p1 := da.lerp(a, float(k + 1) / passi)
		e.position = p1
		e.relative = p1 - p0
		n.call(METODO, e)

## due dita che girano insieme attorno al loro centro (il punto medio resta fermo)
func gira_due(n: Object, c: Vector2, a: Vector2, b: Vector2, gradi: float) -> void:
	var passi := 10
	for k in passi:
		for coppia in [[0, a], [1, b]]:
			var e := InputEventScreenDrag.new()
			e.index = coppia[0]
			var p0 := ruota_intorno(c, coppia[1], gradi * k / passi)
			var p1 := ruota_intorno(c, coppia[1], gradi * (k + 1) / passi)
			e.position = p1
			e.relative = p1 - p0
			n.call(METODO, e)

## confronto con tolleranza di due elenchi di numeri e vettori
func uguali(x: Array, y: Array) -> bool:
	for i in x.size():
		var d = x[i] - y[i]
		var m: float = d.length() if (d is Vector2 or d is Vector3) else absf(d)
		if m > 0.001:
			return false
	return true

func ruota_intorno(c: Vector2, p: Vector2, gradi: float) -> Vector2:
	return c + (p - c).rotated(deg_to_rad(gradi))

func due_su(n: Object, c: Vector2) -> void:
	tocca(n, 0, c + Vector2(-120, 100), true)
	tocca(n, 1, c + Vector2(120, 100), true)
	for k in 10:
		for i in 2:
			var x := -120.0 if i == 0 else 120.0
			var e := InputEventScreenDrag.new()
			e.index = i
			e.position = c + Vector2(x, 100 - (k + 1) * 10)
			e.relative = Vector2(0, -10)
			n.call(METODO, e)
	tocca(n, 0, c + Vector2(-120, 0), false)
	tocca(n, 1, c + Vector2(120, 0), false)

## prova di una vista 2D: a_schermo(mondo)->schermo, da_schermo(schermo)->mondo, stato()->Array, zoom()->float
func prova_2d(nome: String, n: Object, c: Vector2, a_schermo: Callable, da_schermo: Callable, stato: Callable, zoom: Callable, con_rotazione := true) -> void:
	var a := c + Vector2(-150, 0)
	var b := c + Vector2(150, 0)
	if con_rotazione:
		var punto = da_schermo.call(a)
		tocca(n, 0, a, true)
		tocca(n, 1, b, true)
		var a2 := ruota_intorno(c, a, 20)
		trascina(n, 0, a, a2)
		var dove: Vector2 = a_schermo.call(punto)
		var giro := (a - c).angle_to(dove - c)
		controlla(giro > 0.1 and dove.distance_to(a2) < 40.0, nome + ": la rotazione segue le dita (giro %.1f gradi, scarto %.1f px)" % [rad_to_deg(giro), dove.distance_to(a2)])
		tocca(n, 0, a2, false)
	else:
		tocca(n, 0, a, true)
		tocca(n, 1, b, true)
		trascina(n, 0, a, a + Vector2(-30, 10))
		tocca(n, 0, a + Vector2(-30, 10), false)
	var prima: Array = stato.call()
	trascina(n, 1, b, b + Vector2(100, 60))
	controlla(uguali(stato.call(), prima), nome + ": staccando un dito la mappa non salta")
	tocca(n, 1, b + Vector2(100, 60), false)
	var p0 := c + Vector2(40, 30)
	var w0 = da_schermo.call(p0)
	tocca(n, 0, p0, true)
	trascina(n, 0, p0, p0 + Vector2(120, -80))
	tocca(n, 0, p0 + Vector2(120, -80), false)
	var d: float = (a_schermo.call(w0) as Vector2).distance_to(p0 + Vector2(120, -80))
	controlla(d < 6.0, nome + ": un dito trascina la mappa (scarto %.1f px)" % d)
	var z0: float = zoom.call()
	tocca(n, 0, c + Vector2(-100, 0), true)
	tocca(n, 1, c + Vector2(100, 0), true)
	trascina(n, 0, c + Vector2(-100, 0), c + Vector2(-160, 0))
	tocca(n, 0, c + Vector2(-160, 0), false)
	tocca(n, 1, c + Vector2(100, 0), false)
	controlla(zoom.call() > z0 * 1.1, nome + ": il pizzico ingrandisce (%.2f -> %.2f)" % [z0, zoom.call()])

## prova di una vista 3D: proietta(Vector3)->schermo (coordinate del controllo), camera()->Camera3D,
## pitch()->float, distanza()->float (cala quando si ingrandisce)
func prova_3d(nome: String, n: Object, c: Vector2, terra: Vector3, proietta: Callable, camera: Callable, pitch: Callable, distanza: Callable, aggiorna := Callable()) -> void:
	var s0: Vector2 = proietta.call(terra)
	var a := c + Vector2(-150, 0)
	var b := c + Vector2(150, 0)
	tocca(n, 0, a, true)
	tocca(n, 1, b, true)
	gira_due(n, c, a, b, 20)
	if aggiorna.is_valid(): aggiorna.call()
	var s1: Vector2 = proietta.call(terra)
	var giro := (s0 - c).angle_to(s1 - c)
	controlla(giro > 0.05, nome + ": la mappa gira nello stesso verso delle dita (%.1f gradi)" % rad_to_deg(giro))
	tocca(n, 0, ruota_intorno(c, a, 20), false)
	var cam_prima: Vector3 = (camera.call() as Camera3D).global_transform.origin
	var b2 := ruota_intorno(c, b, 20)
	trascina(n, 1, b2, b2 + Vector2(-90, 120))
	if aggiorna.is_valid(): aggiorna.call()
	controlla((camera.call() as Camera3D).global_transform.origin.distance_to(cam_prima) < 0.001, nome + ": staccando un dito la mappa non salta")
	tocca(n, 1, b2 + Vector2(-90, 120), false)
	var q0: Vector2 = proietta.call(terra)
	tocca(n, 0, c, true)
	trascina(n, 0, c, c + Vector2(120, -80))
	tocca(n, 0, c + Vector2(120, -80), false)
	if aggiorna.is_valid(): aggiorna.call()
	var q1: Vector2 = proietta.call(terra)
	controlla(q1.distance_to(q0) > 20.0 and (q1 - q0).dot(Vector2(120, -80)) > 0, nome + ": un dito sposta la mappa nel verso del dito (%.0f px)" % q1.distance_to(q0))
	var d0: float = distanza.call()
	tocca(n, 0, c + Vector2(-100, 0), true)
	tocca(n, 1, c + Vector2(100, 0), true)
	trascina(n, 0, c + Vector2(-100, 0), c + Vector2(-160, 0))
	tocca(n, 0, c + Vector2(-160, 0), false)
	tocca(n, 1, c + Vector2(100, 0), false)
	if aggiorna.is_valid(): aggiorna.call()
	controlla(distanza.call() < d0 * 0.95, nome + ": il pizzico avvicina la camera (%.2f -> %.2f)" % [d0, distanza.call()])
	var p0: float = pitch.call()
	var f0: float = absf(-(camera.call() as Camera3D).global_transform.basis.z.y)
	due_su(n, c)
	if aggiorna.is_valid(): aggiorna.call()
	var f1: float = absf(-(camera.call() as Camera3D).global_transform.basis.z.y)
	controlla(absf(pitch.call() - p0) > 0.05 and f1 < f0, nome + ": due dita che salgono insieme rendono la vista più radente (pitch %.2f -> %.2f)" % [p0, pitch.call()])

func _initialize() -> void:
	var rig = load("res://scripts/ui/camera_rig.gd").new()
	root.add_child(rig)
	await process_frame
	rig.set_process(false)   # niente inseguimento morbido durante la prova: si allinea con snap()
	rig.pitch = 55.0
	rig.dist = 14.0
	rig.snap()
	var cam: Camera3D = rig.cam
	var c := Vector2(cam.get_viewport().get_visible_rect().size) / 2.0
	prova_3d("3D", rig, c, Vector3(3.0, 0.1, 1.5), func(p): return cam.unproject_position(p), func(): return cam, func(): return rig.pitch, func(): return rig.dist, func(): rig.snap())
	# un tocco semplice è un clic
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = c
	e.pressed = true
	rig.handle_input(e)
	e = e.duplicate()
	e.pressed = false
	controlla(str(rig.handle_input(e)) == "click", "3D: un tocco semplice seleziona")
	print("PROVA TOCCO: %d verifiche, " % verifiche, "tutto a posto" if errori == 0 else "%d errori" % errori)
	quit(1 if errori > 0 else 0)
