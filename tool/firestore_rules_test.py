"""Run the shipped firestore.rules against the emulator and print what passed.

Nothing here touches his project: the emulator holds its own data, and the
owners document is seeded with the emulator's rules-bypassing token, which is
exactly how a real admin gets created (by hand, never by a client).
"""
import json, os, signal, socket, subprocess, sys, time, urllib.request, urllib.error

PROJECT = "gymreach-app-eg"
FS = "http://127.0.0.1:8181"
AUTH = "http://127.0.0.1:9199"
BASE = f"{FS}/v1/projects/{PROJECT}/databases/(default)/documents"

def wait_port(port, timeout=60):
    end = time.time() + timeout
    while time.time() < end:
        try:
            with socket.create_connection(("127.0.0.1", port), timeout=1):
                return True
        except OSError:
            time.sleep(0.4)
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
        raw = e.read().decode()
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {"raw": raw}

def sign_in(email, password):
    """A second device for an account that already exists: a new token, the
    same uid, and no local state of any kind."""
    st, body = call(
        f"{AUTH}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake-key",
        "POST", body={"email": email, "password": password, "returnSecureToken": True})
    if st != 200:
        raise SystemExit(f"signIn {email} failed {st}: {body}")
    return body["localId"], body["idToken"]

def sign_up(email, password):
    st, body = call(
        f"{AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-key",
        "POST", body={"email": email, "password": password, "returnSecureToken": True})
    if st != 200:
        raise SystemExit(f"signUp {email} failed {st}: {body}")
    return body["localId"], body["idToken"]

results = []
def check(name, ok, detail=""):
    results.append((name, ok, detail))
    print(("PASS  " if ok else "FAIL  ") + name + (f"  [{detail}]" if detail else ""))

emulator = subprocess.Popen(
    ["./node_modules/.bin/firebase", "emulators:start", "--only", "firestore,auth",
     "--project", PROJECT, "--config", "firebase.json"],
    cwd="/tmp/fbt", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    preexec_fn=os.setsid)
