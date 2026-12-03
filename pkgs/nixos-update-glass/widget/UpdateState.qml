pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Scope {
    id: root
    readonly property string folder: String(Qt.resolvedUrl("."))
    readonly property bool installed: CustomWidgets.widgets.some(widget => widget.id === "nixos-update-glass"
        && String(widget.qmlPath).startsWith(root.folder))
    property bool shown: false
    property string checkedAt: ""
    property string error: ""
    property var rows: []
    property var outcomes: []
    property var review: []
    property var argumentsToApply: []
    property bool reviewing: false
    property bool applying: false
    readonly property bool checking: worker.running
    readonly property int available: rows.filter(row => row.state === "Available").length
    readonly property int bulkAvailable: available
    onInstalledChanged: if (!installed) shown = false

    function open() {
        shown = true
        if (!checkedAt)
            check()
    }

    function check() {
        if (!checking) {
            error = ""
            worker.command = ["@checker@"]
            worker.running = true
        }
    }

    function reviewAll() {
        const args = ["@checker@", "--update"]
        const labels = []
        for (const entry of rows) {
            if (entry.state !== "Available")
                continue
            if (entry.name === "Flatpak · user" || entry.name === "Flatpak · system") {
                args.push("--scope", entry.name.endsWith("user") ? "user" : "system")
                labels.push(entry.name + "  ·  " + entry.detail
                    + (entry.name.endsWith("system") ? " · sudo authorization" : ""))
            } else if (entry.name === "Nix profile" && entry.targets?.length) {
                for (const name of entry.targets)
                    args.push("--profile-entry", name)
                labels.push(entry.name + "  ·  " + entry.targets.length + " reviewed upgrades")
            }
        }
        const release = rows.find(entry => entry.name === "NixOS release" && entry.state === "Available")
        const flake = rows.find(entry => entry.name === "Flake inputs")
        const systemReady = rows.some(entry => entry.state === "Available"
            && ["Flake inputs", "Linux kernel", "NVIDIA driver", "System packages", "User packages"].includes(entry.name))
        if (flake?.lockDigest && (release || systemReady)) {
            args.push("--system", release?.release || "", release?.revision || "", flake.lockDigest)
            labels.push(release ? "NixOS " + release.release + " and flake inputs · stage for next boot"
                : "Flake inputs and NixOS packages · stage for next boot")
        }
        const firmware = rows.find(entry => entry.name === "Firmware" && entry.state === "Available")
        if (firmware?.digest) {
            args.push("--firmware", firmware.digest)
            labels.push("Firmware · install available device updates")
        }
        argumentsToApply = args
        review = labels
        reviewing = true
    }

    function applyReviewed() {
        if (checking || !review.length)
            return
        error = ""
        outcomes = []
        reviewing = false
        applying = true
        worker.command = argumentsToApply
        worker.running = true
    }

    Process {
        id: worker
        command: ["@checker@"]
        stdout: StdioCollector { id: answer; waitForEnd: true }
        onExited: (code, status) => {
            try {
                if (code !== 0)
                    throw new Error("Check failed")
                const snapshot = JSON.parse(answer.text)
                if (root.applying) {
                    root.outcomes = snapshot.operations
                    root.applying = false
                    Qt.callLater(root.check)
                    return
                }
                root.rows = snapshot.rows
                root.checkedAt = snapshot.timestamp
            } catch (err) {
                root.error = root.applying ? "The update could not be completed." : "Update check failed. Try again."
                root.applying = false
            }
        }
    }

    IpcHandler {
        target: "nixosUpdateGlass"
        enabled: root.installed
        function open(): void { root.open() }
        function review(): void { root.reviewAll() }
        function close(): void { root.shown = false }
        function check(): void { root.check() }
        function status(): string {
            return JSON.stringify({ checking: root.checking, checkedAt: root.checkedAt, rows: root.rows, error: root.error })
        }
    }
}
