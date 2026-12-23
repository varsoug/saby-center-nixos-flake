<div align="center">

# Saby Center NixOS flake

**Saby Desktop, системная служба и подключение браузера на NixOS**

[![Check](https://github.com/varsoug/saby-center-nixos-flake/actions/workflows/check.yml/badge.svg)](https://github.com/varsoug/saby-center-nixos-flake/actions/workflows/check.yml)
[![NixOS](https://img.shields.io/badge/NixOS-x86__64--linux-5277C3?logo=nixos&logoColor=white)](https://nixos.org/)
[![Flake](https://img.shields.io/badge/flake.lock-pinned-405677)](flake.lock)

[Установка](#установка) · [Браузер](#браузер) · [Проверка](#проверка) · [Решение проблем](docs/troubleshooting.md) · [English](docs/english.md)

</div>

Неофициальный flake для одного пользователя на **NixOS x86_64**. Добавляет ярлык Saby, запускает Saby Center при загрузке и подключает расширение SYTools к локальному приложению. Проверено на Helium с Wayland и XWayland. Для Chromium и Google Chrome предусмотрены пути к манифесту, но их работа отдельно не проверялась.

> [!IMPORTANT]
> Saby — проприетарное ПО. При сборке Nix загружает пакеты с сервера Saby и сверяет SHA-256. В репозитории нет бинарных пакетов. Перед установкой ознакомьтесь с [условиями поставщика](https://saby.ru/download). КриптоПро CSP, сертификаты и ключи электронной подписи в состав flake не входят.

## Установка

Нужны включённые flakes, существующая обычная учётная запись и графическая сессия с X11 или XWayland. Пример рассчитан на пользователя `alice` и хост `workstation`. Замените их своими именами. **Сохраните существующие inputs и modules** в системном flake.

1. Добавьте вход в `flake.nix`.

   ```nix
   inputs.saby.url = "github:varsoug/saby-center-nixos-flake";
   ```

2. Передайте `saby` в `outputs` и добавьте модуль к вашему хосту. Если используете `outputs = inputs@{ ... }:`, обращайтесь к модулю через `inputs.saby`.

   ```nix
   outputs = { nixpkgs, saby, ... }: {
     nixosConfigurations.workstation = nixpkgs.lib.nixosSystem {
       system = "x86_64-linux";
       modules = [
         ./configuration.nix
         saby.nixosModules.default
         {
           services.sabyCenter = {
             enable = true;
             user = "alice";
           };
         }
       ];
     };
   };
   ```

3. Выберите один способ подключения браузера ниже. Для Home Manager добавьте его настройки **до** пересборки. В каталоге системного flake выполните:

   ```bash
   nix flake lock
   sudo nixos-rebuild switch --flake .#workstation
   ```

Flake использует свой закреплённый nixpkgs и разрешает unfree только для пакета `saby` внутри этого импорта. Глобальный `allowUnfree` для Saby не требуется. Один `nix build` собирает пакет, но для работы нужны также служба и манифест.

## Браузер

Установите [SYTools из Chrome Web Store](https://chromewebstore.google.com/detail/sytools/pbcgcpeifkdjijdjambaakmhhpkfgoec) в тот профиль, где открываете Saby. Манифест разрешает доступ только этому расширению. Используйте обычную установку браузера с доступом к Nix store. Flatpak, Snap и Firefox не проверялись.

| Браузер | Каталог относительно `$XDG_CONFIG_HOME` | Аргумент `saby-doctor` |
| --- | --- | --- |
| Helium | `net.imput.helium` | `helium` |
| Chromium | `chromium` | `chromium` |
| Google Chrome | `google-chrome` | `chrome` |

### С Home Manager

Если Home Manager уже подключён как модуль NixOS, добавьте этот блок в тот же список `modules`, где виден аргумент `saby`. Не импортируйте сам Home Manager повторно.

```nix
{
  home-manager.users.alice = {
    imports = [ saby.homeManagerModules.default ];
    programs.sabyCenter.browserConfigDirs = [ "net.imput.helium" ];
  };
}
```

Для отдельного Home Manager добавьте тот же input, включите `saby.homeManagerModules.default` в `homeConfigurations.<имя>.modules` и задайте `programs.sabyCenter.browserConfigDirs` в `home.nix`. Системный модуль всё равно нужен. Обновляйте оба flake согласованно.

### Без Home Manager

После пересборки выполните от имени пользователя рабочего стола **без sudo**. Для другого браузера замените значение `browser` по таблице.

```bash
browser=net.imput.helium
dir="${XDG_CONFIG_HOME:-$HOME/.config}/$browser/NativeMessagingHosts"
manifest=ru.tensor.sbis_plugin_nmh.json
mkdir -p "$dir"
ln -s "/etc/saby-center/$manifest" "$dir/$manifest"
```

Если файл уже есть, сначала проверьте `readlink -f "$dir/$manifest"`. Не перезаписывайте манифест другой установки. При нестандартном `--user-data-dir` используйте каталог `NativeMessagingHosts` непосредственно в нём, рядом с `Default`.

## Проверка

1. Полностью закройте и снова запустите браузер после сохранения работы. Откройте **Saby** из меню приложений или выполните `saby` в графической сессии. Значок должен появиться в трее.
2. Во втором терминале без sudo запустите `saby-doctor --browser helium`. Для Helium аргумент необязателен.

   ```text
   OK    SabyCenter.service
   OK    helium native host manifest
   OK    Center installed
   OK    Center running
   OK    Plugin installed
   OK    Plugin running
   OK    Native Messaging → Desktop
   ```

3. На [online.saby.ru](https://online.saby.ru/) откройте «Диагностика рабочего места». Проверьте пункты «Расширение SYTools установлено», «Приложение Saby установлено» и «Сайты и сервисы доступны». Названия могут отличаться. Это проверяет реальный путь от страницы до приложения. Команда в терминале тестирует локальные компоненты отдельно от вкладки.

Если мастер предлагает СКЗИ, это отдельная проверка. Когда электронная подпись не нужна, выберите «Пропустить», если мастер предлагает такой вариант. Для подписания требуется совместимая настройка ЭП.

## Как компоненты находят друг друга

```mermaid
flowchart LR
  A["Сайт Saby"] --> B["SYTools"]
  B -->|"Native Messaging"| C["saby-nmh"]
  C -->|"Запуск и связь"| D["Saby Desktop"]
  C -->|"Статус службы"| E["Saby Center"]
  D <-->|"localhost"| E
```

| Компонент | Версия | Назначение |
| --- | --- | --- |
| Saby Center | `26.6200.203` | Системная служба `SabyCenter.service` с правами выбранного пользователя |
| Saby Desktop | `26.6213.116` | Приложение, интерфейс и значок в трее. В диагностике расширения называется `Plugin` |
| NMH Transport | `26.6200.115` | Программа `saby-nmh`, которую браузер запускает через манифест |
| GTK 2 | `2.24.33-7` | Библиотеки совместимости для модуля File System внутри окружения Saby |

[Модуль NixOS](modules/nixos.nix) даёт Center отдельную файловую систему через монтирования systemd. Служба остаётся в пространстве пользователей хоста и может сопоставить локальное соединение с процессом Desktop. Приложение и транспорт запускаются в FHS-окружении. Все три компонента видят один реестр поставщика в `/var/lib/saby-center`. Он создаётся на машине при запуске службы, вне Nix store.

## Обновление и удаление

```bash
nix flake update saby
sudo nixos-rebuild switch --flake .#workstation
```

После обновления перезапустите Desktop и браузер. Для отката восстановите предыдущий `flake.lock` и пересоберите систему. Для удаления уберите модуль и настройки Home Manager, затем input и пересоберите систему. При ручной настройке удалите только созданную вами ссылку в `NativeMessagingHosts`. Состояние в `/var/lib/saby-center`, `~/.Tensor` и `~/.NmhTransport` сохраняется.

[Диагностика неполадок](docs/troubleshooting.md) · [Разработка и обновление пакетов](CONTRIBUTING.md) · [Сообщить о проблеме](https://github.com/varsoug/saby-center-nixos-flake/issues)
