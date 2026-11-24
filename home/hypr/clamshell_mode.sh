#!/usr/bin/env bash


if grep open /proc/acpi/button/lid/LID/state; then
    hyprctl eval 'hl.monitor({ output = "eDP-1", mode = "2880x1800@120.00Hz", position = "auto-left", scale = "1.6", disabled = false })'
else
    if [[ `hyprctl monitors | grep "Monitor" | wc -l` != 1 ]]; then
        hyprctl eval 'hl.monitor({ output = "eDP-1", disabled = true })'
    else
        systemctl suspend
    fi
fi
