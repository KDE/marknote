// SPDX-FileCopyrightText: 2026 Partha Pratim Gogoi
// SPDX-License-Identifier: LGPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Window
import org.kde.kquickcontrolsaddons as KQuickControlsAddons

import org.kde.kirigami as Kirigami
import org.kde.syntaxhighlighting
import org.kde.marknote

BlockTemplate {
    id: root

    isFinalBlock: true
    topMargin: Kirigami.Units.smallSpacing
    bottomMargin: Kirigami.Units.largeSpacing

    readonly property var blockData: root.block.data
    readonly property string expr: String(blockData.expr || "")
    readonly property bool hasExpr: root.expr.trim().length > 0

    property int fontSize: Config.editorFont.pointSize
    property bool sourceVisible: false
    readonly property bool showPreview: !root.sourceVisible && root.hasExpr

    Component.onCompleted: {
        if (!root.hasExpr) {
            root.sourceVisible = true;
        }
    }

    property string mathId: {
        const _font = Config.editorFont;
        const colorStr = String(Kirigami.Theme.textColor);
        return root.showPreview ? MathHelper.mathId(root.expr, colorStr, root.fontSize) : "";
    }

    blockComponent: Item {
        width: parent ? parent.width : 0
        implicitWidth: parent ? parent.width : 0
        implicitHeight: root.showPreview
                        ? Math.max(previewContainer.implicitHeight, buttonRow.implicitHeight + buttonRow.anchors.topMargin * 2)
                        : editorContainer.implicitHeight

        Item {
            id: previewContainer
            visible: root.showPreview
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
            implicitHeight: Math.max(Kirigami.Units.gridUnit * 4, previewColumn.implicitHeight + (Config.renderedItemBackground ? Kirigami.Units.largeSpacing * 2 : 0 ))

            Rectangle {
                visible: Config.renderedItemBackground

                anchors.fill: parent
                color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
                radius: Kirigami.Units.smallSpacing
            }

            ColumnLayout {
                id: previewColumn
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: Kirigami.Units.largeSpacing
                    rightMargin: Kirigami.Units.largeSpacing
                }
                spacing: Kirigami.Units.smallSpacing

                Image {
                    id: mathImage
                    Layout.alignment: Qt.AlignHCenter
                    Layout.maximumWidth: Math.max(1, previewContainer.width - Kirigami.Units.largeSpacing * 2)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    source: root.showPreview && root.mathId.length > 0 ? ("image://math/" + root.mathId) : ""
                }

                Kirigami.InlineMessage {
                    Layout.fillWidth: true
                    type: Kirigami.MessageType.Error
                    visible: mathImage.status === Image.Error
                    text: i18n("LaTeX rendering failed. Check equation syntax.")
                }
            }

            BusyIndicator {
                anchors.centerIn: parent
                running: mathImage.status === Image.Loading
                visible: running
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.sourceVisible = true;
                    if (root.cppModel) {
                        root.cppModel.requestFocus(root.block, mathText.text.length);
                    }
                    mathText.forceActiveFocus();
                }
            }
        }

        Item {
            id: editorContainer
            visible: !root.showPreview
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
            implicitHeight: mathText.implicitHeight

            TextArea {
                id: mathText
                enabled: !root.showPreview
                text: root.expr
                placeholderText: i18n("Enter LaTeX equation…")
                font.family: Kirigami.Theme.fixedWidthFont.family
                font.pointSize: root.fontSize
                color: Kirigami.Theme.textColor
                padding: Kirigami.Units.largeSpacing
                wrapMode: TextEdit.Wrap

                width: parent.width
                implicitHeight: Math.max(buttonRow.implicitHeight + buttonRow.anchors.topMargin * 2, contentHeight + topPadding + bottomPadding)

                background: Rectangle {
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.1)
                    radius: Kirigami.Units.smallSpacing
                }

                selectionColor: if (NavigationController.notebookColor) {
                                    Kirigami.ColorUtils.tintWithAlpha(NavigationController.notebookColor, Kirigami.Theme.backgroundColor, 0.4)
                                } else {
                                    Kirigami.Theme.highlightColor
                                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton
                    cursorShape: Qt.IBeamCursor
                    onClicked: (mouse) => {
                        root.openContextMenu(mathText, mouse.x, mouse.y);
                    }
                }

                property string lastSavedExpr: root.expr
                property int lastSavedCursorPos: 0
                property bool isProgrammaticUpdate: false

                Timer {
                    id: editTimer
                    interval: 400
                    repeat: false
                    onTriggered: {
                        if (mathText.lastSavedExpr !== mathText.text) {
                            CommandManager.editMath(root.block, mathText.lastSavedExpr, mathText.text, mathText.lastSavedCursorPos, mathText.cursorPosition);
                            mathText.lastSavedExpr = mathText.text;
                            mathText.lastSavedCursorPos = mathText.cursorPosition;
                        }
                    }
                }

                function flushTimer() {
                    if (editTimer.running) {
                        editTimer.stop();
                        editTimer.triggered();
                    }
                }

                onTextChanged: {
                    if (isProgrammaticUpdate) {
                        return;
                    }
                    if (mathText.activeFocus && mathText.text !== mathText.lastSavedExpr) {
                        editTimer.restart();
                    }
                }

                Keys.onReturnPressed: (event) => {
                    if (EditorActions.handleKeyEvent(event)) {
                        return;
                    }
                    if (event.modifiers & Qt.ShiftModifier) {
                        flushTimer();
                        if (mathText.text.trim().length > 0) {
                            root.sourceVisible = false;
                        }
                        CommandManager.moveToNextBlock(root.block, mathText.text, 0, true);
                        event.accepted = true;
                    } else {
                        flushTimer();
                        event.accepted = false;
                    }
                }

                Keys.onShortcutOverride: (event) => {
                    if (event.key === Qt.Key_Escape) {
                        event.accepted = true;
                    }
                }

                Keys.onPressed: (event) => {
                    if (EditorActions.handleKeyEvent(event)) {
                        return;
                    }

                    if (event.key === Qt.Key_Escape) {
                        flushTimer();
                        if (mathText.text.trim().length > 0) {
                            root.sourceVisible = false;
                        }
                        if (root.cppModel) {
                            root.cppModel.clearFocus();
                            root.cppModel.clearSelection();
                        }
                        mathText.focus = false;
                        event.accepted = true;
                        return;
                    }

                    if (event.matches(StandardKey.SelectAll)) {
                        if (mathText.text.length === 0 || mathText.selectedText.length === mathText.text.length) {
                            if (root.cppModel) {
                                root.cppModel.clearFocus();
                                root.cppModel.selectAll();
                            }
                            mathText.focus = false;
                            event.accepted = true;
                            return;
                        }
                    }

                    if (event.key === Qt.Key_Z && (event.modifiers & Qt.ControlModifier)) {
                        flushTimer();
                        if (event.modifiers & Qt.ShiftModifier) {
                            CommandManager.redo();
                        } else {
                            CommandManager.undo();
                        }
                        event.accepted = true;
                    }

                    if (event.key === Qt.Key_Up) {
                        let textBeforeCursor = mathText.text.substring(0, mathText.cursorPosition);
                        if (textBeforeCursor.indexOf('\n') === -1) {
                            flushTimer();
                            CommandManager.moveToPreviousBlock(root.block, mathText.text, mathText.cursorPosition);
                            event.accepted = true;
                        }
                    }

                    if (event.key === Qt.Key_Down) {
                        let textAfterCursor = mathText.text.substring(mathText.cursorPosition);
                        if (textAfterCursor.indexOf('\n') === -1) {
                            flushTimer();
                            CommandManager.moveToNextBlock(root.block, mathText.text, mathText.cursorPosition);
                            event.accepted = true;
                        }
                    }
                }

                onActiveFocusChanged: {
                    if (!activeFocus) {
                        flushTimer();
                        if (root.cppModel && root.cppModel.focusedBlock() === root.block) {
                            root.cppModel.setFocusedBlock(null, -1);
                        }
                        if (mathText.text.trim().length > 0) {
                            Qt.callLater(() => {
                                if (!root) {
                                    return;
                                }
                                if (!mathText.activeFocus) {
                                    root.sourceVisible = false;
                                }
                            });
                        }
                    } else {
                        mathText.lastSavedCursorPos = mathText.cursorPosition;
                        if (root.cppModel) {
                            root.cppModel.setFocusedBlock(root.block, mathText.cursorPosition);
                        }
                    }
                }

                Connections {
                    target: root.cppModel

                    function onFocusRequested(requestedBlock, cursorPosition) {
                        if (requestedBlock === root.block) {
                            if (root.showPreview) {
                                root.sourceVisible = true;
                            }
                            if (cursorPosition >= 0) {
                                mathText.cursorPosition = Math.min(cursorPosition, mathText.text.length);
                            }
                            mathText.forceActiveFocus();
                        } else if (root.hasExpr) {
                            mathText.flushTimer();
                            root.sourceVisible = false;
                        }
                    }
                }

                Connections {
                    target: root

                    function onExprChanged() {
                        mathText.lastSavedExpr = root.expr;
                        if (mathText.text !== root.expr) {
                            mathText.isProgrammaticUpdate = true;
                            mathText.text = root.expr;
                            mathText.isProgrammaticUpdate = false;
                        }
                    }
                }

                Component.onCompleted: {
                    Qt.callLater(() => {
                        if (!root) {
                            return;
                        }
                        if (root.cppModel && root.block === root.cppModel.focusedBlock()) {
                            mathText.cursorPosition = Math.min(root.cppModel.focusedBlockCursorPos(), mathText.text.length);
                            mathText.forceActiveFocus();
                        }
                    });
                }
            }

            Loader {
                active: Repository.definitionForName("LaTeX").isValid ?? (Repository.definitionForName("LaTeX").section.length > 0)
                sourceComponent: SyntaxHighlighter {
                    textEdit: mathText
                    definition: "LaTeX"
                }
            }
        }

        RowLayout {
            id: buttonRow

            visible: root.sourceVisible

            anchors {
                right: parent.right
                top: parent.top
                rightMargin: Kirigami.Units.mediumSpacing
                topMargin: Kirigami.Units.mediumSpacing
            }

            KQuickControlsAddons.Clipboard { id: clipboard }

            Button {
                icon.source: "edit-copy-symbolic"
                onClicked: {
                    clipboard.content = mathText.text;
                    showPassiveNotification(i18n("Copied to clipboard!"));
                }
            }
        }
    }
}
