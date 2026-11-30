extends RefCounted
## Short, easy-to-share join codes.
## A code is the host's IPv4 address + port packed into 10 characters (Crockford base32),
## shown as "XXXXX-XXXXX". The joiner types it and the game decodes it back to ip:port.
## Typing a plain address ("192.168.1.5" or "203.0.113.7:7777") also works.

const ALPHABET: String = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"


static func encode(ip: String, port: int) -> String:
	var parts: PackedStringArray = ip.split(".")
	if parts.size() != 4:
		return ""
	var v: int = 0
	for p: String in parts:
		if not p.is_valid_int():
			return ""
		var n: int = p.to_int()
		if n < 0 or n > 255:
			return ""
		v = (v << 8) | n
	v = (v << 16) | (port & 0xFFFF)
	v = v << 2
	var out: String = ""
	for i in 10:
		out += ALPHABET[(v >> ((9 - i) * 5)) & 31]
	return out.substr(0, 5) + "-" + out.substr(5, 5)


## Returns {} when the text is not a valid code, otherwise {"ip": String, "port": int}.
static func decode(text: String) -> Dictionary:
	var clean: String = text.strip_edges().to_upper().replace("-", "").replace(" ", "")
	clean = clean.replace("O", "0").replace("I", "1").replace("L", "1")
	if clean.length() != 10:
		return {}
	var v: int = 0
	for i in 10:
		var idx: int = ALPHABET.find(clean[i])
		if idx < 0:
			return {}
		v = (v << 5) | idx
	v = v >> 2
	var port: int = v & 0xFFFF
	var ip_int: int = v >> 16
	var ip: String = "%d.%d.%d.%d" % [(ip_int >> 24) & 255, (ip_int >> 16) & 255, (ip_int >> 8) & 255, ip_int & 255]
	return {"ip": ip, "port": port}


## Accepts a code, "ip" or "ip:port". Returns {"ok": bool, "ip", "port", "error"}.
static func parse(text: String) -> Dictionary:
	var t: String = text.strip_edges()
	if t.is_empty():
		return {"ok": false, "error": "Type the code first"}
	var ip: String = ""
	var port: int = NetworkConfig.DEFAULT_PORT
	if t.contains(".") or t.contains(":"):
		ip = t
		if t.contains(":"):
			var bits: PackedStringArray = t.rsplit(":", true, 1)
			ip = bits[0]
			if not bits[1].is_valid_int():
				return {"ok": false, "error": "Port must be a number"}
			port = bits[1].to_int()
	else:
		var d: Dictionary = decode(t)
		if d.is_empty():
			return {"ok": false, "error": "That code doesn't look right"}
		ip = str(d["ip"])
		port = int(d["port"])
	if not NetworkConfig.is_valid_address(ip):
		return {"ok": false, "error": "That address doesn't look right"}
	if not NetworkConfig.is_valid_port(port):
		return {"ok": false, "error": "That code doesn't look right"}
	return {"ok": true, "ip": ip, "port": port}
