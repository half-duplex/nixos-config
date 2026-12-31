{
  config,
  lib,
  pkgs,
  ...
}: let
  mvtip = config.multiverse.instance.at "tip";
in {
  virtualisation.libvirtd = {
    enable = true;

    parallelShutdown = 2;
    qemu = {
      runAsRoot = false;
      swtpm.enable = true;
    };
  };
  systemd.services.libvirt-powerpolicy = let
    script = pkgs.writeShellApplication {
      name = "libvirt-powerpolicy";
      text = builtins.readFile ./libvirt-powerpolicy.sh;
      runtimeInputs = [pkgs.libvirt];
    };
    scriptPath = "${script}${script.destination}";
  in {
    after = ["libvirtd.service" "libvirt-guests.service"];
    partOf = ["libvirtd.service"];
    wantedBy = ["libvirtd.service"];
    path = [pkgs.libvirt];
    restartIfChanged = false;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStopSec = 300;
      ExecStart = "${scriptPath} startup";
      ExecStop = "${scriptPath} shutdown";
    };
  };
  systemd.tmpfiles.settings = lib.mkIf config.virtualisation.libvirtd.enable {
    virtio-win."/var/lib/libvirt/images/virtio-win.iso"."L+".argument = "${mvtip.virtio-win.src}";
  };
}
