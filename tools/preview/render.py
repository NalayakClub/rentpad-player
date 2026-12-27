"""Renders RentPad Player's screens with a pretend engine, so they can be checked without a PS5.

    python tools/preview/render.py OUT_DIR [name ...]
"""
import faulthandler, json, os, subprocess, sys, tempfile
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_FORCE_STDERR_LOGGING", "1")  # or problems in the QML go unseen
os.environ.setdefault("QSG_RHI_BACKEND", "d3d11")
from PySide6.QtCore import QResource, QUrl, QSize, Q_ARG, QMetaObject, Qt, QEventLoop, QTimer
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
import PySide6

here = Path(__file__).resolve().parent
repo = here.parent.parent
faulthandler.dump_traceback_later(int(os.environ.get("LIMIT", "45")), exit=True)  # never hang
out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
only = set(sys.argv[2:])

def rcc(src):
    dst = Path(tempfile.gettempdir()) / f"rentpad-preview-{os.getpid()}-{src.stem}.rcc"
    subprocess.run([str(Path(PySide6.__file__).parent / "rcc.exe"), "--binary", str(src), "-o", str(dst)], check=True)
    assert QResource.registerResource(str(dst)); return dst

app = QGuiApplication(sys.argv)
made = [rcc(repo / "gui/src/qml/qml.qrc"), rcc(repo / "gui/res/resources.qrc")]

PS5 = [{"name": "PS5-Home", "duid": "x", "ps5": True, "registered": True, "display": True, "discovered": False, "manual": False}]
TWO = PS5 + [{**PS5[0], "name": "Living room PS5"}]
IN = {"psnRefreshToken": "x", "psnAccountId": "x"}
LIVE = {"hasBooking": True, "game": "Marvel’s Spider-Man 2", "host": "Aarav", "timeRange": "7:00 pm – 9:00 pm", "phase": "live", "secondsLeft": 5025, "progress": 0.3}
SESSION = {"connected": True, "muted": True, "cantDisplay": False, "measuredBitrate": 14.2, "averagePacketLoss": 0.001, "host": "x", "framesLost": 0, "keySet": 0, "twoSticks": False, "sticks": [0, 0, 0, 0]}
playing = [("set", "chiaki", {"session": SESSION}), ("set", "window", {"hasVideo": True, "loadingTransitionComplete": True})]
card = lambda status, text="", help="": {"status": status, "text": text, "help": help}
GPU = "NVIDIA GeForce RTX 3050 Laptop GPU"
ROW = {"id": "a1", "game": "Grand Theft Auto VI", "host": "Aarav", "day": "Tomorrow", "time": "7:00 pm – 9:00 pm", "live": False, "current": False}
ROWS = [ROW, {**ROW, "id": "a2", "game": "Marvel’s Spider-Man 2", "host": "Kabir", "day": "Tue 29 Dec"}, {**ROW, "id": "a3", "game": "EA SPORTS FC 26", "day": "Sat 2 Jan"}, {**ROW, "id": "a4", "day": "Sun 3 Jan"}]
LINKED = {"linked": True, "accountName": "Meera", "bookings": ROWS}
state = lambda n: ("set", "chiaki", {"connectState": n})

