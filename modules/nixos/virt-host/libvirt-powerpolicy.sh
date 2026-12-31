# Set policy:
# virsh metadata SomeVM \
#   --uri 'http://sec.gd/xmlns/libvirt/hostpowerpolicy' \
#   --key hostpowerpolicy \
#   --set '<policy><event name="shutdown" action="shutdown"/></policy>'

if [ "$#" -lt 1 ] ; then
    echo "Usage: $0 [startup|shutdown]"
    exit 1
fi
event="$1"

policy_uri="http://sec.gd/xmlns/libvirt/hostpowerpolicy"
policy_key="hostpowerpolicy"

liststate=""
[ "$event" == "shutdown" ] && liststate="--state-running"

while read -r vm ; do
    uuid=${vm% *}
    name=${vm##* }

    # xml crimes, but how else?
    event_line="$(
        virsh metadata --domain "$uuid" --uri "$policy_uri" --key "$policy_key" \
            | grep '<event ' \
            | grep " name=\"$event\"" \
            || true
    )"
    [ "$event_line" != "" ] || continue
    action="$(echo "$event_line" | sed -re 's/.* action="([^"]+)".*/\1/')"

    case "$action" in
        "");;
        shutdown)
            echo "Shutting down $name..." >&2
            virsh shutdown --domain "$uuid"
            # Fork an await so we can trigger more actions
            virsh await --domain "$uuid" --condition domain-inactive --timeout 120 || true &
            ;;
        *)
            echo "Unknown $event action $action for VM $name" >&2
            ;;
    esac
    sleep 10 # don't stack jobs up *too* aggressively
done < <(virsh list $liststate --uuid --name | grep . || true)

wait
