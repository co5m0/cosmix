#!/usr/bin/env bash
# Reset the AMD xHCI USB controller used by the USB-C dock without rebooting.
# The controller is detected from the dock's VIA Labs USB hubs. If the controller
# has already died, the current boot's kernel journal is used as a fallback.

set -euo pipefail

CONTROLLER=""
DETECTION_SOURCE=""
YES="${RESET_DOCK_YES:-0}"
XHCI_DRIVER="/sys/bus/pci/drivers/xhci_hcd"

usage() {
  cat <<EOF
Usage: ${0##*/} [-y|--yes] [PCI_CONTROLLER]

With no PCI controller, detect the dock controller automatically. A controller
may be supplied as either 0000:c6:00.3 or c6:00.3.
EOF
}

case "${1:-}" in
  -h|--help)
    usage
    exit 0
    ;;
  -y|--yes)
    YES=1
    CONTROLLER="${2:-}"
    ;;
  "") ;;
  *) CONTROLLER="$1" ;;
esac

say() { printf '\n==> %s\n' "$*"; }
run_root() {
  if [[ $EUID -eq 0 ]]; then
    "$@"
  else
    sudo "$@"
  fi
}
write_root() {
  local value="$1" path="$2"
  if [[ $EUID -eq 0 ]]; then
    printf '%s\n' "$value" > "$path"
  else
    printf '%s\n' "$value" | sudo tee "$path" >/dev/null
  fi
}

# These are the dock's USB 2, USB 3, and billboard VIA Labs devices. Unlike
# peripherals plugged into the dock, they remain reliable identifiers if a
# keyboard, webcam, or network adapter is later moved to another USB port.
is_dock_usb_id() {
  case "${1,,}:${2,,}" in
    2109:2817|2109:0817|2109:8817) return 0 ;;
    *) return 1 ;;
  esac
}

