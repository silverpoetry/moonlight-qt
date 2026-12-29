import QtQuick 2.15
import QtQuick.Controls 2.15

Image {
    property string glyph: "e946"
    property color color: palette.windowText
    property bool colorful: false
    readonly property bool hasColorAsset: ["e7f4", "e770", "e767", "e765", "e7fc", "e77f", "e774", "e771", "e9d9", "e713"].indexOf(glyph) >= 0
    SystemPalette { id: palette }
    source: colorful && hasColorAsset ? "qrc:/res/fluent/" + glyph + ".svg" : "image://fluent/" + glyph + "/" + color.toString().substring(1)
    sourceSize: Qt.size(width * 2, height * 2)
    width: 20
    height: 20
    fillMode: Image.PreserveAspectFit
    Accessible.ignored: true
}