# name: (screen, before it loads, after it loads, over the game?)
# every button the reader knows, in rows, as it would report them
PROMPTS = [{"button": b, "x": .3 + .06 * (i % 6), "y": .4 + .12 * (i // 6), "size": .028} for i, b in enumerate(["triangle", "circle", "square", "cross", "l1", "r1", "l2", "r2", "l3", "r3", "l", "r"])]
shots = {
    "home-new": ("Home", [], [], 0),
    "home-booked": ("Home", [("set", "settings", IN), ("set", "chiaki", {"hosts": TWO}), ("set", "rentpad", LINKED)], [], 0),
    "home-empty": ("Home", [("set", "settings", IN), ("set", "rentpad", {"linked": True})], [], 0),
    "home-linking": ("Home", [("set", "rentpad", {"linking": True})], [], 0),
    "home-later": ("Home", [("set", "settings", IN), ("set", "chiaki", {"hosts": PS5}), ("set", "rentpad", {**LIVE, "phase": "before", "secondsToStart": 100000})], [], 0),
    "bookings": ("Bookings", [("set", "rentpad", {**LINKED, "bookings": [{**ROW, "day": "Today", "live": True, "current": True}] + ROWS[1:]})], [], 0),
    "bookings-new": ("Bookings", [], [], 0),
    "bookings-none": ("Bookings", [("set", "rentpad", {"linked": True, "accountName": "Meera"})], [], 0),
    "pair": ("Pair", [("set", "settings", IN), ("set", "chiaki", {"hosts": PS5})], [], 0),
    "pair-booked": ("Pair", [("set", "settings", IN), ("set", "rentpad", LIVE)], [("item", "wrong")], 0),
    "home-live": ("Home", [("set", "settings", IN), ("set", "chiaki", {"hosts": PS5}), ("set", "rentpad", LIVE)], [], 0),
    "home-pad": ("Home", [("set", "settings", IN), ("set", "chiaki", {"hosts": PS5, "controllers": [{"name": "DualSense", "playStation": True}]}), ("set", "rentpad", LIVE)], [], 0),
    "home-before": ("Home", [("set", "settings", IN), ("set", "chiaki", {"hosts": TWO}), ("set", "rentpad", {**LIVE, "phase": "before", "secondsToStart": 754, "game": "EA SPORTS FC 26"})], [], 0),
    "home-starting": ("Home", [("set", "settings", IN), ("set", "chiaki", {"hosts": PS5}), ("set", "rentpad", {**LIVE, "startPending": True})], [], 0),
    "home-waiting": ("Home", [("set", "settings", IN), ("set", "chiaki", {"hosts": PS5}), ("set", "rentpad", {**LIVE, "phase": "before", "secondsToStart": 754, "startPending": True})], [], 0),
    "home-used": ("Home", [("set", "settings", IN), ("set", "chiaki", {"hosts": PS5}), ("set", "rentpad", {"playedPs5s": {"PS5-Home": "Aarav"}})], [("itemset", {"showAll": True})], 0),
    "home-idle": ("Home", [("set", "settings", IN), ("set", "chiaki", {"hosts": PS5}), ("set", "rentpad", {"linked": True, "playedPs5s": {"PS5-Home": "Aarav"}})], [], 0),
    "home-old": ("Home", [("set", "settings", IN), ("set", "chiaki", {"hosts": TWO}), ("set", "rentpad", {**LIVE, "playedPs5s": {"PS5-Home": "Karan"}})], [], 0),
    "home-search": ("Home", [("set", "settings", IN), ("set", "rentpad", LIVE)], [], 0),
    "signin": ("SignIn", [], [], 0),
    "signin-window": ("SignIn", [], [("item", "begin")], 0),
    "signin-wait": ("SignIn", [], [("item", "beginInBrowser")], 0),
    "connect-1": ("Connecting", [("set", "rentpad", LIVE)], [state(2)], 0),
    "connect-pair": ("Connecting", [("set", "rentpad", LIVE)], [state(4)], 0),
    "connect-fail": ("Connecting", [("set", "rentpad", LIVE)], [state(2), state(10)], 0),
    "connect-pin": ("Connecting", [("set", "rentpad", LIVE)], [state(6), ("send", "chiaki", "sessionPinDialogRequested", [])], 0),
    "game-loading": ("Game", [("set", "rentpad", LIVE), ("set", "chiaki", {"session": SESSION})], [], 0),
    "game-start": ("Game", [("set", "rentpad", LIVE)] + playing, [], 1),
    "game-warning": ("Game", [("set", "rentpad", {**LIVE, "secondsLeft": 299})] + playing, [("send", "rentpad", "minutesLeft", [5])], 1),
    "game-menu": ("Game", [("set", "rentpad", LIVE)] + playing, [("send", "window", "menuRequested", [])], 1),
    "game-controls": ("Game", [("set", "rentpad", LIVE)] + playing, [("item", "openControls")], 1),
    "game-hint": ("Game", [("set", "rentpad", {**LIVE, "mouseLook": False})] + playing, [], 1),
    "game-keys": ("Game", [("set", "rentpad", LIVE)] + playing, [("send", "window", "keysRequested", [])], 1),
    "game-prompts": ("Game", [("set", "rentpad", LIVE)] + playing + [("set", "window", {"mouseCaptured": True})], [("set", "hints", {"prompts": PROMPTS})], 1),
    "game-keys-drive": ("Game", [("set", "rentpad", LIVE)] + playing + [("set", "chiaki", {"session": {**SESSION, "keySet": 1}})], [("send", "window", "keysRequested", [])], 1),
    "game-drive": ("Game", [("set", "rentpad", LIVE)] + playing + [("set", "chiaki", {"session": {**SESSION, "keySet": 1}})], [], 1),
    "game-fly": ("Game", [("set", "rentpad", LIVE)] + playing + [("set", "window", {"mouseCaptured": True})], [("set", "chiaki", {"session": {**SESSION, "keySet": 2}})], 1),
    "controls-fly": ("Controls", [], [("itemset", {"keySet": 2})], 0),
    "game-sticks": ("Game", [("set", "rentpad", LIVE)] + playing + [("set", "window", {"mouseCaptured": True}), ("set", "chiaki", {"session": {**SESSION, "twoSticks": True, "sticks": [1, 0, -0.94, 0.34]}})], [], 1),
    "game-leave": ("Game", [("set", "rentpad", LIVE)] + playing, [("send", "chiaki", "sessionStopDialogRequested", [])], 1),
    "game-problem": ("Game", [("set", "rentpad", LIVE)] + playing, [("send", "chiaki", "sessionError", ["Session stopped", "The PS5 closed the connection."]), ("set", "chiaki", {"session": None})], 0),
    "ended": ("Ended", [("set", "rentpad", {**LIVE, "phase": "over", "secondsLeft": 0})], [], 0),
    "ended-saved": ("Ended", [("set", "rentpad", {**LIVE, "phase": "over", "secondsLeft": 0, "leftSaved": True})], [], 0),
    "controls": ("Controls", [], [], 0),
    "controls-drive": ("Controls", [], [("itemset", {"keySet": 1})], 0),
    "controls-other": ("Controls", [("set", "rentpad", {"gtaKeys": False})], [], 0),
    "check-run": ("PcCheck", [("set", "check", {"due": True})], [("set", "check", {"graphics": card("good", GPU), "video": card("run", "Playing a short clip")})], 0),
    "check-good": ("PcCheck", [("set", "check", {"finished": True, "verdict": "good", "graphics": card("good", GPU), "video": card("good", "Up to 412 pictures a second"), "internet": card("good", "86 Mbps, steady")})], [], 0),
    "check-light": ("PcCheck", [("set", "rentpad", {"lightPc": True, "reduceMotion": True}), ("set", "check", {"finished": True, "verdict": "good", "graphics": card("good", "Intel(R) UHD Graphics 620"), "video": card("good", "Up to 96 pictures a second"), "internet": card("good", "86 Mbps, steady")})], [], 0),
    "check-warn": ("PcCheck", [("set", "check", {"finished": True, "verdict": "warn", "needsRestart": True, "graphics": card("good", GPU, "One of the two ways to draw doesn’t work here, so the app switched to the other."), "video": card("good", "Up to 412 pictures a second"), "internet": card("warn", "31 Mbps, but unsteady", "The picture may stutter. A cable, or sitting closer to the Wi-Fi, helps the most.")})], [], 0),
    "check-bad": ("PcCheck", [("set", "check", {"finished": True, "verdict": "bad", "graphics": card("bad", "AMD Radeon(TM) Graphics couldn’t draw the picture", "Update your AMD driver, then check again."), "video": card("bad", "Needs working graphics first"), "internet": card("bad", "24 Mbps, but game streaming is blocked", "School, office and hotel networks often do this. Use home Wi-Fi or a phone hotspot.")})], [], 0),
    "settings": ("PlayerSettings", [("set", "settings", IN)], [], 0),
}

def wait(ms):
    loop = QEventLoop(); QTimer.singleShot(ms, loop.quit); loop.exec()

def act(view, steps):
    root = view.rootObject()
    for step in steps:
        if step[0] == "item":
            QMetaObject.invokeMethod(root.property("item"), step[1], Qt.DirectConnection)
        elif step[0] == "itemset":
            for k, v in step[1].items(): root.property("item").setProperty(k, v)
        else:
            QMetaObject.invokeMethod(root, step[0], Qt.DirectConnection, Q_ARG("QVariant", json.dumps(step[1:])))

size = QSize(*map(int, os.environ.get("SIZE", "1240x780").split("x")))
for name, (screen, before, after, over) in shots.items():
    if only and name not in only:
        continue
    view = QQuickView()
    view.engine().addImportPath(str(here / "mock"))
    view.setResizeMode(QQuickView.SizeRootObjectToView)
    view.resize(size)
    view.setSource(QUrl.fromLocalFile(str(here / "Stage.qml")))
    if view.status() != QQuickView.Ready:
        print(name, "FAILED", [e.toString() for e in view.errors()]); continue
    view.show()
    act(view, before)
    view.rootObject().setProperty("overGame", bool(over))
    view.rootObject().setProperty("screen", screen)
    wait(250); act(view, after); wait(1500)
    view.grabWindow().save(str(out / f"{name}.png"))
    print("rendered", name, flush=True)  # Qt prints any QML problem just above
    view.close(); view.deleteLater(); wait(10)
for f in made: f.unlink(missing_ok=True)
