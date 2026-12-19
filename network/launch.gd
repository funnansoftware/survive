extends RefCounted
## Native switches accept both --key value and --key=value. Web links may
## request a connection to the page's own host, never start a listener.
const DEFAULT_PORT := 17850


static func read() -> Dictionary:
	if OS.has_feature("web"):
		var location = JavaScriptBridge.get_interface("window").location
		return web_options(str(location.search), str(location.hostname), location.protocol == "https:")
	var args := OS.get_cmdline_args()
	if OS.has_feature("editor") and "res://tests/network/probe.tscn" in args:
		return {} # The standalone experiment owns its own peer and switches.
	return parse(args + OS.get_cmdline_user_args(), OS.has_feature("dedicated_server"))


static func web_options(query: String, hostname: String, secure: bool) -> Dictionary:
	var args := PackedStringArray()
	var join := false
	for pair in query.trim_prefix("?").split("&", false):
		var key := pair.get_slice("=", 0)
		if key == "join":
			join = true
		if key in ["join", "port"]:
			args.append("--" + pair.uri_decode())
	if not join:
		return {}
	var options := parse(args, false)
	if options.has("error"):
		return options
	if options.join != hostname:
		return {error="Join must use this page's host"}
	options.join = ("wss://" if secure else "ws://") + hostname
	return options


static func parse(args: PackedStringArray, dedicated: bool) -> Dictionary:
	var options := {}
	var i := 0
	while i < args.size():
		var arg := args[i]
		i += 1
		if arg in ["--server", "--host", "--solo"]:
			options[arg.trim_prefix("--")] = true
			continue
		var key := arg.get_slice("=", 0)
		if key not in ["--join", "--port", "--bind"]:
			continue
		var value := arg.trim_prefix(key + "=")
		if arg == key:
			if i >= args.size() or args[i].begins_with("--"):
				return {error="Missing value for " + key}
			value = args[i]
			i += 1
		if value.is_empty():
			return {error="Missing value for " + key}
		options[key.trim_prefix("--")] = value
	if dedicated:
		options.server = true
	var modes := 0
	for key in ["server", "host", "join", "solo"]:
		if options.has(key):
			modes += 1
	if modes > 1:
		return {error="Choose only one session mode"}
	if options.has("port"):
		var port: String = options.port
		if not port.is_valid_int() or port.to_int() < 1 or port.to_int() > 65535:
			return {error="Port must be between 1 and 65535"}
		options.port = port.to_int()
	if options.has("bind") and not (options.has("host") or options.has("server")):
		return {error="Only a listener can set --bind"}
	return options


static func endpoint(address: String, port: int) -> String:
	var scheme := "wss://" if address.begins_with("wss://") else "ws://"
	var host := address.trim_prefix(scheme).trim_suffix("/")
	if host.begins_with("[") and host.ends_with("]"):
		host = host.substr(1, host.length() - 2)
	if host.is_valid_ip_address():
		if ":" in host:
			host = "[" + host + "]"
	else:
		if host.is_empty():
			return ""
		for ch in host:
			if ch.to_lower() not in "abcdefghijklmnopqrstuvwxyz0123456789.-":
				return ""
	return "%s%s:%d" % [scheme, host, port]
