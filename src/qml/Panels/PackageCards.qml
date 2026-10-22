import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls
import Logos.Icons
import Logos.PackageManagerUi 1.0

import Controls

// Compact (< 600 px) package list: no table, one card-row per package
// (docs/RESPONSIVE.md §3.5).
//
//   Package name                       [Action]
//   type · v0.3.0 installed · 1.2 MB · 13 Oct      ⋯
//   v0.3.0 → v0.3.1   (what the pill's tooltip says on desktop)
//
// Tapping the row opens the details (pushed full width by the page); the
// pill runs the row's action; ⋯ opens Details / Uninstall. Rows are grouped
// by repository with the same section headers as the table.
ListView {
    id: root

    property var packagesModel
    property var repositoryLabels: ({})
    property int minTouch: 44

    signal detailsRequested(int index)
    signal uninstallRequested(int index)
    signal actionRequested(int index, int action)

    objectName: "pmui.PackageCards"
    // Only bound while shown, so desktop never instantiates a second set of
    // rows (and a second set of ActionPills) next to the table's.
    model: visible ? packagesModel : null
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: LogosScrollBar {}

    section.property: "sourceKey"
    section.criteria: ViewSection.FullString
    section.delegate: Rectangle {
        id: sectionHeader
        required property string section
        width: ListView.view ? ListView.view.width : 0
        height: 32
        color: Theme.palette.surface
        LogosText {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.spacing.medium
            anchors.rightMargin: Theme.spacing.medium
            anchors.verticalCenter: parent.verticalCenter
            text: root.repositoryLabels[sectionHeader.section] || qsTr("(unresolved repository)")
            elide: Text.ElideRight
            color: Theme.palette.textSecondary
            font.pixelSize: Theme.typography.secondaryText
            font.weight: Theme.typography.weightBold
        }
    }

    QtObject {
        id: d

        function formatSize(bytes) {
            const n = Number(bytes)
            if (!isFinite(n) || n <= 0) return ""
            if (n < 1024) return n + " B"
            if (n < 1024 * 1024) return (n / 1024).toFixed(1) + " KB"
            if (n < 1024 * 1024 * 1024) return (n / (1024 * 1024)).toFixed(1) + " MB"
            return (n / (1024 * 1024 * 1024)).toFixed(1) + " GB"
        }

        function formatDate(value) {
            if (!value) return ""
            const date = new Date(value)
            if (isNaN(date.getTime())) return ""
            return date.toLocaleDateString(Qt.locale(), Locale.ShortFormat)
        }

        // Same predicate as the table's trash cell (PackageList.qml).
        function canUninstall(r) {
            if (!r) return false
            if (r.installType !== "user") return false
            const s = r.installStatus | 0
            return s === PackageManagerUi.Installed
                || s === PackageManagerUi.UpgradeAvailable
                || s === PackageManagerUi.DowngradeAvailable
                || s === PackageManagerUi.DifferentHash
        }

        function facts(r) {
            if (!r) return ""
            const out = []
            if (r.type) out.push(String(r.type))
            if (r.installedVersion) out.push(qsTr("v%1 installed").arg(r.installedVersion))
            else if (r.version) out.push("v" + r.version)
            const size = formatSize(r.size)
            if (size) out.push(size)
            const date = formatDate(r.dateUpdated)
            if (date) out.push(date)
            return out.join(" · ")
        }
    }

    delegate: AbstractButton {
        id: card
        objectName: "pmui.card"
        required property int index
        required property var model

        width: ListView.view.width
        implicitHeight: Math.max(root.minTouch,
                                 contentItem.implicitHeight + topPadding + bottomPadding)
        leftPadding: Theme.spacing.medium
        rightPadding: Theme.spacing.tiny
        topPadding: Theme.spacing.small
        bottomPadding: Theme.spacing.small
        Accessible.name: (model.displayName || "") + ", " + pill.helpText
        onClicked: root.detailsRequested(index)

        background: Rectangle {
            color: card.pressed ? Theme.palette.backgroundMuted : "transparent"
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: Theme.spacing.medium
                height: 1
                color: Theme.palette.borderSubtle
            }
        }

        contentItem: RowLayout {
            spacing: Theme.spacing.small

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.spacing.tiny

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spacing.small

                    LogosText {
                        Layout.fillWidth: true
                        text: card.model.displayName || ""
                        color: Theme.palette.text
                        font.pixelSize: Theme.typography.primaryText
                        font.weight: Theme.typography.weightMedium
                        elide: Text.ElideRight
                    }

                    ActionPill {
                        id: pill
                        Layout.alignment: Qt.AlignVCenter
                        modelData: card.model
                        onActionRequested: function(action) {
                            root.actionRequested(card.index, action)
                        }
                    }
                }

                LogosText {
                    Layout.fillWidth: true
                    text: d.facts(card.model)
                    color: Theme.palette.textSecondary
                    font.pixelSize: Theme.typography.secondaryText
                    elide: Text.ElideRight
                }

                // The pill's tooltip, printed: the version it moves to, or
                // why it can't install here. Hidden when it only repeats
                // "vX installed".
                LogosText {
                    Layout.fillWidth: true
                    visible: text.length > 0
                             && (pill.runnable
                                 || card.model.rowAction === PackageManagerUi.NotAvailable)
                    text: pill.helpText
                    color: Theme.palette.textTertiary
                    font.pixelSize: Theme.typography.secondaryText
                    elide: Text.ElideRight
                }
            }

            LogosIconButton {
                id: more
                objectName: "pmui.card.more"
                iconColor: Theme.palette.textSecondary
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: root.minTouch
                Layout.preferredHeight: root.minTouch
                size: root.minTouch
                iconSize: 18
                flat: true
                iconSource: LogosIcons.more
                Accessible.name: qsTr("Actions for %1").arg(card.model.displayName || "")
                onClicked: {
                    cardMenu.rowIndex = card.index
                    cardMenu.canUninstall = d.canUninstall(card.model)
                    cardMenu.popupUnder(more)
                }
            }
        }
    }

    LogosMenu {
        id: cardMenu
        // Kept inside the window (a ⋯ at the right edge would otherwise
        // open its menu half off-screen on a phone).
        margins: Theme.spacing.small
        objectName: "pmui.cardMenu"
        property int rowIndex: -1
        property bool canUninstall: false

        LogosMenuItem {
            text: qsTr("Details")
            onTriggered: root.detailsRequested(cardMenu.rowIndex)
        }
        LogosMenuItem {
            text: qsTr("Uninstall")
            enabled: cardMenu.canUninstall
            onTriggered: root.uninstallRequested(cardMenu.rowIndex)
        }
    }
}
