import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.faces as Faces
import org.kde.ksysguard.sensors as Sensors

Faces.CompactSensorFace {
    id: root
    readonly property bool isCpu: reading.sensorId.startsWith("cpu/")
    readonly property bool isDisk: reading.sensorId.startsWith("disk/")
    Layout.minimumWidth: row.implicitWidth + 8
    Layout.preferredWidth: Layout.minimumWidth
    Layout.maximumWidth: Layout.minimumWidth

    Sensors.Sensor {
        id: reading
        sensorId: root.controller.highPrioritySensorIds[0] || ""
        updateRateLimit: root.controller.updateRateLimit
    }

    contentItem: RowLayout {
        id: row
        spacing: 4
        Kirigami.Icon {
            source: Qt.resolvedUrl(root.isDisk ? "disk.svg" : root.isCpu ? "cpu.svg" : "ram.svg")
            isMask: true
            color: root.isCpu ? "#9caac8" : "#c6b7be"
            Layout.preferredWidth: 20
            Layout.preferredHeight: 20
        }
        Controls.Label {
            id: valueLabel
            text: reading.formattedValue || "–"
            font.pointSize: 12
            Layout.minimumWidth: metrics.advanceWidth
            TextMetrics {
                id: metrics
                font: valueLabel.font
                text: root.isCpu || root.isDisk ? "100.0 %" : "9.99 GiB"
            }
        }
    }
}
