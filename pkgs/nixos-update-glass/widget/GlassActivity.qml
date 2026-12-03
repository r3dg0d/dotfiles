pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common

Item {
    id: activity
    implicitHeight: 6
    Accessible.name: "Operation in progress"

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        clip: true
        color: Qt.alpha(Appearance.colors.colPrimary, 0.14)

        Item {
            id: sweep
            width: Math.max(72, track.width * 0.34)
            height: track.height
            x: -width

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.alpha(Appearance.colors.colPrimary, 0) }
                    GradientStop { position: 0.38; color: Qt.alpha(Appearance.colors.colPrimary, 0.44) }
                    GradientStop { position: 0.65; color: Appearance.colors.colPrimary }
                    GradientStop { position: 1; color: Qt.alpha(Appearance.colors.colPrimary, 0) }
                }
            }
        }

        SequentialAnimation {
            running: activity.visible && track.width > 0
            loops: Animation.Infinite
            PropertyAction { target: sweep; property: "x"; value: -sweep.width }
            NumberAnimation {
                target: sweep
                property: "x"
                to: track.width
                duration: 1450
                easing.type: Easing.InOutSine
            }
            PauseAnimation { duration: 130 }
        }
    }
}
