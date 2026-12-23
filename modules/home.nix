{ manifest }:
{ config, lib, ... }:
let
  dirs = config.programs.sabyCenter.browserConfigDirs;
in
{
  options.programs.sabyCenter.browserConfigDirs = lib.mkOption {
    type = lib.types.listOf (
      lib.types.enum [
        "net.imput.helium"
        "chromium"
        "google-chrome"
      ]
    );
    default = [ ];
    example = [ "net.imput.helium" ];
    description = "Browser data directories relative to XDG_CONFIG_HOME for the SYTools host.";
  };
  config.xdg.configFile =
    lib.genAttrs (map (dir: "${dir}/NativeMessagingHosts/ru.tensor.sbis_plugin_nmh.json") dirs)
      (_: {
        source = manifest;
      });
}
