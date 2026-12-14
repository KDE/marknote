// SPDX-FileCopyrightText: 2026 Prayag Jain <prayagjain2@gmail.com>
// SPDX-License-Identifier: LGPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Window

import org.kde.kirigami as Kirigami
import org.kde.marknote

Item {
    id: root

    implicitHeight: editing ? textEdit.implicitHeight : textView.implicitHeight
    implicitWidth: editing ? textEdit.implicitWidth : textView.implicitWidth

    required property var block
    required property var html
    required property var md
    required property var blockType
    required property var delegateModel
    required property var index

    onMdChanged: {
        if (textEdit) {
            if (rawText() !== root.md) {
                textEdit.text = root.md;
            }
            textEdit.lastSavedText = root.md;
        }
    }

    readonly property var model: delegateModel.model
    readonly property var modelIndex: delegateModel.modelIndex(index)

    property var color: Kirigami.Theme.textColor
    property int padding: 0
    property int fontBold: Kirigami.Theme.defaultFont.bold
    property int fontSize: Config.editorFont.pointSize
    property string fontFamily: Config.editorFont.family

    property bool editing: false
    property int wrapMode: TextEdit.Wrap

    onEditingChanged: {
        if (editing) {
            highlighter.rehighlight();
        }
    }

    function rawText(): string {
        return CommandManager.getRawText(textEdit.textDocument);
    }

    TextEdit {
        id: textView

        anchors.fill: parent
        text: root.html
        textFormat: Text.RichText
        color: root.color
        wrapMode: root.wrapMode
        visible: !root.editing
        readOnly: true
        selectByMouse: false
        padding: root.padding
        font.pointSize: root.fontSize
        font.bold: root.fontBold
        font.family: root.fontFamily

    }

    MouseArea {
        anchors.fill: textView
        enabled: !root.editing
        hoverEnabled: true
        cursorShape: hoveringLink ? Qt.PointingHandCursor : Qt.IBeamCursor

        property bool hoveringLink: false

        onPositionChanged: (mouse) => {
            let link = textView.linkAt(mouse.x, mouse.y);
            hoveringLink = (link.length > 0) && (mouse.modifiers & Qt.ControlModifier);
        }

        onExited: {
            hoveringLink = false;
        }

        onClicked: (mouse) => {
            let link = textView.linkAt(mouse.x, mouse.y);
            if (link.length > 0 && (mouse.modifiers & Qt.ControlModifier)) {
                CommandManager.handleLink(link);
                return;
            }

            let clickIndex = textView.positionAt(mouse.x, mouse.y);
            const cursorPosition = CommandManager.getCursorInMdString(textView.getText(0, textView.text.length), root.md, clickIndex);

            model.requestFocus(root.block, cursorPosition);
        }
    }

    TextArea {
        id: textEdit

        text: root.md
        anchors.fill: parent
        visible: root.editing
        wrapMode: root.wrapMode
        background: null
        padding: root.padding
        font.pointSize: root.fontSize
        font.bold: Boolean(root.fontBold)
        font.weight: root.fontBold ? Font.Bold : Font.Normal
        font.family: root.fontFamily
        color: root.color
        selectionColor: if (NavigationController.notebookColor) {
                            Kirigami.ColorUtils.tintWithAlpha(NavigationController.notebookColor, Kirigami.Theme.backgroundColor, 0.4)
                        } else {
                            Kirigami.Theme.highlightColor
                        }


        MDHighlighter {
            id: highlighter
            document: textEdit.textDocument
            fixedFontFamily: Kirigami.Theme.fixedWidthFont.family
            baseFontSize: root.fontSize
            active: root.editing
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            cursorShape: Qt.IBeamCursor
            onClicked: (mouse) => {
                let p = root;
                while (p) {
                    if (p.openContextMenu) {
                        p.openContextMenu(textEdit, mouse.x, mouse.y);
                        break;
                    }
                    p = p.parent;
                }
            }
        }

        placeholderText: {
            if (!root.block) {
                return "";
            }

            let currentType = root.block.data.type;
            let parentType = root.block.parent ? root.block.parent.data.type : -1;

            if (currentType === MDOptions.ElementType.Heading) {
                return "Heading";
            } else if (parentType === MDOptions.ElementType.ListItem) {
                return "List item";
            } else if (parentType === MDOptions.ElementType.Blockquote) {
                return "Quote";
            } else {
                return "Start typing or press '/' for commands";
            }
        }

        property string lastSavedText: root.md
        property int lastSavedCursorPos: 0
        property bool lastSavedTextParsed: true

        Timer {
            id: editTimer
            interval: 500
            repeat: false
            onTriggered: {
                if (textEdit.lastSavedText !== rawText()) {
                    CommandManager.editText(root.block, textEdit.lastSavedText, rawText(), textEdit.lastSavedCursorPos, textEdit.cursorPosition);
                    textEdit.lastSavedText = rawText();
                    textEdit.lastSavedCursorPos = textEdit.cursorPosition;
                    textEdit.lastSavedTextParsed = false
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
            if (root.editing && rawText() !== textEdit.lastSavedText) {
                editTimer.restart();
            }
        }

        Keys.onShortcutOverride: (event) => {
            if (event.key === Qt.Key_Escape) {
                event.accepted = true;
            }
        }

        Keys.onReturnPressed: event => {
            if (EditorActions.handleKeyEvent(event)) {
                return;
            }

            if (event.modifiers & Qt.ShiftModifier) {
                event.accepted = false;
                return;
            }

            flushTimer();
            const cursorPos = textEdit.cursorPosition;

            if (root.block.parent.data.type === MDOptions.ElementType.ListItem) {
                if (rawText() === "") {
                    if (!CommandManager.deIndentListItem(root.block, cursorPos)) {
                        CommandManager.convertToParagraph(root.block, cursorPos);
                    }
                } else {
                    textEdit.lastSavedTextParsed = true;
                    CommandManager.splitListItem(root.block, rawText(), cursorPos);
                }
            } else if (root.block.parent.data.type === MDOptions.ElementType.Blockquote) {
                if (rawText() !== "" || !CommandManager.moveOutsideBlockquote(root.block, cursorPos)) {
                    textEdit.lastSavedTextParsed = true;
                    CommandManager.splitBlock(root.block, rawText(), cursorPos);
                }
            } else {
                textEdit.lastSavedTextParsed = true;
                CommandManager.splitBlock(root.block, rawText(), textEdit.cursorPosition);
            }

            root.editing = false;
            event.accepted = true
        }

        Keys.onPressed: (event) => {
            if (EditorActions.handleKeyEvent(event)) {
                return;
            }

            if (event.key === Qt.Key_Escape) {
                model.clearFocus();
                model.clearSelection();
                textEdit.focus = false;
                event.accepted = true;
                return;
            }

            if (event.matches(StandardKey.SelectAll)) {
                if (rawText().length === 0 || textEdit.selectedText.length === rawText().length) {
                    model.clearFocus();
                    model.selectAll();
                    textEdit.focus = false;
                    event.accepted = true;
                    return;
                }
            }

            if (event.key === Qt.Key_Space) {
                if (CommandManager.autoTransform(root.block, rawText(), textEdit.cursorPosition, index)) {
                    textEdit.text = root.md;
                    event.accepted = true;
                    flushTimer();
                    return;
                }
            }

            if (event.key === Qt.Key_Z && (event.modifiers & Qt.ControlModifier)) {
                flushTimer();
                textEdit.lastSavedTextParsed = true;
                if (event.modifiers & Qt.ShiftModifier) {
                    CommandManager.redo();
                } else {
                    CommandManager.undo();
                }
                event.accepted = true;
            }

            if (event.key === Qt.Key_Backspace && textEdit.cursorPosition === 0) {
                flushTimer();
                if (CommandManager.convertToParagraph(root.block, 0)) {
                    event.accepted = true;
                    return;
                }

                CommandManager.mergeWithPreviousBlock(root.block, rawText());
            }

            if (event.key === Qt.Key_Backtab) {
                if (root.block.parent.data.type === MDOptions.ElementType.ListItem) {
                    flushTimer();
                    CommandManager.deIndentListItem(root.block, textEdit.cursorPosition)
                    event.accepted = true
                }
            }

            if (event.key === Qt.Key_Tab) {
                if (root.block.parent.data.type === MDOptions.ElementType.ListItem) {
                    flushTimer();
                    CommandManager.indentListItem(root.block, textEdit.cursorPosition)
                    event.accepted = true
                }
            }

            if (event.modifiers === Qt.NoModifier && !textEdit.selectedText) {
                if (event.key === Qt.Key_Delete && textEdit.cursorPosition === textEdit.length) {
                    flushTimer();
                    event.accepted = CommandManager.joinNextParagraph(root.block, rawText());
                    return;
                }

                if (event.key === Qt.Key_Left && textEdit.cursorPosition === 0) {
                    CommandManager.moveToPreviousBlockEnd(root.block);
                    flushTimer();
                    event.accepted = true;
                    return;
                }

                if (event.key === Qt.Key_Right && textEdit.cursorPosition === rawText().length) {
                    CommandManager.moveToNextBlock(root.block, rawText(), 0);
                    flushTimer();
                    event.accepted = true;
                    return;
                }
            }

            if (event.key === Qt.Key_Up && event.modifiers === Qt.NoModifier) {
                if (textEdit.cursorRectangle.y <= textEdit.positionToRectangle(0).y) {
                    EditorActions.moveUpCursorX = textEdit.cursorRectangle.x;
                    CommandManager.moveToPreviousBlock(root.block, rawText(), textEdit.cursorPosition);
                    EditorActions.moveUpCursorX = -1;
                    flushTimer();
                    event.accepted = true;
                }
            }

            if (event.key === Qt.Key_Down && event.modifiers === Qt.NoModifier) {
                if (textEdit.cursorRectangle.y >= textEdit.positionToRectangle(textEdit.length).y) {
                    CommandManager.moveToNextBlock(root.block, rawText(), textEdit.cursorPosition);
                    flushTimer();
                    event.accepted = true;
                }
            }
        }

        onActiveFocusChanged: {
            if (!activeFocus) {
                if (model.focusedBlock() === root.block) {
                    let activeItem = textEdit.Window.activeFocusItem;
                    let isFallback = !activeItem;
                    let p = root.parent;
                    while (p && !isFallback) {
                        if (activeItem === p) isFallback = true;
                        p = p.parent;
                    }

                    if (!isFallback) {
                        model.setFocusedBlock(null, -1);
                    } else {
                        // Focus lost due to some unknown reason
                        // We need to bring it back
                        Qt.callLater(() => {
                            model.requestFocus(root.block, model.focusedBlockCursorPos());
                        })
                        return;
                    }
                }

                root.editing = false;
                
                flushTimer();
                
                if (!lastSavedTextParsed) {
                    CommandManager.parseBlock(root.block, rawText());
                    lastSavedTextParsed = true;
                }
            } else {
                textEdit.lastSavedCursorPos = textEdit.cursorPosition;
                model.setFocusedBlock(root.block, textEdit.cursorPosition);
            }
        }
    }

    Connections {
        target: model

        function onFocusRequested(requestedBlock, cursorPosition) {
            if (requestedBlock === root.block) {
                root.editing = true;

                if (cursorPosition >= 0) {
                    textEdit.cursorPosition = cursorPosition;
                }

                // Coming up from the block below, so land on the last wrapped line
                if (!textEdit.activeFocus && EditorActions.moveUpCursorX >= 0) {
                    const lastLine = textEdit.positionToRectangle(textEdit.length);
                    textEdit.cursorPosition = textEdit.positionAt(EditorActions.moveUpCursorX, lastLine.y + lastLine.height / 2);
                }

                textEdit.forceActiveFocus();
            }
        }
    }

    Component.onCompleted: {
        Qt.callLater(() => {
            if (root && root.block === model.focusedBlock()) {
                root.editing = true;

                textEdit.cursorPosition = model.focusedBlockCursorPos();

                textEdit.forceActiveFocus();
            }
        })
    }
}
