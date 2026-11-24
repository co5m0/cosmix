{ config, pkgs, ... }:

{
  # Systemd service to handle AMD GPU stability after suspend/resume
  # Addresses MES (Micro Engine Scheduler) ring buffer saturation on Strix Point

  # Systemd-logind configuration for proper suspend/hibernate handling
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchDocked = "ignore";
    HandleLidSwitchExternalPower = "suspend";

    HandlePowerKey = "suspend";
    HandleSuspendKey = "suspend";
    HandleHibernateKey = "ignore";

    # DMS handles screen blanking / idle.
    IdleAction = "ignore";
    IdleActionSec = "30min";

    # Don't kill user processes on logout (tmux/screen sessions).
    KillUserProcesses = false;
  };

  systemd.services.amdgpu-suspend-fix = {
    description = "AMD GPU stability workaround for suspend/resume";
    wantedBy = [ "suspend.target" ];
    before = [ "suspend.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "amdgpu-pre-suspend" ''
        # Log GPU state before suspend
        echo "AMD GPU pre-suspend: $(date)" >> /var/log/amdgpu-suspend.log

        # Force flush of GPU caches
        sync

        # Drop GPU memory caches if possible
        if [ -w /proc/sys/vm/drop_caches ]; then
          echo 3 > /proc/sys/vm/drop_caches
        fi
      '';
    };
  };

  systemd.services.amdgpu-resume-fix = {
    description = "AMD GPU recovery after suspend/resume";
    wantedBy = [ "suspend.target" ];
    after = [ "suspend.target" ];
    # `dmesg` lives in util-linux, which is NOT on the default unit PATH — the
    # previous version of this script failed with "dmesg: command not found"
    # on every single resume, so its MES check never actually ran.
    path = [ pkgs.util-linux ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "amdgpu-post-resume" ''
        # Log resume event
        echo "AMD GPU post-resume: $(date)" >> /var/log/amdgpu-suspend.log

        # Wait for GPU to stabilize
        sleep 2

        # Report MES errors only. The old code ran `systemctl restart
        # display-manager` here, which would have torn down greetd and killed
        # the entire Hyprland session — a far worse outcome than the MES
        # warning it was reacting to. Log it and let the session live.
        if dmesg | tail -50 | grep -q "MES.*failed\|MES ring buffer"; then
          echo "WARNING: MES errors detected after resume" >> /var/log/amdgpu-suspend.log
        fi
      '';
    };
  };

  # Force monitors back on after resume.
  #
  # Hyprland's `dpms off` is sticky: nothing in the compositor re-enables the
  # panels, so whoever blanked them must explicitly un-blank them. That job
  # belongs to DMS's IdleService, but both of its wake-on-input paths
  # (Lock.qml's lockWakeDebounce and IdleService's lockWakeMonitor) are gated
  # behind `lockScreenPowerOffMonitorsOnLock`. Worse, locking flips
  # IdleService.isShellLocked, which calls _rearmIdleMonitors() and destroys
  # every ext-idle-notification — resetting isIdle to false. After that there
  # is no idle->active edge left to fire, so monitorOffMonitor's
  # requestMonitorOn() never runs either.
  #
  # Net effect: suspending while locked-and-blanked left the screen dark
  # forever, even though keystrokes still reached the lock screen (PAM logged
  # auth attempts against an invisible password field). This hook guarantees
  # the panels come back regardless of what DMS thinks its state is.
  systemd.services.hypr-dpms-resume = {
    description = "Force Hyprland monitors on after suspend/resume";
    wantedBy = [ "suspend.target" ];
    after = [ "suspend.target" ];
    # coreutils for sleep/id — the default unit PATH has neither, which is the
    # same trap that silently broke amdgpu-resume-fix above.
    path = [ pkgs.coreutils config.programs.hyprland.package ];
    serviceConfig = {
      Type = "oneshot";
      User = "co5mo";
      ExecStart = pkgs.writeShellScript "hypr-dpms-resume" ''
        # users.users.co5mo.uid is unset (isNormalUser allocates it), so derive
        # the runtime dir rather than hardcoding 1000.
        export XDG_RUNTIME_DIR="/run/user/$(id -u)"

        # Retry rather than sleeping once: a dpms-on issued while aquamarine is
        # still re-scanning connectors is silently dropped, which would leave
        # the panels dark — the exact failure this service exists to prevent.
        # Being a few seconds late is harmless; being early is not.
        for attempt in 1 2 3; do
          sleep 2

          # hyprctl needs either HYPRLAND_INSTANCE_SIGNATURE or an explicit
          # instance — it does NOT fall back to scanning $XDG_RUNTIME_DIR/hypr
          # on its own. Walk every live socket dir so a stale leftover
          # directory can't shadow the real session.
          for dir in "$XDG_RUNTIME_DIR"/hypr/*/; do
            [ -S "$dir/.socket.sock" ] || continue
            HYPRLAND_INSTANCE_SIGNATURE="$(basename "$dir")" \
              hyprctl dispatch 'hl.dsp.dpms({ action = "on" })' || true
          done
        done
      '';
    };
  };

  # Create log file with proper permissions
  systemd.tmpfiles.rules = [
    "f /var/log/amdgpu-suspend.log 0644 root root -"
  ];

  # Kernel module options for better s2idle stability on Strix Point
  boot.extraModprobeConfig = ''
    # AMD GPU: Ensure MES scheduler stays disabled (backup to kernel param)
    options amdgpu mes=0 runpm=0 gpu_recovery=1

    # Note: xhci_hcd quirks=0x0200 (RESET_ON_RESUME) was removed because it
    # breaks isochronous USB transfers, causing webcam streaming to fail
    # (STREAMON succeeds but DQBUF times out — no frames delivered).
  '';
}
