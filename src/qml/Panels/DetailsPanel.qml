import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls
import Logos.Icons
import Logos.PackageManagerUi 1.0

import Controls

// Details of one package. Where it sits is the page's call (docs/RESPONSIVE.md
// §3.5): beside the table (expanded), a sheet over the table's right side
// (medium), or pushed full width under "‹ Packages" (compact, no ✕ — the
// back row closes it). Below expanded the table no longer carries the version
// dropdown / action / uninstall for every row, so this panel does: an action
// strip for the open row.
Rectangle {
    id: root
    objectName: "pmui.DetailsPanel"

    property var details: ({})

    // ✕ in the header. Off when the page shows its own back row.
    property bool showClose: true
    property int minTouch: 44
    property bool touch: false

    // Action strip (version · action · uninstall) for row `rowIndex` of
    // `packagesModel`. Off on desktop, where the table row carries them.
    property bool showActions: false
    property var packagesModel: null
    property int rowIndex: -1

    signal closeRequested()
    signal actionRequested(int index, int action)
    signal versionChanged(int index, int versionIndex)
    signal uninstallRequested(int index)

    color: Theme.palette.surfaceRaised
    radius: Theme.spacing.radiusXlarge
    clip: true

    QtObject {
        id: d
        // Named so the integration suite can call formatDetails directly. Its
        // "drawn from" branch only fires for a package one catalog draws from
        // another, which no live fixture catalog produces — clicking a row can
        // never reach it.
        objectName: "pmui.DetailsPanel.formatter"


        function formatDetails(detail) {
            if (!detail || !detail.name) return ""
            var header = (detail.displayName && detail.displayName.length > 0)
                         ? detail.displayName : detail.name
            var out = header + "\n\n"

            if (detail.name && detail.name !== header) {
                out += qsTr("Package: %1").arg(detail.name) + "\n"
            }
            if (detail.moduleName && detail.moduleName !== detail.name) {
                out += qsTr("Module Name: %1").arg(detail.moduleName) + "\n"
            }
            out += qsTr("Description: %1")
                .arg(detail.description || qsTr("No description available")) + "\n\n"
            if (detail.type)     out += qsTr("Type: %1").arg(detail.type) + "\n"
            if (detail.category) out += qsTr("Category: %1").arg(detail.category) + "\n"

            // Which catalog this came from, and — when they differ — which
            // catalog actually publishes it. A catalog can draw packages from
            // other catalogs, and such a row is listed under the repository
            // the user added, so the list alone cannot say whose bytes these
            // are. This is the only place that answers it.
            var repoLabel   = detail.repositoryDisplayName || detail.repositoryName || ""
            var originLabel = detail.originRepositoryDisplayName
                              || detail.originRepositoryName || ""
            if (repoLabel) {
                out += (originLabel && originLabel !== repoLabel)
                       ? qsTr("Repository: %1 (drawn from %2)").arg(repoLabel).arg(originLabel) + "\n"
                       : qsTr("Repository: %1").arg(repoLabel) + "\n"
            }

            var status           = detail.installStatus | 0
            var releaseVersion   = detail.version          || ""
            var releaseHash      = detail.hash             || ""
            var installedVersion = detail.installedVersion || ""
            var installedHash    = detail.installedHash    || ""

            if (status === PackageManagerUi.Installed) {
                out += qsTr("Status: Installed") + "\n"
                if (installedVersion) out += qsTr("Installed version: %1").arg(installedVersion) + "\n"
                if (installedHash)    out += qsTr("Installed hash: %1").arg(installedHash) + "\n"
            } else if (status === PackageManagerUi.Installing) {
                out += qsTr("Status: Installing…") + "\n"
            } else if (status === PackageManagerUi.Failed) {
                out += qsTr("Status: Failed") + "\n"
                if (detail.errorMessage) out += qsTr("Error: %1").arg(detail.errorMessage) + "\n"
            } else if (status === PackageManagerUi.UpgradeAvailable
                       || status === PackageManagerUi.DowngradeAvailable
                       || status === PackageManagerUi.DifferentHash) {
                if (status === PackageManagerUi.UpgradeAvailable)
                    out += qsTr("Status: Upgrade Available") + "\n"
                else if (status === PackageManagerUi.DowngradeAvailable)
                    out += qsTr("Status: Downgrade Available") + "\n"
                else
                    out += qsTr("Status: Different Hash") + "\n"
                out += qsTr("Installed: %1 (%2)")
                    .arg(installedVersion).arg(installedHash) + "\n"
                out += qsTr("Release:   %1 (%2)")
                    .arg(releaseVersion).arg(releaseHash) + "\n"
            } else {
                out += qsTr("Status: Not Installed") + "\n"
                if (releaseVersion) out += qsTr("Release version: %1").arg(releaseVersion) + "\n"
                if (releaseHash)    out += qsTr("Release hash: %1").arg(releaseHash) + "\n"
            }

            var deps = detail.dependencies
            if (deps && deps.length > 0) {
                out += "\n" + qsTr("Dependencies:") + "\n"
                for (var i = 0; i < deps.length; i++) out += "  • " + deps[i] + "\n"
            } else {
                out += "\n" + qsTr("Dependencies: None") + "\n"
            }
            return out
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.spacing.medium
        spacing: Theme.spacing.small

        // ─── Header: title + close button ───
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacing.small

            LogosText {
                Layout.fillWidth: true
                text: qsTr("Details")
                font.pixelSize: Theme.typography.panelTitleText
                font.weight: Theme.typography.weightMedium
                color: Theme.palette.text
            }

            LogosIconButton {
                objectName: "pmui.DetailsPanel.close"
                visible: root.showClose
                Accessible.name: qsTr("Close details")
                iconSource: LogosIcons.close
                size: root.touch ? root.minTouch : 28
                iconSize: 14
                iconColor: Theme.palette.textTertiary
                onClicked: root.closeRequested()
            }
        }

        // ─── Body: scrollable formatted text ───
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true

            LogosSelectableText {
                width: parent.width
                text: d.formatDetails(root.details)
                font.pixelSize: Theme.typography.primaryText
                color: Theme.palette.textSecondary
                // Wrap (not WordWrap) so a long unbroken hash still wraps.
                wrapMode: TextEdit.Wrap
            }
        }

        // ─── Action strip for the open row (below expanded) ───
        // Last, like a form's primary action: version · action · uninstall.
        // One Loader per model row, only the open one active: the replica
        // model has no "get row i as an object" call, and a delegate's
        // `model` is exactly what ActionPill and the version list read.
        Column {
            Layout.fillWidth: true
            visible: root.showActions
            Repeater {
                model: root.showActions ? root.packagesModel : null
                delegate: Loader {
                    required property int index
                    required property var model
                    width: parent ? parent.width : 0
                    active: index === root.rowIndex
                    visible: active
                    sourceComponent: actionStrip
                    property var rowItem: model
                    property int rowIndex: index
                }
            }
        }

    }

    Component {
        id: actionStrip
        ColumnLayout {
            id: strip
            readonly property var row: parent ? parent.rowItem : null
            readonly property int index: parent ? parent.rowIndex : -1
            readonly property var versions: {
                const raw = row ? (row.availableVersions || []) : []
                const out = []
                for (let i = 0; i < raw.length; ++i)
                    if (raw[i] && raw[i].version && String(raw[i].version).length > 0)
                        out.push(raw[i])
                return out
            }
            readonly property bool canUninstall: {
                if (!row || row.installType !== "user") return false
                const s = row.installStatus | 0
                return s === PackageManagerUi.Installed
                    || s === PackageManagerUi.UpgradeAvailable
                    || s === PackageManagerUi.DowngradeAvailable
                    || s === PackageManagerUi.DifferentHash
            }
            spacing: Theme.spacing.tiny

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Theme.spacing.small
                spacing: Theme.spacing.small

                LogosComboBox {
                    id: versionCombo
                    objectName: "pmui.DetailsPanel.version"
                    visible: strip.versions.length > 0
                    Layout.fillWidth: true
                    Layout.maximumWidth: 200
                    Layout.preferredHeight: root.touch ? root.minTouch : 32
                    Accessible.name: qsTr("Version")
                    model: strip.versions.map(v => v.version || "")
                    currentIndex: strip.row && strip.row.selectedVersionIndex !== undefined
                                  ? strip.row.selectedVersionIndex : 0
                    onActivated: function(i) {
                        if (strip.row && i !== strip.row.selectedVersionIndex)
                            root.versionChanged(strip.index, i)
                    }
                }

                ActionPill {
                    id: pill
                    Layout.alignment: Qt.AlignVCenter
                    modelData: strip.row
                    onActionRequested: function(action) {
                        root.actionRequested(strip.index, action)
                    }
                }

                Item { Layout.fillWidth: true }

                LogosButton {
                    objectName: "pmui.DetailsPanel.uninstall"
                    visible: strip.canUninstall
                    Layout.preferredHeight: root.touch ? root.minTouch : 32
                    text: qsTr("Uninstall")
                    leadingIcon.source: LogosIcons.trash
                    leadingIcon.size: 16
                    onClicked: root.uninstallRequested(strip.index)
                }
            }

            // The pill's tooltip, visible: what the action changes, or why
            // it can't run here.
            LogosText {
                Layout.fillWidth: true
                visible: text.length > 0
                text: pill.helpText
                color: Theme.palette.textTertiary
                font.pixelSize: Theme.typography.secondaryText
                wrapMode: Text.Wrap
            }
        }
    }
}
