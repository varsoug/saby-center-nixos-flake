{
  pkgs,
  nixpkgs,
  self,
  saby,
  manifest,
  doctor,
}:
let
  host = nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      self.nixosModules.default
      {
        users.users.alice.isNormalUser = true;
        services.sabyCenter = {
          enable = true;
          user = "alice";
        };
        system.stateVersion = "25.11";
      }
    ];
  };
  unit = host.config.systemd.units."SabyCenter.service".unit;
  home = self.homeManagerModules.default {
    inherit (pkgs) lib;
    config.programs.sabyCenter.browserConfigDirs = [ "net.imput.helium" ];
  };
in
{
  package = saby;
  integration =
    assert
      home.config.xdg.configFile."net.imput.helium/NativeMessagingHosts/ru.tensor.sbis_plugin_nmh.json".source
      == manifest;
    pkgs.runCommand "saby-integration" { nativeBuildInputs = [ pkgs.jq ]; } ''
      grep -Fx 'User=alice' ${unit}/SabyCenter.service
      grep -F ':/opt/Tensor/Saby Center' ${unit}/SabyCenter.service
      test -x ${saby}/bin/saby
      test -x ${saby}/bin/saby-nmh
      test -x ${saby.centerLauncher}
      test -f ${saby.desktop}/${saby.version}/integrity.checked
      test -f ${saby.fhsenv}/usr/lib64/libgtk-x11-2.0.so.0
      test -f ${saby}/share/applications/saby.desktop
      jq -e --arg exe '${saby}/bin/saby-nmh' '.path == $exe and .type == "stdio" and (.allowed_origins | length == 1)' ${manifest}
      ${doctor}/bin/saby-doctor --help
      touch "$out"
    '';
}
