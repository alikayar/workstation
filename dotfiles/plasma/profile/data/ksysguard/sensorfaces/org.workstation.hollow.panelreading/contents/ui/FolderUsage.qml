import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import org.kde.plasma.plasma5support as Plasma5Support

ColumnLayout {
    id: folders
    property var entries: []
    property bool busy: false
    property string status: ""
    property bool requested: false
    readonly property string command: "/usr/bin/nice -n 15 /usr/bin/ionice -c 3 /usr/bin/timeout 120 /usr/bin/du -x -B1 -0 --max-depth=1 /"

    function refresh() {
        if (busy) return
        busy = true
        requested = true
        status = "Measuring folders…"
        engine.connectSource(command)
    }

    onVisibleChanged: if (visible && !requested) refresh()

    Plasma5Support.DataSource {
        id: engine
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            if (source !== folders.command || data["exit code"] === undefined) return
            const rows = []
            for (const line of String(data.stdout || "").split("\u0000")) {
                const tab = line.indexOf("\t")
                if (tab < 1) continue
                const size = Number(line.slice(0, tab))
                const path = line.slice(tab + 1)
                if (path !== "/" && size > 0) rows.push({path, size})
            }
            rows.sort((a, b) => b.size - a.size)
            folders.entries = rows.slice(0, 7)
            folders.status = rows.length ? "" : "No folder sizes available"
            engine.disconnectSource(source)
            folders.busy = false
        }
    }
    RowLayout {
        Controls.Label { text: "Largest folders in /"; Layout.fillWidth: true }
        Controls.ToolButton {
            icon.name: "view-refresh"
            text: "Refresh"
            display: Controls.AbstractButton.IconOnly
            enabled: !folders.busy
            Controls.ToolTip.visible: hovered
            Controls.ToolTip.text: text
            onClicked: folders.refresh()
        }
    }
    Repeater {
        model: folders.entries
        RowLayout {
            required property var modelData
            Layout.fillWidth: true
            Controls.Label { text: modelData.path; textFormat: Text.PlainText; elide: Text.ElideMiddle; Layout.fillWidth: true }
            Controls.Label { text: Qt.locale().formattedDataSize(modelData.size, 1, Locale.DataSizeIecFormat) }
        }
    }
    Controls.Label { visible: folders.status.length > 0; text: folders.status; opacity: 0.75; Layout.fillWidth: true; wrapMode: Text.WordWrap }
}
