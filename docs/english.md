# Saby Center for NixOS

An unofficial flake for a single desktop user on x86_64 Linux. The system module installs Saby Desktop, the SYTools native messaging host and a systemd service running as the specified user. The software is proprietary. Nix fetches the upstream packages by hash. No vendor binaries, certificates or CryptoPro CSP are distributed here.

Tested on NixOS with Helium, Wayland and XWayland. Chromium and Google Chrome manifest paths are provided but untested.

## Install

Add this input to your system flake and include `saby` in the arguments of `outputs`.

```nix
inputs.saby.url = "github:varsoug/saby-center-nixos-flake";
```

Append these entries to your existing NixOS `modules` list. Replace `alice` with your normal desktop login.

```nix
saby.nixosModules.default
{
  services.sabyCenter = {
    enable = true;
    user = "alice";
  };
}
```

If Home Manager is integrated into your NixOS configuration, append the following module to the same list. With standalone Home Manager, import the home module in your home configuration and set the option there.

```nix
{
  home-manager.users.alice = {
    imports = [ saby.homeManagerModules.default ];
    programs.sabyCenter.browserConfigDirs = [ "net.imput.helium" ];
  };
}
```

Run `sudo nixos-rebuild switch --flake .#workstation` from your system flake, replacing `workstation` with your hostname.

**Without Home Manager**, create a symlink as your normal user after activation. Substitute `chromium` or `google-chrome` for `net.imput.helium` if applicable. Check existing files before replacing anything.

```bash
dir="${XDG_CONFIG_HOME:-$HOME/.config}/net.imput.helium/NativeMessagingHosts"
name=ru.tensor.sbis_plugin_nmh.json
mkdir -p "$dir"
ln -s "/etc/saby-center/$name" "$dir/$name"
```

## Verify

1. Install [SYTools](https://chromewebstore.google.com/detail/sytools/pbcgcpeifkdjijdjambaakmhhpkfgoec), save your work and restart your browser.
2. Launch Saby from the application menu or run `saby` without sudo. Click its tray icon to verify that the window opens.
3. Run `saby-doctor --browser helium` in a second terminal. Other choices are `chromium` and `chrome`. The check covers service status, manifest, component registration and a local native messaging connection.
4. Open [Saby](https://online.saby.ru/) and run “Диагностика рабочего места” to verify browser integration. Electronic signatures require a separate setup.

For upgrades run `nix flake update saby`, rebuild, and restart Desktop and the browser. Removing the modules and any manual symlink leaves runtime data intact. Keep logs, credentials and registration files private.

[Russian guide](../README.md) · [Troubleshooting in Russian](troubleshooting.md)
