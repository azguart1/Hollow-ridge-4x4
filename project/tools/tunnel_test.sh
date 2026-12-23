#!/bin/bash
# Two players through a tunnel that loses big datagrams: tunnel_test.sh HOST_SOURCE JOINER_SOURCE PORT LIMIT LOSS DELAYms FOLDER_FOR_LOGS   for example  . . 7911 1200 0.02 40 /tmp/tun
# The friend only starts once the host really hosts (READY). Loading can take minutes on a busy PC, and joining before that rightly says "no answer".
G=${GODOT:-/home/claude/godot/Godot_v4.7.2-stable_linux.x86_64}; T=$(cd "$(dirname "$0")" && pwd); P=$3; X=$((P+100)); O=$7; mkdir -p $O; rm -f $O/host $O/friend $O/proxy
XDG_DATA_HOME=$(mktemp -d) timeout 560 $G --headless --path $1 --max-fps 60 -- --tunnel=host --port=$P > $O/host 2>&1 & H=$!
for k in $(seq 300); do grep -q "Sam: READY" $O/host && break; sleep 1; done
grep -q "Sam: READY" $O/host || { echo "The host was not ready in 5 minutes, nothing tested"; kill $H; exit 1; }
python3 $T/tunnel_proxy.py $X $P $4 $5 $6 900 > $O/proxy 2>&1 & Q=$!
sleep 1; XDG_DATA_HOME=$(mktemp -d) timeout 170 $G --headless --path $2 --max-fps 60 -- --tunnel=127.0.0.1:$X > $O/friend 2>&1; kill $Q; [ -n "$QUICK" ] && kill $H; wait
grep -hE "CHECK|SUM|PROXY|SCRIPT|page" $O/host $O/friend $O/proxy
