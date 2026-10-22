import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls
import Logos.Icons

// Page header.
//   medium / expanded: Title + Subtitle on the left, search bar on the right.
//   compact: one 44 px navigation row. On the list it is the page title with
//     the search folded into a 🔍 at its right end (tap unfolds it across the
//     row, ✕ clears and folds). With a package's details pushed it is the
//     "‹ Packages" back row instead (docs/RESPONSIVE.md §2, §4).
Item {
    id: root

    property string searchText: ""
    // "compact" | "medium" | "expanded" (Theme.windowClass of the page).
    property string windowClass: "expanded"
    readonly property bool compact: windowClass === "compact"
    // Compact: a package's details are pushed over the list.
    property bool detailOpen: false
    property int minTouch: 44

    signal searchEdited(string text)
    signal backRequested()

    // The compact search exists only in compact (a Loader), so desktop has
    // exactly one "Search packages…" bar.
    readonly property var compactSearch: compactSearchLoader.item
    readonly property bool searchExpanded: !!compactSearch && compactSearch.expanded

    function setSearchText(text) {
        searchBar.text = text
        if (compactSearch) {
            compactSearch.text = text
            if (text.length > 0) compactSearch.expanded = true
        }
    }

    // A query changed elsewhere (filters cleared, a reveal request) reaches
    // the compact field too.
    onSearchTextChanged: {
        if (compactSearch && compactSearch.text !== searchText) compactSearch.text = searchText
    }

    // Carry the query across a class change: the compact search unfolds with
    // it (onLoaded below); leaving compact hands it back to the full bar.
    onCompactChanged: {
        if (!compact && searchBar.text !== root.searchText) searchBar.text = root.searchText
    }

    implicitHeight: compact ? compactRow.implicitHeight : wideRow.implicitHeight

    // ─── medium / expanded ───
    RowLayout {
        id: wideRow
        anchors.fill: parent
        visible: !root.compact
        spacing: Theme.spacing.large

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.spacing.tiny

            LogosText {
                Layout.fillWidth: true
                text: qsTr("Package Manager")
                font.pixelSize: Theme.typography.pageTitleText
                font.weight: Theme.typography.weightBold
                color: Theme.palette.text
                elide: Text.ElideRight
            }

            LogosText {
                Layout.fillWidth: true
                text: qsTr("Manage your plugins and packages.")
                font.pixelSize: Theme.typography.primaryText
                color: Theme.palette.textSecondary
                elide: Text.ElideRight
            }
        }

        LogosSearchBar {
            id: searchBar
            objectName: "pmui.searchBar"
            Layout.preferredWidth: 605
            Layout.minimumWidth: 200
            // Never wider than half the header: in a medium window the title
            // keeps its room instead of being squeezed to an ellipsis.
            Layout.maximumWidth: Math.max(200, root.width / 2)
            text: root.searchText
            placeholderText: qsTr("Search packages…")
            shortcutHint: searchShortcut.nativeText
            onTextChanged: {
                if (!root.compact && text !== root.searchText)
                    root.searchEdited(text)
            }
        }
    }

    // ─── compact ───
    RowLayout {
        id: compactRow
        anchors.left: parent.left
        anchors.right: parent.right
        visible: root.compact
        spacing: Theme.spacing.tiny

        // "‹ Packages": the whole label is the 44 px back target.
        AbstractButton {
            id: backRow
            objectName: "pmui.back"
            visible: root.detailOpen
            Layout.fillWidth: true
            Layout.leftMargin: -Theme.spacing.small
            implicitHeight: root.minTouch
            Accessible.name: qsTr("Back to packages")
            onClicked: root.backRequested()

            background: Rectangle {
                radius: Theme.spacing.radiusLarge
                color: backRow.pressed ? Theme.palette.backgroundMuted : "transparent"
            }
            contentItem: RowLayout {
                spacing: Theme.spacing.tiny
                LogosIcon {
                    source: LogosIcons.arrowLeft
                    color: Theme.palette.text
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    Layout.leftMargin: Theme.spacing.small
                }
                LogosText {
                    Layout.fillWidth: true
                    text: qsTr("Packages")
                    font.pixelSize: Theme.typography.primaryText
                    font.weight: Theme.typography.weightMedium
                    color: Theme.palette.text
                    elide: Text.ElideRight
                }
            }
        }

        LogosText {
            visible: !root.detailOpen && !root.searchExpanded
            Layout.fillWidth: true
            Layout.preferredHeight: root.minTouch
            verticalAlignment: Text.AlignVCenter
            text: qsTr("Packages")
            font.pixelSize: Theme.typography.panelTitleText
            font.weight: Theme.typography.weightBold
            color: Theme.palette.text
            elide: Text.ElideRight
        }

        Loader {
            id: compactSearchLoader
            active: root.compact
            visible: !root.detailOpen
            Layout.fillWidth: root.searchExpanded
            Layout.preferredWidth: root.searchExpanded ? -1 : root.minTouch
            Layout.preferredHeight: root.minTouch
            sourceComponent: LogosSearchToggle {
                objectName: "pmui.searchToggle"
                placeholderText: qsTr("Search packages…")
                onTextChanged: {
                    if (root.compact && text !== root.searchText)
                        root.searchEdited(text)
                }
            }
            onLoaded: {
                if (root.searchText.length > 0) {
                    item.text = root.searchText
                    item.expanded = true
                }
            }
        }
    }

    Shortcut {
        id: searchShortcut
        sequence: "Ctrl+K"
        context: Qt.WindowShortcut
        onActivated: {
            if (root.compact && root.compactSearch) {
                root.compactSearch.open()
            } else {
                searchBar.textInput.forceActiveFocus()
                searchBar.textInput.selectAll()
            }
        }
    }
}
