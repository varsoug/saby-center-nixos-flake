"""Check the Saby integration without reading browser data or starting Desktop."""

import argparse
import json
import os
from pathlib import Path
import select
import struct
import subprocess
import sys
import time
import uuid

HOST = "ru.tensor.sbis_plugin_nmh"
ORIGIN = "chrome-extension://pbcgcpeifkdjijdjambaakmhhpkfgoec/"
BROWSERS = {
    "helium": "net.imput.helium",
    "chromium": "chromium",
    "chrome": "google-chrome",
}


def read_exact(fd, size, deadline):
    result = bytearray()
    while len(result) < size:
        if not select.select([fd], [], [], max(0, deadline - time.monotonic()))[0]:
            raise TimeoutError("native host timed out")
        chunk = os.read(fd, size - len(result))
        if not chunk:
            raise EOFError("native host closed the connection")
        result.extend(chunk)
    return bytes(result)


def request(executable, **fields):
    message = json.dumps({
        "id": -40,
        "tab_id": -40,
        "type": "FROM_BACKGROUND_SCRIPT_TO_NMH",
        "origin": "https://api.sbis.ru",
        **fields,
    }).encode()
    with subprocess.Popen(
        [executable, ORIGIN], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
    ) as proc:
        try:
            proc.stdin.write(struct.pack("<I", len(message)) + message)
            proc.stdin.flush()
            deadline = time.monotonic() + 10
            fd = proc.stdout.fileno()
            size, = struct.unpack("<I", read_exact(fd, 4, deadline))
            if not 0 < size <= 1024 * 1024:
                raise ValueError("invalid native messaging frame")
            reply = json.loads(read_exact(fd, size, deadline))
            if not isinstance(reply, dict) or reply.get("cmd") == "error":
                raise ValueError("native host reported an error")
            return reply["data"]
        finally:
            proc.stdin.close()
            try:
                proc.wait(timeout=2)
            except subprocess.TimeoutExpired:
                proc.kill()


def check(label, passed):
    print(f"{'OK  ' if passed else 'FAIL'}  {label}")
    return passed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--browser", choices=BROWSERS, default="helium")
    args = parser.parse_args()
    if os.geteuid() == 0:
        parser.error("run as the desktop user without sudo")

    ok = check("SabyCenter.service", subprocess.run(
        ["systemctl", "is-active", "--quiet", "SabyCenter.service"]
    ).returncode == 0)
    config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    path = config / BROWSERS[args.browser] / "NativeMessagingHosts" / (HOST + ".json")
    executable = Path(os.environ["SABY_NATIVE_HOST"])
    try:
        manifest = json.loads(path.read_text())
        registered = (
            manifest["name"] == HOST and manifest["type"] == "stdio"
            and manifest["allowed_origins"] == [ORIGIN]
            and Path(manifest["path"]).samefile(executable)
        )
    except (OSError, ValueError, KeyError, TypeError):
        registered = False
    ok &= check(f"{args.browser} native host manifest", registered)
    for app in ("Center", "Plugin"):
        data = request(executable, cmd="run_action", data="", appName=app,
                       action="checkStatusAction", actionId=str(uuid.uuid4()))
        state = json.loads(data)["state"]
        ok &= check(f"{app} installed", state["installed"] is True)
        ok &= check(f"{app} running", state["running"] is True)
    data = request(executable, cmd="connect", appName="Plugin", data="nng")
    ok &= check("Native Messaging → Desktop", data in ("Connection successed", "Connection succeeded"))
    return 0 if ok else 1


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, EOFError, ValueError, KeyError, TypeError) as error:
        sys.exit(f"FAIL  Saby native host ({type(error).__name__})")
