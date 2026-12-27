"""Drive the app's ads + analytics flow in headless Chrome over CDP.

No virtual clock: the page runs in real time, the driver waits for the flow to
finish, then asks the page for the lines the app produced. After that it reads
the emulator's own documents over REST, so the numbers in the report come from
the database and not from the app's own say-so.
"""
import base64, json, os, signal, socket, subprocess, sys, time, urllib.request, urllib.error
import websocket

PROJECT = "gymreach-app-eg"
FS, AUTH = "http://127.0.0.1:8181", "http://127.0.0.1:9199"
BASE = f"{FS}/v1/projects/{PROJECT}/databases/(default)/documents"


def wait_port(port, timeout=60):
    end = time.time() + timeout
    while time.time() < end:
        try:
            with socket.create_connection(("127.0.0.1", port), timeout=1):
                return True
        except OSError:
            time.sleep(0.3)
    return False


def call(url, method="GET", token=None, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw.strip() else {})
    except urllib.error.HTTPError as e:
        return e.code, {}


emu = subprocess.Popen(["./node_modules/.bin/firebase", "emulators:start",
                        "--only", "firestore,auth", "--project", PROJECT,
                        "--config", "firebase.json"],
                       cwd="/tmp/fbt", stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL, preexec_fn=os.setsid)
chrome = server = None
try:
    if not wait_port(8181) or not wait_port(9199):
        raise SystemExit("emulators did not come up")
    time.sleep(1.0)
    st, body = call(f"{AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake",
                    "POST", body={"email": "admin@test.local",
                                  "password": "Passw0rd-test", "returnSecureToken": True})
    if st != 200:
        raise SystemExit(f"signUp failed {st}")
    uid = body["localId"]
    st, _ = call(f"{BASE}/owners/{uid}", "PATCH", token="owner",
                 body={"fields": {"role": {"stringValue": "platformAdmin"}}})
    print(f"seeded owners/{uid}: HTTP {st}")
    st2, _ = call(f"{AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake",
                  "POST", body={"email": "member@test.local",
                                "password": "Passw0rd-test", "returnSecureToken": True})
    print(f"created member@test.local: HTTP {st2}")

    server = subprocess.Popen([sys.executable, "-m", "http.server", "8191"],
                              cwd="/tmp/clone3/build/web",
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                              preexec_fn=os.setsid)
    time.sleep(1.0)
    chrome = subprocess.Popen(["google-chrome", "--headless=new", "--no-sandbox",
                               "--remote-debugging-port=9333",
                               "--user-data-dir=/tmp/adsverify/profile-ads",
                               "--window-size=760,900", "about:blank"],
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                              preexec_fn=os.setsid)
    if not wait_port(9333):
        raise SystemExit("chrome devtools did not come up")
    tabs = json.loads(urllib.request.urlopen("http://127.0.0.1:9333/json").read())
    ws_url = [t for t in tabs if t["type"] == "page"][0]["webSocketDebuggerUrl"]
    ws = websocket.create_connection(ws_url, timeout=90)
    n = [0]

    def send(method, **params):
        n[0] += 1
        ws.send(json.dumps({"id": n[0], "method": method, "params": params}))
        while True:
            msg = json.loads(ws.recv())
            if msg.get("id") == n[0]:
                return msg.get("result", {})

    send("Page.enable")
    send("Page.navigate", url="http://127.0.0.1:8191/index.html")
    lines = []
    deadline = time.time() + 60
    while time.time() < deadline:
        time.sleep(2)
        res = send("Runtime.evaluate", expression=(
            "window.sessionStorage.getItem('catalogueFlowResults') || ''"), returnByValue=True)
        text = res.get("result", {}).get("value") or ""
        found = [s for s in text.split("\n") if s.startswith(("PASS", "FAIL"))]
        if found:
            lines = found
        if lines and any("the seed flag is readable" in l for l in lines):
            break
    print("---- what the app reported ----")
    for l in lines:
        print(l)
    print("-------------------------------")
    res = send("Page.captureScreenshot", format="png")
    open("/downloads/catalogue-flow-emulator.png", "wb").write(base64.b64decode(res["data"]))

    # The database's own answer, read over REST with the bypassing token:
    # these counts do not depend on the app having told the truth.
    st, gyms = call(f"{BASE}/gyms", token="owner")
    rows = gyms.get("documents", [])
    print("gym documents:", len(rows),
          [(d["name"].split("/")[-1],
            d.get("fields", {}).get("seed", {}).get("booleanValue"),
            d.get("fields", {}).get("name", {}).get("stringValue"))
           for d in rows[:5]])
    st, cs = call(f"{BASE}/coaches", token="owner")
    crows = cs.get("documents", [])
    print("coach documents:", len(crows),
          [(d["name"].split("/")[-1],
            d.get("fields", {}).get("seed", {}).get("booleanValue"))
           for d in crows[:5]])

    print("PASSED" if lines and all(l.startswith("PASS") for l in lines) and len(lines) >= 16
          else "NOT ALL PASSED")
finally:
    for p in (chrome, server, emu):
        if p:
            try:
                os.killpg(os.getpgid(p.pid), signal.SIGTERM)
            except Exception:
                pass
