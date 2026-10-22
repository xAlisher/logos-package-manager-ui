import QtQuick
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls
import Logos.Icons


// Table header: title "Packages" + install-state tabs on the left,
// reload icon / Manage Repositories / "Run Actions (N)" on the right.
//
// The bulk button is now ONE: Install + Uninstall got merged into a
// single user-chosen-per-row plan that fires from "Run Actions". The
// previous two-button arrangement enabled both buttons whenever a mixed
// selection (some installed + some not) was active, and each silently
// acted on its own subset — the original source of the "what's this
// going to do?" confusion. Uninstall is now per-row only (kebab ⋮).
GridLayout {
    id: root

    property bool isInstalling: false
    property bool isLoading: false
    // Number of selected rows that resolve to a runnable RowAction
    // (anything other than NoOp / NotAvailable). Drives the
    // "Run Actions (N)" button label and enabled state. Bound via
    // BackendStore from PackageManagerBackend::refreshActionSummary().
    property int runnableActionCount: 0
    // { install, upgrade, downgrade, reinstall, retry } — non-zero
    // counts only. Forwarded to the confirm-summary popup so the user
    // sees exactly what's about to run before "Run Actions" fires.
    property var actionSummary: ({})

    // Install-state tab: 0 = All, 1 = Installed, 2 = Not Installed. "All" is
    // all install states — availability is the separate filter below, so it
    // stays accurate.
    property int stateIndex: 0
    readonly property alias stateTabs: tabs

    // Availability filter. False (the default) lists only what this host can
    // install; the filter menu is where the rest can be asked for.
    property bool showUnavailable: false
    signal showUnavailableRequested(bool show)

    // ─── Responsive (docs/RESPONSIVE.md) ───
    // "compact" | "medium" | "expanded", from the page's own width. Below
    // expanded there is no categories sidebar: Category and Type become two
    // dropdowns here, and the three labelled buttons fold into a ⋯ menu
    // whose items keep their labels (nothing reduced to an unlabelled icon).
    property string windowClass: "expanded"
    readonly property bool expanded: windowClass === "expanded"
    readonly property bool compact: windowClass === "compact"
    property int minTouch: 44
    // Compact or touch density: every target here is minTouch high.
    property bool touch: false
    readonly property int controlHeight: touch ? minTouch : 40

    property list<string> categories: []
    property int categoryIndex: 0
    property list<string> types: []
    property int typeIndex: -1
    signal categorySelected(int index)
    signal typeSelected(int index)

    signal reloadClicked()
    // Click on "Install Local Package". The parent QML owns the file picker —
    // this signal only says the user asked for one.
    signal installLocalClicked()
    // Click on the new bulk button. The parent QML is responsible for
    // opening the confirm-summary popup (driven by `actionSummary`) and
    // calling `BackendStore.runSelectedActions()` on confirm; this
    // signal does NOT execute anything directly.
    signal runActionsClicked()
    signal stateRequested(int state)
    // Requests navigation to basecamp Settings → Repositories.
    signal repositoriesClicked()

    columnSpacing: Theme.spacing.large
    rowSpacing: Theme.spacing.medium
    columns: root.expanded
             && (leftHalf.implicitWidth + rightHalf.implicitWidth + columnSpacing) <= width
             ? 2 : 1

    // ─── Left half: title + install-state tabs ───
    RowLayout {
        id: leftHalf
        Layout.fillWidth: true
        spacing: Theme.spacing.large

        LogosText {
            visible: !root.compact
            text: qsTr("Packages")
            font.pixelSize: Theme.typography.panelTitleText
            font.weight: Theme.typography.weightMedium
            color: Theme.palette.text
        }

        LogosTabBar {
            id: tabs
            objectName: "pmui.stateTabs"
            spacing: root.compact ? Theme.spacing.medium : Theme.spacing.large

            currentIndex: root.stateIndex
            onCurrentIndexChanged: {
                if (currentIndex !== root.stateIndex)
                    root.stateRequested(currentIndex)
            }

            // Touch: the tabs are 44 tall (the DS only does that at density
            // "touch"; a compact window at comfortable density needs it too).
            LogosTabButton {
                objectName: "pmui.tab.all"
                text: qsTr("All"); iconSource: LogosIcons.pages
                Binding on implicitHeight { when: root.touch; value: root.minTouch }
            }
            LogosTabButton {
                objectName: "pmui.tab.installed"
                text: qsTr("Installed")
                Binding on implicitHeight { when: root.touch; value: root.minTouch }
            }
            LogosTabButton {
                objectName: "pmui.tab.notInstalled"
                text: qsTr("Not Installed")
                Binding on implicitHeight { when: root.touch; value: root.minTouch }
            }
        }

        Item { Layout.fillWidth: true }
    }

    // ─── Right half: release picker + bulk actions ───
    RowLayout {
        id: rightHalf
        Layout.fillWidth: true
        spacing: root.compact ? Theme.spacing.small : Theme.spacing.medium

        Item { visible: root.expanded; Layout.fillWidth: root.columns === 2 }

        // Below expanded: the sidebar's two filters, as dropdowns.
        LogosComboBox {
            id: categoryCombo
            objectName: "pmui.categoryCombo"
            visible: !root.expanded
            Layout.fillWidth: true
            Layout.maximumWidth: root.compact ? -1 : 220
            Layout.preferredHeight: root.controlHeight
            model: root.categories
            currentIndex: root.categoryIndex
            // Two dropdowns both reading "All" don't say which is which.
            displayText: currentIndex <= 0 ? qsTr("All categories") : currentText
            Accessible.name: qsTr("Category")
            onActivated: function(i) { root.categorySelected(i) }
        }

        LogosComboBox {
            id: typeCombo
            objectName: "pmui.typeCombo"
            visible: !root.expanded && root.types.length > 0
            Layout.fillWidth: true
            Layout.maximumWidth: root.compact ? -1 : 180
            Layout.preferredHeight: root.controlHeight
            model: root.types
            currentIndex: root.typeIndex
            displayText: currentIndex <= 0 ? qsTr("All types") : currentText
            Accessible.name: qsTr("Type")
            onActivated: function(i) { root.typeSelected(i) }
        }

        Item { visible: root.windowClass === "medium"; Layout.fillWidth: true }

        // Expanded only; below that "Show unavailable" is a checkable item in
        // the ⋯ menu, which leaves the two dropdowns room for their labels.
        LogosIconButton {
            id: filterButton
            objectName: "pmui.filterButton"
            visible: root.expanded
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: root.controlHeight
            Layout.preferredHeight: root.controlHeight
            size: root.controlHeight
            iconSize: 16
            iconSource: Qt.resolvedUrl("../images/filter.svg")
            iconColor: root.showUnavailable
                       ? Theme.palette.primary
                       : Theme.palette.text
            onClicked: filterMenu.popupUnder(filterButton)
            // Narrowed out of expanded with the menu open: don't leave it
            // floating where the (now hidden) button used to be.
            onVisibleChanged: if (!visible) filterMenu.close()

            background: Rectangle {
                radius: Theme.spacing.radiusLarge
                color: (root.showUnavailable || filterButton.hovered
                        || filterButton.pressed || filterButton.activeFocus)
                       ? Theme.palette.backgroundMuted
                       : "transparent"
            }

            LogosToolTip {
                text: root.showUnavailable
                      ? qsTr("Filters: showing unavailable")
                      : qsTr("Filter packages")
                placement: LogosToolTip.Bottom
                visible: filterButton.hovered && !filterMenu.visible
            }
        }

        LogosMenu {
            id: filterMenu
            // Kept inside the window (a ⋯ at the right edge would otherwise
            // open its menu half off-screen on a phone).
            margins: Theme.spacing.small
            objectName: "pmui.filterMenu"

            LogosMenuItem {
                id: showUnavailableItem
                objectName: "pmui.showUnavailableItem"
                readonly property int indicatorSize: 14
                text: qsTr("Show unavailable")
                checkable: true
                checked: root.showUnavailable
                onTriggered: root.showUnavailableRequested(checked)

                indicator: LogosIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    x: Theme.spacing.medium
                    width: showUnavailableItem.indicatorSize
                    height: showUnavailableItem.indicatorSize
                    visible: showUnavailableItem.checked
                    source: LogosIcons.check
                    color: Theme.palette.text
                }

                contentItem: LogosText {
                    leftPadding: Theme.spacing.medium
                                 + showUnavailableItem.indicatorSize
                                 + Theme.spacing.small
                    rightPadding: Theme.spacing.medium
                    verticalAlignment: Text.AlignVCenter
                    text: showUnavailableItem.text
                    color: showUnavailableItem.enabled
                           ? Theme.palette.text
                           : Theme.palette.textMuted
                }
            }
        }

        LogosButton {
            id: installLocalBtn
            visible: root.expanded
            objectName: "pmui.installLocalButton"
            Layout.fillWidth: true
            Layout.minimumWidth: 120
            Layout.preferredWidth: 180
            Layout.maximumWidth: 180
            Layout.preferredHeight: root.controlHeight
            radius: Theme.spacing.radiusLarge
            text: qsTr("Install Local Package")
            leadingIcon.source: LogosIcons.install
            leadingIcon.size: 18
            enabled: !root.isInstalling && !root.isLoading
            onClicked: root.installLocalClicked()
        }

        LogosButton {
            id: reloadBtn
            visible: root.expanded
            objectName: "pmui.reloadButton"
            Layout.fillWidth: true
            Layout.minimumWidth: 80
            Layout.preferredWidth: 130
            Layout.maximumWidth: 130
            Layout.preferredHeight: root.controlHeight
            radius: Theme.spacing.radiusLarge
            text: qsTr("Reload")
            leadingIcon.source: LogosIcons.refresh
            leadingIcon.size: 18
            enabled: !root.isInstalling && !root.isLoading
            onClicked: root.reloadClicked()
        }

        // Multi-repo: open the Manage Repositories popup.
        LogosButton {
            objectName: "pmui.manageRepositoriesButton"
            visible: root.expanded
            Layout.fillWidth: true
            Layout.minimumWidth: 100
            Layout.preferredWidth: 150
            Layout.maximumWidth: 150
            Layout.preferredHeight: root.controlHeight
            radius: Theme.spacing.radiusLarge
            text: qsTr("Manage Repositories")
            enabled: !root.isInstalling
            onClicked: root.repositoriesClicked()
        }

        // Below expanded: Install Local Package / Reload / Manage Repositories,
        // labelled, behind one ⋯ (44 px on touch).
        LogosIconButton {
            id: moreButton
            objectName: "pmui.moreButton"
            visible: !root.expanded
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: root.controlHeight
            Layout.preferredHeight: root.controlHeight
            size: root.controlHeight
            iconSize: 18
            flat: true
            iconSource: LogosIcons.more
            // Tinted while unavailable packages are shown: the filter's state
            // stays visible with its button folded away.
            iconColor: root.showUnavailable ? Theme.palette.primary : Theme.palette.text
            Accessible.name: qsTr("More actions")
            onClicked: moreMenu.popupUnder(moreButton)
        }

        LogosMenu {
            id: moreMenu
            // Kept inside the window (a ⋯ at the right edge would otherwise
            // open its menu half off-screen on a phone).
            margins: Theme.spacing.small
            objectName: "pmui.moreMenu"

            LogosMenuItem {
                objectName: "pmui.moreMenu.showUnavailable"
                text: root.showUnavailable ? qsTr("Hide unavailable")
                                           : qsTr("Show unavailable")
                onTriggered: root.showUnavailableRequested(!root.showUnavailable)
            }
            LogosMenuSeparator {}
            LogosMenuItem {
                objectName: "pmui.moreMenu.installLocal"
                text: qsTr("Install Local Package…")
                enabled: !root.isInstalling && !root.isLoading
                onTriggered: root.installLocalClicked()
            }
            LogosMenuItem {
                objectName: "pmui.moreMenu.reload"
                text: qsTr("Reload")
                enabled: !root.isInstalling && !root.isLoading
                onTriggered: root.reloadClicked()
            }
            LogosMenuItem {
                objectName: "pmui.moreMenu.repositories"
                text: qsTr("Manage Repositories…")
                enabled: !root.isInstalling
                onTriggered: root.repositoriesClicked()
            }
        }

        // Single bulk-action button. Currently hidden — the bulk
        // selection / confirm-summary surface is off (see the
        // RunActionsConfirm comment block in PackageManager.qml).
        // Kept compiled so re-enabling is a one-line `visible: true`
        // away once the dep-aware per-row flow stabilises.
        LogosButton {
            visible: false
            Layout.fillWidth: true
            Layout.minimumWidth: 130
            Layout.preferredWidth: 160
            Layout.maximumWidth: 180
            Layout.preferredHeight: root.controlHeight
            radius: Theme.spacing.radiusLarge
            text: root.runnableActionCount > 0
                  ? qsTr("Run Actions (%1)").arg(root.runnableActionCount)
                  : qsTr("Run Actions")
            enabled: root.runnableActionCount > 0 && !root.isInstalling
            onClicked: root.runActionsClicked()
        }
    }
}
