// SPDX-FileCopyrightText: 2026 Prayag Jain <prayagjain2@gmail.com>
// SPDX-License-Identifier: LGPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQml.Models

import org.kde.kirigami as Kirigami

Item {
    id: root
    anchors.fill: parent

    required property var richDocumentHandler;

    property alias listView: blockListView

    property var globalBlockContextMenu: contextMenuObj

    required property bool tocPinned



    BlockContextMenu {
        id: contextMenuObj
    }

    Shortcut {
        sequence: StandardKey.SelectAll
        onActivated: {
            if (richDocumentHandler && richDocumentHandler.treeModel) {
                richDocumentHandler.treeModel.clearFocus();
                richDocumentHandler.treeModel.selectAll();
            }
            root.forceActiveFocus();
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: richDocumentHandler.treeModel && richDocumentHandler.treeModel.hasSelection
        onActivated: {
            if (richDocumentHandler && richDocumentHandler.treeModel) {
                richDocumentHandler.treeModel.clearSelection();
            }
        }
    }

    Shortcut {
        sequence: StandardKey.Undo
        enabled: EditorActions.undoAction.enabled
        onActivated: EditorActions.undoAction.trigger()
    }

    Shortcut {
        sequence: StandardKey.Redo
        enabled: EditorActions.redoAction.enabled
        onActivated: EditorActions.redoAction.trigger()
    }

    Shortcut {
        sequence: "Delete"
        enabled: EditorActions.deleteBlockAction.enabled
        onActivated: EditorActions.deleteBlockAction.trigger()
    }

    Shortcut {
        sequence: StandardKey.Copy
        enabled: EditorActions.copyAction.enabled
        onActivated: EditorActions.copyAction.trigger()
    }

    property Item activeItem: root.Window.activeFocusItem
    
    onActiveItemChanged: {
        if (activeItem) {
            if ("cursorRectangle" in activeItem) {
                ensureVisible(activeItem, activeItem.cursorRectangle.y, activeItem.cursorRectangle.height);
            } else {
                ensureVisible(activeItem, 0, activeItem.height);
            }
        }
    }

    Connections {
        target: root.activeItem
        ignoreUnknownSignals: true
        function onCursorRectangleChanged() {
            if (root.activeItem && "cursorRectangle" in root.activeItem) {
                ensureVisible(root.activeItem, root.activeItem.cursorRectangle.y, root.activeItem.cursorRectangle.height);
            }
        }
    }

    function ensureVisible(item, itemY, itemHeight) {
        if (!item || !blockListView.contentItem) return;
        
        let ancestorNode = item;
        let isInsideListView = false;
        while (ancestorNode) {
            if (ancestorNode === blockListView.contentItem) {
                isInsideListView = true;
                break;
            }
            ancestorNode = ancestorNode.parent;
        }
        
        if (!isInsideListView) return;
        
        let mappedPosition = item.mapToItem(blockListView.contentItem, 0, itemY);
        let itemTop = mappedPosition.y;
        let itemBottom = mappedPosition.y + itemHeight;
        
        let viewTop = blockListView.contentY;
        let viewBottom = blockListView.contentY + blockListView.height;
        
        let topPadding = Kirigami.Units.largeSpacing * 2;
        let bottomPadding = Kirigami.Units.gridUnit * 6;
        
        let minContentY = blockListView.originY;
        let maxContentY = Math.max(
            minContentY,
            blockListView.originY + blockListView.contentHeight + blockListView.bottomMargin - blockListView.height
        );

        if (itemBottom + bottomPadding > viewBottom) {
            let targetY = (itemBottom + bottomPadding) - blockListView.height;
            blockListView.contentY = Math.min(maxContentY, Math.max(minContentY, targetY));
        } else if (itemTop - topPadding < viewTop) {
            blockListView.contentY = Math.max(minContentY, itemTop - topPadding);
        }
    }

    property real selectionStartContentX: 0
    property real selectionStartContentY: 0
    property real selectionCurrentContentX: 0
    property real selectionCurrentContentY: 0
    property bool isSelecting: false
    
    property int selectionStartIndex: -1
    property int selectionCurrentIndex: -1

    function getIndexAtContentY(yPos) {
        let children = blockListView.contentItem.children;
        let closestIndex = -1;
        let minDistance = Infinity;
        
        for (let i = 0; i < children.length; ++i) {
            let child = children[i];
            if (child.index !== undefined) {
                if (yPos >= child.y && yPos <= child.y + child.height) {
                    return child.index;
                }
                
                let distToTop = Math.abs(yPos - child.y);
                let distToBottom = Math.abs(yPos - (child.y + child.height));
                let dist = Math.min(distToTop, distToBottom);
                
                if (dist < minDistance) {
                    minDistance = dist;
                    closestIndex = child.index;
                }
            }
        }
        return closestIndex;
    }

    function updateSelection() {
        if (!isSelecting) return;
        
        selectionCurrentIndex = getIndexAtContentY(selectionCurrentContentY);
        
        if (selectionStartIndex !== -1 && selectionCurrentIndex !== -1) {
            let start = Math.min(selectionStartIndex, selectionCurrentIndex);
            let end = Math.max(selectionStartIndex, selectionCurrentIndex);
            
            let newSelected = [];
            for (let i = start; i <= end; ++i) {
                newSelected.push(i);
            }
            richDocumentHandler.treeModel.selectedIndices = newSelected;
        }
    }

    MouseArea {
        parent: root.Overlay.overlay
        anchors.fill: parent
        visible: richDocumentHandler.treeModel && richDocumentHandler.treeModel.hasSelection
        acceptedButtons: Qt.LeftButton
        propagateComposedEvents: true
        preventStealing: false
        onPressed: (mouse) => {
            richDocumentHandler.treeModel.clearSelection();
            mouse.accepted = false; 
        }
    }

    Timer {
        id: autoScrollTimer
        interval: 16
        repeat: true
        running: root.isSelecting
        onTriggered: {
            let localY = selectionDragHandler.centroid.position.y;
            let edgeMargin = 40;
            let scrollSpeed = 0;

            if (localY < edgeMargin) {
                scrollSpeed = (localY - edgeMargin) * 0.5;
            } else if (localY > root.height - edgeMargin) {
                scrollSpeed = (localY - (root.height - edgeMargin)) * 0.5;
            }

            if (scrollSpeed !== 0) {
                let minContentY = blockListView.originY;
                let maxContentY = Math.max(minContentY, blockListView.contentHeight - blockListView.height + blockListView.originY);
                
                let newContentY = blockListView.contentY + scrollSpeed;
                if (newContentY < minContentY) newContentY = minContentY;
                if (newContentY > maxContentY) newContentY = maxContentY;
                
                if (newContentY !== blockListView.contentY) {
                    blockListView.contentY = newContentY;
                    root.selectionCurrentContentY = localY + blockListView.contentY;
                    root.updateSelection();
                }
            }
        }
    }

    DragHandler {
        id: selectionDragHandler
        target: null
        onActiveChanged: {
            if (active) {
                if (richDocumentHandler && richDocumentHandler.treeModel) {
                    richDocumentHandler.treeModel.clearFocus();
                }
                root.forceActiveFocus();

                root.isSelecting = true;
                root.selectionStartContentX = centroid.position.x - blockListView.x + blockListView.contentX;
                root.selectionStartContentY = centroid.position.y - blockListView.y + blockListView.contentY;
                root.selectionCurrentContentX = centroid.position.x - blockListView.x + blockListView.contentX;
                root.selectionCurrentContentY = centroid.position.y - blockListView.y + blockListView.contentY;
                
                root.selectionStartIndex = root.getIndexAtContentY(root.selectionStartContentY);
                root.selectionCurrentIndex = root.selectionStartIndex;
                
                blockListView.interactive = false;
            } else {
                root.isSelecting = false;
                blockListView.interactive = true;
            }
        }
        onCentroidChanged: {
            if (active) {
                root.selectionCurrentContentX = centroid.position.x - blockListView.x + blockListView.contentX;
                root.selectionCurrentContentY = centroid.position.y - blockListView.y + blockListView.contentY;
                root.updateSelection();
            }
        }
    }

    Rectangle {
        visible: root.isSelecting
        x: Math.min(root.selectionStartContentX, root.selectionCurrentContentX) - blockListView.contentX + blockListView.x
        y: Math.min(root.selectionStartContentY, root.selectionCurrentContentY) - blockListView.contentY + blockListView.y
        width: Math.abs(root.selectionCurrentContentX - root.selectionStartContentX)
        height: Math.abs(root.selectionCurrentContentY - root.selectionStartContentY)
        color: Qt.alpha(Kirigami.Theme.highlightColor, 0.3)
        border.color: Kirigami.Theme.highlightColor
        border.width: 1
        z: 99
    }

    DelegateModel {
        id: treeDelegateModel
        model: richDocumentHandler.treeModel

        delegate: BlockChooser { }
    }

    RowLayout {
        id: blockRowLayout
        anchors.fill: parent

        ScrollView {
            id: blockScrollView
            Layout.fillHeight: true
            contentChildren: ListView {
                id: blockListView
                // Keep measured heights across delegate recycling. Use a fixed estimate
                // for unseen rows rather than the average of the current viewport.
                property var measured: new Map()
                property real heightDelta: 0
                readonly property real estimate: Kirigami.Units.gridUnit * 2
                function measure(item) {
                    if (!item || !item.block || item.height <= 0) return;
                    const old = measured.get(item.block) ?? estimate;
                    measured.set(item.block, item.height);
                    heightDelta += item.height - old;
                }
                function resetMeasurements() {
                    measured.clear();
                    heightDelta = 0;
                    for (const item of contentItem.children) measure(item);
                }
                onWidthChanged: Qt.callLater(resetMeasurements)
                onCountChanged: Qt.callLater(resetMeasurements)
                onEstimateChanged: Qt.callLater(resetMeasurements)
                Connections {
                    target: root.richDocumentHandler.treeModel
                    function onModelReset() { Qt.callLater(blockListView.resetMeasurements); }
                }
                property var selectedIndices: richDocumentHandler.treeModel ? richDocumentHandler.treeModel.selectedIndices : []
                model: treeDelegateModel
                Layout.fillWidth: true
                Layout.fillHeight: true
                synchronousDrag: true
                TapHandler {
                    onTapped: point => {
                        const last = blockListView.itemAtIndex(blockListView.count - 1);
                        if (last && point.position.y + blockListView.contentY >= last.y + last.height) {
                            root.richDocumentHandler.treeModel.focusDocumentEnd();
                        }
                    }
                }
                bottomMargin: parent.height / 2.0

                flickableDirection: Flickable.VerticalFlick
                readonly property real startSpace: Kirigami.Units.largeSpacing * 3 + verticalScrollBar.width
                readonly property real columnWidth: Math.min(blockScrollView.maxColumnWidth, blockScrollView.width - startSpace) - (blockScrollView.width - width)
                readonly property real freeSpace: width - startSpace - columnWidth
                contentWidth: columnWidth
                leftMargin: blockScrollView.mirrored
                    ? (blockScrollView.alignRight ? 0 : freeSpace / 2)
                    : startSpace + (blockScrollView.alignRight ? freeSpace : freeSpace / 2)
                rightMargin: width - columnWidth - leftMargin
                contentX: -leftMargin
            }
            Layout.fillWidth: true
            ScrollBar.vertical.policy: ScrollBar.AlwaysOff
            ScrollBar {
                id: verticalScrollBar
                orientation: Qt.Vertical
                readonly property real travel: Math.max(0, blockListView.contentHeight + blockListView.bottomMargin - blockListView.height)
                Binding on position {
                    when: !verticalScrollBar.pressed
                    value: verticalScrollBar.travel > 0 ? (1 - verticalScrollBar.size) * Math.max(0, Math.min(1, (blockListView.contentY - blockListView.originY) / verticalScrollBar.travel)) : 0
                    restoreMode: Binding.RestoreNone
                }
                onPositionChanged: {
                    if (pressed && size < 1) blockListView.contentY = blockListView.originY + travel * position / (1 - size);
                }
                active: pressed || hovered || blockListView.moving
                size: Math.min(1, blockListView.height / Math.max(1, blockListView.count * blockListView.estimate + blockListView.heightDelta + blockListView.bottomMargin))
                parent: blockRowLayout
                policy: ScrollBar.AlwaysOn
                Layout.alignment: Qt.AlignRight
                Layout.fillHeight: true
            }
            readonly property real maxColumnWidth: Config.fullWidth ? Infinity : Kirigami.Units.gridUnit * Config.textWidth
            readonly property bool alignRight: root.tocPinned
                && (parent.width - maxColumnWidth - Kirigami.Units.largeSpacing * 4) * 0.5 <= Kirigami.Units.gridUnit * 14.5
            Layout.rightMargin: alignRight ? Kirigami.Units.gridUnit * 14.5 : Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.largeSpacing
            Layout.bottomMargin: Kirigami.Units.largeSpacing

        }
    }

    Connections {
        target: root.richDocumentHandler
        function onRequestScrollToBlock(topLevelBlockIndex) {
            if (topLevelBlockIndex >= 0 && topLevelBlockIndex < blockListView.count) {
                blockListView.positionViewAtIndex(topLevelBlockIndex, ListView.Center);
                blockListView.currentIndex = topLevelBlockIndex;
            }
        }
    }
}
