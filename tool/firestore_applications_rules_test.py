"""The applications rules, against the emulator, with the shipped file."""
import json, os, signal, socket, subprocess, sys, time, urllib.request, urllib.error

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

def sign_up(email):
    st, b = call(f"{AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake",
                 "POST", body={"email": email, "password": "Passw0rd-test",
                               "returnSecureToken": True})
    return b["localId"], b["idToken"]

results = []
def check(name, ok, detail=""):
    results.append(ok)
    print(("PASS  " if ok else "FAIL  ") + name + (f"  [{detail}]" if detail else ""))

emu = subprocess.Popen(["./node_modules/.bin/firebase", "emulators:start",
                        "--only", "firestore,auth", "--project", PROJECT,
                        "--config", "firebase.json"],
                       cwd="/tmp/fbt", stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL, preexec_fn=os.setsid)
try:
    if not wait_port(8181) or not wait_port(9199):
        raise SystemExit("emulators did not come up")
    time.sleep(1.0)
    admin_uid, admin_tok = sign_up("admin@test.local")
    member_uid, member_tok = sign_up("member@test.local")
    other_uid, other_tok = sign_up("other@test.local")
    call(f"{BASE}/owners/{admin_uid}", "PATCH", token="owner",
         body={"fields": {"role": {"stringValue": "platformAdmin"}}})

    app_doc = {"fields": {
        "uid": {"stringValue": member_uid},
        "email": {"stringValue": "member@test.local"},
        "kind": {"stringValue": "coach"},
        "name": {"stringValue": "أحمد شعبان"},
        "area": {"stringValue": "المعادي"},
        "phone": {"stringValue": "01012345678"},
        "status": {"stringValue": "pending"},
        "answers": {"mapValue": {"fields": {"specialty": {"stringValue": "حديد"}}}},
    }}

    st, _ = call(f"{BASE}/applications?documentId=APP-1", "POST", token=member_tok, body=app_doc)
    check("an applicant may submit his own application", st == 200, f"HTTP {st}")

    forged = json.loads(json.dumps(app_doc))
    forged["fields"]["uid"] = {"stringValue": other_uid}
    st, _ = call(f"{BASE}/applications?documentId=APP-2", "POST", token=member_tok, body=forged)
    check("he may NOT submit one in someone else's name", st == 403, f"HTTP {st}")

    approved_early = json.loads(json.dumps(app_doc))
    approved_early["fields"]["status"] = {"stringValue": "approved"}
    st, _ = call(f"{BASE}/applications?documentId=APP-3", "POST", token=member_tok, body=approved_early)
    check("an application may NOT arrive already approved", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/applications/APP-1?updateMask.fieldPaths=status", "PATCH",
                 token=member_tok, body={"fields": {"status": {"stringValue": "approved"}}})
    check("an applicant may NOT approve himself", st == 403, f"HTTP {st}")

    st, got = call(f"{BASE}/applications/APP-1", token=member_tok)
    check("he reads his own application", st == 200, f"HTTP {st}")
    st, _ = call(f"{BASE}/applications/APP-1", token=other_tok)
    check("another member may NOT read it", st == 403, f"HTTP {st}")
    st, _ = call(f"{BASE}/applications/APP-1", token=admin_tok)
    check("the admin reads it", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/applications/APP-1?updateMask.fieldPaths=status", "PATCH",
                 token=admin_tok, body={"fields": {"status": {"stringValue": "approved"}}})
    check("the admin may approve", st == 200, f"HTTP {st}")
    st, got = call(f"{BASE}/applications/APP-1", token=member_tok)
    check("the applicant sees the decision", got.get("fields", {}).get("status", {}).get("stringValue") == "approved")

    st, _ = call(f"{BASE}/applications/APP-1", "DELETE", token=admin_tok)
    check("an application may NOT be deleted", st == 403, f"HTTP {st}")

    # The door the approval writes: the provider record and the invite naming
    # the account. Only the admin writes them, only the named account reads
    # them, and a suspension is the only thing that closes one.
    prov = {"fields": {
        "id": {"stringValue": "p-APP-1"},
        "uid": {"stringValue": member_uid},
        "email": {"stringValue": "member@test.local"},
        "name": {"stringValue": "أحمد شعبان"},
        "phone": {"stringValue": "01012345678"},
        "kind": {"stringValue": "coach"},
        "area": {"stringValue": "المعادي"},
        "applicationId": {"stringValue": "APP-1"},
        "active": {"booleanValue": True},
    }}
    st, _ = call(f"{BASE}/providers?documentId=p-APP-1", "POST", token=admin_tok, body=prov)
    check("the admin's approval may create the provider", st == 200, f"HTTP {st}")

    invite = {"fields": {
        "id": {"stringValue": member_uid},
        "providerId": {"stringValue": "p-APP-1"},
        "uid": {"stringValue": member_uid},
        "email": {"stringValue": "member@test.local"},
        "name": {"stringValue": "أحمد شعبان"},
        "phone": {"stringValue": "01012345678"},
        "kind": {"stringValue": "coach"},
        "placement": {"stringValue": "المعادي"},
        "status": {"stringValue": "accepted"},
        "applicationId": {"stringValue": "APP-1"},
    }}
    st, _ = call(f"{BASE}/providerInvites?documentId={member_uid}", "POST",
                 token=admin_tok, body=invite)
    check("the admin may write the invite", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/providerInvites/{member_uid}", token=member_tok)
    check("the applicant reads his own invite", st == 200, f"HTTP {st}")
    st, _ = call(f"{BASE}/providerInvites/{member_uid}", token=other_tok)
    check("another account may NOT read his invite", st == 403, f"HTTP {st}")

    self_invite = json.loads(json.dumps(invite))
    self_invite["fields"]["uid"] = {"stringValue": other_uid}
    self_invite["fields"]["id"] = {"stringValue": other_uid}
    st, _ = call(f"{BASE}/providerInvites?documentId={other_uid}", "POST",
                 token=other_tok, body=self_invite)
    check("a member may NOT write himself a door", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/providers/p-APP-1", token=member_tok)
    check("the provider reads his own record", st == 200, f"HTTP {st}")
    st, _ = call(f"{BASE}/providers/p-APP-1", token=other_tok)
    check("another account may NOT read it", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/providers/p-APP-1?updateMask.fieldPaths=active", "PATCH",
                 token=member_tok, body={"fields": {"active": {"booleanValue": False}}})
    check("a provider may NOT switch his own dashboard off", st == 403, f"HTTP {st}")
    st, _ = call(f"{BASE}/providers/p-APP-1?updateMask.fieldPaths=active", "PATCH",
                 token=admin_tok, body={"fields": {"active": {"booleanValue": False}}})
    check("the admin may suspend a provider", st == 200, f"HTTP {st}")
    st, _ = call(f"{BASE}/providers/p-APP-1", "DELETE", token=admin_tok)
    check("a provider may NOT be deleted", st == 403, f"HTTP {st}")

    print(f"\n{sum(results)}/{len(results)} passed")
    sys.exit(0 if all(results) else 1)
finally:
    os.killpg(os.getpgid(emu.pid), signal.SIGTERM)
