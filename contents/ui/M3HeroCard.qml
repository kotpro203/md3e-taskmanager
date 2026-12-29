import QtQuick

Rectangle {
    id: card
    property int tileIndex: 0

    // Plasma 6.0 supports Qt 6.6, where individual corner radii do not exist.
    radius: 22
    Component.onCompleted: {
        if ("topLeftRadius" in card) {
            card["topLeftRadius"] = Qt.binding(function() { return card.tileIndex === 0 ? 22 : 12 })
            card["topRightRadius"] = Qt.binding(function() { return card.tileIndex === 0 ? 12 : 22 })
        }
    }
}
