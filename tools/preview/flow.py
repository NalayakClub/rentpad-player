"""Checks where each press leads, with a pretend engine: python tools/preview/flow.py"""
import faulthandler, os, sys, subprocess, tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_FORCE_STDERR_LOGGING", "1")  # or problems in the QML go unseen
from PySide6.QtCore import QEventLoop, QResource, QTimer, QUrl, QMetaObject, Q_RETURN_ARG
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
import PySide6
faulthandler.dump_traceback_later(45, exit=True)
here = Path(__file__).resolve().parent
app = QGuiApplication(sys.argv)
for name in ("gui/src/qml/qml.qrc", "gui/res/resources.qrc"):
    src, dst = here.parent.parent / name, Path(tempfile.gettempdir()) / f"rentpad-flow-{os.getpid()}-{Path(name).stem}.rcc"
    subprocess.run([str(Path(PySide6.__file__).parent / "rcc.exe"), "--binary", str(src), "-o", str(dst)], check=True)
    QResource.registerResource(str(dst))
view = QQuickView(); view.engine().addImportPath(str(here / "mock"))
view.setSource(QUrl.fromLocalFile(str(here / "Flow.qml"))); view.show()
loop = QEventLoop(); poll = QTimer(); poll.setInterval(100)
poll.timeout.connect(lambda: loop.quit() if not view.rootObject() or view.rootObject().property("finished") else None); poll.start(); loop.exec()
if not view.rootObject():
    print([e.toString() for e in view.errors()]); os._exit(1)
view.rootObject().setProperty("objectName", "done")
report = QMetaObject.invokeMethod(view.rootObject(), "report", Q_RETURN_ARG("QVariant"))
print(report, flush=True)
os._exit(1 if "FAIL" in str(report) or "PASS" not in str(report) else 0)
