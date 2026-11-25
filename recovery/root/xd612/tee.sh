#!/system/bin/sh
# Start tee-supplicant, then the KeyMint and gatekeeper services, once the
# TA store is reachable (OP-TEE checks it on every TA load, and the gatekeeper
# TA keeps its master key there). Metadata-encryption
# builds keep the store on /metadata, the others on /data's unencrypted
# vendor_de; TWRP mounts either when it gets to /data.
while :; do
	# A non-empty store (object names vary with the OP-TEE version).
	if [ -n "$(ls /metadata/tee 2>/dev/null)" ]; then s=meta; break; fi
	if [ -n "$(ls /data/vendor_de/tee 2>/dev/null)" ]; then s=data; break; fi
	sleep 0.2
done
start xd.tee-supplicant-$s
until pidof tee-supplicant >/dev/null; do sleep 0.1; done
sleep 1
start xd.keymint
start xd.gatekeeper-1-0
