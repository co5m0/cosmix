#!/usr/bin/env bash
#
# Interactive Hyprland monitor configurator.
#
# Probes connected monitors with `hyprctl monitors`, presents each monitor's
# capabilities through fzf, and lets you pick a resolution, refresh rate,
# position and scale before applying the result with `hyprctl eval`.
#
# Changes are applied at runtime only and do not survive a Hyprland reload;
# to persist, mirror the printed monitor line into your declarative config.

set -euo pipefail

# --- dependency check ------------------------------------------------------

for dep in hyprctl jq fzf; do
    if ! command -v "$dep" >/dev/null 2>&1; then
        echo "error: '$dep' is required but not found on PATH" >&2
        exit 1
    fi
done

# fzf picker: pick "<prompt>" reads newline-separated options from stdin and
# echoes the chosen line. Aborting fzf (Esc) exits the script.
pick() {
    local prompt="$1"
    fzf --height=40% --reverse --prompt="${prompt} > " \
        || { echo "aborted." >&2; exit 130; }
}

MONITORS_JSON="$(hyprctl monitors all -j)"

# --- 1. select monitor -----------------------------------------------------

mon_count="$(jq 'length' <<<"$MONITORS_JSON")"

if [[ "$mon_count" -eq 0 ]]; then
    echo "error: no monitors reported by hyprctl" >&2
    exit 1
elif [[ "$mon_count" -eq 1 ]]; then
    name="$(jq -r '.[0].name' <<<"$MONITORS_JSON")"
    echo "Only one monitor connected: $name"
else
    selection="$(
        jq -r '.[] | "\(.name)\t\(.description) [\(.width)x\(.height)@\(.refreshRate|floor)Hz, scale \(.scale)]"' \
            <<<"$MONITORS_JSON" | pick "monitor"
    )"
    name="${selection%%$'\t'*}"
fi

# --- 2. cache this monitor's available modes -------------------------------

# availableModes entries look like: 2880x1800@120.00Hz
mapfile -t MODES < <(
    jq -r --arg n "$name" '.[] | select(.name==$n) | .availableModes[]' \
        <<<"$MONITORS_JSON"
)

# --- 3. resolution ---------------------------------------------------------

resolution=""   # final resolution token passed to hyprctl (WxH@RR or "preferred")
res_wh=""       # bare WIDTHxHEIGHT, empty when "preferred" chosen

if [[ "${#MODES[@]}" -eq 0 ]]; then
    # No standard modes reported: prompt for the max resolution manually.
    echo "No standard modes reported for $name."
    read -rp "Enter max resolution (WIDTHxHEIGHT, e.g. 1920x1080): " res_wh
    if [[ ! "$res_wh" =~ ^[0-9]+x[0-9]+$ ]]; then
        echo "error: invalid resolution '$res_wh'" >&2
        exit 1
    fi
else
    # Unique WxH values, sorted high -> low by pixel count.
    mapfile -t RES_LIST < <(
        for m in "${MODES[@]}"; do
            wh="${m%@*}"                 # strip @rate
            w="${wh%x*}"; h="${wh#*x}"
            printf '%s\t%s\n' "$((w * h))" "$wh"
        done | sort -rn -u -k1,1 | cut -f2 | awk '!seen[$0]++'
    )
    choice="$(printf 'preferred (auto)\n%s\n' "$(printf '%s\n' "${RES_LIST[@]}")" | pick "resolution")"
    if [[ "$choice" == "preferred (auto)" ]]; then
        resolution="preferred"
    else
        res_wh="$choice"
    fi
fi

# --- 4. refresh rate -------------------------------------------------------

if [[ -z "$resolution" ]]; then
    # A concrete resolution was chosen; build the WxH@RR token.
    rate=""
    if [[ "${#MODES[@]}" -gt 0 ]]; then
        # Refresh rates available at the chosen resolution, highest first.
        mapfile -t RATE_LIST < <(
            for m in "${MODES[@]}"; do
                [[ "${m%@*}" == "$res_wh" ]] || continue
                r="${m#*@}"; r="${r%Hz}"   # 120.00
                echo "$r"
            done | sort -rn -u
        )
        if [[ "${#RATE_LIST[@]}" -gt 0 ]]; then
            rate="$(printf '%s\n' "${RATE_LIST[@]}" | pick "refresh rate (Hz)")"
        fi
    fi
    if [[ -z "$rate" ]]; then
        # Manually-typed resolution, or no rate info: allow entry, blank = let Hyprland decide.
        read -rp "Enter refresh rate in Hz (blank = auto): " rate
    fi

    if [[ -n "$rate" ]]; then
        resolution="${res_wh}@${rate}"
    else
        resolution="$res_wh"
    fi
fi

# --- 5. position -----------------------------------------------------------

pos_choice="$(printf '%s\n' \
    auto auto-left auto-right auto-up auto-down auto-center-right \
    "custom (enter XxY)" | pick "position")"

if [[ "$pos_choice" == "custom (enter XxY)" ]]; then
    read -rp "Enter position (XxY, e.g. 1920x0): " position
    if [[ ! "$position" =~ ^-?[0-9]+x-?[0-9]+$ ]]; then
        echo "error: invalid position '$position'" >&2
        exit 1
    fi
else
    position="$pos_choice"
fi

# --- 6. scale --------------------------------------------------------------

scale_choice="$(printf '%s\n' auto 1 1.25 1.5 1.6 1.75 2 custom | pick "scale")"

if [[ "$scale_choice" == "custom" ]]; then
    read -rp "Enter scale factor (e.g. 1.333333): " scale
    if [[ ! "$scale" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
        echo "error: invalid scale '$scale'" >&2
        exit 1
    fi
else
    scale="$scale_choice"
fi

# --- 7. build, confirm, apply ----------------------------------------------

monitor_lua="hl.monitor({ output = \"${name}\", mode = \"${resolution}\", position = \"${position}\", scale = \"${scale}\" })"

echo
echo "Monitor configuration:"
echo "    ${monitor_lua}"
echo
read -rp "Apply this configuration? [y/N] " confirm
if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
    echo "aborted."
    exit 0
fi

if [[ "$(hyprctl eval "$monitor_lua")" == "ok" ]]; then
    echo
    echo "Applied. Current state:"
    hyprctl monitors | grep -A1 "Monitor ${name} "
else
    echo "error: hyprctl rejected the configuration" >&2
    exit 1
fi
