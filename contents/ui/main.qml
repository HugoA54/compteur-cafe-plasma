import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property var history: parse(Plasmoid.configuration.history)
    readonly property int limit: Plasmoid.configuration.dailyLimit
    property string today: dayKey(new Date())
    readonly property int count: history[today] || 0

    function parse(s) {
        try { return JSON.parse(s) || {} } catch (e) { return {} }
    }
    function dayKey(d) {
        return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0")
    }
    function setCount(n) {
        const h = Object.assign({}, history)
        h[today] = Math.max(0, n)
        // On garde seulement les 90 derniers jours
        const cutoff = dayKey(new Date(Date.now() - 90 * 86400000))
        for (const k in h) if (k < cutoff) delete h[k]
        Plasmoid.configuration.history = JSON.stringify(h)
    }
    function add() {
        const n = count + 1
        setCount(n)
    }
    function remove() { if (count > 0) setCount(count - 1) }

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

    Timer {
        interval: 60000; running: true; repeat: true
        onTriggered: root.today = root.dayKey(new Date())
    }

    Plasmoid.icon: "coffee"
    toolTipMainText: "☕ " + count + (count > 1 ? " cafés" : " café") + " aujourd'hui"
    toolTipSubText: message(count) + "\nClic : +1 café · Clic molette : −1"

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
            }
            PlasmaComponents.Label {
                anchors.verticalCenter: parent.verticalCenter
                text: root.count
                font.bold: true
                font.features: { "tnum": 1 }
                color: compact.over ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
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

    }
}
