import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls

import Panels

Rectangle {

    id: root


    BackendStore {
        id: store 
        function onSelectionsCleared() { packageList.clearSelections() }
    }

    color: Theme.palette.background

    // ─── Responsive layout (Logos DS docs/RESPONSIVE.md) ───
    // By the width of this view (it sits in a Basecamp tab, a torn-off
    // window, or Basecampium's phone shell), never the screen:
    //   expanded (≥ 840)  categories sidebar · full table · details beside
    //   medium (600–839)  Category / Type dropdowns in the toolbar · table of
    //                     the key columns + ⋯ · details as a sheet over it
    //   compact (< 600)   cards instead of the table · details pushed full
    //                     width under "‹ Packages" · search folded into a 🔍
    // The fallbacks keep this loading on a design system without the
    // responsive tokens (it then lays out by the same thresholds).
    readonly property string windowClass: typeof Theme.windowClass === "function"
        ? Theme.windowClass(width)
        : (width < 600 ? "compact" : width < 840 ? "medium" : "expanded")
    readonly property bool compact: windowClass === "compact"
    readonly property bool expanded: windowClass === "expanded"
    readonly property int minTouch: Theme.minTouchTarget !== undefined ? Theme.minTouchTarget : 44
    readonly property int pageMargin: typeof Theme.pageMargin === "function"
        ? Theme.pageMargin(width)
        : (compact ? Theme.spacing.large : expanded ? Theme.spacing.xxlarge : Theme.spacing.xlarge)
    // Touch rules (44 px targets) apply in compact and at touch density.
    readonly property bool touch: compact || Theme.density === "touch"

    readonly property bool detailOpen: !!store.selectedPackageDetails
                                       && !!store.selectedPackageDetails.name

    // Phone Back key / Esc do what "‹ Packages" does: close the pushed
    // details. (Esc while the compact search is open folds the search first —
    // LogosSearchToggle handles that key itself.)
    Shortcut {
        objectName: "pmui.backShortcut"
        sequences: [StandardKey.Back, "Esc"]
        context: Qt.WindowShortcut
        enabled: root.visible && root.compact && root.detailOpen
        onActivated: store.clearSelectedDetails()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: root.pageMargin
        anchors.rightMargin: root.pageMargin
        anchors.topMargin: root.compact ? Theme.spacing.medium : root.pageMargin
        anchors.bottomMargin: root.compact ? Theme.spacing.medium : root.pageMargin
        spacing: root.compact ? Theme.spacing.medium : Theme.spacing.xlarge

        // ─── Page header: Title + Subtitle + Search ───
        // Compact: one 44 px row — "Packages" + 🔍, or "‹ Packages".
        HeaderBar {
            id: headerBar
            Layout.fillWidth: true

            windowClass: root.windowClass
            detailOpen: root.detailOpen
            minTouch: root.minTouch
            searchText: store.searchText
            onSearchEdited: function(text) { store.setSearchText(text) }
            onBackRequested: store.clearSelectedDetails()
        }

        // ─── Failure notice ── the only place a refused or unanswered
        // confirmation becomes visible; without it those outcomes look exactly
        // like nothing having happened.
        LogosNotice {
            id: messageNotice
            objectName: "pmui.messageNotice"
            Layout.fillWidth: true
            severity: LogosNotice.Error
            message: store.lastMessage
            closable: true
            shown: false
            onDismissed: store.dismissMessage()
        }

        Connections {
            target: store
            function onLastMessageChanged() {
                messageNotice.shown = store.lastMessage.length > 0
            }
        }

        // ─── Body: Categories sidebar (left) | Right container (right) ───
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Theme.spacing.medium

            // Expanded only: below that, Category and Type are dropdowns in
            // the table's toolbar (they are filters, not destinations, so
            // they don't become a rail or a drawer).
            CategorySidebar {
                visible: root.expanded
                touch: root.touch
                minTouch: root.minTouch
                Layout.preferredWidth: 200
                Layout.minimumWidth: 160
                Layout.maximumWidth: 200
                Layout.fillHeight: true

                categories: store.categories
                currentIndex: store.selectedCategoryIndex
                types: store.availableTypes
                currentTypeIndex: store.selectedTypeIndex
                onCategorySelected: function(i) { store.selectCategory(i) }
                onTypeSelected: function(i) { store.selectType(i) }
            }

            // Holds the list and, below expanded, the details (a sheet over
            // the table's right side in medium, the whole area in compact).
            Item {
                id: listArea
                Layout.fillWidth: true
                Layout.fillHeight: true

                // Right container — wraps the package table's own header (bulk
                // actions + release picker), the install-state tabs, the table
                // itself, and the paginator.
                Rectangle {
                    id: listPanel
                    anchors.fill: parent
                    // Compact: the pushed details replace the list.
                    visible: !(root.compact && root.detailOpen)
                    color: Theme.palette.surfaceRaised
                    radius: Theme.spacing.radiusXlarge
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.topMargin: Theme.spacing.medium
                        anchors.bottomMargin: Theme.spacing.medium
                        spacing: Theme.spacing.medium

                        TableHeader {
                            id: tableHeader
                            Layout.fillWidth: true
                            Layout.leftMargin: Theme.spacing.medium
                            Layout.rightMargin: Theme.spacing.medium
                            Layout.minimumWidth: 0

                            windowClass: root.windowClass
                            touch: root.touch
                            minTouch: root.minTouch
                            categories: store.categories
                            categoryIndex: store.selectedCategoryIndex
                            types: store.availableTypes
                            typeIndex: store.selectedTypeIndex
                            onCategorySelected: function(i) { store.selectCategory(i) }
                            onTypeSelected: function(i) { store.selectType(i) }

                            isInstalling: store.isInstalling
                            isLoading: store.isLoading
                            // Bulk action surface (Run Actions button + the
                            // post-confirm popup) is intentionally hidden —
                            // per-row ActionPill is the single way to act.
                            // Backend still publishes runnableActionCount /
                            // actionSummary / actionPlanItems for any
                            // future re-introduction, but no QML reads them
                            // today. See the RunActionsConfirm comment block
                            // at the bottom for the rest of the rationale.
                            runnableActionCount: 0
                            actionSummary: ({})
                            stateIndex: store.installStateFilter
                            showUnavailable: store.showUnavailable
                            onShowUnavailableRequested: function(show) { store.setShowUnavailable(show) }
                            onReloadClicked: store.refreshCatalog()
                            onInstallLocalClicked: installLocalDialog.open()
                            onStateRequested: function(state) { store.setInstallStateFilter(state) }
                            onRepositoriesClicked: store.navigateToRepositories()
                        }

                        // Empty state — only when no repositories are configured
                        // AND there are no local-only installed packages to fall
                        // back on. Any local rows keep the list rendered.
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            visible: store.repositoryCount === 0
                                     && store.totalCount === 0
                                     && !store.isLoading

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: Theme.spacing.medium
                                width: Math.min(parent.width * 0.6, 420)

                                LogosText {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: qsTr("No repositories configured")
                                    font.pixelSize: Theme.typography.subtitleText
                                    font.weight: Theme.typography.weightMedium
                                    color: Theme.palette.text
                                    horizontalAlignment: Text.AlignHCenter
                                }

                                LogosText {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.fillWidth: true
                                    text: qsTr("Add a package repository to browse and install plugins and modules.")
                                    font.pixelSize: Theme.typography.primaryText
                                    color: Theme.palette.textSecondary
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.WordWrap
                                }

                                LogosButton {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.topMargin: Theme.spacing.small
                                    text: qsTr("Manage Repositories")
                                    onClicked: store.navigateToRepositories()
                                }
                            }
                        }

                        Item {
                            id: nothingForThisHost
                            objectName: "pmui.nothingForThisHostView"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            visible: store.repositoryCount > 0
                                     && store.availableHereCount === 0
                                     && !store.showUnavailable
                                     && !store.isLoading

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: Theme.spacing.medium
                                width: Math.min(parent.width * 0.6, 460)

                                LogosText {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: qsTr("Nothing available for this platform")
                                    font.pixelSize: Theme.typography.subtitleText
                                    font.weight: Theme.typography.weightMedium
                                    color: Theme.palette.text
                                    horizontalAlignment: Text.AlignHCenter
                                }

                                LogosText {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.fillWidth: true
                                    text: (store.hostVariant.length > 0
                                           && !store.hostVariant.startsWith("unknown"))
                                          ? qsTr("No configured repository publishes a build for %1.")
                                                .arg(store.hostVariant)
                                          : qsTr("No configured repository publishes a build for this platform.")
                                    font.pixelSize: Theme.typography.primaryText
                                    color: Theme.palette.textSecondary
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.WordWrap
                                }

                                // No call to action: the toolbar filter is the one
                                // way to ask for the hidden rows, and it stays on
                                // screen here — TableHeader is outside this view.
                            }
                        }

                        // Compact: rows as cards (no table on a phone).
                        PackageCards {
                            id: packageCards
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            visible: root.compact && packageList.hasRows

                            packagesModel: store.packagesModel
                            repositoryLabels: store.repositoryLabels
                            minTouch: root.minTouch
                            onDetailsRequested: function(i) { store.requestDetails(i) }
                            onUninstallRequested: function(i) { store.uninstallPackage(i) }
                            onActionRequested: function(i, action) { store.runRowAction(i, action) }
                        }

                        PackageList {
                            id: packageList
                            readonly property bool hasRows: !nothingForThisHost.visible
                                     && (store.repositoryCount > 0
                                         || store.totalCount > 0
                                         || store.isLoading)
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            visible: !root.compact && hasRows

                            windowClass: root.windowClass
                            // Expanded: the panel beside the table repeats some
                            // columns, which then step aside. The medium sheet
                            // floats over the table and changes nothing.
                            detailOpen: root.expanded && root.detailOpen
                            touch: root.touch
                            minTouch: root.minTouch

                            packagesModel: store.packagesModel
                            repositoryLabels: store.repositoryLabels
                            sortRole: store.sortRole
                            sortOrder: store.sortOrder
                            onDetailsRequested: function(i) { store.requestDetails(i) }
                            onSelectionToggled: function(i, checked) { store.toggleSelection(i, checked) }
                            // Per-row Uninstall (trash icon in the trailing cell).
                            // Reload is unsurfaced for now — the backend slot is a
                            // TODO stub; wire a UI affordance back in when the
                            // logoscore load/unload path lands.
                            onUninstallRequested: function(i) { store.uninstallPackage(i) }
                            // Per-row primary action (ActionPill click).
                            // Single (index, action) call instead of one
                            // signal per action type — store.runRowAction
                            // switches to the matching backend slot.
                            onActionRequested: function(i, action) { store.runRowAction(i, action) }
                            onVersionChanged: function(i, vi) { store.setRowVersion(i, vi) }
                            onSortRequested: function(role, order) {
                                store.setSortRole(role)
                                store.setSortOrder(order)
                            }
                        }

                        LogosPaginator {
                            id: paginator
                            Layout.leftMargin: Theme.spacing.medium
                            Layout.rightMargin: Theme.spacing.medium
                            visible: store.totalCount > 0
                            // Compact: just "‹ 1 / 3 ›". The hint, page-size chip and «/» go;
                            // the width is pinned under the full form's minimum so the paginator
                            // takes its own compact form, and its two arrows are lifted to 44
                            // below (the DS sizes them for touch only at density "touch", not in
                            // a compact window).
                            Layout.fillWidth: !root.compact
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: root.compact ? paginator._d.fullMinWidth - 1 : -1
                            showFirstLast: !root.compact
                            // The hint goes below expanded too: it is what squeezes the page-size
                            // chip off the edge at medium + touch density.
                            pageInfoText: root.expanded ? qsTr("Select a package to view details.") : ""
                            totalCount: store.totalCount
                            pageSize: store.pageSize
                            currentPage: store.currentPage
                            pageSizeOptions: root.compact ? [] : [10, 20, 50, 100]

                            Binding { target: paginator.prevButton; when: root.touch; property: "size"; value: root.minTouch }
                            Binding { target: paginator.prevButton; when: root.touch; property: "Layout.minimumWidth"; value: root.minTouch }
                            Binding { target: paginator.prevButton; when: root.touch; property: "Layout.maximumWidth"; value: root.minTouch }
                            Binding { target: paginator.nextButton; when: root.touch; property: "size"; value: root.minTouch }
                            Binding { target: paginator.nextButton; when: root.touch; property: "Layout.minimumWidth"; value: root.minTouch }
                            Binding { target: paginator.nextButton; when: root.touch; property: "Layout.maximumWidth"; value: root.minTouch }

                            onPageRequested:     function(page) { store.setCurrentPage(page) }
                            onPageSizeRequested: function(size) { store.setPageSize(size) }
                        }
                    }
                }
            }

            // Expanded: the details sit here, beside the table.
            Item {
                id: sideSlot
                visible: root.expanded && root.detailOpen
                Layout.preferredWidth: 320
                Layout.minimumWidth: 280
                Layout.maximumWidth: 380
                Layout.fillHeight: true
            }
        }
    }

    // One details panel, placed by window class: beside the table
    // (expanded), a sheet over the table's right side (medium), or pushed
    // full width in place of the list (compact).
    DetailsPanel {
        id: detailsPanel
        parent: root.expanded ? sideSlot : listArea
        x: root.windowClass === "medium" ? parent.width - width : 0
        y: 0
        width: root.windowClass === "medium" ? Math.min(340, parent.width * 0.75)
                                              : parent.width
        height: parent.height
        z: 2
        visible: root.detailOpen
        // Medium: a sheet, so it gets an edge against the table under it.
        border.width: root.windowClass === "medium" ? 1 : 0
        border.color: Theme.palette.border

        details: store.selectedPackageDetails
        showClose: !root.compact
        rowsBody: !root.expanded
        touch: root.touch
        minTouch: root.minTouch
        showActions: !root.expanded
        packagesModel: store.packagesModel
        rowIndex: store.d.selectedPackageIndex
        onCloseRequested: store.clearSelectedDetails()
        onActionRequested: function(i, action) { store.runRowAction(i, action) }
        onVersionChanged: function(i, vi) { store.setRowVersion(i, vi) }
        onUninstallRequested: function(i) { store.uninstallPackage(i) }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.colors.getColor(Theme.palette.background, 0.65)
        visible: store.isLoading
        z: 1

        MouseArea { anchors.fill: parent }

        LogosSpinner {
            anchors.centerIn: parent
            implicitWidth: 36
            implicitHeight: 36
            running: parent.visible
        }
    }

    // ── Run Actions confirm popup ────────────── (currently unwired)
    //
    // The bulk-action surface (checkbox column + "Run Actions (N)"
    // header button + this confirm popup) is disabled. Per-row
    // ActionPill is the single way to act on a package right now.
    // Backend plumbing (actionSummary, actionPlanItems,
    // runSelectedActions) is kept so the bulk path can be turned
    // back on without a re-implementation, but no QML opens this
    // popup today.
    //
    // RunActionsConfirm {
    //     id: runActionsConfirm
    //     onConfirmed: store.runSelectedActions()
    // }

    // ── Local .lgx picker ─────────────────────────────────────────
    FileDialog {
        id: installLocalDialog
        objectName: "pmui.installLocalDialog"
        title: qsTr("Select LGX Package to Install")
        modality: Qt.NonModal
        nameFilters: [qsTr("LGX Package (*.lgx)"), qsTr("All Files (*)")]
        onAccepted: store.installLocalPackage(selectedFile)
    }

    // Provider side of `packages.show` / `packages.install`. The waiter lives
    // in Panels — this is just the doorway.
    PackageRevealRequest {
        id: revealRequest
        store: store
        header: headerBar
    }

    Connections {
        target: logos
        ignoreUnknownSignals: true
        function onIntentRequested(requestId, intent, params, requesterName) {
            if (intent !== "packages.show" && intent !== "packages.install") {
                logos.respond(requestId, false, ({}), "failed")
                return
            }
            revealRequest.begin(requestId, params.name, intent)
        }
    }
}
