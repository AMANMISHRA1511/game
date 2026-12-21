extends Node
signal command(player: int, action: String, pressed: bool)
var server=TCPServer.new()
var clients=[]
var code=""
var active=false
var port=8765
var page=""
func start() -> String:
	if active: return addresses()
	code=str(randi_range(1000,9999))
	var err=server.listen(port,"*")
	if err!=OK: return "Port 8765 unavailable; try again after closing other game instances."
	active=true
	page=FileAccess.get_file_as_string("res://assets/controller.html")
	return addresses()
func addresses() -> String:
	var ips=[]
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."): ips.append("http://"+ip+":"+str(port))
	return ("Open "+("\n".join(ips) if ips.size()>0 else "http://<PC IP>:8765")+" on both phones. Pairing code: "+code)
func stop():
	for c in clients: c.peer.disconnect_from_host()
	clients.clear()
	server.stop()
	active=false
func _process(_delta):
	if not active: return
	while server.is_connection_available() and clients.size()<32:
		clients.append({"peer":server.take_connection(),"buf":"","time":Time.get_ticks_msec()})
	for i in range(clients.size()-1,-1,-1):
		var c=clients[i]
		var p: StreamPeerTCP=c.peer
		p.poll()
		if p.get_status()!=StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec()-c.time>2200:
			p.disconnect_from_host()
			clients.remove_at(i)
			continue
		var n=p.get_available_bytes()
		if n>0:
			c.buf+=p.get_utf8_string(mini(n,4096))
			if c.buf.length()>8192:
				p.disconnect_from_host()
				clients.remove_at(i)
				continue
			if c.buf.contains("\r\n\r\n"):
				var line=c.buf.split("\r\n")[0].split(" ")
				var path=line[1] if line.size()>1 else ""
				var body=""
				var status="200 OK"
				var content_type="text/plain"
				if path=="/":
					body=page
					content_type="text/html; charset=utf-8"
				elif path.begins_with("/input?"):
					var params={}
					for q in path.split("?")[1].split("&"):
						var pair=q.split("=")
						if pair.size()==2: params[pair[0]]=pair[1]
					var player=int(params.get("p","0"))
					var act=params.get("a","")
					if params.get("key","")==code and player in [1,2] and act in ["left","right","punch","kick","block","smash","s1","s2","ultimate","jump","tag"]:
						command.emit(player-1,act,params.get("v","0")=="1")
						body="OK"
					else:
						status="403 Forbidden"
						body="Invalid pairing code"
				else:
					status="404 Not Found"
				var payload=body.to_utf8_buffer()
				p.put_data(("HTTP/1.1 "+status+"\r\nContent-Type: "+content_type+"\r\nContent-Length: "+str(payload.size())+"\r\nConnection: close\r\nCache-Control: no-store\r\n\r\n").to_utf8_buffer())
				p.put_data(payload)
				p.disconnect_from_host()
				clients.remove_at(i)