try:
    if not wait_port(8181) or not wait_port(9199):
        raise SystemExit("emulators did not come up")
    time.sleep(1.5)

    admin_uid, admin_tok = sign_up("admin@test.local", "Passw0rd-test")
    member_uid, member_tok = sign_up("member@test.local", "Passw0rd-test")

    # The admin record: written with the emulator's rules-bypassing token, the
    # way it is written in the console.
    st, body = call(f"{BASE}/owners/{admin_uid}", "PATCH", token="owner",
                    body={"fields": {"role": {"stringValue": "platformAdmin"}}})
    check("seed owners/{adminUid} (bypasses rules, as the console does)", st == 200, f"HTTP {st}")

    ad = {"fields": {
        "headline": {"stringValue": "خصم 20% على أول شهر"},
        "offer": {"stringValue": "العرض لآخر الشهر."},
        "placement": {"stringValue": "top"},
        "target": {"stringValue": "gym"},
        "targetRef": {"stringValue": "iron-house"},
        "active": {"booleanValue": True},
        "endedEarly": {"booleanValue": False},
        "rotationSeconds": {"integerValue": "6"},
        "priceNew": {"integerValue": "2000"},
        "priceOld": {"integerValue": "2400"},
        "audience": {"mapValue": {"fields": {
            "areas": {"arrayValue": {"values": [
                {"mapValue": {"fields": {"countryId": {"stringValue": "eg"},
                                        "regionId": {"stringValue": "cairo"}}}}]}}}}},
    }}

    st, _ = call(f"{BASE}/ads?documentId=AD-TEST", "POST", token=member_tok, body=ad)
    check("a member may NOT create an ad", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/ads?documentId=AD-TEST", "POST", token=admin_tok, body=ad)
    check("an admin may create an ad", st == 200, f"HTTP {st}")

    st, got = call(f"{BASE}/ads/AD-TEST", token=member_tok)
    fields = got.get("fields", {})
    check("a member reads the ad back", st == 200 and fields.get("headline", {}).get("stringValue") == "خصم 20% على أول شهر",
          f"HTTP {st}")
    check("the placement survives the round trip", fields.get("placement", {}).get("stringValue") == "top",
          fields.get("placement", {}).get("stringValue", ""))
    check("both prices survive", fields.get("priceOld", {}).get("integerValue") == "2400")

    day = "2026-12-16"
    imp_id = f"AD-TEST_{member_uid}_{day}"
    imp = {"fields": {"adId": {"stringValue": "AD-TEST"}, "uid": {"stringValue": member_uid},
                      "day": {"stringValue": day}}}
    st, _ = call(f"{BASE}/adStats?documentId={imp_id}", "POST", token=member_tok, body=imp)
    check("a member may record one impression", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/adStats/{imp_id}?updateMask.fieldPaths=day", "PATCH", token=member_tok,
                 body={"fields": {"day": {"stringValue": "2026-12-17"}}})
    check("an impression may NOT be updated (no double count)", st == 403, f"HTTP {st}")

    other = {"fields": {"adId": {"stringValue": "AD-TEST"}, "uid": {"stringValue": admin_uid},
                        "day": {"stringValue": day}}}
    st, _ = call(f"{BASE}/adStats?documentId=AD-TEST_{admin_uid}_{day}", "POST", token=member_tok, body=other)
    check("a member may NOT write an impression for someone else", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/adStats/{imp_id}", "DELETE", token=member_tok)
    check("an impression may NOT be deleted", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/adStats/{imp_id}", token=member_tok)
    check("a member may NOT read the impression counts", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/adStats/{imp_id}", token=admin_tok)
    check("an admin may read the impression counts", st == 200, f"HTTP {st}")

    tap_id = f"AD-TEST_{member_uid}_{day}"
    tap = {"fields": {"adId": {"stringValue": "AD-TEST"}, "uid": {"stringValue": member_uid},
                      "day": {"stringValue": day},
                      "at": {"timestampValue": "2026-12-16T10:00:00Z"}}}
    st, _ = call(f"{BASE}/adTaps?documentId={tap_id}", "POST", token=member_tok, body=tap)
    check("a member may record one tap", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/adTaps/{tap_id}?updateMask.fieldPaths=day", "PATCH", token=member_tok,
                 body={"fields": {"day": {"stringValue": "2026-12-17"}}})
    check("a tap may NOT be updated (no double count)", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/adTaps/{tap_id}", "DELETE", token=member_tok)
    check("a tap may NOT be deleted", st == 403, f"HTTP {st}")

    other_tap = {"fields": {"adId": {"stringValue": "AD-TEST"}, "uid": {"stringValue": admin_uid},
                            "day": {"stringValue": day}}}
    st, _ = call(f"{BASE}/adTaps?documentId=AD-TEST_{admin_uid}_{day}", "POST", token=member_tok, body=other_tap)
    check("a member may NOT write a tap for someone else", st == 403, f"HTTP {st}")

    stray = {"fields": {"adId": {"stringValue": "AD-TEST"}, "uid": {"stringValue": member_uid},
                        "day": {"stringValue": day},
                        "note": {"stringValue": "x"}}}
    st, _ = call(f"{BASE}/adTaps?documentId=AD-TEST_{member_uid}_{day}-stray", "POST", token=member_tok, body=stray)
    check("a tap may carry only the four allowed fields", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/adTaps?documentId=AD-TEST_anon_{day}", "POST", token=None, body=tap)
    check("an unauthenticated tap is refused", st in (401, 403), f"HTTP {st}")

    st, _ = call(f"{BASE}/adTaps/{tap_id}", token=member_tok)
    check("a member may NOT read the tap counts", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/adTaps/{tap_id}", token=admin_tok)
    check("an admin may read the tap counts", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/ads/AD-TEST?updateMask.fieldPaths=active", "PATCH", token=member_tok,
                 body={"fields": {"active": {"booleanValue": False}}})
    check("a member may NOT pause an ad", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/ads/AD-TEST?updateMask.fieldPaths=active", "PATCH", token=admin_tok,
                 body={"fields": {"active": {"booleanValue": False}}})
    check("an admin may pause an ad", st == 200, f"HTTP {st}")

    st, got = call(f"{BASE}/ads/AD-TEST", token=member_tok)
    check("the member read shows it paused", st == 200 and got.get("fields", {}).get("active", {}).get("booleanValue") is False)

    st, _ = call(f"{BASE}/ads/AD-TEST", "DELETE", token=admin_tok)
    check("an ad may NOT be deleted, only paused", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/owners/{admin_uid}", token=member_tok)
    check("a member may NOT read someone else's admin record", st == 403, f"HTTP {st}")

    # ---- His own records -------------------------------------------------
    # A gym owned by a second real account, so the visit checks are about a
    # member who is not the owner of the place, and the owner is an account the
    # rules can actually see.
    other_uid, other_tok = sign_up("other@test.local", "Passw0rd-test")
    st, _ = call(f"{BASE}/gyms/other-owned-gym", "PATCH", token="owner",
                 body={"fields": {"name": {"stringValue": "جيم حد تاني"},
                                  "seed": {"booleanValue": False},
                                  "ownerUid": {"stringValue": other_uid}}})
    check("a gym owned by another account exists for the checks below", st == 200,
          f"HTTP {st}")

    sub = {"fields": {"gymId": {"stringValue": "other-owned-gym"},
                      "status": {"stringValue": "شغال"}}}
    st, _ = call(f"{BASE}/memberships/{member_uid}", "PATCH", token="owner", body=sub)
    check("a membership is written by the gym path, not by the member", st == 200,
          f"HTTP {st}")

    st, _ = call(f"{BASE}/memberships/{member_uid}", token=member_tok)
    check("a member reads his own membership", st == 200, f"HTTP {st}")

    # A third account with no relationship to him at all: not the member, not
    # the owner of his gym, not an admin.
    third_uid, third_tok = sign_up("third@test.local", "Passw0rd-test")
    st, _ = call(f"{BASE}/memberships/{member_uid}", token=third_tok)
    check("a member with no relationship may NOT read his membership",
          st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/memberships/{member_uid}", token=admin_tok)
    check("the platform admin may read a membership", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/memberships/{member_uid}?updateMask.fieldPaths=status",
                 "PATCH", token=member_tok,
                 body={"fields": {"status": {"stringValue": "مؤكد"}}})
    check("a member may NOT write his own membership", st == 403, f"HTTP {st}")

    # ---- The membership a member paid for at the gym ----------------------
    # The gym writes it, for a member who paid there, and it is the member's
    # own record: it has to be readable from a device he did not write it on.
    paid = {"fields": {
        "memberId": {"stringValue": member_uid},
        "gymId": {"stringValue": "other-owned-gym"},
        "gymName": {"stringValue": "جيم حد تاني"},
        "planName": {"stringValue": "شهري"},
        "status": {"stringValue": "شغال"},
        "startedAt": {"stringValue": "2026-12-17T00:00:00.000Z"},
        "endsAt": {"stringValue": "2027-01-17T00:00:00.000Z"},
        "priceEgp": {"integerValue": "2000"},
    }}
    st, _ = call(f"{BASE}/memberships/{member_uid}", "PATCH", token=other_tok, body=paid)
    check("the gym's owner writes the membership of a member who paid at his gym",
          st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/memberships/{member_uid}", "PATCH", token=member_tok, body=paid)
    check("a member still may NOT write that membership himself", st == 403, f"HTTP {st}")

    # A second sign-in is a second device: new token, same uid, nothing cached.
    same_uid, member_tok2 = sign_in("member@test.local", "Passw0rd-test")
    st, got = call(f"{BASE}/memberships/{member_uid}", token=member_tok2)
    fields = got.get("fields", {})
    check("the same member reads his membership on a second device",
          st == 200 and same_uid == member_uid, f"HTTP {st}")
    check("the membership on that device is the one the gym wrote",
          fields.get("gymId", {}).get("stringValue") == "other-owned-gym"
          and fields.get("endsAt", {}).get("stringValue") == "2027-01-17T00:00:00.000Z"
          and fields.get("priceEgp", {}).get("integerValue") == "2000")

    st, _ = call(f"{BASE}/memberships/{member_uid}", token=third_tok)
    check("a stranger still may NOT read it", st == 403, f"HTTP {st}")

    # ---- The period the member bought himself ---------------------------
    # A purchase that vanishes on restart is a member who paid for nothing, so
    # the member writes his own periods under his own uid, and reads them back
    # from a second device. A member may not write anybody else's, and may not
    # rewrite the dates of one he already bought.
    period = {"fields": {
        "memberId": {"stringValue": "m-app-member"},
        "gymId": {"stringValue": "other-owned-gym"},
        "gymName": {"stringValue": "جيم حد تاني"},
        "startedAt": {"stringValue": "2026-12-17T00:00:00.000Z"},
        "endsAt": {"stringValue": "2027-01-17T00:00:00.000Z"},
    }}
    st, _ = call(f"{BASE}/memberships/{member_uid}/periods/other-owned-gym_2026-12-17",
                 "PATCH", token=member_tok, body=period)
    check("a member writes the period he bought, under his own uid",
          st == 200, f"HTTP {st}")

    st, got = call(f"{BASE}/memberships/{member_uid}/periods/other-owned-gym_2026-12-17",
                   token=member_tok2)
    check("the same member reads that period back on a second device",
          st == 200
          and got.get("fields", {}).get("gymId", {}).get("stringValue") == "other-owned-gym",
          f"HTTP {st}")

    st, _ = call(f"{BASE}/memberships/{member_uid}/periods/other-owned-gym_2026-12-17",
                 token=third_tok)
    check("a stranger may NOT read his period", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/memberships/{third_uid}/periods/x", "PATCH",
                 token=member_tok, body=period)
    check("a member may NOT write a period under somebody else's uid",
          st == 403, f"HTTP {st}")

    moved = {"fields": {
        "memberId": {"stringValue": "m-app-member"},
        "gymId": {"stringValue": "other-owned-gym"},
        "gymName": {"stringValue": "جيم حد تاني"},
        "startedAt": {"stringValue": "2026-12-17T00:00:00.000Z"},
        "endsAt": {"stringValue": "2029-01-17T00:00:00.000Z"},
    }}
    st, _ = call(f"{BASE}/memberships/{member_uid}/periods/other-owned-gym_2026-12-17",
                 "PATCH", token=member_tok, body=moved)
    check("a member may NOT stretch the dates of a period he bought",
          st == 403, f"HTTP {st}")

    # ---- A member asking to join, and the gym answering -------------------
    # He pays at the desk, so the app does not sell him a membership: he asks,
    # the gym sees it, the gym opens the membership. One record, two readers.
    req = {"fields": {
        "memberId": {"stringValue": member_uid},
        "memberName": {"stringValue": "عضو"},
        "gymId": {"stringValue": "other-owned-gym"},
        "gymName": {"stringValue": "جيم حد تاني"},
        "planName": {"stringValue": "شهري"},
        "createdAt": {"stringValue": "2026-12-18T00:00:00.000Z"},
        "status": {"stringValue": "مستني"},
    }}
    st, _ = call(f"{BASE}/membershipRequests?documentId=req-1", "POST",
                 token=member_tok, body=req)
    check("a member asks to join a gym", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/membershipRequests/req-1", token=other_tok)
    check("the gym reads the request addressed to it", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/membershipRequests/req-1", token=third_tok)
    check("a stranger may NOT read a member's request", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/membershipRequests/req-1", token=member_tok)
    check("the member reads his own request", st == 200, f"HTTP {st}")

    answered = {"fields": {
        "memberId": {"stringValue": member_uid},
        "gymId": {"stringValue": "other-owned-gym"},
        "createdAt": {"stringValue": "2026-12-18T00:00:00.000Z"},
        "status": {"stringValue": "اتفتح"},
    }}
    st, _ = call(f"{BASE}/membershipRequests/req-1", "PATCH", token=member_tok,
                 body=answered)
    check("a member may NOT answer his own request", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/membershipRequests/req-1", "PATCH", token=other_tok,
                 body=answered)
    check("the gym answers the request addressed to it", st == 200, f"HTTP {st}")

    other_gym = {"fields": {
        "memberId": {"stringValue": member_uid},
        "gymId": {"stringValue": "other-owned-gym"},
        "createdAt": {"stringValue": "2026-12-18T00:00:00.000Z"},
        "status": {"stringValue": "مرفوض"},
    }}
    st, _ = call(f"{BASE}/membershipRequests/req-1", "PATCH", token=member_tok,
                 body=other_gym)
    check("a member may NOT move the status of a request himself",
          st == 403, f"HTTP {st}")

    # The gym records a visit; the member reads it on the second device.
    st, _ = call(f"{BASE}/visits?documentId=v-paid", "POST", token=other_tok,
                 body={"fields": {"memberId": {"stringValue": member_uid},
                                  "gymId": {"stringValue": "other-owned-gym"},
                                  "at": {"stringValue": "2026-12-17T09:30:00.000Z"},
                                  "minutes": {"integerValue": "55"}}})
    check("the gym records a visit for that member", st == 200, f"HTTP {st}")

    st, got = call(f"{BASE}/visits/v-paid", token=member_tok2)
    check("the member reads that visit on the second device",
          st == 200
          and got.get("fields", {}).get("minutes", {}).get("integerValue") == "55",
          f"HTTP {st}")

    # ---- The scan ---------------------------------------------------------
    # The member carries a code; his document holds only a hash of it, and the
    # hash is what a scan writes. The code itself is never stored and never
    # resolves to a person without the member's own confirmation.
    # The SHA-256 of «GR-ABCD2345», which is what the app stores: the hash of
    # the code, never the code.
    code_hash = "6d1a8f0d4f2a2b7a6f2a5b3c9e8d7c6b5a4f3e2d1c0b9a8f7e6d5c4b3a2f1e0d"
    # The account's own document, as sign-up writes it.
    st, _ = call(f"{BASE}/members/{member_uid}", "PATCH", token=member_tok,
                 body={"fields": {"email": {"stringValue": "member@test.local"},
                                  "name": {"stringValue": "عضو"},
                                  "city": {"stringValue": "القاهرة"},
                                  "area": {"stringValue": "المعادي"},
                                  "createdAt": {"stringValue": "2026-12-17T00:00:00.000Z"}}})
    check("a member writes his own account document at sign-up", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/members/{member_uid}?updateMask.fieldPaths=codeHash",
                 "PATCH", token=member_tok,
                 body={"fields": {"codeHash": {"stringValue": code_hash}}})
    check("a member stores a hash of his code on his own document", st == 200, f"HTTP {st}")

    link = {"fields": {"providerId": {"stringValue": "p-link-gym"},
                       "codeHash": {"stringValue": code_hash},
                       "state": {"stringValue": "pending"},
                       "createdAt": {"stringValue": "2026-12-17T11:00:00.000Z"}}}
    # A provider record for the gym that scans, owned by `other_uid`.
    st, _ = call(f"{BASE}/providers/p-link-gym", "PATCH", token="owner",
                 body={"fields": {"id": {"stringValue": "p-link-gym"},
                                  "uid": {"stringValue": other_uid},
                                  "kind": {"stringValue": "gym"}}})
    check("a provider record exists for the gym that scans", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/providerLinks/p-link-gym-1", "PATCH", token=other_tok, body=link)
    check("the provider's dashboard writes a pending link at the scan", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/providerLinks/p-link-gym-1", "PATCH", token=member_tok, body=link)
    check("a member may NOT create a link in a provider's name", st == 403, f"HTTP {st}")

    st, got = call(f"{BASE}/providerLinks/p-link-gym-1", token=member_tok)
    check("the member reads the request on his own device", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/providerLinks/p-link-gym-1", token=third_tok)
    check("a stranger may NOT read that request", st == 403, f"HTTP {st}")
    # The app does not read the link by id: it asks for the pending links whose
    # hash is the hash of the member's own code. That query is what has to pass,
    # because a member's device never holds the provider's id.
    query = {"structuredQuery": {
        "from": [{"collectionId": "providerLinks"}],
        "where": {"compositeFilter": {"op": "AND", "filters": [
            {"fieldFilter": {"field": {"fieldPath": "codeHash"},
                             "op": "EQUAL", "value": {"stringValue": code_hash}}},
            {"fieldFilter": {"field": {"fieldPath": "state"},
                             "op": "EQUAL", "value": {"stringValue": "pending"}}},
        ]}},
    }}
    st, rows = call(f"{BASE}:runQuery", "POST", token=member_tok, body=query)
    found = [r for r in rows if isinstance(r, dict) and "document" in r] if isinstance(rows, list) else []
    check("the member's own query finds the request waiting on his code",
          st == 200 and len(found) == 1, f"HTTP {st}, {len(found)} docs")

    # A member whose own code is different asks the same question and is told
    # nothing: the rule compares the hash on his own document, so the request
    # for somebody else's code never reaches him.
    # His account document first, the way sign-up writes it, and only then the
    # hash: a merge onto a document that does not exist is a create, and the
    # create rule wants the account's own fields.
    st, _ = call(f"{BASE}/members/{third_uid}", "PATCH", token=third_tok,
                 body={"fields": {"email": {"stringValue": "third@test.local"},
                                  "name": {"stringValue": "تالت"},
                                  "city": {"stringValue": "القاهرة"},
                                  "area": {"stringValue": "المعادي"},
                                  "createdAt": {"stringValue": "2026-12-17T00:00:00.000Z"}}})
    check("a second member has his own account document", st == 200, f"HTTP {st}")
    st, _ = call(f"{BASE}/members/{third_uid}?updateMask.fieldPaths=codeHash",
                 "PATCH", token=third_tok,
                 body={"fields": {"codeHash": {"stringValue": "0" * 64}}})
    check("a second member stores his own different code hash", st == 200, f"HTTP {st}")
    # Asking with somebody else's hash is refused outright: the rule compares
    # the hash on the asker's own document, so a query for a link that is not
    # his is not filtered, it is denied.
    st, rows = call(f"{BASE}:runQuery", "POST", token=third_tok, body=query)
    found = [r for r in rows if isinstance(r, dict) and "document" in r] if isinstance(rows, list) else []
    check("a second member asking with the first member's hash is refused",
          st == 403 and len(found) == 0, f"HTTP {st}, {len(found)} docs")

    # And his own question, with his own hash, is answered plainly: nothing
    # waiting, not an error.
    mine = {"structuredQuery": {
        "from": [{"collectionId": "providerLinks"}],
        "where": {"compositeFilter": {"op": "AND", "filters": [
            {"fieldFilter": {"field": {"fieldPath": "codeHash"},
                             "op": "EQUAL", "value": {"stringValue": "0" * 64}}},
            {"fieldFilter": {"field": {"fieldPath": "state"},
                             "op": "EQUAL", "value": {"stringValue": "pending"}}},
        ]}},
    }}
    st, rows = call(f"{BASE}:runQuery", "POST", token=third_tok, body=mine)
    found = [r for r in rows if isinstance(r, dict) and "document" in r] if isinstance(rows, list) else []
    check("a member with nothing waiting gets an empty list, not a refusal",
          st == 200 and len(found) == 0, f"HTTP {st}, {len(found)} docs")



    st, _ = call(f"{BASE}/providerLinks/p-link-gym-1", token=other_tok)
    check("the provider reads back the link he created", st == 200, f"HTTP {st}")

    # The provider cannot confirm his own request, and the member cannot confirm
    # one that names somebody else.
    st, _ = call(f"{BASE}/providerLinks/p-link-gym-1?updateMask.fieldPaths=memberId&updateMask.fieldPaths=state",
                 "PATCH", token=other_tok,
                 body={"fields": {"memberId": {"stringValue": member_uid},
                                  "state": {"stringValue": "confirmed"}}})
    check("a provider may NOT confirm his own scan", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/providerLinks/p-link-gym-1?updateMask.fieldPaths=memberId&updateMask.fieldPaths=state",
                 "PATCH", token=member_tok,
                 body={"fields": {"memberId": {"stringValue": third_uid},
                                  "state": {"stringValue": "confirmed"}}})
    check("a member may NOT confirm a link that names somebody else", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/providerLinks/p-link-gym-1?updateMask.fieldPaths=memberId&updateMask.fieldPaths=state",
                 "PATCH", token=member_tok,
                 body={"fields": {"memberId": {"stringValue": member_uid},
                                  "state": {"stringValue": "confirmed"}}})
    check("the member confirms the link on his own device", st == 200, f"HTTP {st}")

    st, got = call(f"{BASE}/providerLinks/p-link-gym-1", token=other_tok)
    check("after the confirmation the provider can see who he scanned",
          st == 200
          and got.get("fields", {}).get("memberId", {}).get("stringValue") == member_uid,
          f"HTTP {st}")

    # ---- The whole chain, two accounts -----------------------------------
    # The gym the provider owns, as a catalogue document: the membership rule
    # checks ownership against the gym, and a provider record is not a gym.
    st, _ = call(f"{BASE}/gyms/p-link-gym", "PATCH", token="owner",
                 body={"fields": {"name": {"stringValue": "جيم المسح"},
                                  "seed": {"booleanValue": False},
                                  "ownerUid": {"stringValue": other_uid}}})
    check("the gym that scans exists as a gym owned by that account",
          st == 200, f"HTTP {st}")

    # The gym writes the membership for the member the scan identified, and the
    # member reads it on a device he did not write it on. This is the sequence
    # the app runs, in order, with the accounts it runs it with.
    st, got = call(f"{BASE}/providerLinks/p-link-gym-1", token=other_tok)
    scanned_uid = got.get("fields", {}).get("memberId", {}).get("stringValue")
    check("the gym has the member's uid from the confirmation, not from a lookup",
          st == 200 and scanned_uid == member_uid, f"HTTP {st}")

    scanned_membership = {"fields": {
        "memberId": {"stringValue": scanned_uid},
        "gymId": {"stringValue": "p-link-gym"},
        "gymName": {"stringValue": "جيم المسح"},
        "planName": {"stringValue": "شهري"},
        "status": {"stringValue": "شغال"},
        "startedAt": {"stringValue": "2026-12-17T12:00:00.000Z"},
        "endsAt": {"stringValue": "2027-01-17T12:00:00.000Z"},
        "priceEgp": {"integerValue": "1500"},
    }}
    st, _ = call(f"{BASE}/memberships/{scanned_uid}", "PATCH", token=other_tok,
                 body=scanned_membership)
    check("the gym writes the membership against the uid the scan produced",
          st == 200, f"HTTP {st}")

    _, fresh_tok = sign_in("member@test.local", "Passw0rd-test")
    st, got = call(f"{BASE}/memberships/{scanned_uid}", token=fresh_tok)
    fields = got.get("fields", {})
    check("the member reads that membership on a fresh device",
          st == 200
          and fields.get("gymId", {}).get("stringValue") == "p-link-gym"
          and fields.get("status", {}).get("stringValue") == "شغال",
          f"HTTP {st}")

    # And the visit that follows it, recorded by the gym, read by the member.
    st, _ = call(f"{BASE}/visits?documentId=v-scan", "POST", token=other_tok,
                 body={"fields": {"memberId": {"stringValue": scanned_uid},
                                  "gymId": {"stringValue": "p-link-gym"},
                                  "at": {"stringValue": "2026-12-17T18:05:00.000Z"},
                                  "minutes": {"integerValue": "62"}}})
    check("the gym records the first visit after the scan", st == 200, f"HTTP {st}")
    st, got = call(f"{BASE}/visits/v-scan", token=fresh_tok)
    check("the member reads that visit on the fresh device",
          st == 200
          and got.get("fields", {}).get("minutes", {}).get("integerValue") == "62",
          f"HTTP {st}")

    # The member's own list of visits, as a query rather than one document by
    # id: the app asks for "my visits" and the rules have to allow that shape
    # too, because a query is refused whole if any result could be refused.
    def run_query(token, collection, field, value):
        body = {"structuredQuery": {
            "from": [{"collectionId": collection}],
            "where": {"fieldFilter": {
                "field": {"fieldPath": field},
                "op": "EQUAL",
                "value": {"stringValue": value}}},
        }}
        return call(f"{FS}/v1/projects/{PROJECT}/databases/(default)/documents:runQuery",
                    "POST", token=token, body=body)

    st, rows = run_query(member_tok2, "visits", "memberId", member_uid)
    check("the member may list his own visits with a query",
          st == 200 and isinstance(rows, list) and len(rows) >= 1, f"HTTP {st}")

    st, rows = run_query(third_tok, "visits", "memberId", member_uid)
    check("a stranger listing someone else's visits gets nothing",
          st in (200, 403)
          and (st == 403 or not any("document" in r for r in rows)),
          f"HTTP {st}")

    # ---- A gym that signed up --------------------------------------------
    # The approval writes the provider, his page and his first branch; then he
    # edits his own page, and the platform activates his branch.
    new_uid, new_tok = sign_up("newgym@test.local", "Passw0rd-test")
    st, _ = call(f"{BASE}/providers/p-newgym", "PATCH", token="owner",
                 body={"fields": {"id": {"stringValue": "p-newgym"},
                                  "uid": {"stringValue": new_uid},
                                  "kind": {"stringValue": "gym"},
                                  "active": {"booleanValue": True}}})
    check("the approval writes the provider record", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/gyms/p-newgym", "PATCH", token="owner",
                 body={"fields": {"name": {"stringValue": "جيم جديد"},
                                  "kind": {"stringValue": "gym"},
                                  "ownerUid": {"stringValue": new_uid},
                                  "seed": {"booleanValue": False},
                                  "active": {"booleanValue": True}}})
    check("the approval writes the gym's own page", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/gyms/p-newgym/branches/main", "PATCH", token="owner",
                 body={"fields": {"name": {"stringValue": "الفرع الرئيسي"},
                                  "active": {"booleanValue": True}}})
    check("the approval writes the gym's first branch", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/gyms/p-newgym?updateMask.fieldPaths=specialties",
                 "PATCH", token=new_tok,
                 body={"fields": {"specialties": {"stringValue": "حديد · كارديو"}}})
    check("the new owner edits his own page", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/gyms/p-newgym?updateMask.fieldPaths=name",
                 "PATCH", token=third_tok,
                 body={"fields": {"name": {"stringValue": "اسم مش بتاعه"}}})
    check("nobody else edits his page", st == 403, f"HTTP {st}")

    # Activation is the platform's write, against that branch, for a number of
    # days, and the gym reads it back.
    st, _ = call(
        f"{BASE}/gyms/p-newgym/branches/main?updateMask.fieldPaths=activatedUntil",
        "PATCH", token=admin_tok,
        body={"fields": {"activatedUntil": {"stringValue": "2027-01-28T00:00:00.000Z"}}})
    check("the platform activates the branch of a real signup", st == 200, f"HTTP {st}")

    st, got = call(f"{BASE}/gyms/p-newgym/branches/main", token=new_tok)
    check("the owner reads his branch's activation",
          st == 200
          and got.get("fields", {}).get("activatedUntil", {}).get("stringValue")
              == "2027-01-28T00:00:00.000Z",
          f"HTTP {st}")

    st, _ = call(
        f"{BASE}/gyms/p-newgym/branches/main?updateMask.fieldPaths=activatedUntil",
        "PATCH", token=new_tok,
        body={"fields": {"activatedUntil": {"stringValue": "2030-01-01T00:00:00.000Z"}}})
    check("a gym may NOT activate its own branch", st == 403, f"HTTP {st}")

    # A code alone grants nothing: an account that is neither the provider nor
    # the member holding that code cannot read the link, and there is no
    # document anywhere that maps a code to a person.
    st, _ = call(f"{BASE}/providerLinks/p-link-gym-1", token=third_tok)
    check("the confirmed link is still unreadable to anyone else", st == 403, f"HTTP {st}")

    # A booking the member makes is readable by the gym he booked.
    st, _ = call(f"{BASE}/bookings?documentId=b-paid", "POST", token=member_tok2,
                 body={"fields": {"memberId": {"stringValue": member_uid},
                                  "gymId": {"stringValue": "other-owned-gym"},
                                  "slot": {"stringValue": "السبت 19 ديسمبر · 6:00 م"},
                                  "status": {"stringValue": "محجوز"},
                                  "at": {"stringValue": "2026-12-17T10:00:00.000Z"}}})
    check("the member books a slot from the second device", st == 200, f"HTTP {st}")

    st, got = call(f"{BASE}/bookings/b-paid", token=other_tok)
    check("the gym reads the booking the member made",
          st == 200
          and got.get("fields", {}).get("memberId", {}).get("stringValue") == member_uid,
          f"HTTP {st}")


    visit = {"fields": {"memberId": {"stringValue": member_uid},
                        "gymId": {"stringValue": "other-owned-gym"},
                        "minutes": {"integerValue": "55"}}}
    st, _ = call(f"{BASE}/visits?documentId=v1", "POST", token=member_tok, body=visit)
    check("a member may NOT check himself in", st == 403, f"HTTP {st}")

    # The owner of the place records the visit, not the member.
    st, _ = call(f"{BASE}/visits?documentId=v2", "POST", token=other_tok, body=visit)
    check("the gym that owns the place may record a visit for a member it has",
          st == 200, f"HTTP {st}")

    booking = {"fields": {"memberId": {"stringValue": member_uid},
                          "gymId": {"stringValue": "other-owned-gym"},
                          "status": {"stringValue": "محجوز"}}}
    st, _ = call(f"{BASE}/bookings?documentId=b1", "POST", token=member_tok, body=booking)
    check("a member may book for himself", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/bookings/b1?updateMask.fieldPaths=status",
                 "PATCH", token=member_tok,
                 body={"fields": {"status": {"stringValue": "مؤكد"}}})
    check("a member may NOT confirm his own booking as paid", st == 403, f"HTTP {st}")

    # ---- The catalogue ---------------------------------------------------
    seeded = {"fields": {"name": {"stringValue": "جيم مزروع"},
                         "seed": {"booleanValue": True},
                         "ownerUid": {"nullValue": None}}}
    st, _ = call(f"{BASE}/gyms/seed-gym", "PATCH", token="owner", body=seeded)
    check("a seeded gym is written by the console path", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/gyms/seed-gym", token=member_tok)
    check("a member may read a seeded gym", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/gyms/seed-gym", token=None)
    check("an unauthenticated read of the catalogue is refused",
          st in (401, 403), f"HTTP {st}")

    mine = {"fields": {"name": {"stringValue": "جيم العضو"},
                       "seed": {"booleanValue": False},
                       "ownerUid": {"stringValue": member_uid}}}
    st, _ = call(f"{BASE}/gyms?documentId=member-gym-created", "POST",
                 token=member_tok, body={"fields": {
                     "name": {"stringValue": "جيم العضو"},
                     "seed": {"booleanValue": False},
                     "ownerUid": {"stringValue": member_uid}}})
    check("a provider may create his own gym", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/gyms?documentId=other-gym", "POST", token=member_tok,
                 body={"fields": {"name": {"stringValue": "مش بتاعي"},
                                  "seed": {"booleanValue": False},
                                  "ownerUid": {"stringValue": admin_uid}}})
    check("a provider may NOT create a gym owned by someone else",
          st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/gyms/seed-gym?updateMask.fieldPaths=name", "PATCH",
                 token=member_tok, body={"fields": {"name": {"stringValue": "x"}}})
    check("a provider may NOT edit a gym he does not own", st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/gyms/member-gym-created/branches/b1", "PATCH", token=member_tok,
                 body={"fields": {"name": {"stringValue": "فرع"}}})
    check("an owner may write his own gym's branch", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/gyms/seed-gym/branches/b1", "PATCH", token=member_tok,
                 body={"fields": {"name": {"stringValue": "فرع"}}})
    check("a provider may NOT write a branch of a gym he does not own",
          st == 403, f"HTTP {st}")

    st, _ = call(f"{BASE}/gyms/seed-gym?updateMask.fieldPaths=name", "PATCH",
                 token=admin_tok, body={"fields": {"name": {"stringValue": "مصحح"}}})
    check("the platform admin may correct a catalogue document", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/gyms?documentId=admin-seeded", "POST", token=admin_tok,
                 body={"fields": {"name": {"stringValue": "جيم مزروع من الإدارة"},
                                  "seed": {"booleanValue": True},
                                  "ownerUid": {"nullValue": None}}})
    check("the platform admin may seed a catalogue document", st == 200, f"HTTP {st}")

    st, _ = call(f"{BASE}/gyms?documentId=member-seeded", "POST", token=member_tok,
                 body={"fields": {"name": {"stringValue": "مش من حقه"},
                                  "seed": {"booleanValue": True},
                                  "ownerUid": {"stringValue": member_uid}}})
    check("a provider may NOT create a document that claims to be seed",
          st == 403, f"HTTP {st}")


    st, _ = call(f"{BASE}/ads/NOPE", token=None)
    check("an unauthenticated read is refused", st in (401, 403), f"HTTP {st}")

    failed = [r for r in results if not r[1]]
    print(f"\n{len(results) - len(failed)}/{len(results)} passed")
    sys.exit(1 if failed else 0)
finally:
    os.killpg(os.getpgid(emulator.pid), signal.SIGTERM)
