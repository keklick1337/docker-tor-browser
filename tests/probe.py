"""Checks a Tor Browser started with -marionette on the local port 2828."""
import json
import socket
import sys
import time

for _ in range(60):
    try:
        sock = socket.create_connection(("127.0.0.1", 2828), 30)
        break
    except OSError:
        time.sleep(1)
else:
    sys.exit("marionette did not start")
stream = sock.makefile("rb")


def receive():
    size = b""
    while (char := stream.read(1)) != b":":
        if not char:
            sys.exit("browser closed the connection")
        size += char
    return json.loads(stream.read(int(size)))


def command(name, params):
    data = json.dumps([0, 1, name, params]).encode()
    sock.sendall(str(len(data)).encode() + b":" + data)
    _, _, error, result = receive()
    if error:
        sys.exit(f"{name}: {error['message']}")
    return result


receive()
command("WebDriver:NewSession", {})
command("Marionette:SetContext", {"value": "chrome"})
state = json.loads(command("WebDriver:ExecuteScript", {"sandbox": "system", "args": [], "script": """
return (async () => {
  const { Downloads } = ChromeUtils.importESModule("resource://gre/modules/Downloads.sys.mjs");
  const dir = await Downloads.getPreferredDownloadsDirectory();
  await IOUtils.writeUTF8(PathUtils.join(dir, "probe.txt"), "ok");
  const info = await IOUtils.readJSON(
    PathUtils.join(Services.dirsvc.get("GreD", Ci.nsIFile).path, "tbb_version.json"));
  const win = Services.wm.getMostRecentWindow("navigator:browser");
  return JSON.stringify({
    version: info.version,
    policies: Services.policies.status == Services.policies.ACTIVE,
    updates: Services.policies.isAllowed("appUpdate"),
    notifications: win.gNotificationBox.allNotifications.map(n => n.getAttribute("value")),
  });
})();"""})["value"])
print(state)
expected = {"version": sys.argv[1], "policies": True, "updates": False, "notifications": []}
if state != expected:
    sys.exit(f"expected {expected}")
