/**
 * DetailsView.qml — Dynamic "Details" tab content for the popup
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

import "js/moonphase.js" as Moon

Item {
    id: root
    property var weatherRoot

    // Helper: true if weatherRoot exists and has a valid (non-NaN) temperature
    readonly property bool hasData: weatherRoot && !isNaN(weatherRoot.temperatureC)

    // Implicit height based on content (Flickable's contentHeight) or empty label
    // While loading, reserve the card-grid height (it is stable for a given
    // card set) so the popup doesn't jump when the data arrives
    implicitHeight: Math.max(hasData ? detailsScroll.contentHeight : 236, 50)

    // Font for weather icons
    FontLoader {
        id: wiFont
        source: Qt.resolvedUrl("../fonts/weathericons-regular-webfont.ttf")
    }

    // ── Icon size from configuration ──────────────────────────────────────
    readonly property int iconSize: Plasmoid.configuration.widgetIconSize || 16

    // ── Theme helper — true when KDE is using a dark colour scheme ────────
    readonly property bool isDark: Kirigami.Theme.textColor.r > 0.5

    // ── Colour palette — adapts to dark / light theme ─────────────────────
    readonly property color cardBg: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.07)
    readonly property color cardBorder: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.13)
    readonly property color valueColor: Kirigami.Theme.textColor

    // Accent colours — shift toward darker hues on light themes for contrast
    readonly property color accentBlue: isDark ? "#5ea8ff" : "#1a6fcc"
    readonly property color accentWarm: isDark ? "#ffb347" : "#b86000"
    readonly property color accentTeal: isDark ? "#4ecdc4" : "#007070"
    readonly property color accentGold: isDark ? "#ffcf63" : "#9c7400"
    readonly property color accentOrange: isDark ? "#ff8c52" : "#c04000"
    readonly property color accentViolet: isDark ? "#c4b4ff" : "#5030a0"

    // ── icon theme ────────────────────────────────────────────────────────
    readonly property string iconTheme: Plasmoid.configuration.widgetIconTheme || "kde"
    readonly property int iconSz: iconSize
    readonly property bool isList: (Plasmoid.configuration.widgetDetailsLayout || "cards2") === "list"

    // Resolved SVG URL for non-kde/wi-font themes
    function svgIconUrl(filename) {
        if (iconTheme === "kde" || iconTheme === "wi-font")
            return "";
        return Qt.resolvedUrl("../icons/" + iconTheme + "/" + iconSize + "/" + filename);
    }

    // ── Lookup tables ─────────────────────────────────────────────────────
    function wiGlyph(id) {
        return ({
                humidity: "\uF07A",
                pressure: "\uF079",
                wind: "\uF050",
                uvindex: "\uF072",
                snowcover: "\uF076",
                pollen: "\uF082",
                condition: "\uF013"
            })[id] || "\uF00D";
    }
    function wiFile(id) {
        return ({
                humidity: "wi-humidity.svg",
                pressure: "wi-barometer.svg",
                wind: "wi-strong-wind.svg",
                uvindex: "wi-hot.svg",
                snowcover: "wi-snowflake-cold.svg",
                pollen: "wi-sandstorm.svg",
                condition: "wi-day-sunny.svg"
            })[id] || "wi-na.svg";
    }
    function kdeIcon(id) {
        return ({
                humidity: "weather-humidity",
                pressure: "weather-pressure",
                wind: "weather-windy",
                uvindex: "weather-clear",
                snowcover: "weather-snow-day",
                pollen: "weather-fog",
                condition: "weather-few-clouds"
            })[id] || "weather-none-available";
    }
    function accentFor(id) {
        return ({
                humidity: root.accentBlue,
                pressure: root.accentTeal,
                wind: root.accentBlue,
                uvindex: root.accentOrange,
                snowcover: root.accentBlue,
                pollen: root.accentGold,
                condition: Kirigami.Theme.textColor
            })[id] || root.accentBlue;
    }
    function labelFor(id) {
        return ({
                humidity: i18n("Humidity"),
                pressure: i18n("Pressure"),
                wind: i18n("Wind"),
                uvindex: i18n("UV Index"),
                snowcover: i18n("Snow Cover"),
                pollen: i18n("Pollen"),
                condition: i18n("Condition")
            })[id] || id;
    }
    function dataValue(id) {
        if (!weatherRoot)
            return "--";
        switch (id) {
        case "humidity":
            return isNaN(weatherRoot.humidityPercent) ? "--" : Math.round(weatherRoot.humidityPercent) + "%";
        case "pressure":
            return weatherRoot.pressureValue(weatherRoot.pressureHpa);
        case "uvindex":
            return weatherRoot.uvIndexText(weatherRoot.uvIndex);
        case "snowcover":
            return weatherRoot.snowDepthText(weatherRoot.snowDepthCm);
        case "pollen":
            return weatherRoot.pollenText();
        case "condition":
            return weatherRoot.weatherCodeToText(weatherRoot.weatherCode, weatherRoot.isNightTime());
        default:
            return "";
        }
    }

    // Detail IDs the widget still supports — unknown/retired tokens in a
    // stored order (e.g. "feelslike") are ignored
    readonly property var knownDetailIds: ["humidity", "pressure", "wind", "uvindex", "snowcover", "pollen", "moonphase", "suntimes", "condition"]

    // List of detail IDs in configured order
    property var detailIds: (Plasmoid.configuration.widgetDetailsOrder || "humidity;pressure;wind;uvindex;snowcover;pollen;suntimes;moonphase").split(";").map(s => s.trim()).filter(s => root.knownDetailIds.indexOf(s) !== -1)

    // Build rows: each row is an array of 1 or 2 IDs
    function buildRows() {
        var rows = [];
        var i = 0;
        if (root.isList) {
            while (i < root.detailIds.length) {
                rows.push([root.detailIds[i]]);
                i++;
            }
        } else {
            while (i < root.detailIds.length) {
                if (i + 1 < root.detailIds.length) {
                    rows.push([root.detailIds[i], root.detailIds[i + 1]]);
                    i += 2;
                } else {
                    rows.push([root.detailIds[i]]);
                    i++;
                }
            }
        }
        return rows;
    }

    // ── empty state ───────────────────────────────────────────────────────
    Label {
        id: emptyLabel
        anchors.centerIn: parent
        visible: !root.hasData
        text: (weatherRoot && weatherRoot.loading) ? i18n("Loading details…") : i18n("No details data")
        color: Kirigami.Theme.textColor
        opacity: 0.4
        font: weatherRoot ? weatherRoot.wf(12, false) : Qt.font({})
    }

    // ── UI when data exists ───────────────────────────────────────────────
    // Flickable instead of ScrollView: a styled ScrollView pads the view by
    // the scrollbar size, which caused a binding loop and a crash in
    // plasmawindowed; attached ScrollBars overlay the content instead
    Flickable {
        id: detailsScroll
        anchors.fill: parent
        clip: true
        visible: root.hasData
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: detailsColumn.height

        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }

        Column {
            id: detailsColumn
            width: detailsScroll.width
            spacing: 8
            bottomPadding: 4

            Repeater {
                model: root.buildRows()

                delegate: RowLayout {
                    id: rowItem
                    required property var modelData   // array of 1 or 2 IDs
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: rowItem.modelData

                        delegate: Rectangle {
                            id: card
                            required property string modelData   // the detail ID

                            // Cards with a custom body hide the standard label row
                            readonly property bool isCustomCard: card.modelData === "suntimes" || card.modelData === "moonphase"
                            readonly property int autoHeight: 52
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredHeight: Plasmoid.configuration.widgetCardsHeightAuto ? autoHeight : Plasmoid.configuration.widgetCardsHeight
                            radius: root.isList ? 6 : 10
                            color: root.cardBg
                            border.color: root.cardBorder
                            border.width: 1

                            // Standard item: single row
                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 10
                                    rightMargin: 10
                                }
                                spacing: 8
                                visible: !card.isCustomCard && card.modelData !== "wind"

                                // Icon
                                Text {
                                    visible: root.iconTheme === "wi-font" && wiFont.status === FontLoader.Ready
                                    text: root.wiGlyph(card.modelData)
                                    font.family: wiFont.font.family
                                    font.pixelSize: root.iconSize
                                    color: root.accentFor(card.modelData)
                                    Layout.alignment: Qt.AlignVCenter
                                }
                                Kirigami.Icon {
                                    visible: root.iconTheme === "kde"
                                    source: root.kdeIcon(card.modelData)
                                    implicitWidth: root.iconSize
                                    implicitHeight: root.iconSize
                                    color: root.accentFor(card.modelData)
                                    Layout.alignment: Qt.AlignVCenter
                                }
                                Kirigami.Icon {
                                    visible: root.iconTheme !== "kde" && root.iconTheme !== "wi-font"
                                    source: root.svgIconUrl(root.wiFile(card.modelData))
                                    isMask: root.iconTheme === "symbolic"
                                    color: root.iconTheme === "symbolic" ? Kirigami.Theme.textColor : "transparent"
                                    implicitWidth: root.iconSize
                                    implicitHeight: root.iconSize
                                    Layout.alignment: Qt.AlignVCenter
                                }
                                // label (dim)
                                Label {
                                    text: root.labelFor(card.modelData) + ":"
                                    color: Kirigami.Theme.textColor
                                    opacity: 0.55
                                    font: weatherRoot ? weatherRoot.wf(11, false) : Qt.font({})
                                    elide: Text.ElideRight
                                    Layout.alignment: Qt.AlignVCenter
                                }
                                Item {
                                    Layout.fillWidth: true
                                }
                                // scalar value
                                Label {
                                    visible: card.modelData !== "wind"
                                    text: root.dataValue(card.modelData)
                                    color: root.valueColor
                                    font: weatherRoot ? weatherRoot.wf(13, true) : Qt.font({
                                        bold: true
                                    })
                                    Layout.alignment: Qt.AlignVCenter
                                }
                            }

                            // Wind special (icon + speed + arrow)
                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 10
                                    rightMargin: 10
                                }
                                spacing: 8
                                visible: card.modelData === "wind"

                                // Icon (same as above)
                                Text {
                                    visible: root.iconTheme === "wi-font" && wiFont.status === FontLoader.Ready
                                    text: root.wiGlyph("wind")
                                    font.family: wiFont.font.family
                                    font.pixelSize: root.iconSize
                                    color: root.accentFor("wind")
                                    Layout.alignment: Qt.AlignVCenter
                                }
                                Kirigami.Icon {
                                    visible: root.iconTheme === "kde"
                                    source: root.kdeIcon("wind")
                                    implicitWidth: root.iconSize
                                    implicitHeight: root.iconSize
                                    color: root.accentFor("wind")
                                    Layout.alignment: Qt.AlignVCenter
                                }
                                Kirigami.Icon {
                                    visible: root.iconTheme !== "kde" && root.iconTheme !== "wi-font"
                                    source: root.svgIconUrl(root.wiFile("wind"))
                                    isMask: root.iconTheme === "symbolic"
                                    color: root.iconTheme === "symbolic" ? Kirigami.Theme.textColor : "transparent"
                                    implicitWidth: root.iconSize
                                    implicitHeight: root.iconSize
                                    Layout.alignment: Qt.AlignVCenter
                                }
                                Label {
                                    text: root.labelFor("wind") + ":"
                                    color: Kirigami.Theme.textColor
                                    opacity: 0.55
                                    font: weatherRoot ? weatherRoot.wf(11, false) : Qt.font({})
                                    Layout.alignment: Qt.AlignVCenter
                                }
                                Item {
                                    Layout.fillWidth: true
                                }
                                // Speed
                                Label {
                                    text: weatherRoot ? weatherRoot.windValue(weatherRoot.windKmh) : "--"
                                    color: root.valueColor
                                    font: weatherRoot ? weatherRoot.wf(13, true) : Qt.font({
                                        bold: true
                                    })
                                    Layout.alignment: Qt.AlignVCenter
                                }
                            } // RowLayout (standard)

                            // ── Suntimes: sunrise left | sunset right, no title ──
                            Item {
                                anchors.fill: parent
                                visible: card.modelData === "suntimes"

                                RowLayout {
                                    anchors {
                                        left: parent.left
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 10
                                        rightMargin: 10
                                    }
                                    spacing: 8

                                    // Sunrise icon (wi-font)
                                    Text {
                                        visible: root.iconTheme === "wi-font" && wiFont.status === FontLoader.Ready
                                        text: "\uF051"
                                        font.family: wiFont.font.family
                                        font.pixelSize: root.iconSize
                                        color: root.accentGold
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                    Kirigami.Icon {
                                        visible: root.iconTheme !== "wi-font"
                                        source: root.iconTheme === "kde" ? "weather-sunrise" : root.svgIconUrl("wi-sunrise.svg")
                                        isMask: root.iconTheme === "symbolic"
                                        color: root.iconTheme === "symbolic" ? Kirigami.Theme.textColor : "transparent"
                                        implicitWidth: root.iconSize
                                        implicitHeight: root.iconSize
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                    Label {
                                        text: weatherRoot ? weatherRoot.formatTimeForDisplay(weatherRoot.sunriseTimeText) : "--"
                                        color: root.accentGold
                                        font: weatherRoot ? weatherRoot.wf(13, true) : Qt.font({
                                            bold: true
                                        })
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                    }

                                    // Sunset icon (wi-font)
                                    Text {
                                        visible: root.iconTheme === "wi-font" && wiFont.status === FontLoader.Ready
                                        text: "\uF052"
                                        font.family: wiFont.font.family
                                        font.pixelSize: root.iconSize
                                        color: root.accentOrange
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                    Kirigami.Icon {
                                        visible: root.iconTheme !== "wi-font"
                                        source: root.iconTheme === "kde" ? "weather-sunset" : root.svgIconUrl("wi-sunset.svg")
                                        isMask: root.iconTheme === "symbolic"
                                        color: root.iconTheme === "symbolic" ? Kirigami.Theme.textColor : "transparent"
                                        implicitWidth: root.iconSize
                                        implicitHeight: root.iconSize
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                    Label {
                                        text: weatherRoot ? weatherRoot.formatTimeForDisplay(weatherRoot.sunsetTimeText) : "--"
                                        color: root.accentOrange
                                        font: weatherRoot ? weatherRoot.wf(13, true) : Qt.font({
                                            bold: true
                                        })
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                }
                            } // Item (suntimes)

                            // ── Moon phase: icon + phase name, no title ──
                            Item {
                                anchors.fill: parent
                                visible: card.modelData === "moonphase"

                                RowLayout {
                                    anchors {
                                        left: parent.left
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 10
                                        rightMargin: 10
                                    }
                                    spacing: 8

                                    Text {
                                        visible: root.iconTheme === "wi-font" && wiFont.status === FontLoader.Ready
                                        text: Moon.moonPhaseFontIcon()
                                        font.family: wiFont.font.family
                                        font.pixelSize: root.iconSize
                                        color: root.accentViolet
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                    Kirigami.Icon {
                                        visible: root.iconTheme !== "wi-font"
                                        source: root.iconTheme === "kde" ? "weather-clear-night" : root.svgIconUrl("wi-" + Moon.moonPhaseSvgStem() + ".svg")
                                        isMask: root.iconTheme === "symbolic"
                                        color: root.iconTheme === "symbolic" ? Kirigami.Theme.textColor : "transparent"
                                        implicitWidth: root.iconSize
                                        implicitHeight: root.iconSize
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                    Label {
                                        text: weatherRoot ? weatherRoot.moonPhaseLabel() : "--"
                                        color: root.accentViolet
                                        font: weatherRoot ? weatherRoot.wf(13, true) : Qt.font({
                                            bold: true
                                        })
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                }
                            } // Item (moonphase)

                        } // Rectangle (card)
                    } // Repeater (items)

                    // spacer for odd rows
                    Item {
                        Layout.fillWidth: true
                        visible: rowItem.modelData.length === 1
                    }
                } // RowLayout (row)
            } // Repeater (rows)
        } // Column
    } // Flickable
}
