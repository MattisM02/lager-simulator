class_name Firewall
## Schaut nach, ob die Windows-Firewall dieses Spiel aussperrt. Liest nur die Regeln, ändert nie etwas.

const RULES := "hklm/system/currentcontrolset/services/sharedaccess/parameters/firewallpolicy/firewallrules"

static var blocked := false


## Dauert etwa eine Sekunde, darum nebenher. done läuft danach auf dem Hauptstrang.
static func look(done: Callable) -> void:
	if OS.get_name() != "Windows" or DisplayServer.get_name() == "headless" or NetSession.local:
		return
	WorkerThreadPool.add_task(func() -> void:
		var exe := OS.get_executable_path()
		var output := []
		OS.execute("reg", ["query", RULES.replace("/", "\\"), "/d", "/f", exe.get_file()], output)
		var found := shuts_out("".join(output), exe)
		(func() -> void:
			blocked = found
			if done.is_valid():
				done.call()).call_deferred())


## Sperrt eine dieser Regeln das Programm für Ankommendes?
static func shuts_out(rules: String, exe: String) -> bool:
	var path := ("|App=" + exe.replace("/", "\\") + "|").to_lower()
	for line in rules.to_lower().split("\n"):
		if path in line and "|action=block|" in line and "|active=true|" in line and "|dir=in|" in line:
			return true
	return false
