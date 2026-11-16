#!/system/bin/sh
# Start tee-supplicant, then the keymaster and gatekeeper services, once the
# TA store is reachable. Started earlier, the keymaster TA would find no master
# key and create a new one, and nothing would decrypt. Metadata-encryption
# builds keep the store on /metadata, the others on /data's unencrypted
# vendor_de; TWRP mounts either when it gets to /data.
while :; do
	if [ -f /metadata/tee/dirf.db ]; then s=meta; break; fi
	if [ -f /data/vendor_de/tee/dirf.db ]; then s=data; break; fi
	sleep 0.2
done
start xd.tee-supplicant-$s
until pidof tee-supplicant >/dev/null; do sleep 0.1; done
sleep 1
start xd.keymaster-3-0
start xd.gatekeeper-1-0
