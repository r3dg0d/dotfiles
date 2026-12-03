pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.modules.common
import qs.modules.common.widgets

PanelWindow {
    anchors { top: true; right: true }
    margins { top: 47; right: 18 }
    implicitWidth: Math.min(512, (screen?.width ?? 560) - 34)
    implicitHeight: Math.min(696, (screen?.height ?? 820) - 100)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:nixos-update-glass"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    BackgroundEffect.blurRegion: Appearance.compositorBlurActive ? glassRegion : null

    Region { id: glassRegion; item: plate }
    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        onActivated: UpdateState.shown = false
    }

    Rectangle {
        id: plate
        anchors.fill: parent
        radius: 22
        clip: true
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(Appearance.colors.colLayer1, Appearance.compositorBlurActive ? 0.72 : 1) }
            GradientStop { position: 1; color: Qt.alpha(Appearance.colors.colLayer2, Appearance.compositorBlurActive ? 0.88 : 1) }
        }
        border.color: Qt.alpha(Appearance.colors.colPrimary, 0.48)
        border.width: 1
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 19
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                Rectangle {
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 42
                    radius: 13
                    color: Qt.alpha(Appearance.colors.colPrimary, 0.15)
                    border.color: Qt.alpha(Appearance.colors.colPrimary, 0.31)
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "system_update_alt"
                        iconSize: 23
                        color: Appearance.colors.colPrimary
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    StyledText {
                        text: "NixOS Updates"
                        font.weight: Font.DemiBold
                        font.pixelSize: 22
                        color: Appearance.colors.colOnLayer1
                    }
                    StyledText {
                        text: UpdateState.checking ? (UpdateState.applying ? "Applying reviewed updates…" : "Checking sources…")
                            : UpdateState.checkedAt ? "Checked at " + new Date(UpdateState.checkedAt).toLocaleTimeString(Qt.locale(), "HH:mm")
                            : "Ready to check"
                        color: Appearance.colors.colOnLayer1
                        opacity: 0.72
                    }
                }
                GlassButton { text: "×"; Accessible.name: "Close updates"; onClicked: UpdateState.shown = false }
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: summary.implicitHeight + 20
                radius: 13
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(Appearance.colors.colPrimary, 0.18) }
                    GradientStop { position: 1; color: Qt.alpha(Appearance.colors.colPrimary, 0.06) }
                }
                RowLayout {
                    id: summary
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: 12
                    StyledText {
                        text: UpdateState.checkedAt ? String(UpdateState.bulkAvailable) : "—"
                        color: Appearance.colors.colPrimary
                        font.weight: Font.Bold
                        font.pixelSize: 26
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: "Ready for Update all"
                        color: Appearance.colors.colOnLayer1
                    }
                    StyledText {
                        text: UpdateState.rows.length ? UpdateState.rows.length + " sources checked" : ""
                        color: Appearance.colors.colOnLayer1
                        opacity: 0.7
                    }
                }
            }
            StyledText {
                Layout.fillWidth: true
                visible: !!UpdateState.error || UpdateState.outcomes.length > 0
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                color: Appearance.colors.colOnLayer1
                text: UpdateState.error || UpdateState.outcomes.map(result =>
                    result.name + " · " + result.state + " — " + result.detail).join("\n")
            }
            GlassActivity { visible: UpdateState.checking; Layout.fillWidth: true }
            ScrollView {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                clip: true
                Column {
                    width: scroll.availableWidth
                    spacing: 6
                    Repeater {
                        model: UpdateState.reviewing ? [] : UpdateState.rows
                        delegate: Rectangle {
                            id: entry
                            required property var modelData
                            property bool expanded: false
                            width: parent.width
                            height: content.implicitHeight + 18
                            radius: 11
                            color: Qt.alpha(Appearance.colors.colOnLayer1, 0.048)
                            border.width: 1
                            border.color: Qt.alpha(Appearance.colors.colOnLayer1, 0.08)
                            ColumnLayout {
                                id: content
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 9
                                spacing: 4
                                RowLayout {
                                    Layout.fillWidth: true
                                    StyledText {
                                        Layout.fillWidth: true
                                        text: entry.modelData.name
                                        font.weight: Font.DemiBold
                                        color: Appearance.colors.colOnLayer1
                                    }
                                    StyledText {
                                        text: entry.modelData.state
                                        color: entry.modelData.state === "Available" ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer1
                                    }
                                    GlassButton {
                                        implicitHeight: 26
                                        leftPadding: 7
                                        rightPadding: 7
                                        visible: entry.modelData.changes.length > 0
                                        text: entry.expanded ? "−" : "+"
                                        Accessible.name: "Toggle details for " + entry.modelData.name
                                        onClicked: entry.expanded = !entry.expanded
                                    }
                                }
                                StyledText {
                                    Layout.fillWidth: true
                                    textFormat: Text.PlainText
                                    text: entry.modelData.detail
                                    wrapMode: Text.Wrap
                                    color: Appearance.colors.colOnLayer1
                                    opacity: 0.78
                                }
                                StyledText {
                                    visible: entry.expanded
                                    Layout.fillWidth: true
                                    textFormat: Text.PlainText
                                    text: entry.modelData.changes.join("\n")
                                    wrapMode: Text.Wrap
                                    color: Appearance.colors.colOnLayer1
                                }
                            }
                        }
                    }
                }
            }
            Rectangle {
                visible: UpdateState.reviewing
                Layout.fillWidth: true
                implicitHeight: reviewBody.implicitHeight + 24
                radius: 13
                color: Qt.alpha(Appearance.colors.colPrimary, 0.14)
                ColumnLayout {
                    id: reviewBody
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    StyledText {
                        text: "Review available updates"
                        font.weight: Font.DemiBold
                        color: Appearance.colors.colOnLayer1
                    }
                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        text: UpdateState.review.length
                            ? UpdateState.review.join("\n") + "\n\nSystem changes require authorization. The widget won't reboot your workstation."
                            : "There are no checked updates to apply."
                        color: Appearance.colors.colOnLayer1
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                GlassButton {
                    text: UpdateState.reviewing ? "Cancel" : "Check again"
                    enabled: !UpdateState.checking
                    onClicked: {
                        if (UpdateState.reviewing)
                            UpdateState.reviewing = false
                        else
                            UpdateState.check()
                    }
                }
                GlassButton {
                    text: UpdateState.reviewing ? "Apply updates" : "Update all"
                    primary: true
                    enabled: !UpdateState.checking && (UpdateState.reviewing
                        ? UpdateState.review.length > 0 : !!UpdateState.checkedAt)
                    onClicked: {
                        if (UpdateState.reviewing)
                            UpdateState.applyReviewed()
                        else
                            UpdateState.reviewAll()
                    }
                }
            }
        }
    }
}
