{
  saby,
  manifest,
  doctor,
}:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.sabyCenter;
  account = config.users.users.${cfg.user} or { };
  group = account.group or "users";
in
{
  options.services.sabyCenter = {
    enable = lib.mkEnableOption "Saby Center, Desktop and the SYTools native host";
    user = lib.mkOption {
      type = lib.types.strMatching "[a-z_][a-z0-9_-]*";
      example = "alice";
      description = "Existing graphical login that owns the private Saby state and runs Center.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.system == "x86_64-linux";
        message = "Saby requires x86_64-linux.";
      }
      {
        assertion = account.isNormalUser or false;
        message = "services.sabyCenter.user must name a normal NixOS user.";
      }
    ];
    environment.systemPackages = [
      saby
      doctor
    ];
    environment.etc."saby-center/ru.tensor.sbis_plugin_nmh.json".source = manifest;
    systemd.tmpfiles.rules = [
      "d /var/lib/saby-center 0700 ${cfg.user} ${group} -"
      "d /var/lib/saby-center/Tensor 0700 ${cfg.user} ${group} -"
      "d /var/lib/saby-center/NmhTransport 0700 ${cfg.user} ${group} -"
    ];
    systemd.services.SabyCenter = {
      description = "Saby Center";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      preStart = ''
        mkdir -p "$STATE_DIRECTORY/Tensor/Saby Center/logs" "$STATE_DIRECTORY/NmhTransport"
      '';
      serviceConfig = {
        User = cfg.user;
        Type = "forking";
        StateDirectory = "saby-center";
        StateDirectoryMode = "0700";
        RuntimeDirectory = "saby-center";
        PIDFile = "/run/saby-center/center.pid";
        Environment = "HOME=/var/lib/saby-center";
        # Center maps loopback ports to processes in the host user namespace.
        # Use service-local mounts so it can resolve the user's desktop session.
        TemporaryFileSystem = [
          "/opt"
          "/usr/share"
        ];
        BindReadOnlyPaths = [
          "${saby.fhsenv}/usr/lib64:/lib64"
          "${saby.desktop}:/opt/Tensor/Saby"
          ''"${saby.center}:/opt/Tensor/Saby Center"''
          "${saby.transport}:/opt/nmh-transport"
        ];
        BindPaths = [
          "/var/lib/saby-center/Tensor:/usr/share/Tensor"
          "/var/lib/saby-center/NmhTransport:/usr/share/NmhTransport"
        ];
        ExecStart = "${saby.centerLauncher} start";
        ExecStop = "${saby.centerLauncher} stop";
        Restart = "on-failure";
      };
    };

  };
}
