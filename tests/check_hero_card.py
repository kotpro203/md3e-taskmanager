"""Optional headless Qt test: QT_QPA_PLATFORM=offscreen python tests/check_hero_card.py
Run with PySide6 6.6 and 6.7+ to cover both Rectangle APIs.
"""
from pathlib import Path
from PySide6.QtCore import QUrl, qVersion
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine

app = QGuiApplication([])
engine = QQmlEngine()
source = Path(__file__).resolve().parents[1] / "contents/ui/M3HeroCard.qml"
component = QQmlComponent(engine, QUrl.fromLocalFile(str(source)))
card = component.create()
assert card is not None, component.errorString()
assert card.property("radius") == 22
if tuple(map(int, qVersion().split(".")[:2])) >= (6, 7):
    assert card.property("topLeftRadius") == 22
    assert card.property("topRightRadius") == 12
    assert card.property("bottomLeftRadius") == 22
    assert card.property("bottomRightRadius") == 22
    card.setProperty("tileIndex", 1)
    assert card.property("topLeftRadius") == 12
    assert card.property("topRightRadius") == 22
else:
    assert card.metaObject().indexOfProperty("topLeftRadius") == -1
    card.setProperty("tileIndex", 1)
    assert card.property("radius") == 22
print(f"M3HeroCard.qml: checks passed (Qt {qVersion()})")
