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
    readonly property var drinks: parse(Plasmoid.configuration.drinks)
    readonly property int limit: Plasmoid.configuration.dailyLimit
    property string today: dayKey(new Date())
    // Cafés + autres boissons converties en équivalent café, par jour
    readonly property var merged: Stats.merge(history, drinks)
    readonly property int cups: history[today] || 0
    readonly property var todayDrinks: drinks[today] || []
    readonly property real count: merged[today] || 0
    readonly property bool hasEntries: cups > 0 || todayDrinks.length > 0
    readonly property var stats: { root.today; return Stats.compute(history, times, limit, new Date(), drinks) }

    // Boissons proposées en un clic (caféine indicative)
    readonly property var presets: [
        { n: "Monster 50 cl", mg: 160 },
        { n: "Red Bull 25 cl", mg: 80 },
        { n: "Coca 33 cl", mg: 32 },
        { n: "Thé", mg: 45 }
    ]

    function parse(s) {
        try { return JSON.parse(s) || {} } catch (e) { return {} }
    }
    function dayKey(d) { return Stats.dayKey(d) }
    // L'historique est conservé en entier (quelques Ko par an) pour les stats
    function setCups(n) {
        const h = Object.assign({}, history)
        h[today] = Math.max(0, n)
        Plasmoid.configuration.history = JSON.stringify(h)
    }
    function setDrinks(list) {
        const t = Object.assign({}, drinks)
        if (list.length) t[today] = list
        else delete t[today]
        Plasmoid.configuration.drinks = JSON.stringify(t)
    }
    function clock() {
        const d = new Date()
        return String(d.getHours()).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0")
    }
    // Heure de chaque café, pour les stats d'horaires
    function setTimes(list) {
        const t = Object.assign({}, times)
        if (list.length) t[today] = list
        else delete t[today]
        Plasmoid.configuration.times = JSON.stringify(t)
    }
    // Prévient au moment où on franchit un seuil (une Monster peut en sauter plusieurs)
    function warn(before, after) {
        if (before < limit + 4 && after >= limit + 4)
            notify("☕☕☕ Alerte rouge", fmt(after) + " cafés. Tu entends les couleurs maintenant ?")
        else if (before <= limit && after > limit)
            notify("☕ Alerte café", (Number.isInteger(after) ? "C'est ton " + after + "e café aujourd'hui."
                                                              : "Ça fait " + fmt(after) + " cafés aujourd'hui.")
                                    + " Pose cette tasse doucement…")
    }
    function add() {
        const before = count
        setTimes((times[today] || []).concat([clock()]))
        setCups(cups + 1)
        bump("+1")
        warn(before, count)
    }
    function addDrink(name, mg) {
        mg = Math.round(Number(mg))
        if (!(mg > 0)) return
        const before = count
        setDrinks(todayDrinks.concat([{ t: clock(), mg: mg, n: name || "Autre", after: cups }]))
        bump("+" + fmt(Stats.mgToCups(mg)))
        warn(before, count)
    }
    function removeDrink(i) {
        setDrinks(todayDrinks.filter((d, j) => j !== i))
    }
    // Annule le dernier ajout : café ou boisson, selon ce qui est venu en dernier
    function remove() {
        const last = todayDrinks[todayDrinks.length - 1]
        if (last && (cups === 0 || last.after >= cups)) {
            removeDrink(todayDrinks.length - 1)
        } else if (cups > 0) {
            setTimes((times[today] || []).slice(0, -1))
            setCups(cups - 1)
        }
    }
    function reset() {
        setTimes([])
        setDrinks([])
        setCups(0)
    }
    function fmt(x) {
        const r = Math.round(x * 10) / 10
        return r.toLocaleString(Qt.locale(), "f", r % 1 === 0 ? 0 : 1)
    }
    function plural(n, word) { return fmt(n) + " " + word + (n >= 2 ? "s" : "") }

    signal bump(string label)

    function message(n) {
        if (n === 0) return "Pas encore de café ? Courageux."
        if (n <= 1) return "La journée peut commencer ☀️"
        if (n <= 2) return "Ça carbure !"
        if (n < limit) return "Tu vibres un peu là…"
        if (n <= limit) return "Limite atteinte. On s'arrête là ?"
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
            out.push({ label: i === 0 ? "Auj." : days[d.getDay()], value: merged[k] || 0, isToday: i === 0 })
        }
        return out
    }
    readonly property real weekTotal: Math.round(week.reduce((a, d) => a + d.value, 0) * 10) / 10
    readonly property real record: {
        let m = 0
        for (const k in merged) m = Math.max(m, merged[k])
        return m
    }

    Plasmoid.icon: "coffee"
    toolTipMainText: "☕ " + plural(count, "café") + " aujourd'hui"
    toolTipSubText: message(count) + "\nClic : +1 café · Clic molette : annuler le dernier ajout"

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: "Annuler le dernier ajout"
            icon.name: "list-remove"
            enabled: root.hasEntries
            onTriggered: root.remove()
        },
        PlasmaCore.Action {
            text: "Statistiques"
            icon.name: "office-chart-bar"
            onTriggered: { root.page = 1; root.expanded = true }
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
            function onBump(label) {
                plusOne.text = label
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
                text: root.fmt(root.count)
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

    // ───────────── Briques du tableau de bord ─────────────

    component SectionTitle: Kirigami.Heading {
        level: 4
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.largeSpacing
    }

    component StatCard: Rectangle {
        property string title
        property string value
        property string sub
        property color valueColor: Kirigami.Theme.textColor
        Layout.fillWidth: true
        Layout.preferredWidth: 1   // cartes de largeur égale
        implicitHeight: cardCol.implicitHeight + Kirigami.Units.largeSpacing * 2
        radius: 6
        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.06)
        ColumnLayout {
            id: cardCol
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: 0
            PlasmaComponents.Label {
                Layout.fillWidth: true
                text: title
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                opacity: 0.7
                elide: Text.ElideRight
            }
            PlasmaComponents.Label {
                Layout.fillWidth: true
                text: value
                font.bold: true
                font.pixelSize: Kirigami.Units.gridUnit * 1.3
                font.features: { "tnum": 1 }
                color: valueColor
                elide: Text.ElideRight
            }
            PlasmaComponents.Label {
                Layout.fillWidth: true
                visible: sub !== ""
                text: sub
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                opacity: 0.6
                wrapMode: Text.WordWrap
            }
        }
    }

    // Histogramme vertical. model : [{ value, axis, tip, over, strong, off }]
    component Bars: ColumnLayout {
        id: barsRoot
        property var model: []
        property real maxVal: 1
        property var refs: []   // [{ value, label, color }] : lignes de repère étiquetées
        Layout.fillWidth: true
        spacing: 2

        Item {
            id: plot
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 5.5

            RowLayout {
                anchors.fill: parent
                spacing: 2
                Repeater {
                    model: barsRoot.model
                    delegate: Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.max(2, Math.min(parent.width, Kirigami.Units.gridUnit * 1.2))
                            height: modelData.value > 0 ? Math.max(3, plot.height * modelData.value / barsRoot.maxVal) : 1
                            radius: Math.min(3, width / 2)
                            color: modelData.off ? "transparent"
                                 : modelData.value === 0 ? Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.25)
                                 : modelData.over ? Kirigami.Theme.negativeTextColor
                                 : Kirigami.Theme.highlightColor
                            opacity: modelData.strong || modelData.over ? 1 : 0.65
                            Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        }
                        MouseArea {
                            id: barHover
                            anchors.fill: parent
                            hoverEnabled: true
                        }
                        PlasmaComponents.ToolTip {
                            visible: barHover.containsMouse && !modelData.off
                            text: modelData.tip
                            delay: 0
                        }
                    }
                }
            }

            Repeater {
                model: barsRoot.refs
                delegate: Item {
                    visible: modelData.value > 0
                    width: plot.width
                    y: plot.height * (1 - modelData.value / barsRoot.maxVal)
                    Rectangle {
                        width: parent.width
                        height: 1
                        color: modelData.color
                        opacity: 0.8
                    }
                    PlasmaComponents.Label {
                        x: modelData.left ? 0 : parent.width - width
                        anchors.bottom: parent.top
                        text: modelData.label
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        opacity: 0.8
                    }
                }
            }
        }
        Rectangle {   // ligne de base
            Layout.fillWidth: true
            height: 1
            color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.3)
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 2
            Repeater {
                model: barsRoot.model
                delegate: Item {
                    Layout.fillWidth: true
                    implicitHeight: axisLabel.implicitHeight
                    PlasmaComponents.Label {
                        id: axisLabel
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.axis || ""
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        font.bold: !!modelData.strong
                        opacity: 0.7
                    }
                }
            }
        }
    }

    // Barres horizontales. model : [{ label, value, text, tip }]
    component HBars: ColumnLayout {
        id: hbarsRoot
        property var model: []
        property real maxVal: 1
        Layout.fillWidth: true
        spacing: 3
        Repeater {
            model: hbarsRoot.model
            delegate: RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                PlasmaComponents.Label {
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                    text: modelData.label
                    opacity: 0.8
                    elide: Text.ElideRight
                }
                Item {
                    Layout.fillWidth: true
                    implicitHeight: Kirigami.Units.gridUnit * 0.75
                    Rectangle {
                        anchors.fill: parent
                        radius: 3
                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.06)
                    }
                    Rectangle {
                        height: parent.height
                        width: modelData.value > 0 ? Math.max(4, parent.width * modelData.value / hbarsRoot.maxVal) : 0
                        radius: 3
                        color: Kirigami.Theme.highlightColor
                        Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                    }
                    MouseArea { id: hHover; anchors.fill: parent; hoverEnabled: true }
                    PlasmaComponents.ToolTip { visible: hHover.containsMouse && !!modelData.tip; text: modelData.tip || ""; delay: 0 }
                }
                PlasmaComponents.Label {
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 3.5
                    horizontalAlignment: Text.AlignRight
                    text: modelData.text
                    font.features: { "tnum": 1 }
                }
            }
        }
    }

    // ───────────── Popup ─────────────

    property int page: 0

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 24
        Layout.preferredHeight: Kirigami.Units.gridUnit * 30
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.minimumHeight: Kirigami.Units.gridUnit * 20
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents.TabBar {
            id: tabs
            Layout.fillWidth: true
            currentIndex: root.page
            onCurrentIndexChanged: root.page = currentIndex
            PlasmaComponents.TabButton { text: "Aujourd'hui"; icon.name: "coffee" }
            PlasmaComponents.TabButton { text: "Statistiques"; icon.name: "office-chart-bar" }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: tabs.currentIndex

            // ── Onglet « Aujourd'hui »
            PlasmaComponents.ScrollView {
                id: todayView
                contentWidth: availableWidth

                ColumnLayout {
                    width: todayView.availableWidth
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
                            text: "× " + root.fmt(root.count)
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
                            icon.name: "edit-undo"
                            text: "Annuler"
                            enabled: root.hasEntries
                            onClicked: root.remove()
                            PlasmaComponents.ToolTip.text: "Retire le dernier café ou la dernière boisson ajoutée"
                            PlasmaComponents.ToolTip.visible: hovered
                        }
                        PlasmaComponents.Button {
                            icon.name: "list-add"
                            text: "Un café !"
                            onClicked: root.add()
                        }
                    }

                    Kirigami.Separator { Layout.fillWidth: true; Layout.topMargin: Kirigami.Units.smallSpacing }

                    PlasmaComponents.Label {
                        text: "Autre boisson caféinée"
                        font.bold: true
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing
                        Repeater {
                            model: root.presets
                            delegate: PlasmaComponents.Button {
                                text: modelData.n + " · " + modelData.mg + " mg"
                                onClicked: root.addDrink(modelData.n, modelData.mg)
                                PlasmaComponents.ToolTip.text: "≈ " + root.plural(Stats.mgToCups(modelData.mg), "café")
                                PlasmaComponents.ToolTip.visible: hovered
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing
                        PlasmaComponents.TextField {
                            id: drinkName
                            Layout.fillWidth: true
                            placeholderText: "Nom (facultatif)"
                            onAccepted: addCustom.clicked()
                        }
                        PlasmaComponents.SpinBox {
                            id: mgBox
                            from: 1; to: 1000; stepSize: 10
                            value: 100
                            editable: true
                            textFromValue: (v) => v + " mg"
                            valueFromText: (t) => parseInt(t) || 0
                        }
                        PlasmaComponents.Button {
                            id: addCustom
                            icon.name: "list-add"
                            text: "Ajouter"
                            onClicked: {
                                root.addDrink(drinkName.text.trim(), mgBox.value)
                                drinkName.text = ""
                            }
                        }
                    }
                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: mgBox.value + " mg ≈ " + root.plural(Stats.mgToCups(mgBox.value), "café")
                              + " (" + Stats.mgPerCup() + " mg = 1 café)"
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        opacity: 0.6
                    }
                    Repeater {
                        model: root.todayDrinks
                        delegate: RowLayout {
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing
                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                text: modelData.t + "  " + modelData.n
                                elide: Text.ElideRight
                            }
                            PlasmaComponents.Label {
                                text: modelData.mg + " mg ≈ " + root.plural(Stats.mgToCups(modelData.mg), "café")
                                opacity: 0.7
                                font.features: { "tnum": 1 }
                            }
                            PlasmaComponents.ToolButton {
                                icon.name: "edit-delete"
                                onClicked: root.removeDrink(index)
                                PlasmaComponents.ToolTip.text: "Supprimer"
                                PlasmaComponents.ToolTip.visible: hovered
                            }
                        }
                    }

                    Kirigami.Separator { Layout.fillWidth: true; Layout.topMargin: Kirigami.Units.smallSpacing }

                    PlasmaComponents.Label {
                        text: "7 derniers jours"
                        font.bold: true
                    }
                    Bars {
                        model: root.week.map(d => ({
                            value: d.value, axis: d.label, strong: d.isToday, over: d.value > root.limit,
                            tip: root.plural(d.value, "café")
                        }))
                        maxVal: Math.max(root.limit + 1, ...root.week.map(d => d.value))
                        refs: [{ value: root.limit, label: "limite " + root.limit, color: Kirigami.Theme.negativeTextColor }]
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        columns: 2
                        PlasmaComponents.Label { text: "Total de la semaine"; opacity: 0.7; Layout.fillWidth: true }
                        PlasmaComponents.Label { text: root.fmt(root.weekTotal) + " ☕"; Layout.alignment: Qt.AlignRight }
                        PlasmaComponents.Label { text: "Moyenne par jour (sans les 0)"; opacity: 0.7 }
                        PlasmaComponents.Label {
                            readonly property int active: root.week.filter(d => d.value > 0).length
                            text: active ? root.fmt(root.weekTotal / active) : "—"
                            Layout.alignment: Qt.AlignRight
                        }
                        PlasmaComponents.Label { text: "Record"; opacity: 0.7 }
                        PlasmaComponents.Label { text: root.fmt(root.record) + " ☕ en un jour"; Layout.alignment: Qt.AlignRight }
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

            // ── Onglet « Statistiques »
            PlasmaComponents.ScrollView {
                id: statsView
                contentWidth: availableWidth
                readonly property int cols: availableWidth > Kirigami.Units.gridUnit * 30 ? 3 : 2

                ColumnLayout {
                    width: statsView.availableWidth
                    spacing: Kirigami.Units.smallSpacing

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        Layout.topMargin: Kirigami.Units.gridUnit * 3
                        visible: root.stats.empty
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: "Pas encore de données.\nBois un café, on en reparle ☕"
                        opacity: 0.7
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: !root.stats.empty
                        spacing: Kirigami.Units.smallSpacing

                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: "Depuis le " + root.stats.sinceLabel + " · " + root.plural(root.stats.tracked, "jour") + " suivi" + (root.stats.tracked > 1 ? "s" : "")
                            opacity: 0.7
                            wrapMode: Text.WordWrap
                        }

                        SectionTitle { text: "Vue d'ensemble"; Layout.topMargin: Kirigami.Units.smallSpacing }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: statsView.cols
                            columnSpacing: Kirigami.Units.smallSpacing
                            rowSpacing: Kirigami.Units.smallSpacing
                            StatCard {
                                title: "Total"
                                value: root.fmt(root.stats.total) + " ☕"
                                sub: "≈ " + root.fmt(root.stats.caffeineTotalG) + " g de caféine"
                            }
                            StatCard {
                                title: "Moyenne par jour"
                                value: root.fmt(root.stats.avgActive)
                                sub: "sans les jours à 0\n" + root.fmt(root.stats.avgAll) + " en comptant tout"
                            }
                            StatCard {
                                title: "Moyenne par semaine"
                                value: root.fmt(root.stats.avgWeek)
                                sub: root.stats.tracked < 7 ? "projection sur " + root.plural(root.stats.tracked, "jour") : "sur " + root.fmt(root.stats.tracked / 7) + " semaines"
                            }
                            StatCard {
                                title: "Jours avec café"
                                value: root.stats.activeDays + " / " + root.stats.tracked
                                sub: root.plural(root.stats.zeroDays, "jour") + " sans café (" + Math.round(root.stats.zeroDays / root.stats.tracked * 100) + " %)"
                            }
                            StatCard {
                                title: "Record"
                                value: root.plural(root.stats.record, "café")
                                sub: "le " + root.stats.recordLabel
                            }
                            StatCard {
                                title: "Limite dépassée"
                                value: root.plural(root.stats.overDays, "jour")
                                valueColor: root.stats.overDays > 0 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                                sub: root.stats.overPct + " % des jours (limite : " + root.stats.limit + ")"
                            }
                        }

                        SectionTitle { text: "Tendances" }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: Kirigami.Units.smallSpacing
                            rowSpacing: Kirigami.Units.smallSpacing
                            StatCard {
                                title: "7 derniers jours"
                                value: root.plural(root.stats.last7, "café")
                                sub: root.stats.trend7 === null ? "rien les 7 jours d'avant"
                                   : root.stats.trend7 === 0 ? "= pareil que les 7 jours d'avant"
                                   : (root.stats.trend7 > 0 ? "↑ +" : "↓ ") + root.stats.trend7 + " % vs 7 jours d'avant (" + root.stats.prev7 + ")"
                            }
                            StatCard {
                                title: "Cette semaine"
                                value: root.plural(root.stats.thisWeek, "café")
                                sub: "semaine dernière : " + root.stats.lastWeek
                            }
                            StatCard {
                                title: "Ce mois-ci"
                                value: root.plural(root.stats.thisMonth, "café")
                                sub: "mois dernier : " + root.stats.lastMonth
                            }
                            StatCard {
                                title: "Jour le plus caféiné"
                                value: root.stats.favouriteDay
                                sub: "en moyenne, jours à 0 inclus"
                            }
                        }

                        SectionTitle { text: "30 derniers jours" }
                        Bars {
                            model: (root.stats.last30 || []).map((d, i) => ({
                                value: d.value, off: !d.tracked, strong: d.isToday, over: d.value > root.stats.limit,
                                axis: ((29 - i) % 7 === 3) ? d.label : "",
                                tip: d.weekday + " " + d.label + " : " + root.plural(d.value, "café")
                            }))
                            maxVal: Math.max(root.stats.limit + 1, ...(root.stats.last30 || []).map(d => d.value))
                            refs: [
                                { value: root.stats.limit, label: "limite " + root.stats.limit, color: Kirigami.Theme.negativeTextColor },
                                { value: root.stats.avgActive, label: "moy. " + root.fmt(root.stats.avgActive), color: Kirigami.Theme.textColor, left: true }
                            ]
                        }

                        SectionTitle { text: "Calendrier" }
                        Item {
                            id: heat
                            Layout.fillWidth: true
                            readonly property real gap: 2
                            readonly property real labelW: Kirigami.Units.gridUnit * 1.6
                            readonly property int weeks: (root.stats.heatmap || []).length
                            readonly property real cell: weeks ? Math.min(Kirigami.Units.gridUnit * 1.1, (width - labelW) / weeks - gap) : 0
                            implicitHeight: heatGrid.implicitHeight

                            Column {
                                id: heatGrid
                                spacing: heat.gap
                                Row {
                                    x: heat.labelW
                                    spacing: heat.gap
                                    Repeater {
                                        model: root.stats.heatmap || []
                                        delegate: Item {
                                            width: heat.cell
                                            height: monthLabel.implicitHeight
                                            PlasmaComponents.Label {
                                                id: monthLabel
                                                text: modelData.month
                                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                                opacity: 0.7
                                            }
                                        }
                                    }
                                }
                                Row {
                                    spacing: 0
                                    Column {
                                        width: heat.labelW
                                        spacing: heat.gap
                                        Repeater {
                                            model: ["Lun", "", "Mer", "", "Ven", "", "Dim"]
                                            delegate: Item {
                                                width: heat.labelW
                                                height: heat.cell
                                                PlasmaComponents.Label {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: modelData
                                                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                                    opacity: 0.7
                                                }
                                            }
                                        }
                                    }
                                    Row {
                                        spacing: heat.gap
                                        Repeater {
                                            model: root.stats.heatmap || []
                                            delegate: Column {
                                                spacing: heat.gap
                                                Repeater {
                                                    model: modelData.days
                                                    delegate: Rectangle {
                                                        width: heat.cell
                                                        height: heat.cell
                                                        radius: 3
                                                        readonly property var d: modelData
                                                        color: d.state !== "tracked" ? "transparent"
                                                             : d.value === 0 ? Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.08)
                                                             : d.value > root.stats.limit ? Kirigami.Theme.negativeTextColor
                                                             : Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b,
                                                                       0.3 + 0.7 * d.value / root.stats.limit)
                                                        border.width: d.state === "untracked" ? 1 : 0
                                                        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.08)
                                                        MouseArea { id: cellHover; anchors.fill: parent; hoverEnabled: true }
                                                        PlasmaComponents.ToolTip {
                                                            visible: cellHover.containsMouse && d.state !== "future"
                                                            text: d.label + " : " + (d.state === "untracked" ? "pas suivi" : root.plural(d.value, "café"))
                                                            delay: 0
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        RowLayout {   // légende du calendrier
                            Layout.alignment: Qt.AlignRight
                            spacing: 3
                            PlasmaComponents.Label { text: "0"; font.pixelSize: Kirigami.Theme.smallFont.pixelSize; opacity: 0.7 }
                            Repeater {
                                model: [0, 0.25, 0.5, 0.75, 1]
                                delegate: Rectangle {
                                    width: Kirigami.Units.gridUnit * 0.7; height: width; radius: 2
                                    color: modelData === 0 ? Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.08)
                                         : Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.3 + 0.7 * modelData)
                                }
                            }
                            PlasmaComponents.Label { text: root.stats.limit + "   "; font.pixelSize: Kirigami.Theme.smallFont.pixelSize; opacity: 0.7 }
                            Rectangle { width: Kirigami.Units.gridUnit * 0.7; height: width; radius: 2; color: Kirigami.Theme.negativeTextColor }
                            PlasmaComponents.Label { text: "au-dessus de la limite"; font.pixelSize: Kirigami.Theme.smallFont.pixelSize; opacity: 0.7 }
                        }

                        SectionTitle { text: "Par jour de la semaine" }
                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: "Moyenne de cafés par jour, jours à 0 inclus (survole pour la moyenne sans les 0)"
                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                            opacity: 0.6
                            wrapMode: Text.WordWrap
                        }
                        HBars {
                            model: (root.stats.weekdays || []).map(w => ({
                                label: w.label, value: w.avgAll, text: root.fmt(w.avgAll),
                                tip: "Sans les jours à 0 : " + root.fmt(w.avg) + " · total : " + w.total
                            }))
                            maxVal: Math.max(1, ...(root.stats.weekdays || []).map(w => w.avgAll))
                        }

                        SectionTitle { text: "Combien par jour ?" }
                        HBars {
                            model: (root.stats.distribution || []).map(d => ({
                                label: root.plural(d.cups, "café"), value: d.days, text: root.plural(d.days, "jour"),
                                tip: Math.round(d.days / Math.max(1, root.stats.activeDays) * 100) + " % des jours avec café"
                            }))
                            maxVal: Math.max(1, ...(root.stats.distribution || []).map(d => d.days))
                        }

                        SectionTitle { text: "Séries" }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: Kirigami.Units.smallSpacing
                            rowSpacing: Kirigami.Units.smallSpacing
                            StatCard {
                                title: "Jours d'affilée avec café"
                                value: root.plural(root.stats.coffeeStreak, "jour")
                                sub: "record : " + root.plural(root.stats.bestCoffeeStreak, "jour")
                            }
                            StatCard {
                                title: "Sans dépasser la limite"
                                value: root.plural(root.stats.currentOk, "jour")
                                sub: "record : " + root.plural(root.stats.bestOk, "jour")
                            }
                        }

                        SectionTitle { text: "Horaires" }
                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            visible: root.stats.timedCups === 0
                            text: "L'heure de chaque café est enregistrée à partir de maintenant. Reviens dans quelques jours pour voir à quelle heure tu bois ton premier et ton dernier café."
                            wrapMode: Text.WordWrap
                            opacity: 0.6
                        }
                        GridLayout {
                            Layout.fillWidth: true
                            visible: root.stats.timedCups > 0
                            columns: statsView.cols
                            columnSpacing: Kirigami.Units.smallSpacing
                            rowSpacing: Kirigami.Units.smallSpacing
                            StatCard { title: "1er café (moyenne)"; value: root.stats.firstCup; sub: "le plus tôt : " + root.stats.earliest }
                            StatCard { title: "Dernier café (moyenne)"; value: root.stats.lastCup; sub: "le plus tard : " + root.stats.latest }
                            StatCard { title: "Heure de pointe"; value: root.stats.peakHour; sub: "sur " + root.plural(root.stats.timedCups, "café") + " horodaté" + (root.stats.timedCups >= 2 ? "s" : "") }
                        }
                        Bars {
                            visible: root.stats.timedCups > 0
                            model: (root.stats.hours || []).map((n, h) => ({
                                value: n, axis: h % 3 === 0 ? h + "h" : "",
                                tip: h + "h–" + (h + 1) + "h : " + root.plural(n, "café")
                            }))
                            maxVal: Math.max(1, ...(root.stats.hours || []))
                        }

                        SectionTitle { text: "Caféine" }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: statsView.cols
                            columnSpacing: Kirigami.Units.smallSpacing
                            rowSpacing: Kirigami.Units.smallSpacing
                            StatCard {
                                title: "Aujourd'hui"
                                value: "≈ " + root.stats.caffeineTodayMg + " mg"
                                valueColor: root.stats.caffeineTodayMg > 400 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                                sub: root.stats.caffeineTodayMg > 400 ? "au-dessus des 400 mg/jour conseillés" : "repère : 400 mg/jour max"
                            }
                            StatCard { title: "Moyenne par jour"; value: "≈ " + root.stats.caffeineAvgMg + " mg"; sub: "jours avec café" }
                            StatCard { title: "Depuis le début"; value: "≈ " + root.fmt(root.stats.caffeineTotalG) + " g"; sub: "de caféine au total" }
                        }
                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            Layout.bottomMargin: Kirigami.Units.largeSpacing
                            text: "Estimation à " + root.stats.mgPerCup + " mg par café ; les autres boissons comptent pour leur caféine réelle."
                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                            opacity: 0.5
                        }
                    }
                }
            }
        }
    }
}
