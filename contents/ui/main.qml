import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import "stats.js" as Stats

PlasmoidItem {
    id: root

    readonly property var history: parse(Plasmoid.configuration.history)
    readonly property var times: parse(Plasmoid.configuration.times)
    readonly property int limit: Plasmoid.configuration.dailyLimit
    property string today: dayKey(new Date())
    readonly property int count: history[today] || 0

    function parse(s) {
        try { return JSON.parse(s) || {} } catch (e) { return {} }
    }
    function dayKey(d) { return Stats.dayKey(d) }
    // L'historique est conservé en entier (quelques Ko par an) pour les stats
    function setCount(n) {
        const h = Object.assign({}, history)
        h[today] = Math.max(0, n)
        Plasmoid.configuration.history = JSON.stringify(h)
    }
    // Heure de chaque café, pour les stats d'horaires
    function setTimes(list) {
        const t = Object.assign({}, times)
        if (list.length) t[today] = list
        else delete t[today]
        Plasmoid.configuration.times = JSON.stringify(t)
    }
    function add() {
        const n = count + 1
        const d = new Date()
        setTimes((times[today] || []).concat([String(d.getHours()).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0")]))
        setCount(n)
        bump()
        if (n === limit + 1)
            notify("☕ Alerte café", "C'est ton " + n + "e café aujourd'hui. Pose cette tasse doucement…")
        else if (n === limit + 4)
            notify("☕☕☕ Alerte rouge", n + " cafés. Tu entends les couleurs maintenant ?")
    }
    function remove() {
        if (count === 0) return
        setTimes((times[today] || []).slice(0, -1))
        setCount(count - 1)
    }
    function reset() {
        setTimes([])
        setCount(0)
    }

    signal bump()

    function message(n) {
        if (n === 0) return "Pas encore de café ? Courageux."
        if (n === 1) return "La journée peut commencer ☀️"
        if (n === 2) return "Ça carbure !"
        if (n < limit) return "Tu vibres un peu là…"
        if (n === limit) return "Limite atteinte. On s'arrête là ?"
        if (n <= limit + 2) return "⚠️ Tes mains tremblent. Pose ce café."
        if (n <= limit + 5) return "Tu vois les sons maintenant ?"
        return "Le café coule dans tes veines 🩸"
    }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function notify(title, body) {
        exec.connectSource("notify-send -a 'Compteur de café' -i coffee " + q(title) + " " + q(body) + " # " + Date.now())
    }

    Timer {
        interval: 60000; running: true; repeat: true
        onTriggered: root.today = root.dayKey(new Date())
    }

    readonly property var week: {
        const days = ["D", "L", "M", "M", "J", "V", "S"]
        const out = []
        for (let i = 6; i >= 0; i--) {
            const d = new Date(Date.now() - i * 86400000)
            const k = dayKey(d)
            out.push({ label: i === 0 ? "Auj." : days[d.getDay()], value: history[k] || 0, isToday: i === 0 })
        }
        return out
    }
    readonly property int weekTotal: week.reduce((a, d) => a + d.value, 0)
    readonly property int record: {
        let m = 0
        for (const k in history) m = Math.max(m, history[k])
        return m
    }

    Plasmoid.icon: "coffee"
    toolTipMainText: "☕ " + count + (count > 1 ? " cafés" : " café") + " aujourd'hui"
    toolTipSubText: message(count) + "\nClic : +1 café · Clic molette : −1"

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: "Retirer un café"
            icon.name: "list-remove"
            enabled: root.count > 0
            onTriggered: root.remove()
        },
        PlasmaCore.Action {
            text: "Statistiques"
            icon.name: "office-chart-bar"
            onTriggered: root.expanded = true
        },
        PlasmaCore.Action {
            text: "Remettre à zéro aujourd'hui"
            icon.name: "edit-reset"
            onTriggered: root.reset()
        }
    ]

    compactRepresentation: MouseArea {
        id: compact
        readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
        readonly property bool over: root.count > root.limit
        Layout.minimumWidth: vertical ? 0 : row.implicitWidth + Kirigami.Units.smallSpacing * 2
        Layout.preferredWidth: Layout.minimumWidth
        Layout.minimumHeight: vertical ? row.implicitHeight : 0
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        hoverEnabled: true
        onClicked: (mouse) => {
            if (mouse.button === Qt.MiddleButton) root.remove()
            else root.add()
        }

        Connections {
            target: root
            function onBump() {
                cupAnim.restart()
                plusOne.y = 0
                plusAnim.restart()
            }
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing / 2
            Text {
                id: cup
                anchors.verticalCenter: parent.verticalCenter
                text: "☕"
                font.family: "Noto Color Emoji"
                font.pixelSize: Math.max(12, Math.round(compact.height * 0.5))
                transformOrigin: Item.Bottom
                SequentialAnimation {
                    id: cupAnim
                    NumberAnimation { target: cup; property: "rotation"; to: -18; duration: 90 }
                    NumberAnimation { target: cup; property: "rotation"; to: 14; duration: 140 }
                    NumberAnimation { target: cup; property: "rotation"; to: 0; duration: 200; easing.type: Easing.OutBack }
                }
                SequentialAnimation {
                    running: compact.over
                    loops: Animation.Infinite
                    onStopped: cup.x = 0
                    NumberAnimation { target: cup; property: "x"; to: -1.5; duration: 40 }
                    NumberAnimation { target: cup; property: "x"; to: 1.5; duration: 40 }
                    NumberAnimation { target: cup; property: "x"; to: 0; duration: 40 }
                    PauseAnimation { duration: 600 }
                }
            }
            PlasmaComponents.Label {
                anchors.verticalCenter: parent.verticalCenter
                text: root.count
                font.bold: true
                font.features: { "tnum": 1 }
                color: compact.over ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            }
        }

        PlasmaComponents.Label {
            id: plusOne
            anchors.horizontalCenter: parent.horizontalCenter
            text: "+1"
            font.bold: true
            color: Kirigami.Theme.positiveTextColor
            opacity: 0
            ParallelAnimation {
                id: plusAnim
                NumberAnimation { target: plusOne; property: "y"; from: compact.height * 0.3; to: -compact.height * 0.1; duration: 700; easing.type: Easing.OutCubic }
                SequentialAnimation {
                    NumberAnimation { target: plusOne; property: "opacity"; to: 1; duration: 120 }
                    PauseAnimation { duration: 300 }
                    NumberAnimation { target: plusOne; property: "opacity"; to: 0; duration: 280 }
                }
            }
        }
    }

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 18
        Layout.minimumWidth: Kirigami.Units.gridUnit * 15
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing
            Text {
                text: "☕"
                font.family: "Noto Color Emoji"
                font.pixelSize: Kirigami.Units.gridUnit * 2.5
            }
            Kirigami.Heading {
                text: "× " + root.count
                level: 1
                font.pixelSize: Kirigami.Units.gridUnit * 2.2
                color: root.count > root.limit ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            }
        }
        PlasmaComponents.Label {
            Layout.alignment: Qt.AlignHCenter
            text: root.message(root.count)
            opacity: 0.8
        }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Kirigami.Units.smallSpacing
            PlasmaComponents.Button {
                icon.name: "list-remove"
                text: "−1"
                enabled: root.count > 0
                onClicked: root.remove()
            }
            PlasmaComponents.Button {
                icon.name: "list-add"
                text: "Un café !"
                onClicked: root.add()
            }
        }

        Kirigami.Separator { Layout.fillWidth: true; Layout.topMargin: Kirigami.Units.smallSpacing }

        PlasmaComponents.Label {
            text: "7 derniers jours"
            font.bold: true
        }
        RowLayout {
            id: chart
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 5
            spacing: Kirigami.Units.smallSpacing
            readonly property int maxVal: Math.max(root.limit, ...root.week.map(d => d.value))

            Repeater {
                model: root.week
                delegate: ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 2
                    PlasmaComponents.Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: modelData.value || ""
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        opacity: 0.8
                    }
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(parent.width, Kirigami.Units.gridUnit * 1.4)
                            height: Math.max(2, parent.height * modelData.value / chart.maxVal)
                            radius: 3
                            color: modelData.value > root.limit ? Kirigami.Theme.negativeTextColor
                                 : modelData.isToday ? Kirigami.Theme.highlightColor
                                 : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.3)
                            Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        }
                    }
                    PlasmaComponents.Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: modelData.label
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        font.bold: modelData.isToday
                    }
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            columns: 2
            PlasmaComponents.Label { text: "Total de la semaine"; opacity: 0.7 }
            PlasmaComponents.Label { text: root.weekTotal + " ☕"; Layout.alignment: Qt.AlignRight }
            PlasmaComponents.Label { text: "Moyenne par jour"; opacity: 0.7 }
            PlasmaComponents.Label { text: (root.weekTotal / 7).toFixed(1); Layout.alignment: Qt.AlignRight }
            PlasmaComponents.Label { text: "Record"; opacity: 0.7 }
            PlasmaComponents.Label { text: root.record + " ☕ en un jour"; Layout.alignment: Qt.AlignRight }
            PlasmaComponents.Label { text: "Limite par jour"; opacity: 0.7 }
            PlasmaComponents.SpinBox {
                Layout.alignment: Qt.AlignRight
                from: 1; to: 15
                value: root.limit
                onValueModified: Plasmoid.configuration.dailyLimit = value
            }
        }
    }
}
