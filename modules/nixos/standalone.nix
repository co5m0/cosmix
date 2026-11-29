# Hosts that own their kernel, network and input devices (not containers).
{ pkgs, ... }:

{
  boot.kernel.sysctl = {
    "net.core.default_qdisc" = "cake";
    "vm.swappiness" = 10;
    "fs.inotify.max_user_watches" = 524288;
  };

  services.tailscale.enable = true;
  # NOTE: Do NOT enable networking.nftables here. It switches the firewall
  # backend to native nftables, which conflicts with Docker's iptables-nft
  # bridge/NAT rules and makes containers (and the host bridge) unreachable.
  # The host firewall is disabled, so trustedInterfaces/allowedUDPPorts would
  # be inert anyway; Tailscale works fine on the default (iptables) backend.
  networking.firewall.enable = false;

  # Optimization: don't block boot waiting for the network to come online
  # (helpful with VPNs like Tailscale).
  systemd.network.wait-online.enable = false;
  boot.initrd.systemd.network.wait-online.enable = false;

  networking.networkmanager.enable = true;
  users.users.co5mo.extraGroups = [
    "networkmanager"
    "video"
    "input"
  ];

  security.polkit.enable = true;

  environment.systemPackages = with pkgs; [
    vim
    htop
    netcat-gnu
    pciutils
    usbutils
  ];

  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
  };

  services.keyd = {
    enable = true;
    keyboards.default = {
      ids = [ "*" ];
      settings = {
        main = {
          capslock = "overload(ctrl_vim, esc)";
        };

        # ctrl_vim modifier layer; inherits from 'Ctrl' modifier layer
        "ctrl_vim:C" = {
          space = "swap(vim_mode)";
        };

        # vim_mode modifier layer; also inherits from 'Ctrl' modifier layer
        "vim_mode:C" = {
          h = "left";
          j = "down";
          k = "up";
          l = "right";
          # forward word
          w = "C-right";
          # backward word
          b = "C-left";
        };
      };
    };
  };
}
