/**
 * ForecastView.qml — "Forecast" tab of the main widget popup
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

import "js/weather.js" as W

Item {
    id: forecastRoot
    property var weatherRoot
    property int expandedIndex: -1

    // Set implicit height based on content
    implicitHeight: (weatherRoot && weatherRoot.dailyData.length > 0) ? forecastColumn.height : (emptyLabel.implicitHeight + 40) // extra space for centering

    // Resolved at load time so the path is correct in all rendering contexts
    readonly property url iconsBaseDir: Qt.resolvedUrl("../icons/")

    // Widget icon theme — needed to build correct SVG icon paths
    readonly property string widgetIconTheme: Plasmoid.configuration.widgetIconTheme || "symbolic"
    readonly property int iconSz: Plasmoid.configuration.widgetIconSize || 16
    readonly property string iconTheme: widgetIconTheme

    // ── empty state ───────────────────────────────────────────────────────
    Label {
        id: emptyLabel
        anchors.centerIn: parent
        visible: !weatherRoot || weatherRoot.dailyData.length === 0
        text: (weatherRoot && weatherRoot.loading) ? i18n("Loading forecast…") : i18n("No forecast data")
        color: Kirigami.Theme.textColor
        opacity: 0.4
        font: weatherRoot ? weatherRoot.wf(12, false) : Qt.font({})
    }

    // Scrolls the tab content vertically (positive delta — up)
    function scrollTab(delta) {
        var max = Math.max(0, forecastScroll.contentHeight - forecastScroll.height);
        forecastScroll.contentY = Math.min(max, Math.max(0, forecastScroll.contentY - delta));
    }

    Flickable {
        id: forecastScroll
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: forecastColumn.height
        boundsBehavior: Flickable.StopAtBounds
        visible: weatherRoot && weatherRoot.dailyData.length > 0
        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }

        Column {
            id: forecastColumn
            width: forecastScroll.width
            spacing: 0

            Repeater {
                model: weatherRoot && weatherRoot.dailyData.length > 0 ? Math.min(Plasmoid.configuration.forecastDays, weatherRoot.dailyData.length) : 0

                delegate: Column {
                    required property int index
                    width: parent.width
                    spacing: 0

                    // ── day row ─────────────────────────────────────────
                    Rectangle {
                        id: dayRow
                        width: parent.width
                        height: Math.max(52, rowLayoutInner.implicitHeight + 12)
                        color: (rowMouse.containsMouse || forecastRoot.expandedIndex === index) ? Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.08) : "transparent"
                        Behavior on color {
                            ColorAnimation {
                                duration: 120
                            }
                        }

                        RowLayout {
                            id: rowLayoutInner
                            anchors {
                                fill: parent
                                leftMargin: 10
                                rightMargin: 14
                            }
                            spacing: 0

                            ColumnLayout {
                                Layout.preferredWidth: 110
                                Layout.minimumWidth: 110
                                Layout.maximumWidth: 110
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1
                                Label {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: {
                                        if (index === 0)
                                            return i18n("Today");
                                        var ds = weatherRoot.dailyData[index].dateStr;
                                        if (!ds)
                                            return "";
                                        var parts = ds.split("-");
                                        if (parts.length !== 3)
                                            return "";
                                        var d = new Date(parts[0], parts[1] - 1, parts[2]);
                                        var n = Qt.locale().dayName(d.getDay(), Locale.LongFormat);
                                        return n.charAt(0).toUpperCase() + n.slice(1);
                                    }
                                    color: Kirigami.Theme.textColor
                                    font: weatherRoot.wf(12, true)
                                }
                                Label {
                                    text: {
                                        var ds = weatherRoot.dailyData[index].dateStr || "";
                                        if (!ds)
                                            return "";
                                        var parts = ds.split("-");
                                        if (parts.length !== 3)
                                            return "";
                                        var d = new Date(parts[0], parts[1] - 1, parts[2]);
                                        var loc = Qt.locale();
                                        return (d.getDate() < 10 ? "0" : "") + d.getDate() + " " + loc.monthName(d.getMonth(), Locale.LongFormat);
                                    }
                                    color: Kirigami.Theme.textColor
                                    opacity: 0.42
                                    font: weatherRoot.wf(9, false)
                                }
                            }

                            Kirigami.Icon {
                                source: W.weatherCodeToIcon(weatherRoot.dailyData[index].code)
                                width: 28
                                height: 28
                                Layout.alignment: Qt.AlignVCenter
                                Layout.leftMargin: 6
                                Layout.rightMargin: 4
                            }

                            Label {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                text: weatherRoot.weatherCodeToText(weatherRoot.dailyData[index].code)
                                color: Kirigami.Theme.textColor
                                opacity: 0.48
                                font: weatherRoot.wf(11, false)
                                wrapMode: Text.WordWrap
                            }

                            Item {
                                Layout.preferredWidth: 8
                            }

                            RowLayout {
                                id: dayTempRow
                                spacing: 2
                                Layout.alignment: Qt.AlignRight

                                readonly property real singleTemp: {
                                    var m = weatherRoot.dailyData[index].meanC;
                                    if (typeof m === "number" && !isNaN(m))
                                        return m;
                                    var mx = weatherRoot.dailyData[index].maxC;
                                    var mn = weatherRoot.dailyData[index].minC;
                                    if (typeof mx === "number" && !isNaN(mx) && mx === mn)
                                        return mx;
                                    return NaN;
                                }

                                Label {
                                    visible: !isNaN(dayTempRow.singleTemp)
                                    text: weatherRoot.tempValue(dayTempRow.singleTemp)
                                    color: weatherRoot.tempColor(dayTempRow.singleTemp)
                                    font: weatherRoot.wf(12, true)
                                }
                                Label {
                                    visible: isNaN(dayTempRow.singleTemp)
                                    text: weatherRoot.tempValue(weatherRoot.dailyData[index].minC)
                                    color: weatherRoot.tempColor(weatherRoot.dailyData[index].minC)
                                    font: weatherRoot.wf(12, false)
                                }
                                Label {
                                    visible: isNaN(dayTempRow.singleTemp)
                                    text: "/"
                                    color: Kirigami.Theme.textColor
                                    opacity: 0.22
                                    font: weatherRoot.wf(12, false)
                                }
                                Label {
                                    visible: isNaN(dayTempRow.singleTemp)
                                    text: weatherRoot.tempValue(weatherRoot.dailyData[index].maxC)
                                    color: weatherRoot.tempColor(weatherRoot.dailyData[index].maxC)
                                    font: weatherRoot.wf(12, true)
                                }
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (forecastRoot.expandedIndex === index) {
                                    forecastRoot.expandedIndex = -1;
                                } else {
                                    forecastRoot.expandedIndex = index;
                                    if (weatherRoot) {
                                        weatherRoot.hourlyData = [];
                                        weatherRoot.fetchHourlyForDate(weatherRoot.dailyData[index].dateStr || "");
                                    }
                                }
                            }
                        }
                    }

                    // ── inline hourly panel ─────────────────────────────
                    Rectangle {
                        width: parent.width
                        height: forecastRoot.expandedIndex === index ? 140 : 0
                        visible: height > 0
                        clip: true
                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.04)

                        Item {
                            anchors.fill: parent
                            anchors.margins: 8
                            visible: !weatherRoot || weatherRoot.hourlyData.length === 0

                            Row {
                                id: skeletonRow
                                spacing: 6
                                height: parent.height
                                property real pulse: 0.5

                                SequentialAnimation on pulse {
                                    running: skeletonRow.visible
                                    loops: Animation.Infinite

                                    NumberAnimation {
                                        from: 0.5
                                        to: 1.0
                                        duration: 650
                                        easing.type: Easing.InOutSine
                                    }
                                    NumberAnimation {
                                        from: 1.0
                                        to: 0.5
                                        duration: 650
                                        easing.type: Easing.InOutSine
                                    }
                                }

                                Repeater {
                                    model: 5

                                    delegate: Rectangle {
                                        width: 100
                                        height: 100
                                        radius: 8
                                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.08)
                                        opacity: skeletonRow.pulse
                                    }
                                }
                            }
                        }

                        Flickable {
                            id: hourlyFlick
                            anchors.fill: parent
                            anchors.margins: 8
                            visible: weatherRoot && weatherRoot.hourlyData.length > 0
                            clip: true
                            contentWidth: hourlyRow.width
                            contentHeight: height
                            boundsBehavior: Flickable.StopAtBounds
                            flickableDirection: Flickable.HorizontalFlick
                            ScrollBar.horizontal: ScrollBar {
                                policy: ScrollBar.AsNeeded
                            }

                            // Wheel: horizontal scroll first, then the tab content
                            WheelHandler {
                                onWheel: (event) => {
                                    var dx = event.angleDelta.x;
                                    var dy = event.angleDelta.y;
                                    if (dx === 0 && dy === 0) {
                                        dx = event.pixelDelta.x;
                                        dy = event.pixelDelta.y;
                                    }
                                    var maxH = Math.max(0, hourlyFlick.contentWidth - hourlyFlick.width);
                                    if (dx !== 0)
                                        hourlyFlick.contentX = Math.min(maxH, Math.max(0, hourlyFlick.contentX + dx));
                                    if (dy !== 0) {
                                        if (dx !== 0) {
                                            forecastRoot.scrollTab(dy);
                                        } else {
                                            var rest = -dy;
                                            var target = Math.min(maxH, Math.max(0, hourlyFlick.contentX + rest));
                                            rest -= target - hourlyFlick.contentX;
                                            hourlyFlick.contentX = target;
                                            if (rest !== 0)
                                                forecastRoot.scrollTab(-rest);
                                        }
                                    }
                                    event.accepted = true;
                                }
                            }

                            Row {
                                id: hourlyRow
                                spacing: 6
                                height: parent.height

                                Repeater {
                                    model: weatherRoot ? weatherRoot.hourlyData : []

                                    delegate: Rectangle {
                                        required property var modelData
                                        width: 100
                                        height: 100
                                        radius: 8
                                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.08)
                                        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.12)
                                        border.width: 1

                                        ColumnLayout {
                                            anchors {
                                                fill: parent
                                                margins: 6
                                            }
                                            spacing: 4

                                            Item {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 2

                                                Kirigami.Icon {
                                                    Layout.alignment: Qt.AlignVCenter
                                                    source: {
                                                        // Derive night flag from the hour vs sunrise/sunset
                                                        var isNight = false;
                                                        if (modelData.hour && modelData.hour !== "--") {
                                                            var parts = modelData.hour.split(":");
                                                            if (parts.length >= 2) {
                                                                var hMins = parseInt(parts[0], 10) * 60 + parseInt(parts[1], 10);
                                                                function parseSunMins(t) {
                                                                    if (!t || t === "--") return -1;
                                                                    var p = t.split(":");
                                                                    return p.length < 2 ? -1 : parseInt(p[0], 10) * 60 + parseInt(p[1], 10);
                                                                }
                                                                var rise = parseSunMins(weatherRoot ? weatherRoot.sunriseTimeText : "--");
                                                                var set_ = parseSunMins(weatherRoot ? weatherRoot.sunsetTimeText : "--");
                                                                if (rise >= 0 && set_ >= 0)
                                                                    isNight = hMins < rise || hMins >= set_;
                                                            }
                                                        }
                                                        return W.weatherCodeToIcon(modelData.code || 0, isNight);
                                                    }
                                                    Layout.preferredWidth: 48
                                                    Layout.preferredHeight: 48
                                                }

                                                Label {
                                                    Layout.fillWidth: true
                                                    Layout.alignment: Qt.AlignVCenter
                                                    horizontalAlignment: Text.AlignLeft
                                                    fontSizeMode: Text.HorizontalFit
                                                    minimumPixelSize: 8
                                                    text: weatherRoot ? weatherRoot.tempValue(modelData.tempC) : "--"
                                                    color: Kirigami.Theme.textColor
                                                    font: weatherRoot ? weatherRoot.wf(11, true) : Qt.font({
                                                        bold: true
                                                    })
                                                }
                                            }

                                            Label {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: {
                                                    if (!modelData.hour || modelData.hour === "--")
                                                        return "--";
                                                    var parts = modelData.hour.split(":");
                                                    if (parts.length < 2)
                                                        return modelData.hour;
                                                    var h = parseInt(parts[0], 10);
                                                    var m = parseInt(parts[1], 10);
                                                    if (isNaN(h) || isNaN(m))
                                                        return modelData.hour;
                                                    var d = new Date();
                                                    d.setHours(h, m, 0, 0);
                                                    return Qt.formatTime(d, Qt.locale().timeFormat(Locale.ShortFormat)).replace(/^0/, "");
                                                }
                                                color: Kirigami.Theme.textColor
                                                opacity: 0.52
                                                font: weatherRoot ? weatherRoot.wf(9, false) : Qt.font({})
                                            }

                                            Item {
                                                Layout.fillHeight: true
                                            }

                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.08)
                    }
                }
            }
        }
    }
}
