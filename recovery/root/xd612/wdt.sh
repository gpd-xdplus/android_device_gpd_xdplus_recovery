#!/system/bin/sh
# Feed the boot watchdog while recovery is reachable over USB. If the gadget
# has not bound for 3 min the feed stops, so a hung recovery resets itself.
exec 3>/dev/watchdog
n=0
while [ $n -lt 18 ]; do
	echo 1 >&3
	u=
	read -r u < /config/usb_gadget/g1/UDC 2>/dev/null
	[ -n "$u" ] && n=0 || n=$((n + 1))
	sleep 10
done
