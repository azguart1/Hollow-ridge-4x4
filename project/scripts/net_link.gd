class_name NetLink
extends RefCounted
## A small stop between our game and the host's, inside the joiner's own PC. Tunnels like playit lose datagrams bigger than about 1200 bytes, and the
## network layer (ENet) fills them up to 1392. ENet can use smaller ones, but only asks for that in its very first message, and Godot has no setting for it.
## So that one number is changed here on its way out. From then on both sides keep every datagram, bundled, cut up or sent again, to MOST bytes.
## Everything else passes through untouched, and is counted for the connection report. It runs in its own thread, so it adds about a millisecond.

const MOST := 576               # bytes in one datagram. The least that ENet takes, and small enough for any tunnel
var port := 0                   # where our own game should connect to, on this PC
var sent := 0                   # datagrams and bytes, out and in
var sent_bytes := 0
var got := 0
var got_bytes := 0
var biggest := 0                # largest datagram either way
var first := 0                  # when the host's first answer came, in ticks. 0: never
var last := 0                   # when we last heard anything
var refused := false            # the other PC said that nobody listens on that port
var bye := false                # the host said goodbye, so it was no lost connection
var _in := PacketPeerUDP.new()
var _out := PacketPeerUDP.new()
var _from := 0
var _quit := false
var _thread: Thread

func open(ip: String, to: int) -> bool:
	if _in.bind(0, "127.0.0.1") != OK or _out.connect_to_host(ip, to) != OK: _in.close(); _out.close(); return false
	port = _in.get_local_port(); _thread = Thread.new()
	if port > 0 and _thread.start(_run) == OK: return true
	_thread = null; _in.close(); _out.close(); return false
func close() -> void:
	_quit = true
	if _thread: _thread.wait_to_finish(); _thread = null
	_in.close(); _out.close()
func _run() -> void:
	while true:
		var ending := _quit; _pass_on()      # once more after the end, so our goodbye still goes out
		if ending: return
		OS.delay_usec(700)
func _pass_on() -> void:
	while _in.get_available_packet_count() > 0:
		var d := _in.get_packet(); var p := _in.get_packet_port()
		if _in.get_packet_error() != OK or d.is_empty() or _from != 0 and p != _from: continue      # only our own game may use this
		if _from == 0: _from = p; _in.set_dest_address("127.0.0.1", p)
		smaller(d); sent += 1; sent_bytes += d.size(); biggest = maxi(biggest, d.size()); _out.put_packet(d)
	var n := _out.get_available_packet_count()
	if n < 0 and got == 0: refused = true
	while n > 0:
		n -= 1; var d := _out.get_packet()
		if _out.get_packet_error() != OK or d.is_empty(): continue
		got += 1; got_bytes += d.size(); biggest = maxi(biggest, d.size()); last = Time.get_ticks_msec(); bye = command(d) == 4
		if first == 0: first = last
		if _from != 0: _in.put_packet(d)
## What the first message in a datagram is: 2 asks to connect, 4 says goodbye.
static func command(d: PackedByteArray) -> int: var o := start(d); return d[o] & 15 if d.size() > o else 0
static func start(d: PackedByteArray) -> int: return 4 if d[0] & 0x80 else 2      # with or without a time in front
## Asking to connect: ask for small datagrams. The host answers with the smaller of the two, and both use that.
static func smaller(d: PackedByteArray) -> void:
	var o := start(d)
	if d.size() < o + 48 or command(d) != 2 or (d[0] & 15) != 15 or d[1] != 255: return
	var was := d[o + 8] << 24 | d[o + 9] << 16 | d[o + 10] << 8 | d[o + 11]
	if was > MOST and was <= 4096: d[o + 8] = 0; d[o + 9] = 0; d[o + 10] = MOST >> 8; d[o + 11] = MOST & 255
