/**
 * FullView.qml — Main widget popup
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Window          // for Screen
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

import "js/weather.js" as W

Rectangle {
    id: fullView
    property var weatherRoot

    // Layout.preferred* is what Plasma reads to size the panel popup window.
    // width/height are used when the widget sits on the desktop.
    // The height follows the content and is capped by the available screen
    // area — the tab views scroll only when the content does not fit.
    readonly property int desiredHeight: (weatherRoot && weatherRoot.hasSelectedTown) ? Math.min(mainContent.implicitHeight + 22, maxHeight) : 280
    // Push the content height to the root: popups read
    // PlasmoidItem.implicitHeight and the root cannot bind to a lazily
    // instantiated representation
    function reportHeight() {
        if (weatherRoot && weatherRoot.fullHeight !== desiredHeight)
            weatherRoot.fullHeight = desiredHeight;
    }
    Component.onCompleted: reportHeight()
    onDesiredHeightChanged: reportHeight()

    Layout.preferredWidth: 540
    Layout.preferredHeight: desiredHeight
    // The popup restores a saved size from config and then ignores the
    // preferred/implicit hints; min = max = content makes it follow the
    // content in every session regardless
    Layout.minimumHeight: desiredHeight
    Layout.maximumHeight: desiredHeight
    width: 540
    height: desiredHeight
    clip: true

    // The popup may grow up to the full available screen height
    readonly property int maxHeight: Screen.desktopAvailableHeight - 24

    // Always transparent — Plasma draws the background via backgroundHints
    // (DefaultBackground | ConfigurableBackground set in main.qml).
    // On the desktop the standard Plasma frame is used; in the panel the
    // popup dialog shell provides its own background.  The user can toggle
    // the background on/off with the button that appears in desktop edit mode.
    color: "transparent"

    // ── No-location placeholder ───────────────────────────────────────────
    ColumnLayout {
        anchors.centerIn: parent
        spacing: 14
        visible: !weatherRoot || !weatherRoot.hasSelectedTown

        Kirigami.Icon {
            Layout.alignment: Qt.AlignHCenter
            source: "mark-location"
            width: 64
            height: 64
            opacity: 0.4
        }
        Label {
            Layout.alignment: Qt.AlignHCenter
            text: i18n("No location set")
            // #2: textColor instead of hardcoded white
            color: Qt.tint(Kirigami.Theme.textColor, Qt.rgba(0, 0, 0, 0))
            opacity: 0.6
            font: weatherRoot ? weatherRoot.wf(14, true) : Qt.font({
                bold: true
            })
        }
        Button {
            Layout.alignment: Qt.AlignHCenter
            text: i18n("Set Location…")
            icon.name: "mark-location"
            onClicked: if (weatherRoot)
                weatherRoot.openLocationSettings()
        }
    }

    // ── Main content ──────────────────────────────────────────────────────
    ColumnLayout {
        id: mainContent
        anchors {
            fill: parent
            topMargin: 14
            leftMargin: 16
            rightMargin: 16
            bottomMargin: 8
        }
        spacing: 0
        visible: weatherRoot && weatherRoot.hasSelectedTown

        // ── Header: location pin + name + detect + refresh ────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Kirigami.Icon {
                source: "mark-location"
                width: 13
                height: 13
                opacity: 0.4
                Layout.alignment: Qt.AlignVCenter
            }

            Label {
                Layout.fillWidth: true
                text: (Plasmoid.configuration.locationName || "").split(",")[0].trim()
                // #2
                color: Kirigami.Theme.textColor
                opacity: 0.65
                font: weatherRoot ? weatherRoot.wf(11, false) : Qt.font({})
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }

            ToolButton {
                icon.name: "find-location"
                flat: true
                display: AbstractButton.IconOnly
                width: 22
                height: 22
                opacity: 0.55
                ToolTip.visible: hovered
                ToolTip.text: i18n("Detect / change location…")
                onClicked: if (weatherRoot)
                    weatherRoot.openLocationSettings()
            }

            Label {
                visible: weatherRoot && weatherRoot.loading
                text: i18n("Updating…")
                // #2
                color: Kirigami.Theme.textColor
                opacity: 0.35
                font: weatherRoot ? weatherRoot.wf(10, false) : Qt.font({})
            }

            ToolButton {
                icon.name: "view-refresh"
                enabled: weatherRoot && !weatherRoot.loading
                opacity: enabled ? 0.6 : 0.25
                flat: true
                display: AbstractButton.IconOnly
                width: 26
                height: 26
                ToolTip.visible: hovered
                ToolTip.text: i18n("Refresh")
                onClicked: if (weatherRoot)
                    weatherRoot.refreshWeather()
            }
        }

        Item {
            Layout.preferredHeight: 8
        }

        // ── Hero: icon + temperature on one line, condition / feels-like
        //    below; today's High / Low stays on the right
        Item {
            id: hero
            Layout.fillWidth: true
            Layout.preferredHeight: heroColumn.implicitHeight

            ColumnLayout {
                id: heroColumn
                anchors {
                    left: parent.left
                    top: parent.top
                }
                spacing: 2

                RowLayout {
                    spacing: 10

                    Kirigami.Icon {
                        source: weatherRoot ? W.weatherCodeToIcon(weatherRoot.weatherCode, weatherRoot.isNightTime()) : "weather-none-available"
                        implicitWidth: 120
                        implicitHeight: 120
                        smooth: true
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Label {
                        text: weatherRoot ? weatherRoot.tempValue(weatherRoot.temperatureC) : "--"
                        color: Kirigami.Theme.textColor
                        font {
                            pixelSize: Math.round(Kirigami.Units.gridUnit * 3.6)
                            bold: true
                        }
                        minimumPixelSize: 26
                        fontSizeMode: Text.HorizontalFit
                        Layout.maximumWidth: 130
                        Layout.alignment: Qt.AlignVCenter
                    }
                }

                Label {
                    text: {
                        if (!weatherRoot)
                            return "";
                        var cond = weatherRoot.weatherCodeToText(weatherRoot.weatherCode, weatherRoot.isNightTime());
                        if (isNaN(weatherRoot.apparentC))
                            return cond;
                        return i18n("%1 / Feels like %2", cond, weatherRoot.tempValue(weatherRoot.apparentC));
                    }
                    color: Kirigami.Theme.textColor
                    opacity: 0.6
                    font: weatherRoot ? weatherRoot.wf(12, false) : Qt.font({})
                    wrapMode: Text.WordWrap
                    Layout.maximumWidth: 320
                }
            }

            // RIGHT — today's High / Low (#7)
            ColumnLayout {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                spacing: 8

                // High
                ColumnLayout {
                    spacing: 1
                    Layout.alignment: Qt.AlignHCenter
                    Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: i18n("High")
                        color: Kirigami.Theme.textColor
                        opacity: 0.45
                        font: weatherRoot ? weatherRoot.wf(9, false) : Qt.font({})
                    }
                    Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: (weatherRoot && weatherRoot.dailyData && weatherRoot.dailyData.length > 0) ? weatherRoot.tempValue(weatherRoot.dailyData[0].maxC) : "--"
                        color: weatherRoot ? weatherRoot.tempColor((weatherRoot.dailyData[0] || {}).maxC) : Kirigami.Theme.textColor
                        font: weatherRoot ? weatherRoot.wf(15, true) : Qt.font({
                            bold: true
                        })
                    }
                }

                // Low
                ColumnLayout {
                    spacing: 1
                    Layout.alignment: Qt.AlignHCenter
                    Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: i18n("Low")
                        color: Kirigami.Theme.textColor
                        opacity: 0.45
                        font: weatherRoot ? weatherRoot.wf(9, false) : Qt.font({})
                    }
                    Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: (weatherRoot && weatherRoot.dailyData && weatherRoot.dailyData.length > 0) ? weatherRoot.tempValue(weatherRoot.dailyData[0].minC) : "--"
                        color: weatherRoot ? weatherRoot.tempColor((weatherRoot.dailyData[0] || {}).minC) : Kirigami.Theme.textColor
                        font: weatherRoot ? weatherRoot.wf(15, true) : Qt.font({
                            bold: true
                        })
                    }
                }
            }
        }

        Item {
            Layout.preferredHeight: 12
        }

        // ── Tab bar ───────────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: 17
            // #2: tab bar background adapts to theme
            color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.07)

            RowLayout {
                anchors {
                    fill: parent
                    margins: 3
                }
                spacing: 0

                Repeater {
                    model: [i18n("Details"), i18n("Forecast")]
                    delegate: Rectangle {
                        required property string modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 14
                        readonly property bool isActive: weatherRoot.activeTab === index
                        color: isActive ? Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.17) : "transparent"
                        Behavior on color {
                            ColorAnimation {
                                duration: 140
                            }
                        }
                        Label {
                            anchors.centerIn: parent
                            text: parent.modelData
                            // #2
                            color: Kirigami.Theme.textColor
                            opacity: parent.isActive ? 1.0 : 0.42
                            font: weatherRoot ? weatherRoot.wf(11, parent.isActive) : Qt.font({
                                bold: parent.isActive
                            })
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 140
                                }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: weatherRoot.activeTab = index
                        }
                    }
                }
            }
        }

        Item {
            Layout.preferredHeight: 10
        }

        // ── Tab content ───────────────────────────────────────────────
        StackLayout {
            id: tabContent
            Layout.fillWidth: true
            currentIndex: weatherRoot.activeTab
            implicitHeight: currentIndex === 1 ? forecastView.implicitHeight : detailsView.implicitHeight

            DetailsView {
                id: detailsView
                weatherRoot: fullView.weatherRoot
            }
            ForecastView {
                id: forecastView
                weatherRoot: fullView.weatherRoot
            }
        }

    }
}
