import QtQuick
import QtQuick.Layouts
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: root

    ColumnLayout {
        width: parent.width
        spacing: 12

        RowLayout {
            spacing: 12

            Label {
                text: i18n("Author")
                opacity: 0.6
            }

            Label {
                text: "Maxim Kuznetsov"
            }
        }

        RowLayout {
            spacing: 12

            Label {
                text: i18n("Email")
                opacity: 0.6
            }

            Label {
                text: "me@kaminari.pro"
            }
        }
    }
}
