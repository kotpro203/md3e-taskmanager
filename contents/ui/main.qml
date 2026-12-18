import QtCore
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.ksysguard.sensors as Sensors
import "taskmanager_logic.js" as Logic

PlasmoidItem {
    id: root

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: (Plasmoid.formFactor === PlasmaCore.Types.Horizontal || Plasmoid.formFactor === PlasmaCore.Types.Vertical)
        ? null
        : fullRepresentation

    readonly property bool isPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal || Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool activeSampling: !root.isPanel || root.expanded

    onExpandedChanged: function(isExpanded) {
        if (isExpanded) loadConfig(false)
    }

    // UI state
    property string toastText: ""

    // Config state (backed by ~/.config/m3-expressive-taskmanager/config.toml)
    property real seedHue: 0.75
    property var enabledMetrics: Logic.DEFAULT_METRICS.slice()
    property string gpuDevice: "all"
    property string diskDevice: "all"
    property bool showCpuTemp: true

    readonly property string configDirUrl: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/m3-expressive-taskmanager"
    property bool configDirReady: false
    property string lastConfigRaw: ""
    property double lastConfigReadMs: 0
    property bool configReadInFlight: false
    property bool configReadQueued: false
    property bool configReadFailed: false
    property int configSeq: 0
    readonly property string instanceTag: Math.floor(Math.random() * 1000000).toString(36)

    function hasMetric(id) {
        return root.enabledMetrics.indexOf(id) !== -1
    }

    readonly property bool systemIsDark: {
        const c = Kirigami.Theme.backgroundColor
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) < 0.5
    }

    M3Palette {
        id: m3
        isDark: root.systemIsDark
        seedHue: root.seedHue
    }

    // --- KSysGuard sensors (each enabled only when its metric is active) ---
    Sensors.Sensor { id: sCpu; sensorId: "cpu/all/usage"; enabled: root.activeSampling && root.hasMetric("cpu") }
    Sensors.Sensor { id: sCpuTemp; sensorId: "cpu/all/averageTemperature"; enabled: root.activeSampling && root.hasMetric("cpu") && root.showCpuTemp }

    Sensors.Sensor { id: sMemUsed; sensorId: "memory/physical/used"; enabled: root.activeSampling && root.hasMetric("ram") }
    Sensors.Sensor { id: sMemTotal; sensorId: "memory/physical/total"; enabled: root.activeSampling && root.hasMetric("ram") }
    Sensors.Sensor { id: sMemPct; sensorId: "memory/physical/usedPercent"; enabled: root.activeSampling && root.hasMetric("ram") }

    Sensors.Sensor { id: sDiskUsed; sensorId: "disk/" + root.diskDevice + "/used"; enabled: root.activeSampling && root.hasMetric("disk_space") }
    Sensors.Sensor { id: sDiskTotal; sensorId: "disk/" + root.diskDevice + "/total"; enabled: root.activeSampling && root.hasMetric("disk_space") }
    Sensors.Sensor { id: sDiskPct; sensorId: "disk/" + root.diskDevice + "/usedPercent"; enabled: root.activeSampling && root.hasMetric("disk_space") }

    Sensors.Sensor { id: sGpuUsage; sensorId: "gpu/" + root.gpuDevice + "/usage"; enabled: root.activeSampling && root.hasMetric("gpu") }
    Sensors.Sensor { id: sGpuUsedVram; sensorId: "gpu/" + root.gpuDevice + "/usedVram"; enabled: root.activeSampling && root.hasMetric("gpu") }
    Sensors.Sensor { id: sGpuTotalVram; sensorId: "gpu/" + root.gpuDevice + "/totalVram"; enabled: root.activeSampling && root.hasMetric("gpu") }
    Sensors.Sensor {
        id: sGpuTemp
        sensorId: root.gpuDevice === "all" ? "gpu/gpu0/temperature" : ("gpu/" + root.gpuDevice + "/temperature")
        enabled: root.activeSampling && root.hasMetric("gpu") && root.gpuDevice !== "all"
    }

    Sensors.Sensor { id: sNetDown; sensorId: "network/all/download"; enabled: root.activeSampling && root.hasMetric("net") }
    Sensors.Sensor { id: sNetUp; sensorId: "network/all/upload"; enabled: root.activeSampling && root.hasMetric("net") }

    Sensors.Sensor { id: sSwapUsed; sensorId: "memory/swap/used"; enabled: root.activeSampling && root.hasMetric("swap") }
    Sensors.Sensor { id: sSwapTotal; sensorId: "memory/swap/total"; enabled: root.activeSampling && root.hasMetric("swap") }
    Sensors.Sensor { id: sSwapPct; sensorId: "memory/swap/usedPercent"; enabled: root.activeSampling && root.hasMetric("swap") }

    // Derived sensor readouts
    readonly property real cpuPercent: Logic.normalizeCpu(sCpu.value, sCpu.maximum > 0 ? sCpu.maximum : 100)
    readonly property real cpuTempC: (sCpuTemp.status === Sensors.Sensor.Ready && isFinite(Number(sCpuTemp.value))) ? Number(sCpuTemp.value) : 0

    readonly property double memUsedBytes: Logic.toBytes(sMemUsed.value, sMemUsed.unit)
    readonly property double memTotalBytes: Logic.toBytes(sMemTotal.value, sMemTotal.unit)
    readonly property real memPercent: {
        if (memTotalBytes > 0) return Math.max(0, Math.min(100, (memUsedBytes / memTotalBytes) * 100))
        const p = Number(sMemPct.value)
        return isFinite(p) ? Math.max(0, Math.min(100, p)) : 0
    }
    readonly property string memSummary: Logic.formatCompactPair(memUsedBytes, memTotalBytes)

    readonly property double diskUsedBytes: Logic.toBytes(sDiskUsed.value, sDiskUsed.unit)
    readonly property double diskTotalBytes: Logic.toBytes(sDiskTotal.value, sDiskTotal.unit)
    readonly property real diskSpacePercent: {
        if (diskTotalBytes > 0) return Math.max(0, Math.min(100, (diskUsedBytes / diskTotalBytes) * 100))
        const p = Number(sDiskPct.value)
        return isFinite(p) ? Math.max(0, Math.min(100, p)) : 0
    }
    readonly property string diskSpaceSummary: {
        if (sDiskTotal.status === Sensors.Sensor.Error || sDiskUsed.status === Sensors.Sensor.Error) return "н/д"
        return Logic.formatCompactPair(diskUsedBytes, diskTotalBytes)
    }

    readonly property real gpuPercent: Logic.normalizeCpu(sGpuUsage.value, sGpuUsage.maximum > 0 ? sGpuUsage.maximum : 100)
    readonly property double gpuUsedVramBytes: Logic.toBytes(sGpuUsedVram.value, sGpuUsedVram.unit)
    readonly property double gpuTotalVramBytes: Logic.toBytes(sGpuTotalVram.value, sGpuTotalVram.unit)
    readonly property real gpuTempC: (root.gpuDevice !== "all" && sGpuTemp.status === Sensors.Sensor.Ready && isFinite(Number(sGpuTemp.value)))
        ? Number(sGpuTemp.value) : 0
    readonly property string gpuSummary: {
        if (sGpuUsage.status === Sensors.Sensor.Error && gpuTotalVramBytes <= 0) return "Нет данных"
        if (gpuTotalVramBytes <= 0) return sGpuUsage.status === Sensors.Sensor.Ready ? "VRAM н/д" : "…"
        const vram = Logic.formatCompactPair(gpuUsedVramBytes, gpuTotalVramBytes)
        return gpuTempC > 0 ? (vram + " · " + Math.round(gpuTempC) + "°C") : vram
    }

    readonly property double netDownBytes: Logic.toBytes(sNetDown.value, sNetDown.unit)
    readonly property double netUpBytes: Logic.toBytes(sNetUp.value, sNetUp.unit)
    readonly property double netTotalBytes: netDownBytes + netUpBytes

    readonly property double swapUsedBytes: Logic.toBytes(sSwapUsed.value, sSwapUsed.unit)
    readonly property double swapTotalBytes: Logic.toBytes(sSwapTotal.value, sSwapTotal.unit)
    readonly property real swapPercent: {
        if (swapTotalBytes > 0) return Math.max(0, Math.min(100, (swapUsedBytes / swapTotalBytes) * 100))
        const p = Number(sSwapPct.value)
        return isFinite(p) ? Math.max(0, Math.min(100, p)) : 0
    }
    readonly property string swapSummary: swapTotalBytes > 0
        ? Logic.formatCompactPair(swapUsedBytes, swapTotalBytes)
        : (sSwapTotal.status === Sensors.Sensor.Ready ? "Откл." : "…")

    // --- TOML Config (~/.config/m3-expressive-taskmanager/config.toml) ---
    function toUtf8Base64(str) {
        const utf8 = unescape(encodeURIComponent(str))
        const bytes = new Uint8Array(utf8.length)
        for (let i = 0; i < utf8.length; i++) bytes[i] = utf8.charCodeAt(i)
        return Qt.btoa(bytes.buffer)
    }

    function showToast(msg) {
        root.toastText = msg
        toastTimer.restart()
    }

    function loadConfig(ensureDefault) {
        if (root.configReadInFlight) {
            root.configReadQueued = true
            return
        }
        root.configReadInFlight = true
        root.configReadQueued = false
        root.lastConfigReadMs = Date.now()
        root.configSeq += 1

        let cmd = "d=\"${XDG_CONFIG_HOME:-$HOME/.config}/m3-expressive-taskmanager\"; f=\"$d/config.toml\"; "
        if (ensureDefault) {
            const defB64 = toUtf8Base64(Logic.DEFAULT_CONFIG_TOML)
            cmd += "mkdir -p \"$d\" && ([ -e \"$f\" ] || (t=\"$d/config.$$.tmp\"; printf %s '" + defB64
                + "' | base64 -d > \"$t\" && (mv -n \"$t\" \"$f\" 2>/dev/null || rm -f \"$t\"))) && "
        }
        // A missing file means defaults; unreadable data should not discard the current config.
        cmd += "if [ -d \"$d\" ] && [ ! -x \"$d\" ]; then exit 1; "
            + "elif [ -f \"$f\" ]; then cat \"$f\"; "
            + "elif [ -e \"$f\" ] || [ -L \"$f\" ]; then exit 1; fi #r-"
            + root.instanceTag + "-" + root.configSeq
        configReadSource.connectSource(cmd)
    }

    FolderListModel {
        id: configWatcher
        folder: root.configDirReady ? root.configDirUrl : ""
        showDirs: false
        showHidden: true
        onCountChanged: if (root.configDirReady) configDebounce.restart()
        onStatusChanged: if (root.configDirReady && status === FolderListModel.Ready) configDebounce.restart()
    }

    Timer {
        id: configDebounce
        interval: 80
        repeat: false
        onTriggered: root.loadConfig(false)
    }

    // FolderListModel sees directory changes, but may miss writes to an existing file.
    // Backstop it while the widget is visible; a collapsed panel reloads on expansion.
    Timer {
        interval: 2000
        repeat: true
        running: root.activeSampling
        onTriggered: if (!root.configReadInFlight) root.loadConfig(false)
    }

    Timer {
        id: toastTimer
        interval: 4000
        repeat: false
        onTriggered: root.toastText = ""
    }

    Plasma5Support.DataSource {
        id: configReadSource
        engine: "executable"
        connectedSources: []

        onNewData: function(sourceName, data) {
            configReadSource.disconnectSource(sourceName)
            root.configReadInFlight = false
            root.configDirReady = true
            const failed = Number(data["exit code"]) !== 0
            if (failed && !root.configReadFailed) root.showToast("Не удалось прочитать config.toml")
            root.configReadFailed = failed
            const raw = data["stdout"] || ""
            if (!failed && raw !== root.lastConfigRaw) {
                const parsed = Logic.parseToml(raw)
                if (!parsed.ok) {
                    root.lastConfigRaw = raw
                    root.showToast("Ошибка config.toml: " + parsed.error)
                } else {
                    root.lastConfigRaw = raw
                    const cfg = Logic.resolveConfig(parsed.data, m3.swatches)
                    root.seedHue = cfg.seedHue
                    root.enabledMetrics = cfg.metrics
                    root.gpuDevice = cfg.gpuDevice
                    root.diskDevice = cfg.diskDevice
                    root.showCpuTemp = cfg.showCpuTemp
                }
            }
            if (root.configReadQueued) {
                root.configReadQueued = false
                configDebounce.restart()
            }
        }
    }

    Component.onCompleted: loadConfig(true)

    fullRepresentation: Item {
        readonly property int pillCount: Math.max(0, root.enabledMetrics.length - 2)

        Layout.minimumWidth: 190
        Layout.minimumHeight: 120
        Layout.preferredWidth: 244
        Layout.preferredHeight: 18 + (root.enabledMetrics.length > 0 ? 102 : 34) + pillCount * 50

        // Compact M3 Expressive outer container with tight frame around stretched metrics
        Rectangle {
            id: surface
            anchors.fill: parent
            radius: Math.max(18, Math.min(28, Math.round(Math.min(width, height) * 0.11)))
            color: m3.surfaceContainer
            border.width: 1
            border.color: m3.outlineVariant
            clip: true

            Behavior on color { ColorAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on border.color { ColorAnimation { duration: 240; easing.type: Easing.OutCubic } }

            HoverHandler {
                onHoveredChanged: {
                    if (hovered && Date.now() - root.lastConfigReadMs > 1000) {
                        root.loadConfig(false)
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                // Inline config error pill
                Item {
                    visible: Layout.preferredHeight > 1
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.toastText.length > 0 ? 26 : 0
                    opacity: root.toastText.length > 0 ? 1.0 : 0.0
                    clip: true

                    Behavior on Layout.preferredHeight { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 160 } }

                    Rectangle {
                        anchors.fill: parent
                        radius: 13
                        color: m3.errorContainer

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                            text: root.toastText
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: m3.textOnErrorContainer
                        }
                    }
                }

                // Empty config state
                Text {
                    visible: root.enabledMetrics.length === 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    text: "Метрики отключены в config.toml"
                    color: m3.textOnSurfaceVariant
                    font.pixelSize: 11
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                // Stretched M3 Expressive shapes & pills grid (minimal background exposed)
                GridLayout {
                    id: metricsGrid
                    visible: root.enabledMetrics.length > 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 2
                    columnSpacing: 6
                    rowSpacing: 6

                    readonly property int pillRows: Math.max(0, root.enabledMetrics.length - 2)
                    readonly property real colWidth: Math.max(72, Math.floor((width - columnSpacing) / 2))
                    readonly property real maxHeroH: Math.max(72, Math.floor(height - pillRows * (44 + rowSpacing)))
                    readonly property real heroSquare: Math.min(colWidth, maxHeroH)

                    Repeater {
                        model: root.enabledMetrics

                        delegate: Item {
                            id: tile

                            required property int index
                            required property string modelData

                            readonly property string metricId: modelData
                            readonly property bool isHero: index < 2
                            readonly property bool altPill: !isHero && ((index % 2) === 1)
                            readonly property bool useTertiary: metricId === "ram" || metricId === "gpu" || metricId === "net" || metricId === "swap"
                            readonly property bool isRateMetric: metricId === "net"

                            readonly property string cardTitle: {
                                if (metricId === "cpu") return "CPU"
                                if (metricId === "ram") return "RAM"
                                if (metricId === "disk_space") return "Диск"
                                if (metricId === "gpu") return "GPU"
                                if (metricId === "net") return "Сеть"
                                if (metricId === "swap") return "Swap"
                                return metricId
                            }

                            readonly property string cardValue: {
                                if (metricId === "cpu") return Math.round(root.cpuPercent) + "%"
                                if (metricId === "ram") return Math.round(root.memPercent) + "%"
                                if (metricId === "disk_space") return Math.round(root.diskSpacePercent) + "%"
                                if (metricId === "gpu") return sGpuUsage.status === Sensors.Sensor.Error ? "н/д" : (Math.round(root.gpuPercent) + "%")
                                if (metricId === "net") return Logic.formatRate(root.netTotalBytes)
                                if (metricId === "swap") return (root.swapTotalBytes <= 0 && sSwapTotal.status === Sensors.Sensor.Ready)
                                    ? "0%" : (Math.round(root.swapPercent) + "%")
                                return ""
                            }

                            readonly property string cardSubtitle: {
                                if (metricId === "cpu") {
                                    return (root.showCpuTemp && root.cpuTempC > 0)
                                        ? (Math.round(root.cpuTempC) + " °C")
                                        : (sCpu.status === Sensors.Sensor.Ready ? "ядра" : "…")
                                }
                                if (metricId === "ram") return root.memSummary
                                if (metricId === "disk_space") return root.diskSpaceSummary
                                if (metricId === "gpu") return root.gpuSummary
                                if (metricId === "net") return "↓ " + Logic.formatRate(root.netDownBytes) + " · ↑ " + Logic.formatRate(root.netUpBytes)
                                if (metricId === "swap") return root.swapSummary
                                return ""
                            }

                            readonly property real cardRatio: {
                                if (metricId === "cpu") return Math.max(0, Math.min(1, root.cpuPercent / 100))
                                if (metricId === "ram") return Math.max(0, Math.min(1, root.memPercent / 100))
                                if (metricId === "disk_space") return Math.max(0, Math.min(1, root.diskSpacePercent / 100))
                                if (metricId === "gpu") return Math.max(0, Math.min(1, root.gpuPercent / 100))
                                if (metricId === "net") return Logic.logActivityRatio(root.netTotalBytes, 125 * 1024 * 1024)
                                if (metricId === "swap") return Math.max(0, Math.min(1, root.swapPercent / 100))
                                return 0
                            }

                            Layout.fillWidth: true
                            Layout.fillHeight: !isHero
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: isHero ? metricsGrid.heroSquare : 46
                            Layout.minimumHeight: isHero ? metricsGrid.heroSquare : 40
                            Layout.maximumHeight: isHero ? metricsGrid.heroSquare : 10000
                            Layout.columnSpan: (!isHero || root.enabledMetrics.length === 1) ? 2 : 1

                            HoverHandler { id: tileHover }

                            // --- TIER 1: Full-bleed Stretched M3 Expressive Hero Card + Circular Ring ---
                            Rectangle {
                                id: heroCard
                                visible: tile.isHero
                                anchors.fill: parent
                                topLeftRadius: tile.index === 0 ? 22 : 12
                                topRightRadius: tile.index === 0 ? 12 : 22
                                bottomLeftRadius: 22
                                bottomRightRadius: 22
                                color: tile.useTertiary ? m3.tertiaryContainer : m3.primaryContainer
                                scale: tileHover.hovered ? 1.015 : 1.0
                                clip: true

                                readonly property color fgColor: tile.useTertiary ? m3.textOnTertiaryContainer : m3.textOnPrimaryContainer
                                readonly property color ringAccent: tile.useTertiary ? m3.tertiary : m3.primary
                                readonly property real ringBox: Math.max(30, Math.min(48, Math.round(Math.min(width, height) * 0.42)))

                                Behavior on color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 1.0 } }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 11
                                    spacing: 4

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignTop
                                            spacing: 1

                                            Text {
                                                text: tile.cardTitle
                                                textFormat: Text.PlainText
                                                color: heroCard.fgColor
                                                font.pixelSize: 13
                                                font.weight: Font.Bold
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                            }

                                            Text {
                                                text: tile.cardSubtitle
                                                textFormat: Text.PlainText
                                                color: heroCard.fgColor
                                                opacity: 0.78
                                                font.pixelSize: 11
                                                font.weight: Font.Medium
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                                Behavior on color { ColorAnimation { duration: 180 } }
                                            }
                                        }

                                        M3ShapeGauge {
                                            Layout.preferredWidth: heroCard.ringBox
                                            Layout.preferredHeight: heroCard.ringBox
                                            Layout.alignment: Qt.AlignTop
                                            shapeType: "ringOnly"
                                            progress: tile.cardRatio
                                            strokeWidth: Math.max(3.5, Math.min(5, heroCard.ringBox * 0.12))
                                            trackColor: Qt.rgba(heroCard.ringAccent.r, heroCard.ringAccent.g, heroCard.ringAccent.b, 0.24)
                                            accentColor: heroCard.ringAccent
                                        }
                                    }

                                    Item { Layout.fillHeight: true }

                                    Text {
                                        text: tile.cardValue
                                        textFormat: Text.PlainText
                                        color: heroCard.fgColor
                                        font.pixelSize: tile.isRateMetric
                                            ? Math.max(14, Math.min(20, Math.round(heroCard.height * 0.20)))
                                            : Math.max(20, Math.min(30, Math.round(heroCard.height * 0.28)))
                                        font.weight: Font.Bold
                                        font.letterSpacing: -0.5
                                        lineHeight: 0.9
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                        Behavior on color { ColorAnimation { duration: 180 } }
                                    }
                                }
                            }

                            // --- TIER 2: Clean Full-Width M3 Expressive Pill + Translucent Circular Ring ---
                            Rectangle {
                                visible: !tile.isHero
                                anchors.fill: parent
                                radius: Math.min(24, height / 2)
                                color: tileHover.hovered ? m3.surfaceContainerHighest : m3.surfaceContainerHigh

                                readonly property color ringAccent: tile.useTertiary ? m3.tertiary : m3.primary

                                Behavior on color { ColorAnimation { duration: 200; easing.type: Easing.OutCubic } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 9
                                    spacing: 10

                                    M3ShapeGauge {
                                        readonly property real ringBox: Math.max(26, Math.min(38, parent.height - 12))
                                        Layout.preferredWidth: ringBox
                                        Layout.preferredHeight: ringBox
                                        Layout.alignment: Qt.AlignVCenter
                                        shapeType: "ringOnly"
                                        progress: tile.cardRatio
                                        strokeWidth: 3.6
                                        trackColor: Qt.rgba(parent.parent.ringAccent.r, parent.parent.ringAccent.g, parent.parent.ringAccent.b, 0.22)
                                        accentColor: parent.parent.ringAccent

                                        Rectangle {
                                            visible: tile.isRateMetric
                                            anchors.centerIn: parent
                                            width: 6
                                            height: 6
                                            radius: 3
                                            color: parent.parent.parent.ringAccent
                                            opacity: tile.cardRatio > 0.01 ? 1.0 : 0.35
                                            Behavior on opacity { NumberAnimation { duration: 180 } }
                                            Behavior on color { ColorAnimation { duration: 180 } }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: 0

                                        Text {
                                            text: tile.cardTitle
                                            textFormat: Text.PlainText
                                            color: m3.textOnSurface
                                            font.pixelSize: 12
                                            font.weight: Font.Bold
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                            Behavior on color { ColorAnimation { duration: 180 } }
                                        }

                                        Text {
                                            text: tile.cardSubtitle
                                            textFormat: Text.PlainText
                                            color: m3.textOnSurfaceVariant
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                            Behavior on color { ColorAnimation { duration: 180 } }
                                        }
                                    }

                                    Rectangle {
                                        Layout.preferredHeight: 26
                                        Layout.preferredWidth: pillVal.implicitWidth + 16
                                        Layout.alignment: Qt.AlignVCenter
                                        radius: 13
                                        color: tile.useTertiary ? m3.tertiaryContainer : m3.primaryContainer
                                        Behavior on color { ColorAnimation { duration: 180 } }

                                        Text {
                                            id: pillVal
                                            anchors.centerIn: parent
                                            text: tile.cardValue
                                            textFormat: Text.PlainText
                                            color: tile.useTertiary ? m3.textOnTertiaryContainer : m3.textOnPrimaryContainer
                                            font.pixelSize: 12
                                            font.weight: Font.Bold
                                            Behavior on color { ColorAnimation { duration: 180 } }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
