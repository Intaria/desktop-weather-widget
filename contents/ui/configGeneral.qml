import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    id: root

    property string cfg_weatherProvider: "adaptive"
    property bool cfg_autoRefresh: true
    property int cfg_refreshIntervalMinutes: 15
    property bool cfg_animateTransitions: true

    readonly property bool isAdaptive: cfg_weatherProvider === "adaptive"

    readonly property var providerModel: [
        {
            text: i18n("Open-Meteo (recommended, free)"),
            value: "openMeteo"
        },
        {
            text: i18n("met.no (free)"),
            value: "metno"
        },
        {
            text: i18n("BBC Weather (free)"),
            value: "bbc"
        }
    ]

    function providerIndexFor(val) {
        for (var i = 0; i < providerModel.length; ++i)
            if (providerModel[i].value === val)
                return i;
        return 0;
    }

    ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth

        ColumnLayout {
            width: parent.width
            spacing: 12

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Kirigami.Heading {
                        text: i18n("Weather Provider")
                        level: 4
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Kirigami.Theme.separatorColor
                        opacity: 0.5
                    }
                }

                Item {
                    Layout.preferredHeight: 8
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Switch {
                        id: adaptiveSwitch
                        checked: root.isAdaptive
                        onToggled: {
                            if (checked) {
                                root.cfg_weatherProvider = "adaptive";
                            } else {
                                root.cfg_weatherProvider = "openMeteo";
                                providerCombo.currentIndex = root.providerIndexFor("openMeteo");
                            }
                        }
                    }
                    Label {
                        text: i18n("Adaptive (auto-fallback)")
                        font.bold: true
                        verticalAlignment: Text.AlignVCenter
                        MouseArea {
                            anchors.fill: parent
                            onClicked: adaptiveSwitch.toggle()
                        }
                    }
                }

                Kirigami.InlineMessage {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    visible: root.isAdaptive
                    type: Kirigami.MessageType.Information
                    text: i18n("Providers are tried in order until one succeeds:\nOpen-Meteo → met.no → BBC Weather\nAll are free and require no API key.")
                }

                Item {
                    Layout.preferredHeight: 8
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: !root.isAdaptive

                    Label {
                        text: i18n("Provider:")
                        opacity: 0.75
                    }

                    ComboBox {
                        id: providerCombo
                        Layout.preferredWidth: 280
                        model: root.providerModel
                        textRole: "text"
                        currentIndex: root.providerIndexFor(root.cfg_weatherProvider)
                        onActivated: {
                            root.cfg_weatherProvider = root.providerModel[currentIndex].value;
                        }
                    }

                    Label {
                        visible: root.isAdaptive === false
                        opacity: 0.6
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        text: {
                            if (root.cfg_weatherProvider === "metno")
                                return i18n("Free Norwegian Meteorological Institute service. No API key needed.");
                            if (root.cfg_weatherProvider === "bbc")
                                return i18n("BBC Weather. Free, no API key needed.");
                            return i18n("Free and open-source. No API key needed. Recommended.");
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Kirigami.Heading {
                        text: i18n("Data Refresh")
                        level: 4
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Kirigami.Theme.textColor
                        opacity: 0.5
                    }
                }

                Item {
                    Layout.preferredHeight: 4
                }

                CheckBox {
                    text: i18n("Refresh weather automatically")
                    checked: root.cfg_autoRefresh
                    onToggled: root.cfg_autoRefresh = checked
                }

                RowLayout {
                    spacing: 8
                    enabled: root.cfg_autoRefresh
                    opacity: root.cfg_autoRefresh ? 1.0 : 0.5

                    Label {
                        text: i18n("Interval:")
                    }
                    SpinBox {
                        from: 5
                        to: 180
                        value: root.cfg_refreshIntervalMinutes
                        onValueModified: root.cfg_refreshIntervalMinutes = value
                    }
                    Label {
                        text: i18n("minutes")
                    }
                }
            }

            Item {
                Layout.preferredHeight: 16
            }
        }
    }
}
