/*
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Window

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

import "js/weather.js" as W

Item {
    id: compactRoot

    property var weatherRoot

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    // Всё от фактической высоты виджета — без _fullPanelH
    readonly property int iconPx: vertical ? compactRoot.width : compactRoot.height
    readonly property int panelFontPx: Math.max(8, Math.round((vertical ? compactRoot.width : compactRoot.height) * 11 / 24))
    readonly property int spacing: 3

    // Иконка погоды — KDE SVG
    readonly property string weatherIcon: weatherRoot
        ? W.weatherCodeToIcon(weatherRoot.weatherCode, weatherRoot.isNightTime())
        : "weather-none-available"

    // Текст температуры
    readonly property string tempText: weatherRoot
        ? weatherRoot.tempValue(weatherRoot.temperatureC)
        : ""

    // Ширина = иконка + текст + safety margin (без запаса)
    implicitWidth: vertical
        ? Kirigami.Units.gridUnit * 2
        : Math.max(Kirigami.Units.gridUnit * 2,
              iconPx + tempLabel.implicitWidth + Kirigami.Units.smallSpacing)
    implicitHeight: vertical
        ? Math.max(Kirigami.Units.gridUnit * 2, iconPx + panelFontPx + spacing)
        : Kirigami.Units.gridUnit * 2

    Layout.fillHeight: vertical
    Layout.fillWidth: !vertical && Plasmoid.configuration.panelFillWidth
    Layout.preferredWidth: implicitWidth

    TapHandler {
        acceptedButtons: Qt.LeftButton
        grabPermissions: PointerHandler.CanTakeOverFromAnything
        onTapped: if (compactRoot.weatherRoot)
            compactRoot.weatherRoot.expanded = !compactRoot.weatherRoot.expanded
    }

    // Горизонтальная панель: иконка + температура в ряд
    Row {
        anchors.centerIn: parent
        spacing: compactRoot.spacing
        visible: !compactRoot.vertical

        Kirigami.Icon {
            id: iconItem
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: compactRoot.iconPx
            implicitHeight: implicitWidth
            source: compactRoot.weatherIcon
        }

        PlasmaComponents3.Label {
            id: tempLabel
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: compactRoot.panelFontPx
            text: compactRoot.tempText
            color: Kirigami.Theme.textColor
        }
    }

    // Вертикальная панель: иконка сверху, температура снизу
    Column {
        anchors.centerIn: parent
        spacing: compactRoot.spacing
        visible: compactRoot.vertical

        Kirigami.Icon {
            implicitWidth: compactRoot.iconPx
            implicitHeight: implicitWidth
            source: compactRoot.weatherIcon
        }

        PlasmaComponents3.Label {
            font.pixelSize: compactRoot.panelFontPx
            text: compactRoot.tempText
            color: Kirigami.Theme.textColor
        }
    }
}
