import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.platform as Platform
import org.kde.plasma.components as PlasmaComponents
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.iconthemes as KIconThemes

KCM.AbstractKCM {
    id: root
    Kirigami.ColumnView.fillWidth: true

    FontLoader {
        id: wiFont
        source: "../fonts/weathericons-regular-webfont.ttf"
    }

    // ── Shared icon-config dialog for the Custom icon theme ─────────────────
    // Opens when the user clicks the configure button on a panel item.
    // For suntimes: shows separate sunrise + sunset icon pickers plus mode combo.
    // For other items: shows a single icon picker.
    // KIconThemes.IconDialog is still used to browse; changes apply immediately.

    property string _editingIconKey: ""   // key passed to setCustomIcon/getCustomIcon

    // Two separate KIconThemes dialogs so sunrise and sunset can each have one open
    KIconThemes.IconDialog {
        id: iconDialogMain
        onIconNameChanged: {
            if (iconName && root._editingIconKey.length > 0)
                root.setCustomIcon(root._editingIconKey, iconName);
        }
    }
    KIconThemes.IconDialog {
        id: iconDialogRise
        onIconNameChanged: {
            if (iconName)
                root.setCustomIcon("suntimes-sunrise", iconName);
        }
    }
    KIconThemes.IconDialog {
        id: iconDialogSet
        onIconNameChanged: {
            if (iconName)
                root.setCustomIcon("suntimes-sunset", iconName);
        }
    }
    // ── Per-condition icon picker — single shared KIconThemes dialog ──────────
    // Feeds into conditionIconDialog._tempMap; only committed on OK.
    property string _editingConditionKey: ""

    KIconThemes.IconDialog {
        id: iconDialogCondition
        onIconNameChanged: {
            if (iconName && root._editingConditionKey.length > 0)
                conditionIconDialog._setTempIcon(root._editingConditionKey, iconName);
        }
    }

    // ── Condition icon dialog — redesigned ─────────────────────────────────────
    // KDE vs Custom switch + 9 per-condition rows + OK / Cancel (temp-state pattern).
    Dialog {
        id: conditionIconDialog
        property bool useCustom: false
        property var _tempMap: ({})
        property string _tempMapStr: ""    // reactive trigger — updated alongside _tempMap

        // The 9 weather-condition slots (order matches Open-Meteo code ranges)
        readonly property var conditionSlots: [
            {
                key: "condition-clear",
                label: i18n("Clear (day)"),
                defaultIcon: "weather-clear"
            },
            {
                key: "condition-clear-night",
                label: i18n("Clear (night)"),
                defaultIcon: "weather-clear-night"
            },
            {
                key: "condition-cloudy-day",
                label: i18n("Partly cloudy (day)"),
                defaultIcon: "weather-few-clouds"
            },
            {
                key: "condition-cloudy-night",
                label: i18n("Partly cloudy (night)"),
                defaultIcon: "weather-few-clouds-night"
            },
            {
                key: "condition-overcast",
                label: i18n("Overcast"),
                defaultIcon: "weather-overcast"
            },
            {
                key: "condition-fog",
                label: i18n("Fog"),
                defaultIcon: "weather-fog"
            },
            {
                key: "condition-rain",
                label: i18n("Rain"),
                defaultIcon: "weather-showers"
            },
            {
                key: "condition-snow",
                label: i18n("Snow"),
                defaultIcon: "weather-snow"
            },
            {
                key: "condition-storm",
                label: i18n("Storm / Thunderstorm"),
                defaultIcon: "weather-storm"
            }
        ]

        function _rawConfig() {
            return root.cfg_panelCustomIcons;
        }

        // Open and snapshot current saved state into _tempMap
        function openWithState() {
            var m = root.parseCustomIcons(_rawConfig());
            // Deep-copy into a plain object so we don't alias the original
            var copy = {};
            for (var k in m)
                if (m.hasOwnProperty(k))
                    copy[k] = m[k];
            _tempMap = copy;
            useCustom = (copy["condition-custom"] === "1");
            _tempMapStr = JSON.stringify(copy);
            open();
        }

        // Write a key into the temp map and fire reactive update
        function _setTempIcon(key, name) {
            var m = {};
            for (var k in _tempMap)
                if (_tempMap.hasOwnProperty(k))
                    m[k] = _tempMap[k];
            if (name && name.length > 0)
                m[key] = name;
            else
                delete m[key];
            _tempMap = m;
            _tempMapStr = JSON.stringify(m);
        }

        // Read from temp map (binding must read _tempMapStr first to be reactive)
        function _getTempIcon(key) {
            var _t = _tempMapStr;   // reactive dependency
            return (_tempMap && key in _tempMap) ? _tempMap[key] : "";
        }

        // Commit temp state to the real config key
        function _commit() {
            var m = root.parseCustomIcons(_rawConfig());
            if (useCustom) {
                m["condition-custom"] = "1";
                conditionSlots.forEach(function (s) {
                    if (s.key in _tempMap && _tempMap[s.key].length > 0)
                        m[s.key] = _tempMap[s.key];
                    else
                        delete m[s.key];
                });
            } else {
                // KDE mode: strip condition-custom flag and all per-slot keys
                delete m["condition-custom"];
                conditionSlots.forEach(function (s) {
                    delete m[s.key];
                });
            }
            root.cfg_panelCustomIcons = root.serializeCustomIcons(m);
        }

        title: i18n("Condition Icons")
        modal: true
        parent: Overlay.overlay
        anchors.centerIn: parent
        standardButtons: Dialog.NoButton
        width: 480

        contentItem: ColumnLayout {
            spacing: Kirigami.Units.largeSpacing

            // ── Icon-source switch ─────────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Label {
                    text: i18n("Icon source:")
                    font.bold: true
                    opacity: 0.85
                }

                RadioButton {
                    text: i18n("KDE System Icons (automatic, follows weather code)")
                    checked: !conditionIconDialog.useCustom
                    onClicked: conditionIconDialog.useCustom = false
                }
                RadioButton {
                    text: i18n("Custom per-condition icons")
                    checked: conditionIconDialog.useCustom
                    onClicked: conditionIconDialog.useCustom = true
                }
            }

            Kirigami.Separator {
                Layout.fillWidth: true
            }

            // ── KDE mode: informational text ──────────────────────────────
            Label {
                visible: !conditionIconDialog.useCustom
                Layout.fillWidth: true
                text: i18n("The condition icon will automatically reflect the current weather using your KDE system icon theme. No customisation is needed.")
                opacity: 0.65
                font: Kirigami.Theme.smallFont
                wrapMode: Text.WordWrap
                Layout.maximumWidth: 420
            }

            // ── Custom mode: 9 per-condition rows ─────────────────────────
            ColumnLayout {
                visible: conditionIconDialog.useCustom
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: conditionIconDialog.conditionSlots

                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        // Icon preview (custom if set, else KDE default for slot)
                        Kirigami.Icon {
                            source: {
                                var _t = conditionIconDialog._tempMapStr;
                                var saved = conditionIconDialog._getTempIcon(modelData.key);
                                return saved.length > 0 ? saved : modelData.defaultIcon;
                            }
                            implicitWidth: Kirigami.Units.iconSizes.medium
                            implicitHeight: Kirigami.Units.iconSizes.medium
                            Layout.alignment: Qt.AlignVCenter
                        }

                        // Label + current icon name
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Label {
                                text: modelData.label
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                            Label {
                                text: {
                                    var _t = conditionIconDialog._tempMapStr;
                                    var saved = conditionIconDialog._getTempIcon(modelData.key);
                                    return saved.length > 0 ? saved : modelData.defaultIcon;
                                }
                                font: Kirigami.Theme.smallFont
                                opacity: 0.55
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                        }

                        // Browse button
                        Button {
                            text: i18n("Browse…")
                            icon.name: "document-open"
                            onClicked: {
                                root._editingConditionKey = modelData.key;
                                iconDialogCondition.open();
                            }
                        }

                        // Reset button (reverts slot to its default)
                        Button {
                            text: i18n("Reset")
                            icon.name: "edit-undo"
                            enabled: {
                                var _t = conditionIconDialog._tempMapStr;
                                return conditionIconDialog._getTempIcon(modelData.key).length > 0;
                            }
                            onClicked: conditionIconDialog._setTempIcon(modelData.key, "")
                        }
                    }
                }

                Kirigami.Separator {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                }

                Button {
                    text: i18n("Reset All to Defaults")
                    icon.name: "edit-clear-all"
                    onClicked: {
                        conditionIconDialog.conditionSlots.forEach(function (s) {
                            conditionIconDialog._setTempIcon(s.key, "");
                        });
                    }
                }
            }
        }

        footer: DialogButtonBox {
            Button {
                text: i18n("OK")
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
                onClicked: {
                    conditionIconDialog._commit();
                    conditionIconDialog.close();
                }
            }
            Button {
                text: i18n("Cancel")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
                onClicked: conditionIconDialog.close()
            }
        }
    }

    // The configure dialog itself.
    Dialog {
        id: iconConfigDialog
        property string itemId: ""
        property string itemLabel: ""
        property string itemFallback: ""
        property bool isSuntimes: false

        function getIcon(id) {
            return root.getCustomIcon(id);
        }
        function setIcon(id, name) {
            root.setCustomIcon(id, name);
        }
        function watchRaw() {
            return root.cfg_panelCustomIcons;
        }

        title: i18n("Configure icon — %1", itemLabel)
        modal: true
        parent: Overlay.overlay
        anchors.centerIn: parent
        standardButtons: Dialog.Ok | Dialog.Close
        width: Math.min(implicitWidth + 40, 480)

        contentItem: ColumnLayout {
            spacing: Kirigami.Units.largeSpacing

            // ── Single-item picker (all non-suntimes items) ───────────────
            ColumnLayout {
                visible: !iconConfigDialog.isSuntimes
                spacing: Kirigami.Units.smallSpacing
                Layout.fillWidth: true

                Label {
                    text: i18n("Icon:")
                    font.bold: true
                    opacity: 0.85
                }
                RowLayout {
                    spacing: Kirigami.Units.smallSpacing
                    Layout.fillWidth: true

                    // Live preview
                    Kirigami.Icon {
                        source: {
                            var _w = iconConfigDialog.watchRaw();
                            var saved = iconConfigDialog.getIcon(iconConfigDialog.itemId);
                            return saved.length > 0 ? saved : iconConfigDialog.itemFallback;
                        }
                        implicitWidth: Kirigami.Units.iconSizes.medium
                        implicitHeight: Kirigami.Units.iconSizes.medium
                        Layout.alignment: Qt.AlignVCenter
                    }

                    // Browse button
                    Button {
                        text: i18n("Browse…")
                        icon.name: "document-open"
                        Layout.alignment: Qt.AlignVCenter
                        onClicked: {
                            root._editingIconKey = iconConfigDialog.itemId;
                            iconDialogMain.open();
                        }
                    }

                    // Reset button
                    Button {
                        text: i18n("Reset to default")
                        icon.name: "edit-undo"
                        enabled: {
                            var _w = iconConfigDialog.watchRaw();
                            return iconConfigDialog.getIcon(iconConfigDialog.itemId).length > 0;
                        }
                        Layout.alignment: Qt.AlignVCenter
                        onClicked: iconConfigDialog.setIcon(iconConfigDialog.itemId, "")
                    }
                }
            }

            // ── Suntimes picker (sunrise + sunset + mode) ─────────────────
            ColumnLayout {
                visible: iconConfigDialog.isSuntimes
                spacing: Kirigami.Units.smallSpacing
                Layout.fillWidth: true

                // Mode selector
                Label {
                    text: i18n("Display mode:")
                    font.bold: true
                    opacity: 0.85
                }
                ComboBox {
                    id: sunModeDialogCombo
                    Layout.fillWidth: true
                    textRole: "text"
                    model: [
                        {
                            text: i18n("Upcoming (next sunrise or sunset)"),
                            value: "upcoming"
                        },
                        {
                            text: i18n("Both  07:17 / 18:03"),
                            value: "both"
                        },
                        {
                            text: i18n("Sunrise only  07:17"),
                            value: "sunrise"
                        },
                        {
                            text: i18n("Sunset only   18:03"),
                            value: "sunset"
                        }
                    ]
                    Component.onCompleted: {
                        for (var i = 0; i < model.length; ++i)
                            if (model[i].value === root.cfg_panelSunTimesMode) {
                                currentIndex = i;
                                break;
                            }
                    }
                    onActivated: root.cfg_panelSunTimesMode = model[currentIndex].value
                }

                Kirigami.Separator {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    Layout.bottomMargin: 4
                }

                // Sunrise icon
                Label {
                    text: i18n("Sunrise icon:")
                    font.bold: true
                    opacity: 0.85
                }
                RowLayout {
                    spacing: Kirigami.Units.smallSpacing
                    Layout.fillWidth: true

                    Kirigami.Icon {
                        source: {
                            var _w = iconConfigDialog.watchRaw();
                            var saved = iconConfigDialog.getIcon("suntimes-sunrise");
                            return saved.length > 0 ? saved : "weather-sunrise";
                        }
                        implicitWidth: Kirigami.Units.iconSizes.medium
                        implicitHeight: Kirigami.Units.iconSizes.medium
                        Layout.alignment: Qt.AlignVCenter
                    }
                    Button {
                        text: i18n("Browse…")
                        icon.name: "document-open"
                        onClicked: {
                            iconDialogRise.open();
                        }
                    }
                    Button {
                        text: i18n("Reset")
                        icon.name: "edit-undo"
                        enabled: {
                            var _w = iconConfigDialog.watchRaw();
                            return iconConfigDialog.getIcon("suntimes-sunrise").length > 0;
                        }
                        onClicked: iconConfigDialog.setIcon("suntimes-sunrise", "")
                    }
                }

                // Sunset icon
                Label {
                    text: i18n("Sunset icon:")
                    font.bold: true
                    opacity: 0.85
                }
                RowLayout {
                    spacing: Kirigami.Units.smallSpacing
                    Layout.fillWidth: true

                    Kirigami.Icon {
                        source: {
                            var _w = iconConfigDialog.watchRaw();
                            var saved = iconConfigDialog.getIcon("suntimes-sunset");
                            return saved.length > 0 ? saved : "weather-sunset";
                        }
                        implicitWidth: Kirigami.Units.iconSizes.medium
                        implicitHeight: Kirigami.Units.iconSizes.medium
                        Layout.alignment: Qt.AlignVCenter
                    }
                    Button {
                        text: i18n("Browse…")
                        icon.name: "document-open"
                        onClicked: {
                            iconDialogSet.open();
                        }
                    }
                    Button {
                        text: i18n("Reset")
                        icon.name: "edit-undo"
                        enabled: {
                            var _w = iconConfigDialog.watchRaw();
                            return iconConfigDialog.getIcon("suntimes-sunset").length > 0;
                        }
                        onClicked: iconConfigDialog.setIcon("suntimes-sunset", "")
                    }
                }
            }
        }
    }

    // ── Panel config aliases ──────────────────────────────────────────────
    property int cfg_panelFontSize: 0
    property string cfg_panelSunTimesMode: "upcoming"
    property bool cfg_panelFillWidth: false
    property bool cfg_panelShowTemperature: true
    property bool cfg_panelShowWeatherIcon: false
    property bool cfg_panelShowSunTimes: false
    property bool cfg_panelShowWind: false
    property bool cfg_panelShowFeelsLike: false
    property bool cfg_panelShowHumidity: true
    property bool cfg_panelShowPressure: false
    property bool cfg_panelShowCondition: false
    property bool cfg_panelShowLocation: true

    // Simple mode sub‑options

    // ── Widget config aliases ─────────────────────────────────────────────
    property string cfg_forecastLayout: "rows"
    property int cfg_forecastDays: 5
    property bool cfg_roundValues: true
    // Issue #7: widgetDetailsOrder replaces individual booleans
    property string cfg_widgetDetailsOrder: "humidity;pressure;wind;uvindex;snowcover;pollen;suntimes;moonphase"
    property string cfg_widgetDetailsLayout: "cards2"  // "cards2" | "list"
    property int cfg_widgetIconSize: 16
    property string cfg_widgetIconTheme: "symbolic"   // "kde" | "wi-font" | "flat-color" | "symbolic"
    property int cfg_widgetWidth: 0       // 0 = default 540 px
    property int cfg_widgetHeight: 0       // 0 = default 500 px
    property bool cfg_widgetShowHumidity: true
    property bool cfg_widgetShowPressure: true
    property bool cfg_widgetShowWind: true
    property bool cfg_widgetShowSunrise: true

    // ✦ NEW: Cards height properties ✦
    property bool cfg_widgetCardsHeightAuto: true
    property int cfg_widgetCardsHeight: 44

    // ── Units config aliases (Issue #8) ──────────────────────────────────
    property string cfg_unitsMode: "metric"
    property string cfg_temperatureUnit: "C"
    property string cfg_pressureUnit: "hPa"
    property string cfg_windSpeedUnit: "kmh"
    property string cfg_precipitationUnit: "mm"

    // ── Font config aliases ───────────────────────────────────────────────
    property bool cfg_useSystemFont: true
    property string cfg_fontFamily: "Noto Sans"
    property int cfg_fontSize: 11
    property bool cfg_fontBold: false

    // ── Panel font config aliases ─────────────────────────────────────────
    property bool cfg_panelUseSystemFont: true
    property string cfg_panelFontFamily: ""
    property bool cfg_panelFontBold: false

    // ── Panel icon theme ("wi-font" | "symbolic" | "flat-color" | "kde") ─────
    property string cfg_panelCustomIcons: ""      // "id=iconName;id=iconName;..." for custom theme

    // Manual size properties for simple mode
    property string cfg_simpleIconSizeMode: "auto"
    property int cfg_simpleIconSizeManual: 32
    property string cfg_simpleFontSizeMode: "auto"
    property int cfg_simpleFontSizeManual: 14
    property int cfg_simpleIconAutoSz: 0   // written by CompactView; read-only here
    property int cfg_simpleFontAutoSz: 0   // written by CompactView; read-only here
    // Panel geometry written back by CompactView so the config page can
    // recompute auto sizes for the CURRENTLY SELECTED layout type even
    // before the user clicks Apply (config dialog buffers cfg_* values).
    property int cfg_simplePanelDim: 48        // _fullPanelW (vertical) or _fullPanelH (horizontal)
    property bool cfg_simplePanelIsVertical: false

    // Compute auto icon size for a given layout type using the live panel dim.
    // Mirrors CompactView simpleIconSz formula exactly.
    function _autoIconSz(lt) {
        var dim = root.cfg_simplePanelDim > 0 ? root.cfg_simplePanelDim : 48;
        if (root.cfg_simplePanelIsVertical)
            return lt === 0 ? Math.max(16, Math.round(dim / 2)) : Math.max(16, dim);
        else
            return lt === 1 ? Math.max(16, Math.round(dim / 2)) : Math.max(16, dim);
    }
    // Compute auto font size for a given layout type using the live panel dim.
    // Mirrors CompactView simpleFontSz formula exactly.
    function _autoFontSz(lt) {
        var dim = root.cfg_simplePanelDim > 0 ? root.cfg_simplePanelDim : 48;
        if (root.cfg_simplePanelIsVertical)
            return Math.max(8, Math.round(dim / 3));
        else
            return lt === 1 ? Math.max(8, Math.round(dim / 3)) : Math.max(8, Math.round(dim * 11 / 24));
    }

    // ── Custom icon map helpers ──────────────────────────────────────────
    function parseCustomIcons(raw) {
        var m = {};
        if (!raw || raw.length === 0)
            return m;
        raw.split(";").forEach(function (pair) {
            var kv = pair.split("=");
            if (kv.length === 2 && kv[0].trim().length > 0)
                m[kv[0].trim()] = kv[1].trim();
        });
        return m;
    }
    function serializeCustomIcons(map) {
        var parts = [];
        for (var k in map)
            if (map.hasOwnProperty(k) && map[k].length > 0)
                parts.push(k + "=" + map[k]);
        return parts.join(";");
    }
    function setCustomIcon(itemId, iconName) {
        var m = parseCustomIcons(root.cfg_panelCustomIcons);
        if (iconName.length > 0)
            m[itemId] = iconName;
        else
            delete m[itemId];
        root.cfg_panelCustomIcons = serializeCustomIcons(m);
    }
    function getCustomIcon(itemId) {
        var m = parseCustomIcons(root.cfg_panelCustomIcons);
        return (itemId in m) ? m[itemId] : "";
    }
    // Panel item definitions (Issue #3: feelslike uses F055, not F05D)
    // ─────────────────────────────────────────────────────────────────────
    readonly property var allPanelItemDefs: [
        {
            itemId: "condition",
            label: i18n("Condition"),
            description: i18n("Weather icon + condition text"),
            wiChar: "\uF00D",
            iconFallback: "weather-clear"
        },
        {
            itemId: "temperature",
            label: i18n("Temperature"),
            description: i18n("Current temperature"),
            wiChar: "\uF055",
            iconFallback: "thermometer"
        },
        {
            itemId: "suntimes",
            label: i18n("Sunrise/Sunset"),
            description: i18n("Sunrise and sunset times"),
            wiChar: "\uF051",
            iconFallback: "weather-clear-night"
        },
        {
            itemId: "wind",
            label: i18n("Wind"),
            description: i18n("Wind speed and direction"),
            wiChar: "\uF059",
            iconFallback: "weather-windy"
        },
        // Issue #3: feelslike now uses F055 (thermometer), not F05D
        {
            itemId: "feelslike",
            label: i18n("Feels Like"),
            description: i18n("Apparent (feels-like) temperature"),
            wiChar: "\uF055",
            iconFallback: "thermometer"
        },
        {
            itemId: "humidity",
            label: i18n("Humidity"),
            description: i18n("Relative humidity percentage"),
            wiChar: "\uF07A",
            iconFallback: "weather-showers"
        },
        {
            itemId: "pressure",
            label: i18n("Pressure"),
            description: i18n("Atmospheric pressure"),
            wiChar: "\uF079",
            iconFallback: "weather-overcast"
        },
        {
            itemId: "location",
            label: i18n("Location Name"),
            description: i18n("City / location name"),
            wiChar: "\uF0B1",
            iconFallback: "mark-location"
        },
        {
            itemId: "moonphase",
            label: i18n("Moon Phase"),
            description: i18n("Current moon phase"),
            wiChar: "\uF0D0",
            iconFallback: "weather-clear-night"
        }
    ]

    // Widget details item definitions (Issue #7)
    // Widget details item definitions — with wi-font icons matching Panel items
    readonly property var allDetailsDefs: [
        {
            itemId: "humidity",
            label: i18n("Humidity"),
            description: i18n("Relative humidity %"),
            wiChar: "\uF07A",
            iconFallback: "weather-showers"
        },
        {
            itemId: "pressure",
            label: i18n("Pressure"),
            description: i18n("Atmospheric pressure"),
            wiChar: "\uF079",
            iconFallback: "weather-overcast"
        },
        {
            itemId: "wind",
            label: i18n("Wind"),
            description: i18n("Wind speed + direction"),
            wiChar: "\uF050",
            iconFallback: "weather-windy"
        },
        {
            itemId: "suntimes",
            label: i18n("Sunrise/Sunset"),
            description: i18n("Sun rise & set times"),
            wiChar: "\uF051",
            iconFallback: "weather-clear"
        },
        {
            itemId: "moonphase",
            label: i18n("Moon Phase"),
            description: i18n("Current moon phase"),
            wiChar: "\uF0D0",
            iconFallback: "weather-clear-night"
        },
        {
            itemId: "uvindex",
            label: i18n("UV Index"),
            description: i18n("Ultraviolet index"),
            wiChar: "\uF072",
            iconFallback: "weather-clear"
        },
        {
            itemId: "snowcover",
            label: i18n("Snow Cover"),
            description: i18n("Snow depth"),
            wiChar: "\uF076",
            iconFallback: "weather-snow-day"
        },
        {
            itemId: "pollen",
            label: i18n("Pollen"),
            description: i18n("Dominant pollen type and index"),
            wiChar: "\uF082",
            iconFallback: "weather-fog"
        }
    ]

    // ── Working models ────────────────────────────────────────────────────
    ListModel {
        id: panelWorkingModel
    }
    ListModel {
        id: detailsWorkingModel
    }

    // ─────────────────────────────────────────────────────────────────────
    // Panel items helpers
    // ─────────────────────────────────────────────────────────────────────
    function parsePanelItemIcons() {
        var raw = cfg_panelItemIcons || "";
        var map = {};
        raw.split(";").forEach(function (pair) {
            var kv = pair.split("=");
            if (kv.length === 2)
                map[kv[0].trim()] = (kv[1].trim() === "1");
        });
        return map;
    }
    function serializePanelItemIcons(map) {
        return allPanelItemDefs.map(function (d) {
            return d.itemId + "=" + ((d.itemId in map ? map[d.itemId] : true) ? "1" : "0");
        }).join(";");
    }
    function initPanelModel() {
        panelWorkingModel.clear();
        var iconMap = parsePanelItemIcons();
        var enabled = cfg_panelItemOrder.split(";").filter(function (t) {
            return t.trim().length > 0;
        });
        enabled.forEach(function (tok) {
            tok = tok.trim();
            for (var j = 0; j < allPanelItemDefs.length; ++j) {
                if (allPanelItemDefs[j].itemId === tok) {
                    panelWorkingModel.append({
                        itemId: allPanelItemDefs[j].itemId,
                        itemLabel: allPanelItemDefs[j].label,
                        itemDesc: allPanelItemDefs[j].description,
                        itemWiChar: allPanelItemDefs[j].wiChar,
                        itemFallback: allPanelItemDefs[j].iconFallback,
                        itemEnabled: true,
                        itemShowIcon: (tok in iconMap) ? iconMap[tok] : true
                    });
                    break;
                }
            }
        });
        allPanelItemDefs.forEach(function (def) {
            if (enabled.indexOf(def.itemId) < 0) {
                panelWorkingModel.append({
                    itemId: def.itemId,
                    itemLabel: def.label,
                    itemDesc: def.description,
                    itemWiChar: def.wiChar,
                    itemFallback: def.iconFallback,
                    itemEnabled: false,
                    itemShowIcon: (def.itemId in iconMap) ? iconMap[def.itemId] : true
                });
            }
        });
    }
    function firstPanelDisabledIndex() {
        for (var i = 0; i < panelWorkingModel.count; ++i)
            if (!panelWorkingModel.get(i).itemEnabled)
                return i;
        return -1;
    }
    function applyPanelItems() {
        var ids = [], iconMap = {};
        for (var i = 0; i < panelWorkingModel.count; ++i) {
            var item = panelWorkingModel.get(i);
            iconMap[item.itemId] = item.itemShowIcon;
            if (item.itemEnabled)
                ids.push(item.itemId);
        }
        cfg_panelItemOrder = ids.join(";");
        cfg_panelItemIcons = serializePanelItemIcons(iconMap);
        cfg_panelShowCondition = ids.indexOf("condition") >= 0;
        cfg_panelShowTemperature = ids.indexOf("temperature") >= 0;
        cfg_panelShowSunTimes = ids.indexOf("suntimes") >= 0;
        cfg_panelShowWind = ids.indexOf("wind") >= 0;
        cfg_panelShowFeelsLike = ids.indexOf("feelslike") >= 0;
        cfg_panelShowHumidity = ids.indexOf("humidity") >= 0;
        cfg_panelShowPressure = ids.indexOf("pressure") >= 0;
        cfg_panelShowLocation = ids.indexOf("location") >= 0;
    }

    // ─────────────────────────────────────────────────────────────────────
    // Details items helpers (Issue #7)
    // ─────────────────────────────────────────────────────────────────────
    function initDetailsModel() {
        detailsWorkingModel.clear();
        var enabled = cfg_widgetDetailsOrder.split(";").filter(function (t) {
            return t.trim().length > 0;
        });
        enabled.forEach(function (tok) {
            tok = tok.trim();
            for (var j = 0; j < allDetailsDefs.length; ++j) {
                if (allDetailsDefs[j].itemId === tok) {
                    detailsWorkingModel.append({
                        itemId: allDetailsDefs[j].itemId,
                        itemLabel: allDetailsDefs[j].label,
                        itemDesc: allDetailsDefs[j].description,
                        itemEnabled: true,
                        itemWiChar: allDetailsDefs[j].wiChar,
                        itemFallback: allDetailsDefs[j].iconFallback
                    });
                    break;
                }
            }
        });
        allDetailsDefs.forEach(function (def) {
            if (enabled.indexOf(def.itemId) < 0) {
                detailsWorkingModel.append({
                    itemId: def.itemId,
                    itemLabel: def.label,
                    itemDesc: def.description,
                    itemEnabled: false,
                    itemWiChar: def.wiChar,
                    itemFallback: def.iconFallback
                });
            }
        });
    }
    function applyDetailsItems() {
        var ids = [];
        for (var i = 0; i < detailsWorkingModel.count; ++i) {
            if (detailsWorkingModel.get(i).itemEnabled)
                ids.push(detailsWorkingModel.get(i).itemId);
        }
        cfg_widgetDetailsOrder = ids.join(";");
        // Sync legacy booleans
        cfg_widgetShowHumidity = ids.indexOf("humidity") >= 0;
        cfg_widgetShowPressure = ids.indexOf("pressure") >= 0;
        cfg_widgetShowWind = ids.indexOf("wind") >= 0;
        cfg_widgetShowSunrise = ids.indexOf("suntimes") >= 0;
    }
    function firstDetailsDisabledIndex() {
        for (var i = 0; i < detailsWorkingModel.count; ++i)
            if (!detailsWorkingModel.get(i).itemEnabled)
                return i;
        return -1;
    }

    // ─────────────────────────────────────────────────────────────────────
    // Combo init helper
    // ─────────────────────────────────────────────────────────────────────
    function setCombo(combo, value) {
        for (var i = 0; i < combo.model.length; ++i)
            if (combo.model[i].value === value) {
                combo.currentIndex = i;
                return;
            }
    }

    // Component.onCompleted intentionally removed:
    // Each ComboBox initialises itself via its own Component.onCompleted.
    // The root's onCompleted fires before the deferred mainPage Component is
    // instantiated by StackView, so any ID references (panelModeCombo etc.)
    // are undefined at that point — self-init inside each ComboBox is the fix.

    // ══════════════════════════════════════════════════════════════════════
    // TAB BAR — 2 tabs: Widget, Misc
    // ══════════════════════════════════════════════════════════════════════
    header: PlasmaComponents.TabBar {
        id: tabBar
        visible: stack.depth <= 1

        PlasmaComponents.TabButton {
            icon.name: "plasma-symbolic"
            text: i18n("Widget")
        }
        PlasmaComponents.TabButton {
            icon.name: "preferences-desktop"
            text: i18n("Misc")
        }
    }

    StackView {
        id: stack
        anchors.fill: parent
        initialItem: mainPage
    }

    // ════════════════════════════════════════════════════════════════════════
    // MAIN PAGE — StackLayout switches tabs
    // ════════════════════════════════════════════════════════════════════════
    Component {
        id: mainPage
        Kirigami.ScrollablePage {
            anchors.fill: parent
            StackLayout {
                currentIndex: tabBar.currentIndex
                Layout.fillWidth: true

                // TAB 1 — WIDGET
                // ════════════════════════════════════════════════════════
                Kirigami.FormLayout {
                    Kirigami.Separator {
                        Kirigami.FormData.label: i18n("Widget settings")
                        Kirigami.FormData.isSection: true
                    }
                    SpinBox {
                        Kirigami.FormData.label: i18n("Forecast days:")
                        from: 3
                        to: 7
                        value: root.cfg_forecastDays
                        onValueModified: root.cfg_forecastDays = value
                    }
                    // ── Widget items ──────────────────────────────────────
                    Kirigami.Separator {
                        Kirigami.FormData.label: i18n("Widget items")
                        Kirigami.FormData.isSection: true
                    }

                    // ── Widget icon theme selector ────────────────────────
                    RowLayout {
                        Kirigami.FormData.label: i18n("Icon theme:")
                        spacing: Kirigami.Units.largeSpacing
                        ComboBox {
                            id: widgetIconThemeCombo
                            Layout.preferredWidth: 200
                            textRole: "text"
                            model: [
                                {
                                    text: i18n("Symbolic (SVG)"),
                                    value: "symbolic"
                                },
                                {
                                    text: i18n("Flat Color (SVG)"),
                                    value: "flat-color"
                                },
                            ]
                            Component.onCompleted: {
                                var theme = root.cfg_widgetIconTheme;
                                if (theme === "kde" || theme === "wi-font")
                                    theme = "symbolic";
                                for (var i = 0; i < model.length; ++i)
                                    if (model[i].value === theme) {
                                        currentIndex = i;
                                        break;
                                    }
                                if (currentIndex < 0)
                                    currentIndex = 0;
                            }
                            onActivated: root.cfg_widgetIconTheme = model[currentIndex].value
                        }
                    }

                    // ── Widget icon size (shown for SVG themes) ───────────
                    RowLayout {
                        Kirigami.FormData.label: i18n("Icon size:")
                        spacing: Kirigami.Units.largeSpacing
                        ComboBox {
                            id: widgetIconSizeCombo
                            Layout.preferredWidth: 120
                            textRole: "text"
                            model: [
                                {
                                    text: "16 px",
                                    value: 16
                                },
                                {
                                    text: "22 px",
                                    value: 22
                                },
                                {
                                    text: "24 px",
                                    value: 24
                                },
                                {
                                    text: "32 px",
                                    value: 32
                                }
                            ]
                            Component.onCompleted: {
                                for (var i = 0; i < model.length; ++i)
                                    if (model[i].value === root.cfg_widgetIconSize) {
                                        currentIndex = i;
                                        break;
                                    }
                                if (currentIndex < 0)
                                    currentIndex = 0;
                            }
                            onActivated: root.cfg_widgetIconSize = model[currentIndex].value
                        }
                    }

                    // ── Cards height (hidden in list mode) ────────────────
                    RowLayout {
                        visible: root.cfg_widgetDetailsLayout !== "list"
                        Kirigami.FormData.label: i18n("Cards height:")
                        spacing: Kirigami.Units.largeSpacing
                        ComboBox {
                            id: cardsHeightModeCombo
                            Layout.preferredWidth: 130
                            textRole: "text"
                            model: [
                                {
                                    text: i18n("Auto"),
                                    value: true
                                },
                                {
                                    text: i18n("Manual"),
                                    value: false
                                }
                            ]
                            // Bind current index to config
                            currentIndex: root.cfg_widgetCardsHeightAuto ? 0 : 1
                            onActivated: {
                                var newMode = model[currentIndex].value;
                                if (root.cfg_widgetCardsHeightAuto !== newMode) {
                                    root.cfg_widgetCardsHeightAuto = newMode;
                                }
                            }
                        }
                        SpinBox {
                            enabled: !root.cfg_widgetCardsHeightAuto
                            from: 30
                            to: 120
                            value: root.cfg_widgetCardsHeight
                            onValueModified: root.cfg_widgetCardsHeight = value
                        }
                        Label {
                            visible: !root.cfg_widgetCardsHeightAuto
                            text: "px"
                            opacity: 0.65
                        }
                    }

                    // Issue #7: Details items configurator (enable/disable, no drag)
                    Item {
                        Kirigami.FormData.label: i18n("Details items:")
                        implicitWidth: detailsPreviewRow.implicitWidth
                        implicitHeight: detailsPreviewRow.implicitHeight
                        RowLayout {
                            id: detailsPreviewRow
                            spacing: 10
                            Flow {
                                spacing: 4
                                Layout.maximumWidth: 260
                                Repeater {
                                    model: root.cfg_widgetDetailsOrder.split(";").filter(function (t) {
                                        return t.length > 0;
                                    })
                                    delegate: Rectangle {
                                        radius: 3
                                        color: Qt.rgba(1, 1, 1, 0.10)
                                        border.color: Qt.rgba(1, 1, 1, 0.22)
                                        border.width: 1
                                        implicitWidth: detailChipLbl.implicitWidth + 10
                                        implicitHeight: detailChipLbl.implicitHeight + 6
                                        Label {
                                            id: detailChipLbl
                                            anchors.centerIn: parent
                                            text: {
                                                var d = modelData.trim();
                                                for (var i = 0; i < root.allDetailsDefs.length; ++i)
                                                    if (root.allDetailsDefs[i].itemId === d)
                                                        return root.allDetailsDefs[i].label;
                                                return d;
                                            }
                                        }
                                    }
                                }
                            }
                            Button {
                                text: i18n("Configure…")
                                icon.name: "configure"
                                onClicked: {
                                    root.initDetailsModel();
                                    stack.push(detailsSubPage);
                                }
                            }
                        }
                    }
                }

                // ════════════════════════════════════════════════════════
                // TAB 3 — MISC (renamed from Units; includes Round Values)
                // ════════════════════════════════════════════════════════
                Kirigami.FormLayout {
                    Kirigami.Separator {
                        Kirigami.FormData.label: i18n("Display")
                        Kirigami.FormData.isSection: true
                    }
                    RowLayout {
                        Kirigami.FormData.label: i18n("Round values:")
                        spacing: 12
                        Switch {
                            id: roundValuesSwitch
                            checked: root.cfg_roundValues
                            onToggled: root.cfg_roundValues = checked
                        }
                        Label {
                            text: roundValuesSwitch.checked ? i18n("Values are rounded to whole numbers") : i18n("Values show decimal places")
                            opacity: 0.8
                        }
                    }

                    Kirigami.Separator {
                        Kirigami.FormData.label: i18n("Units")
                        Kirigami.FormData.isSection: true
                    }
                    ComboBox {
                        id: unitsModeCombo
                        Kirigami.FormData.label: i18n("Unit preset:")
                        Layout.preferredWidth: 270
                        model: [
                            {
                                text: i18n("Metric (°C, km/h, hPa, mm)"),
                                value: "metric"
                            },
                            {
                                text: i18n("Imperial (°F, mph, inHg, in)"),
                                value: "imperial"
                            },
                            {
                                text: i18n("Use KDE locale settings"),
                                value: "kde"
                            },
                            {
                                text: i18n("Custom (set each unit manually)"),
                                value: "custom"
                            }
                        ]
                        Component.onCompleted: {
                            for (var i = 0; i < model.length; ++i)
                                if (model[i].value === root.cfg_unitsMode) {
                                    currentIndex = i;
                                    break;
                                }
                            // Apply kde resolution immediately on load so the
                            // individual unit combos reflect the actual locale.
                            if (root.cfg_unitsMode === "kde") {
                                var isImp = (Qt.locale().measurementSystem === 1);
                                root.cfg_temperatureUnit = isImp ? "F" : "C";
                                root.cfg_windSpeedUnit = isImp ? "mph" : "kmh";
                                root.cfg_pressureUnit = isImp ? "inHg" : "hPa";
                                root.cfg_precipitationUnit = isImp ? "in" : "mm";
                            }
                        }
                        textRole: "text"
                        onActivated: {
                            var mode = model[currentIndex].value;
                            root.cfg_unitsMode = mode;
                            if (mode === "metric") {
                                root.cfg_temperatureUnit = "C";
                                root.cfg_windSpeedUnit = "kmh";
                                root.cfg_pressureUnit = "hPa";
                                root.cfg_precipitationUnit = "mm";
                                setCombo(tempUnitCombo, "C");
                                setCombo(windUnitCombo, "kmh");
                                setCombo(pressUnitCombo, "hPa");
                            } else if (mode === "imperial") {
                                root.cfg_temperatureUnit = "F";
                                root.cfg_windSpeedUnit = "mph";
                                root.cfg_pressureUnit = "inHg";
                                root.cfg_precipitationUnit = "in";
                                setCombo(tempUnitCombo, "F");
                                setCombo(windUnitCombo, "mph");
                                setCombo(pressUnitCombo, "inHg");
                            } else if (mode === "kde") {
                                var isImperial = (Qt.locale().measurementSystem === 1);
                                root.cfg_temperatureUnit = isImperial ? "F" : "C";
                                root.cfg_windSpeedUnit = isImperial ? "mph" : "kmh";
                                root.cfg_pressureUnit = isImperial ? "inHg" : "hPa";
                                root.cfg_precipitationUnit = isImperial ? "in" : "mm";
                                setCombo(tempUnitCombo, root.cfg_temperatureUnit);
                                setCombo(windUnitCombo, root.cfg_windSpeedUnit);
                                setCombo(pressUnitCombo, root.cfg_pressureUnit);
                            }
                            // "custom": don't auto-change, user sets below
                        }
                    }
                    Kirigami.Separator {
                        Kirigami.FormData.label: i18n("Individual units")
                        Kirigami.FormData.isSection: true
                    }
                    ComboBox {
                        id: tempUnitCombo
                        Kirigami.FormData.label: i18n("Temperature:")
                        enabled: root.cfg_unitsMode === "custom"
                        opacity: enabled ? 1.0 : 0.5
                        Layout.preferredWidth: 200
                        model: [
                            {
                                text: i18n("Celsius (°C)"),
                                value: "C"
                            },
                            {
                                text: i18n("Fahrenheit (°F)"),
                                value: "F"
                            }
                        ]
                        Component.onCompleted: {
                            for (var i = 0; i < model.length; ++i)
                                if (model[i].value === root.cfg_temperatureUnit) {
                                    currentIndex = i;
                                    break;
                                }
                        }
                        textRole: "text"
                        onActivated: if (root.cfg_unitsMode === "custom")
                            root.cfg_temperatureUnit = model[currentIndex].value
                    }
                    ComboBox {
                        id: windUnitCombo
                        Kirigami.FormData.label: i18n("Wind speed:")
                        enabled: root.cfg_unitsMode === "custom"
                        opacity: enabled ? 1.0 : 0.5
                        Layout.preferredWidth: 200
                        model: [
                            {
                                text: "km/h",
                                value: "kmh"
                            },
                            {
                                text: "mph",
                                value: "mph"
                            },
                            {
                                text: "m/s",
                                value: "ms"
                            },
                            {
                                text: i18n("Knots (kn)"),
                                value: "kn"
                            }
                        ]
                        Component.onCompleted: {
                            for (var i = 0; i < model.length; ++i)
                                if (model[i].value === root.cfg_windSpeedUnit) {
                                    currentIndex = i;
                                    break;
                                }
                        }
                        textRole: "text"
                        onActivated: if (root.cfg_unitsMode === "custom")
                            root.cfg_windSpeedUnit = model[currentIndex].value
                    }
                    ComboBox {
                        id: pressUnitCombo
                        Kirigami.FormData.label: i18n("Pressure:")
                        enabled: root.cfg_unitsMode === "custom"
                        opacity: enabled ? 1.0 : 0.5
                        Layout.preferredWidth: 200
                        model: [
                            {
                                text: "hPa",
                                value: "hPa"
                            },
                            {
                                text: "mmHg",
                                value: "mmHg"
                            },
                            {
                                text: "inHg",
                                value: "inHg"
                            }
                        ]
                        Component.onCompleted: {
                            for (var i = 0; i < model.length; ++i)
                                if (model[i].value === root.cfg_pressureUnit) {
                                    currentIndex = i;
                                    break;
                                }
                        }
                        textRole: "text"
                        onActivated: if (root.cfg_unitsMode === "custom")
                            root.cfg_pressureUnit = model[currentIndex].value
                    }
                    Label {
                        Kirigami.FormData.label: ""
                        text: i18n("Individual dropdowns are editable only in Custom mode.\nOther presets set units automatically.")
                        wrapMode: Text.WordWrap
                        opacity: 0.65
                        font: Kirigami.Theme.smallFont
                        Layout.maximumWidth: 340
                    }
                }
            }
        }
    }

    // ════════════════════════════════════════════════════════════════════════
    // SUB-PAGE: Panel Items
    // ════════════════════════════════════════════════════════════════════════

    // ════════════════════════════════════════════════════════════════════════
    // SUB-PAGE: Widget Details Items — full parity with Panel Items sub-page
    // ════════════════════════════════════════════════════════════════════════
    Component {
        id: detailsSubPage
        ColumnLayout {
            id: detailsSubPageRoot
            spacing: 0
            property string _savedOrder: root.cfg_widgetDetailsOrder
            Dialog {
                id: detailsLeaveDialog
                title: i18n("Apply Settings?")
                modal: true
                parent: Overlay.overlay
                anchors.centerIn: parent
                standardButtons: Dialog.NoButton
                Label {
                    text: i18n("Keep the changes you made to Details Items?")
                    wrapMode: Text.WordWrap
                }
                footer: DialogButtonBox {
                    Button {
                        text: i18n("Keep Changes")
                        DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
                        onClicked: {
                            detailsLeaveDialog.accept();
                            stack.pop();
                        }
                    }
                    Button {
                        text: i18n("Discard")
                        DialogButtonBox.buttonRole: DialogButtonBox.DestructiveRole
                        onClicked: {
                            root.cfg_widgetDetailsOrder = detailsSubPageRoot._savedOrder;
                            detailsLeaveDialog.close();
                            stack.pop();
                        }
                    }
                    Button {
                        text: i18n("Cancel")
                        DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
                        onClicked: detailsLeaveDialog.close()
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                Layout.leftMargin: 4
                Layout.rightMargin: 8
                Layout.bottomMargin: 4
                spacing: 4
                Button {
                    icon.name: "go-previous"
                    text: i18n("Back")
                    flat: true
                    onClicked: {
                        if (root.cfg_widgetDetailsOrder !== detailsSubPageRoot._savedOrder)
                            detailsLeaveDialog.open();
                        else
                            stack.pop();
                    }
                }
                Label {
                    Layout.fillWidth: true
                    text: i18n("Details Items")
                    font.bold: true
                }
            }
            Kirigami.Separator {
                Layout.fillWidth: true
            }
            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                ListView {
                    id: detailsList
                    width: parent.width
                    implicitHeight: contentHeight
                    clip: true
                    spacing: 0
                    model: detailsWorkingModel
                    highlightMoveDuration: Kirigami.Units.longDuration
                    displaced: Transition {
                        YAnimator {
                            duration: Kirigami.Units.longDuration
                        }
                    }
                    section.property: "itemEnabled"
                    section.criteria: ViewSection.FullString
                    section.delegate: Kirigami.ListSectionHeader {
                        required property string section
                        width: detailsList.width
                        label: section === "true" ? i18n("Shown") : i18n("Hidden")
                    }
                    delegate: Item {
                        id: detailsDelegateRoot
                        width: detailsList.width
                        implicitHeight: detailsDelegateCol.implicitHeight
                        ColumnLayout {
                            id: detailsDelegateCol
                            spacing: 0
                            width: parent.width
                            ItemDelegate {
                                id: detailsRowDelegate
                                Layout.fillWidth: true
                                hoverEnabled: true
                                down: false
                                contentItem: RowLayout {
                                    spacing: Kirigami.Units.smallSpacing
                                    // ── Drag handle (only active for enabled items) ──────
                                    Kirigami.ListItemDragHandle {
                                        listItem: detailsRowDelegate
                                        listView: detailsList
                                        enabled: model.itemEnabled
                                        opacity: model.itemEnabled ? 1.0 : 0.0
                                        onMoveRequested: function (oldIndex, newIndex) {
                                            var boundary = root.firstDetailsDisabledIndex();
                                            var clamped = (boundary < 0) ? newIndex : Math.min(newIndex, boundary - 1);
                                            if (clamped !== oldIndex)
                                                detailsWorkingModel.move(oldIndex, clamped, 1);
                                        }
                                        onDropped: root.applyDetailsItems()
                                    }
                                    // ── Item icon — mirrors the active widget icon theme ──
                                    Item {
                                        implicitWidth: Kirigami.Units.iconSizes.smallMedium
                                        implicitHeight: Kirigami.Units.iconSizes.smallMedium
                                        opacity: model.itemEnabled ? 1.0 : 0.35
                                        // wi-font glyph
                                        Text {
                                            anchors.centerIn: parent
                                            text: model.itemWiChar
                                            font.family: wiFont.status === FontLoader.Ready ? wiFont.font.family : ""
                                            font.pixelSize: Kirigami.Units.iconSizes.smallMedium - 2
                                            color: Kirigami.Theme.textColor
                                            visible: root.cfg_widgetIconTheme === "wi-font" && model.itemWiChar.length > 0 && wiFont.status === FontLoader.Ready
                                        }
                                        // KDE / wi-font fallback
                                        Kirigami.Icon {
                                            anchors.fill: parent
                                            source: model.itemFallback
                                            visible: (root.cfg_widgetIconTheme === "wi-font" && (model.itemWiChar.length === 0 || wiFont.status !== FontLoader.Ready)) || root.cfg_widgetIconTheme === "kde"
                                        }
                                        // SVG theme icon (symbolic / flat-color)
                                        Kirigami.Icon {
                                            anchors.fill: parent
                                            visible: root.cfg_widgetIconTheme !== "wi-font" && root.cfg_widgetIconTheme !== "kde" && root.cfg_widgetIconTheme.length > 0
                                            source: {
                                                var th = root.cfg_widgetIconTheme;
                                                if (!th || th === "wi-font" || th === "kde")
                                                    return "";
                                                var b = Qt.resolvedUrl("../icons/" + th + "/16/wi-");
                                                var id = model.itemId;
                                                if (id === "humidity")
                                                    return b + "humidity.svg";
                                                if (id === "pressure")
                                                    return b + "barometer.svg";
                                                if (id === "wind")
                                                    return b + "strong-wind.svg";
                                                if (id === "suntimes")
                                                    return b + "sunrise.svg";
                                                if (id === "moonphase")
                                                    return b + "wi-moon-alt-full.svg";
                                                return "";
                                            }
                                            isMask: root.cfg_widgetIconTheme === "symbolic"
                                            color: Kirigami.Theme.textColor
                                        }
                                    }
                                    // ── Labels ───────────────────────────────────────────
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0
                                        Label {
                                            Layout.fillWidth: true
                                            text: model.itemLabel
                                            elide: Text.ElideRight
                                            opacity: model.itemEnabled ? 1.0 : 0.55
                                        }
                                        Label {
                                            Layout.fillWidth: true
                                            text: model.itemDesc
                                            font: Kirigami.Theme.smallFont
                                            elide: Text.ElideRight
                                            opacity: 0.55
                                        }
                                    }
                                    // ── Enable / disable toggle ───────────────────────────
                                    ToolButton {
                                        implicitWidth: Kirigami.Units.iconSizes.medium
                                        implicitHeight: Kirigami.Units.iconSizes.medium
                                        icon.name: model.itemEnabled ? "font-enable" : "font-disable"
                                        ToolTip.visible: hovered
                                        ToolTip.text: model.itemEnabled ? i18n("Hide from details") : i18n("Show in details")
                                        onClicked: {
                                            var idx = model.index;
                                            var nowOn = !model.itemEnabled;
                                            detailsWorkingModel.setProperty(idx, "itemEnabled", nowOn);
                                            var boundary = root.firstDetailsDisabledIndex();
                                            if (nowOn) {
                                                // Re-enabling: move from disabled zone to just before first disabled
                                                if (boundary > 0 && idx >= boundary)
                                                    detailsWorkingModel.move(idx, boundary - 1, 1);
                                            } else {
                                                // Disabling: move to end of enabled group
                                                var lastEnabled = -1;
                                                for (var i = 0; i < detailsWorkingModel.count; ++i)
                                                    if (detailsWorkingModel.get(i).itemEnabled)
                                                        lastEnabled = i;
                                                if (lastEnabled >= 0 && idx <= lastEnabled)
                                                    detailsWorkingModel.move(idx, lastEnabled, 1);
                                                else if (lastEnabled < 0 && idx > 0)
                                                    detailsWorkingModel.move(idx, 0, 1);
                                            }
                                            root.applyDetailsItems();
                                        }
                                    }
                                }
                            }
                            Kirigami.Separator {
                                Layout.fillWidth: true
                                opacity: 0.4
                            }
                        }
                    }
                }
            }
            // ── Button guide ──────────────────────────────────────────────────
            Kirigami.Separator {
                Layout.fillWidth: true
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.margins: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing
                Label {
                    text: i18n("Button guide")
                    font.bold: true
                    opacity: 0.85
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.largeSpacing
                    RowLayout {
                        spacing: 4
                        Kirigami.Icon {
                            source: "handle-sort"
                            implicitWidth: Kirigami.Units.iconSizes.small
                            implicitHeight: Kirigami.Units.iconSizes.small
                        }
                        Label {
                            text: i18n("Drag to reorder shown items")
                            font: Kirigami.Theme.smallFont
                            opacity: 0.75
                        }
                    }
                    RowLayout {
                        spacing: 4
                        Kirigami.Icon {
                            source: "font-enable"
                            implicitWidth: Kirigami.Units.iconSizes.small
                            implicitHeight: Kirigami.Units.iconSizes.small
                        }
                        Label {
                            text: i18n("Show or hide this detail item")
                            font: Kirigami.Theme.smallFont
                            opacity: 0.75
                        }
                    }
                }
            }
        }
    }

    // ════════════════════════════════════════════════════════════════════════
}
