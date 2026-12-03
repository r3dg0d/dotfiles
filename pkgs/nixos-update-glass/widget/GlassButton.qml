import QtQuick
import QtQuick.Controls
import qs.modules.common

Button {
    id: control
    property bool primary: false
    implicitHeight: 36
    leftPadding: 12
    rightPadding: 12
    hoverEnabled: true
    contentItem: Text {
        text: control.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.family: Appearance.font.family.main
        font.weight: Font.DemiBold
        color: control.primary && control.enabled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer1
        opacity: control.enabled ? 1 : 0.5
    }
    background: Rectangle {
        radius: 11
        color: control.primary && control.enabled ? Appearance.colors.colPrimary
            : Qt.alpha(Appearance.colors.colOnLayer1, control.down ? 0.18 : control.hovered ? 0.12 : 0.065)
        border.width: 1
        border.color: Qt.alpha(Appearance.colors.colPrimary, control.visualFocus ? 0.85 : 0.23)
        Behavior on color { ColorAnimation { duration: 110 } }
    }
}
