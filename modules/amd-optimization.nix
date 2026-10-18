{ pkgs, ... }:

{
  boot.kernelParams = [
    # --- CPU & System ---
    "amd_pstate=active" # AMD P-State driver for better CPU power management
    "iommu=pt" # IOMMU passthrough for better performance

    # --- GPU: Kernel 6.18.2 + Aggressive Workarounds ---
    # Based on Arch Wiki (P14s Gen 6): https://wiki.archlinux.org/title/Lenovo_ThinkPad_P14s_(AMD)_Gen_6
    "amdgpu.dcdebugmask=0x10" # Arch Wiki: Fixes screen flickering & massive terminal lags

    # Aggressive workarounds for MES buffer saturation on Strix Point (gfx1150)
    "amdgpu.runpm=0" # Disable runtime PM - prevents GPU power state issues
    "amdgpu.mes=0" # Disable MES (Micro Engine Scheduler) - known to cause ring buffer hangs
    "amdgpu.gpu_recovery=1" # Enable GPU recovery for ring timeout/hang scenarios (taints kernel but needed for stability)
    "amdgpu.lockup_timeout=10000" # Increase timeout for GPU operations (10 seconds)
    "amdgpu.noretry=0" # Enable retries for failed operations

    # VPE (Video Processing Engine v6.1) fails to reset during s2idle suspend:
    # "amdgpu: VPE queue reset failed" → causes suspend instability on Strix Point.
    # amdgpu has no 'vpe=' param; use ip_block_mask instead.
    # IP blocks 0-10 = 0x7FF (all except block 11 = VPE).
    "amdgpu.ip_block_mask=0x7FF"
  ];

  # Force amdgpu driver early load
  boot.initrd.kernelModules = [ "amdgpu" ];

  hardware = {
    enableAllFirmware = true;
    graphics = {
      enable = true;
      enable32Bit = true;
      extraPackages = with pkgs; [
        # Vulkan support (moved from system packages)
        vulkan-loader

        # Video acceleration (Note: VPE disabled, using software encoding)
        libva-utils # VA-API utilities
        libva-vdpau-driver # VA-API to VDPAU translation (renamed from vaapiVdpau)
        libvdpau-va-gl # VDPAU support

        # Uncomment if you need OpenCL/ROCm support for GPU compute:
        # rocmPackages.clr.icd
      ];
    };
  };

  # Udev rules for AMD GPU stability
  services.udev.extraRules = ''
    # AMD Strix Point GPU - Force specific power management settings
    # Prevents aggressive power state transitions that can trigger MES hangs
    ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x1002", ATTR{device}=="0x1114", \
      ATTR{power/control}="on"

    # Keep GPU DRM device always active
    ACTION=="add", SUBSYSTEM=="drm", KERNEL=="card1", \
      ATTR{device/power/control}="on"
  '';

  services.power-profiles-daemon.enable = false;
  services.tlp = {
    enable = true;
    # Entries matching a TLP default are omitted: a restated default diverges
    # silently when upstream changes it.
    settings = {
      # --- CPU: amd-pstate-epp, active mode ---
      # The governor must be "powersave" on BOTH profiles. Under amd-pstate-epp
      # "powersave" is the normal dynamic mode; "performance" pins CPPC des_perf
      # to highest_perf AND locks EPP to "performance". That silently voided
      # CPU_ENERGY_PERF_POLICY_ON_AC below for as long as it was set.
      CPU_SCALING_GOVERNOR_ON_AC = "powersave";
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";

      # Both match TLP defaults. Kept explicit because the AC value was dead and
      # nothing in the config said so.
      CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";

      # Just under the Zen 5c ceiling (3506494 kHz), so this is a no-op on the
      # four efficiency cores and trims only the steep top of the Zen 5 V/f
      # curve. Never pair with CPU_BOOST_ON_BAT=0: TLP applies boost after the
      # cap, and boost=0 re-clamps every thread to nominal_perf (2.0 GHz).
      CPU_SCALING_MAX_FREQ_ON_BAT = 3500000;

      # Explicit on both profiles: TLP ships no default for these, so omitting
      # them leaves the sysfs node at whatever last wrote it. Dropping
      # CPU_BOOST_ON_BAT=0 alone would have stranded boost off forever.
      CPU_BOOST_ON_AC = 1;
      CPU_BOOST_ON_BAT = 1;

      # TLP defaults here are "performance" and "balanced".
      PLATFORM_PROFILE_ON_AC = "balanced";
      PLATFORM_PROFILE_ON_BAT = "low-power";

      # Misleading name: RADEON_DPM_PERF_LEVEL_* writes
      # power_dpm_force_performance_level and does drive amdgpu (TLP
      # func.d/45-tlp-func-gpu:281). "low" pinned the iGPU to its 600 MHz step
      # on battery. RADEON_DPM_STATE_* is the radeon-only half, dropped.
      # AMDGPU_ABM_LEVEL_* is unset on purpose: this panel exposes no
      # panel_power_savings node, so it would be silently ignored.
      RADEON_DPM_PERF_LEVEL_ON_BAT = "auto";

      # Was "on", which held nvme, mt7925e, r8169, both USB4 controllers, the
      # NPU and the ccp permanently awake to protect a GPU that never needed it:
      # TLP's RUNTIME_PM_DRIVER_DENYLIST default already contains "amdgpu".
      # Setting that variable replaces the default list, so re-add amdgpu if you
      # ever do. PCIE_ASPM_ON_AC is dropped for the same reason; "performance"
      # disabled L0s/L1/L1.2 on every link.
      RUNTIME_PM_ON_AC = "auto";

      # Both default to 0.
      USB_EXCLUDE_BTUSB = 1;
      USB_EXCLUDE_PHONE = 1;
      # Synaptics fingerprint reader (06cb:00f9): loses state after s2idle resume,
      # causing fprintd "device disconnected" errors.
      # Chicony Integrated Camera (04f2:b840): fails to wake from USB autosuspend,
      # causing corrupted/frozen video stream in browsers.
      USB_DENYLIST = "06cb:00f9 04f2:b840";

      # Battery charge thresholds for longevity.
      START_CHARGE_THRESH_BAT0 = 60;
      STOP_CHARGE_THRESH_BAT0 = 90;
    };
  };
}