usb_pci_controller() {
  local path candidate class
  path="$(readlink -f "$1")"

  while [[ "$path" == /sys/* ]]; do
    candidate="${path##*/}"
    if [[ "$candidate" =~ ^[[:xdigit:]]{4}:[[:xdigit:]]{2}:[[:xdigit:]]{2}\.[[:xdigit:]]$ ]] &&
       [[ -r "$path/class" ]]; then
      class="$(<"$path/class")"
      if [[ "$class" == 0x0c03* ]]; then
        printf '%s\n' "${candidate,,}"
        return 0
      fi
    fi
    [[ "$path" == */* ]] || break
    path="${path%/*}"
  done
  return 1
}

detect_live_controller() {
  local usb_dev vendor product candidate
  local best="" best_score=0 score
  local -A scores=()

  for usb_dev in /sys/bus/usb/devices/*; do
    [[ -r "$usb_dev/idVendor" && -r "$usb_dev/idProduct" ]] || continue
    vendor="$(<"$usb_dev/idVendor")"
    product="$(<"$usb_dev/idProduct")"
    is_dock_usb_id "$vendor" "$product" || continue
    candidate="$(usb_pci_controller "$usb_dev")" || continue
    scores["$candidate"]=$(( ${scores["$candidate"]:-0} + 1 ))
  done

  for candidate in "${!scores[@]}"; do
    score="${scores["$candidate"]}"
    if (( score > best_score )); then
      best="$candidate"
      best_score="$score"
    elif (( score == best_score )); then
      best=""
    fi
  done

  [[ -n "$best" ]] || return 1
  CONTROLLER="$best"
  DETECTION_SOURCE="connected VIA Labs dock hubs"
}

detect_journal_controller() {
  local line bus vendor product candidate last=""
  local -A bus_controller=()

  command -v journalctl >/dev/null 2>&1 || return 1
  while IFS= read -r line; do
    if [[ "$line" =~ xhci_hcd[[:space:]]+([[:xdigit:]]{4}:[[:xdigit:]]{2}:[[:xdigit:]]{2}\.[[:xdigit:]]):.*assigned[[:space:]]+bus[[:space:]]+number[[:space:]]+([0-9]+) ]]; then
      candidate="${BASH_REMATCH[1],,}"
      bus="${BASH_REMATCH[2]}"
      bus_controller["$bus"]="$candidate"
    elif [[ "$line" =~ usb[[:space:]]+([0-9]+)-[^:]*:.*idVendor=([[:xdigit:]]{4}),[[:space:]]+idProduct=([[:xdigit:]]{4}) ]]; then
      bus="${BASH_REMATCH[1]}"
      vendor="${BASH_REMATCH[2]}"
      product="${BASH_REMATCH[3]}"
      if is_dock_usb_id "$vendor" "$product" && [[ -n "${bus_controller["$bus"]:-}" ]]; then
        # Keep the most recently enumerated dock controller in case the dock
        # was moved between USB-C ports during this boot.
        last="${bus_controller["$bus"]}"
      fi
    fi
  done < <(journalctl -k -b -o cat --no-pager 2>/dev/null || true)

  [[ -n "$last" ]] || return 1
  CONTROLLER="$last"
  DETECTION_SOURCE="VIA Labs dock history in the current kernel journal"
}

if [[ -z "$CONTROLLER" ]]; then
  detect_live_controller || detect_journal_controller || {
    printf 'Could not detect the dock USB controller.\n' >&2
    printf 'Connect the dock, or pass its PCI address explicitly (for example, %s c6:00.3).\n' "${0##*/}" >&2
    exit 1
  }
  say "Detected ${CONTROLLER} from ${DETECTION_SOURCE}"
elif [[ "$CONTROLLER" =~ ^[[:xdigit:]]{2}:[[:xdigit:]]{2}\.[[:xdigit:]]$ ]]; then
  CONTROLLER="0000:${CONTROLLER,,}"
fi

PCI_DEV="/sys/bus/pci/devices/${CONTROLLER}"

if [[ ! -e "$PCI_DEV" ]]; then
  printf 'Controller %s does not exist at %s\n' "$CONTROLLER" "$PCI_DEV" >&2
  exit 1
fi

say "Current dock-related USB devices"
lsusb | grep -Ei 'VIA|Realtek|0bda|2109|Wavo|Keyboardio|1b3f|3496|31b2' || true

say "Current PCI state"
lspci -nnk -s "${CONTROLLER#0000:}" || true
if [[ -r "$PCI_DEV/power/control" ]]; then
  printf 'power/control: %s\n' "$(cat "$PCI_DEV/power/control")"
fi
if [[ -r "$PCI_DEV/power/runtime_status" ]]; then
  printf 'runtime_status: %s\n' "$(cat "$PCI_DEV/power/runtime_status")"
fi

if [[ "$YES" != 1 ]]; then
  cat <<EOF

This will reset USB controller ${CONTROLLER}.
USB devices on that controller will disconnect briefly. If your keyboard/mouse are
through the dock, use the laptop keyboard/touchpad or run this over SSH.
EOF
  read -r -p "Continue? [y/N] " answer
  case "$answer" in
    y|Y|yes|YES) ;;
    *) echo "Aborted."; exit 0 ;;
  esac
fi

say "Resetting ${CONTROLLER} via xhci_hcd unbind/bind"
if [[ -e "$XHCI_DRIVER/$CONTROLLER" ]]; then
  write_root "$CONTROLLER" "$XHCI_DRIVER/unbind"
  sleep 3
  write_root "$CONTROLLER" "$XHCI_DRIVER/bind" || {
    say "bind failed; falling back to PCI remove/rescan"
    write_root 1 "$PCI_DEV/remove"
    sleep 3
    write_root 1 /sys/bus/pci/rescan
  }
else
  say "Controller is not currently bound to xhci_hcd; using PCI remove/rescan"
  write_root 1 "$PCI_DEV/remove"
  sleep 3
  write_root 1 /sys/bus/pci/rescan
fi

sleep 3

if [[ -w "$PCI_DEV/power/control" || -e "$PCI_DEV/power/control" ]]; then
  say "Keeping controller powered on for this boot"
  write_root on "$PCI_DEV/power/control" || true
fi

say "Resulting dock-related USB devices"
lsusb | grep -Ei 'VIA|Realtek|0bda|2109|Wavo|Keyboardio|1b3f|3496|31b2' || true

say "Network links"
ip -br link || true

cat <<EOF

If the VIA/Realtek dock devices are still missing, physically unplug the dock from
USB-C for 10 seconds, reconnect it, then run this again if needed.
If the dock keeps crashing, try removing the Wavo POD/webcam from the dock first.
EOF
