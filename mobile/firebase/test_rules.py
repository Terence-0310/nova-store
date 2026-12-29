"""Checks firestore.rules and database.rules.json against the local Firebase emulators.

    cd mobile
    firebase emulators:exec --project demo-nova "python -I firebase/test_rules.py"

Standard library only. Exit code 1 if any check fails.
"""
import json
import sys
import urllib.error
import urllib.request

AUTH = "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-key"
DOCS = "projects/demo-nova/databases/(default)/documents"
FIRESTORE = "http://127.0.0.1:8085/v1/"
RTDB = "http://127.0.0.1:9000/shopping_lists"
failures = 0


def call(method, url, body=None, token=None):
    request = urllib.request.Request(url, method=method, data=None if body is None else json.dumps(body).encode())
    request.add_header("Content-Type", "application/json")
    if token:
        request.add_header("Authorization", f"Bearer {token}")
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            return response.status, json.loads(response.read() or "null")
    except urllib.error.HTTPError as error:
        return error.code, None


def check(name, allowed, status):
    global failures
    # Denied must mean denied by the rules (401/403), not a malformed request.
    ok = status == 200 if allowed else status in (401, 403)
    failures += not ok
    print(f"{'PASS' if ok else 'FAIL'}  {name} (HTTP {status})")


def sign_up():
    _, user = call("POST", AUTH, {"returnSecureToken": True})
    return user["localId"], user["idToken"]


def send(chat, token, message_id, sender="customer", text="Xin chào", server_time=True, extra=None):
    fields = {"text": {"stringValue": text}, "sender": {"stringValue": sender}, **(extra or {})}
    write = {
        "update": {"name": f"{DOCS}/support_chats/{chat}/messages/{message_id}", "fields": fields},
        "currentDocument": {"exists": False},
    }
    if server_time:
        write["updateTransforms"] = [{"fieldPath": "sentAt", "setToServerValue": "REQUEST_TIME"}]
    else:
        fields["sentAt"] = {"timestampValue": "2020-01-01T00:00:00Z"}
    return call("POST", f"{FIRESTORE}{DOCS}:commit", {"writes": [write]}, token)[0]


an, an_token = sign_up()
_, mai_token = sign_up()

chat = f"{an}_account-1"
messages = f"{FIRESTORE}{DOCS}/support_chats/{chat}/messages"
check("chat: owner sends", True, send(chat, an_token, "m1"))
check("chat: owner reads", True, call("GET", messages, token=an_token)[0])
check("chat: another user reads", False, call("GET", messages, token=mai_token)[0])
check("chat: signed-out reads", False, call("GET", messages)[0])
check("chat: another user sends", False, send(chat, mai_token, "m2"))
check("chat: pretending to be support", False, send(chat, an_token, "m3", sender="support"))
check("chat: empty text", False, send(chat, an_token, "m4", text=""))
check("chat: 1000 characters", True, send(chat, an_token, "m5", text="a" * 1000))
check("chat: 1001 characters", False, send(chat, an_token, "m6", text="a" * 1001))
check("chat: forged time", False, send(chat, an_token, "m7", server_time=False))
check("chat: unknown field", False, send(chat, an_token, "m8", extra={"admin": {"booleanValue": True}}))
check("chat: delete", False, call("DELETE", f"{messages}/m1", token=an_token)[0])
check("other collection", False, call("GET", f"{FIRESTORE}{DOCS}/orders", token=an_token)[0])


def item(method, uid, token, body=None, path="/i1"):
    url = f"{RTDB}/{uid}/account-1{path}.json?ns=demo-nova-default-rtdb" + (f"&auth={token}" if token else "")
    return call(method, url, body)[0]


good = {"name": "Đèn bàn", "done": False, "createdAt": {".sv": "timestamp"}}
check("list: owner adds", True, item("PUT", an, an_token, good))
check("list: owner reads", True, item("GET", an, an_token, path=""))
check("list: owner ticks", True, item("PATCH", an, an_token, {"done": True}))
check("list: another user reads", False, item("GET", an, mai_token, path=""))
check("list: another user writes", False, item("PUT", an, mai_token, good))
check("list: signed-out reads", False, item("GET", an, None, path=""))
check("list: name too long", False, item("PUT", an, an_token, {**good, "name": "a" * 101}))
check("list: missing field", False, item("PUT", an, an_token, {"name": "x"}))
check("list: unknown field", False, item("PUT", an, an_token, {**good, "price": 1}))
check("list: owner deletes", True, item("DELETE", an, an_token))

print(f"{failures} failure(s)")
sys.exit(1 if failures else 0)
