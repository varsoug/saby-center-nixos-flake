{
  appimageTools,
  buildFHSEnv,
  dpkg,
  fetchurl,
  lib,
  runCommand,
  writeShellScript,
}:
let
  version = "26.6213.116";
  src = fetchurl {
    url = "https://update.saby.ru/SabyDesktop/${version}/linux/saby.deb";
    hash = "sha256-PUz2O7blen1iliAwgaTv53qQ/PKbJrFlOjyLfuzLE0c=";
  };
  desktop = runCommand "saby-desktop-${version}" { } ''
    ${dpkg}/bin/dpkg-deb -x ${src} unpacked
    mv unpacked/opt/Tensor/Saby/temp_saby "$out"
    chmod -R go-w "$out"
    test -x "$out/${version}/service/saby"
    # The Debian postinst records the verified version before the tree becomes read-only.
    touch "$out/${version}/integrity.checked"
  '';
  # File System requires the GTK 2 ABI even though the tray uses GTK 3.
  gtkDeb = fetchurl {
    url = "https://deb.debian.org/debian/pool/main/g/gtk+2.0/libgtk2.0-0t64_2.24.33-7_amd64.deb";
    hash = "sha256-0y29AyepEy7IldNQpwhSaIqfSB8XM6LPTvQGQhgdros=";
  };
  gtkCompat = runCommand "saby-gtk2" { } ''
    ${dpkg}/bin/dpkg-deb -x ${gtkDeb} unpacked
    mkdir -p "$out/lib"
    cp -a unpacked/usr/lib/x86_64-linux-gnu/lib{gtk,gdk}-x11-2.0.so.* "$out/lib/"
  '';
  nmhVersion = "26.6200.115";
  nmhDeb = fetchurl {
    url = "https://update.saby.ru/NmhTransport/${nmhVersion}/linux/nmh-transport.deb";
    hash = "sha256-HK6/fvw6LkozZUfAfDbayJ8WgCpMOR703TK00dkBe1E=";
  };
  transport = runCommand "saby-transport-${nmhVersion}" { } ''
    ${dpkg}/bin/dpkg-deb -x ${nmhDeb} unpacked
    mv unpacked/opt/nmh-transport/temp_nmh "$out"
    chmod -R go-w "$out"
  '';
  centerVersion = "26.6200.203";
  centerDeb = fetchurl {
    url = "https://update.saby.ru/SabyCenter/${centerVersion}/linux/sabycenter.deb";
    hash = "sha256-TOPLjH/WYfZFBAu+w2y5ExRb322HKRa8QfAyjphyzN4=";
  };
  center = runCommand "saby-center-${centerVersion}" { } ''
    ${dpkg}/bin/dpkg-deb -x ${centerDeb} unpacked
    mv "unpacked/opt/Tensor/Saby Center/temp_sabycenter" "$out"
    chmod -R go-w "$out"
  '';
  base = appimageTools.defaultFhsEnvArgs // {
    extraBuildCommands = ''
      mkdir -p "$out/usr/share/Tensor" "$out/usr/share/NmhTransport"
    '';
  };
  mounts = [
    "--tmpfs /opt"
    "--ro-bind ${desktop} /opt/Tensor/Saby"
    "--ro-bind ${transport} /opt/nmh-transport"
    ''--ro-bind ${center} "/opt/Tensor/Saby Center"''
    "--bind /var/lib/saby-center/Tensor /usr/share/Tensor"
    "--bind /var/lib/saby-center/NmhTransport /usr/share/NmhTransport"
  ];
  centerLauncher = writeShellScript "saby-center-launch" ''
    export LD_LIBRARY_PATH=/lib64
    export PATH="/run/current-system/sw/bin:$PATH"
    set -eu
    cd "/opt/Tensor/Saby Center/${centerVersion}/service"
    if [ "$1" = start ]; then
      # Generate the vendor registry locally, including instance-specific IDs.
      ./components-registrator installActions ru
      /opt/Tensor/Saby/${version}/service/components-registrator installActions ru
      /opt/nmh-transport/${nmhVersion}/service/components-registrator installActions
    fi
    exec ./sabycenter --name SabyCenter --library auto --ep auto \
      --pidfile /run/saby-center/center.pid "$@" --daemon \
      --output_file "/usr/share/Tensor/Saby Center/logs/service_daemon.log"
  '';
  nmh = buildFHSEnv (
    base
    // {
      pname = "saby-nmh";
      version = nmhVersion;
      targetPkgs =
        pkgs:
        base.targetPkgs pkgs
        ++ [
          pkgs.pcsclite.lib
          gtkCompat
        ];
      extraBwrapArgs = mounts;
      runScript = "/opt/nmh-transport/${nmhVersion}/service/nmh-transport";
    }
  );
in
buildFHSEnv (
  base
  // {
    pname = "saby";
    inherit version;
    passthru = {
      inherit
        center
        desktop
        transport
        centerLauncher
        ;
    };
    targetPkgs =
      pkgs:
      base.targetPkgs pkgs
      ++ [
        pkgs.pcsclite.lib
        gtkCompat
      ];
    extraBwrapArgs = mounts;
    runScript = "/opt/Tensor/Saby/saby";
    extraInstallCommands = ''
      mkdir -p "$out/bin"
      ln -s ${nmh}/bin/saby-nmh "$out/bin/saby-nmh"
      install -Dm644 ${desktop}/icons/default_dark.png "$out/share/pixmaps/saby.png"
      mkdir -p "$out/share/applications"
      cat > "$out/share/applications/saby.desktop" <<EOF_DESKTOP
      [Desktop Entry]
      Name=Saby
      Exec=saby %U
      Icon=saby
      Terminal=false
      Type=Application
      Categories=Network;
      EOF_DESKTOP
    '';
    meta = {
      license = lib.licenses.unfree;
      platforms = [ "x86_64-linux" ];
      mainProgram = "saby";
    };
  }
)
