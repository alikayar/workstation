import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.faces as Faces
import org.kde.ksysguard.process as Processes
import org.kde.ksysguard.sensors as Sensors

Faces.SensorFace {
    id: root
    readonly property string sensorId: controller.highPrioritySensorIds[0] || ""
    readonly property bool disk: sensorId.startsWith("disk/")
    readonly property bool cpu: sensorId.startsWith("cpu/")
    property var leaders: []
    property bool showFolders: false
    Layout.minimumWidth: 340
    Layout.preferredWidth: 360
    Layout.minimumHeight: disk ? 350 : 280
    Layout.preferredHeight: disk ? 365 : 300

    Processes.ProcessDataModel {
        id: processes
        flatList: true
        enabled: root.visible && !root.showFolders
        enabledAttributes: root.disk ? ["name", "ioCharactersActuallyReadRate", "ioCharactersActuallyWrittenRate"]
                                     : ["name", root.cpu ? "usage" : "vmRSS"]
    }
    Sensors.Sensor {
        id: used
        sensorId: root.disk ? "disk/all/used" : root.sensorId
    }
    Sensors.Sensor {
        id: capacity
        sensorId: root.disk ? "disk/all/total" : ""
    }

    function refresh() {
        const result = []
        const roles = Processes.ProcessDataModel
        for (let i = 0; i < processes.rowCount(); ++i) {
            const index = processes.index(i, 1)
            const value = Number(processes.data(index, roles.Value))
            const writeIndex = disk ? processes.index(i, 2) : index
            const rank = value + (disk ? Number(processes.data(writeIndex, roles.Value)) : 0)
            if (!(rank > 0)) continue
            result.push({
                name: String(processes.data(processes.index(i, 0), Qt.DisplayRole)),
                rank: rank,
                value: processes.data(index, roles.FormattedValue),
                write: disk ? processes.data(writeIndex, roles.FormattedValue) : ""
            })
        }
        result.sort((a, b) => b.rank - a.rank)
        leaders = result.slice(0, 7)
    }

    Timer {
        interval: 2000
        running: root.visible && !root.showFolders
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    contentItem: ColumnLayout {
        spacing: 6
        Kirigami.Heading {
            level: 3
            text: root.disk ? "Disk activity" : root.cpu ? "CPU usage" : "Memory usage"
        }
        Controls.Label {
            text: root.disk ? used.formattedValue + " used of " + capacity.formattedValue : used.formattedValue + " in use"
            opacity: 0.8
        }
        Kirigami.Separator { Layout.fillWidth: true }
        Controls.TabBar {
            visible: root.disk
            Layout.fillWidth: true
            Controls.TabButton { text: "Processes" }
            Controls.TabButton { text: "Folders" }
            onCurrentIndexChanged: root.showFolders = currentIndex === 1
        }
        FolderUsage {
            visible: root.disk && root.showFolders
            Layout.fillWidth: true
        }
        ColumnLayout {
            visible: !root.showFolders
            Layout.fillWidth: true
            RowLayout {
                Controls.Label { text: "Process"; Layout.fillWidth: true }
                Controls.Label { text: root.disk ? "Read" : root.cpu ? "CPU" : "Resident memory"; Layout.preferredWidth: root.disk ? 85 : implicitWidth; horizontalAlignment: Text.AlignRight }
                Controls.Label { visible: root.disk; text: "Write"; Layout.preferredWidth: 85; horizontalAlignment: Text.AlignRight }
            }
            Repeater {
                model: root.leaders
                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Controls.Label { text: modelData.name; Layout.fillWidth: true; elide: Text.ElideRight }
                    Controls.Label { text: modelData.value; Layout.preferredWidth: 85; horizontalAlignment: Text.AlignRight }
                    Controls.Label { visible: root.disk; text: modelData.write; Layout.preferredWidth: 85; horizontalAlignment: Text.AlignRight }
                }
            }
            Controls.Label { visible: !root.leaders.length; text: root.disk ? "No measured disk activity" : "Waiting for process data…" }
        }
        Item { Layout.fillHeight: true }
    }
}
