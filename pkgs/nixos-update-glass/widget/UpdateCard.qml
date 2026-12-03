import QtQuick
import QtQuick.Controls
import qs.modules.common

Button {
    id: root
    property string iiSlot: ""
    property string irisSlot: ""
    property var targetScreen
    text: UpdateState.checking ? "Checking updates…" : UpdateState.available
        ? "NixOS Updates · " + UpdateState.available : "NixOS Updates"
    implicitWidth: Math.max(150, implicitContentWidth + 22)
    implicitHeight: 38
    onClicked: UpdateState.open()
    background: Rectangle {
        color: Qt.alpha(Appearance.colors.colOnLayer1, root.hovered ? 0.12 : 0.06)
        radius: height / 2
        border.width: 1
        border.color: Qt.alpha(Appearance.colors.colPrimary, root.visualFocus ? 0.8 : 0.25)
    }
    contentItem: Text {
        text: root.text
        font.family: Appearance.font.family.main
        color: Appearance.colors.colOnLayer1
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}
