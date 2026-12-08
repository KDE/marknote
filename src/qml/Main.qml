/*
 *   SPDX-License-Identifier: GPL-2.0-or-later
 *   SPDX-FileCopyrightText: 2021 Mathis Brüchert <mbb-mail@gmx.de>
 *   SPDX-FileCopyrightText: 2026 Valentyn Bondarenko <bondarenko@vivaldi.net>
 */

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.marknote
import org.kde.marknote.settings
import org.kde.kirigamiaddons.delegates as Delegates
import org.kde.kirigamiaddons.statefulapp as StatetfulApp
import org.kde.kirigamiaddons.components as Components

StatetfulApp.StatefulWindow {
    id: root

    property int minWideScreenWidth: 600
    property bool isWideScreen: width >= minWideScreenWidth && !Config.fillWindow
    property int normalColumnWidth: Kirigami.Units.gridUnit * 15
    property double maximalColumWidthPercentage: 0.45
    property int minimalColumnWidth: (minWideScreenWidth * maximalColumWidthPercentage) - (Kirigami.Units.gridUnit * 2)
    property bool columnModeDelayed: false
    property int currentWidth: normalColumnWidth
    property var currentDocument: null

    minimumWidth: Kirigami.Settings.isMobile ? Kirigami.Units.gridUnit * 10 : Kirigami.Units.gridUnit * 22
    minimumHeight: Kirigami.Settings.isMobile ? Kirigami.Units.gridUnit * 10 : Kirigami.Units.gridUnit * 20
    application: App
    windowName: 'main'
    visible: false

    color: "transparent"
    background: Rectangle {
        Kirigami.Theme.colorSet: Kirigami.Theme.View
        Kirigami.Theme.inherit: false

        color: Config.useTranslucentBackground
        ? Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g, Kirigami.Theme.backgroundColor.b, Config.backgroundOpacity)
        : Kirigami.Theme.backgroundColor
    }

    onIsWideScreenChanged: Kirigami.Settings.isMobile ? drawer.close() : (!isWideScreen ? drawer.close() : drawer.open())
    onWidthChanged: pageStack.defaultColumnWidth = Math.max(Math.min(root.width * maximalColumWidthPercentage, pageStack.defaultColumnWidth), minimalColumnWidth)
    onCurrentWidthChanged: pageStack.defaultColumnWidth = root.currentWidth

    function safePush(moduleUri: string, typeName: string, properties = {}): void {
        let component = Qt.createComponent(moduleUri, typeName);

        function tryPush() {
            if (component.status === Component.Ready) {
                // Search the stack for an existing instance of this page type
                let alreadyExists = false;
                for (let i = 0; i < root.pageStack.items.length; i++) {
                    if (root.pageStack.items[i].objectName !== null && root.pageStack.items[i].objectName === typeName) {
                        alreadyExists = true;
                        break;
                    }
                }

                // Only create and push if it's not already there
                if (!alreadyExists) {
                    let page = component.createObject(pageStack, properties);
                    if (page) {
                        root.pageStack.push(page);
                        if (!root.visible) root.visible = true;
                    }
                }
            } else if (component.status === Component.Error) {
                console.error("Failed to load " + typeName + ":", component.errorString());
            }
        }

        component.statusChanged.connect(tryPush);
        tryPush();
    }

    pageStack {
        globalToolBar {
            style: Kirigami.Settings.isMobile ? Kirigami.ApplicationHeaderStyle.Titles : Kirigami.ApplicationHeaderStyle.Auto
            showNavigationButtons: Config.fillWindow ? Kirigami.ApplicationHeaderStyle.None : Kirigami.ApplicationHeaderStyle.ShowBackButton
        }
        columnView {
            columnResizeMode: (root.isWideScreen || (!drawer.opened && drawer.position > 0)) && pageStack.depth >= 2 ?
            Kirigami.ColumnView.FixedColumns : Kirigami.ColumnView.SingleColumn
        }
    }

    MouseArea {
        id: collumnResizeArea
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        parent: root.overlay
        visible: pageStack.columnView.columnResizeMode !== Kirigami.ColumnView.SingleColumn
        x: pageStack.defaultColumnWidth - width / 2 + root.x + root.globalDrawer.width // Changed here
        width: Kirigami.Units.smallSpacing * 2
        z: root.z + 1
        cursorShape: Qt.SplitHCursor
        property int _lastX

        onPressed: mouse => {
            _lastX = mouse.x;
        }
        onPositionChanged: mouse => {
            if (_lastX == -1) {
                return;
            } else {
                const tmpWidth = Math.round(root.currentWidth - (_lastX - mouse.x));
                if (tmpWidth > minimalColumnWidth && tmpWidth < root.width * maximalColumWidthPercentage) // Changed here
                    root.currentWidth = tmpWidth;
            }
        }
    }

    Connections {
        target: typeof KRunner !== "undefined" ? KRunner : null

        function onNotebookSelected(path) {
            root.raise()
            root.requestActivate()

            NavigationController.notebookPath = path
            pageStack.clear()
            safePush("org.kde.marknote", "NotesPage");
            safePush("org.kde.marknote", NavigationController.sourceMode ? "RawEditPage" : "RichEditPage");
            bottomDrawer.close()
        }
    }

    Kirigami.Action {
        fromQAction: App.action('open_about_page')
    }

    Loader {
        id: globalMenuLoader
        active: !Kirigami.Settings.isMobile
        sourceComponent: GlobalMenuBar {}
    }

    Connections {
        target: App

        function onNewNotebook(): void {
            const component = Qt.createComponent("org.kde.marknote", "NotebookMetadataDialog");
            const dialog = component.createObject(root, {
                mode: NotebookMetadataDialog.Mode.Add,
                model: noteBooksModel,
            });
            dialog.open();
        }

        function onNewNote(): void {
            if (NavigationController.notebookPath.length === 0) {
                root.showPassiveNotification(
                    i18nc("@info:status", "Unable to create a new note, you need to create a notebook first."),
                                             "long",
                                             i18nc("@action:button", "Create Notebook"),
                                             () => { newNotebookAction.trigger(); });
                return;
            }
        }

        function onPreferences(): void {
            settingsView.open();
        }

        function onImportFromMaildir(): void {
            const component = Qt.createComponent("org.kde.marknote", "ImportMaildirDialog");
            if (component.status !== Component.Ready) {
                console.error(component.errorString());
                return;
            }
            const dialog = component.createObject(root, {
                mode: ImportMaildirDialog.Mode.Maildir,
                model: noteBooksModel,
            });
            dialog.open();
        }

        function onImportFromKNotes(): void {
            const component = Qt.createComponent("org.kde.marknote", "ImportMaildirDialog");
            if (component.status !== Component.Ready) {
                console.error(component.errorString());
                return;
            }
            const dialog = component.createObject(root, {
                mode: ImportMaildirDialog.Mode.KNotes,
                model: noteBooksModel,
            });
            dialog.open();
        }

        function onOpenKCommandBarAction(): void {
            try {
                if (App.actionsModel) {
                    App.actionsModel.filterString = "";
                }
            } catch (e) {
            }
        }
    }

    CommandBarHelper {
        id: commandBarHelper
        application: App
        storagePath: Config.storage

        onNavigateToNote: (notebookPath, notePath) => {
            root.raise();
            root.requestActivate();
            NavigationController.notebookPath = notebookPath;
            NavigationController.notePath = notePath;
        }
    }

    MarkNoteSettings {
        id: settingsView
        window: root
        application: App
    }

    Component.onCompleted: {
        Config.fillWindow = false;
        if (typeof KRunner !== "undefined") {
            KRunner.model = noteBooksModel;
        }

        Kirigami.Settings.isMobile ? drawer.close() : (!isWideScreen ? drawer.close() : drawer.open());
        NavigationController.mobileMode = Kirigami.Settings.isMobile;
        if (noteBooksModel.rowCount() !== 0) {
            NavigationController.notebookPath = noteBooksModel.data(noteBooksModel.index(0, 0), NoteBooksModel.Path);
        } else {
            safePush("org.kde.marknote", "WelcomePage");
        }
    }

    function openBottomDrawer(): void {
        bottomDrawer.open()
    }

    Connections {
        target: Kirigami.Settings
        function onIsMobileChanged(): void {
            NavigationController.mobileMode = Kirigami.Settings.isMobile;
        }
    }

    Connections {
        target: NavigationController

        function onNotebookPathChanged(): void {
            if (NavigationController.notePath.length === 0) {
                while (root.pageStack.depth > 1) {
                    let oldPage = root.pageStack.pop();
                    if (oldPage) {
                        oldPage.saved = true;
                        oldPage.destroy();
                    }
                }
            }
            // Only clear and push if we aren't already on the NotesPage
            if (root.pageStack.depth === 0 || (root.pageStack.items[0] && root.pageStack.items[0].objectName !== "NotesPage")) {
                root.pageStack.clear();
                safePush("org.kde.marknote", "NotesPage");
            }
        }

        function onNotePathChanged(): void {
            if (NavigationController.notePath.length > 0) {
                const hasEditPage = root.pageStack.items.some(item => item.objectName === "RichEditPage") || root.pageStack.items.some(item => item.objectName === "RawEditPage");

                // If NotesPage is already loading or present, just append the EditPage
                if (!hasEditPage) {
                    safePush("org.kde.marknote", NavigationController.sourceMode ? "RawEditPage" : "RichEditPage");
                }
            } else {
                while (root.pageStack.depth > 1) {
                    let oldPage = root.pageStack.pop();
                    if (oldPage) {
                        oldPage.saved = true;
                        oldPage.destroy();
                    }
                }
            }
        }

        function onSourceModeChanged(): void {
            // when this is called, then navigate to raw/rich edit page with same note path
            if (NavigationController.notebookPath.length > 0 && NavigationController.notePath.length > 0) {
                if (root.pageStack.items[0].objectName === "NotesPage" && root.pageStack.depth === 2){
                    if (root.pageStack.items[1].objectName === "RichEditPage"){
                        let oldPage = root.pageStack.pop();
                        if (oldPage) oldPage.destroy();
                        safePush("org.kde.marknote", "RawEditPage");
                    } else if (root.pageStack.items[1].objectName === "RawEditPage"){
                        let oldPage = root.pageStack.pop();
                        if (oldPage) oldPage.destroy();
                        safePush("org.kde.marknote", "RichEditPage");
                    }
                }
            }
        }
    }

    globalDrawer: Kirigami.OverlayDrawer {
        id: drawer

        Behavior on width {
            NumberAnimation {
                duration: Kirigami.Units.longDuration * 2
                easing.type: Easing.InOutQuart
            }
        }

        Component.onCompleted: if (Config.fillWindow === true || Kirigami.Settings.isMobile === true) { drawer.close() }

        NoteBooksModel {
            id: noteBooksModel
            storagePath: Config.storage
            onNoteBookRenamed: (oldName, newName, path) => {
                if (NavigationController.notebookName === oldName) {
                    NavigationController.notebookPath = path;
                }
            }
        }

        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        modal: Kirigami.Settings.isMobile
        property double expandedWidth: 13 * Kirigami.Units.gridUnit
        property double normalWidth: 80
        width: Config.expandedSidebar ? expandedWidth : normalWidth
        leftPadding: 0
        rightPadding: 0
        topPadding: 0
        bottomPadding: 0

        contentItem: ColumnLayout {
            spacing: 0

            Behavior on x {
                NumberAnimation {
                    duration: Kirigami.Units.mediumDuration * 2
                    easing.type: Easing.InOutQuart
                }
            }

            Controls.ToolBar {
                Layout.fillWidth: true
                Layout.preferredHeight: root.pageStack.globalToolBar.preferredHeight
                leftPadding: 0
                rightPadding: 0

                contentItem: Item {
                    Controls.ToolButton {
                        id: menuButton
                        x: Config.expandedSidebar ? Kirigami.Units.smallSpacing : (drawer.normalWidth / 2) - (width / 2)
                        z: heading.z + 20
                        display: Controls.AbstractButton.IconOnly
                        text: i18nc("@action:button", "Show Menu")
                        icon.name: "application-menu-symbolic"
                        anchors.verticalCenter: parent.verticalCenter
                        down: pressed || menuItem.visible
                        function openMenu(): void {
                            if (!menuItem.visible) {
                                menuItem.open();
                            } else {
                                menuItem.dismiss()
                            }
                        }

                        onPressed: openMenu()
                        Keys.onReturnPressed: openMenu()
                        Keys.onEnterPressed: openMenu()
                        Accessible.role: Accessible.ButtonMenu
                        Accessible.onPressAction: openMenu()

                        Controls.ToolTip.visible: hovered && !menuItem.visible
                        Controls.ToolTip.text: text
                        Controls.ToolTip.delay: Kirigami.Units.toolTipDelay

                        Behavior on x {
                            NumberAnimation {
                                duration: Kirigami.Units.longDuration * 2
                                easing.type: Easing.InOutQuart
                            }
                        }

                        property Controls.Menu menuItem: Controls.Menu {
                            id: optionPopup
                            y: menuButton.height
                            onClosed: menuButton.toggle()

                            Kirigami.Action {
                                id: newNotebookAction
                                fromQAction: App.action('add_notebook')
                            }

                            Kirigami.Action {
                                id: newNoteAction
                                fromQAction: App.action('add_note')
                            }

                            Controls.Menu {
                                title: i18nc("@title:menu", "Import")
                                icon.name: "kontact-import-wizard"
                                Kirigami.Action { fromQAction: App.action('import_maildir') }
                                Kirigami.Action { fromQAction: App.action('import_knotes') }
                            }

                            Controls.MenuSeparator {}

                            Controls.Menu {
                                title: i18nc("@title:menu", "Sort Notes List")
                                icon.name: "view-sort"

                                Controls.MenuItem {
                                    id: sortName
                                    checkable: true
                                    text: i18n("by Name")
                                    icon.name: "sort-name"
                                    autoExclusive: true
                                    onClicked: {
                                        Config.sortBehaviour = "sort-name";
                                        Config.save();
                                    }
                                    checked: Config.sortBehaviour == "sort-name"
                                }

                                Controls.MenuItem {
                                    id: sortDate
                                    checkable: true
                                    text: i18n("by Date")
                                    icon.name: "view-sort-descending"
                                    autoExclusive: true
                                    onClicked: {
                                        Config.sortBehaviour = "sort-date";
                                        Config.save();
                                    }
                                    checked: Config.sortBehaviour == "sort-date"
                                }
                            }

                            Kirigami.Action { fromQAction: App.action('open_kcommand_bar') }
                            Kirigami.Action { fromQAction: App.action('options_configure') }
                            Controls.MenuSeparator {}

                            Controls.MenuItem {
                                id: expandSidebar
                                text: Config.expandedSidebar ? i18n("Collapse Sidebar") : i18n("Expand Sidebar")
                                icon.name: Config.expandedSidebar ? "sidebar-collapse-left" : "sidebar-expand-left"
                                onClicked: {
                                    Config.expandedSidebar = !Config.expandedSidebar;
                                    Config.save();
                                }
                                Shortcut {
                                    sequence: "Ctrl+Shift+S"
                                    onActivated: expandSidebar.clicked()
                                }
                            }
                        }
                    }

                    Kirigami.Heading {
                        id: heading
                        text: i18nc("Application name", "Marknote")
                        horizontalAlignment: Qt.AlignHCenter
                        opacity: Config.expandedSidebar ? 1 : 0
                        width: parent.width - menuButton.width - sidebarButton.width - Kirigami.Units.smallSpacing * 2

                        anchors.centerIn: parent
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Kirigami.Units.longDuration * 2
                                easing.type: Easing.InOutQuart
                            }
                        }
                    }

                    Controls.ToolButton {
                        id: sidebarButton
                        icon.name: "sidebar-collapse-left"
                        onClicked: expandSidebar.clicked()
                        x: drawer.width - width - Kirigami.Units.smallSpacing
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: Config.expandedSidebar ? 1 : 0
                        enabled: Config.expandedSidebar
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Kirigami.Units.longDuration * 2
                                easing.type: Easing.InOutQuart
                            }
                        }
                    }
                }
            }

            Controls.ScrollView {
                Layout.fillHeight: true
                Layout.fillWidth: true
                Controls.ScrollBar.vertical.interactive: false

                ListView {
                    spacing: 0

                    populate: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: 0.0
                            to: 1.0
                            duration: Kirigami.Units.longDuration
                            easing.type: Easing.OutQuart
                        }
                    }

                    add: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: 0.0
                            to: 1.0
                            duration: Kirigami.Units.longDuration
                            easing.type: Easing.InOutQuart
                        }
                    }

                    addDisplaced: Transition {
                        NumberAnimation {
                            properties: "x,y"
                            duration: Kirigami.Units.longDuration
                            easing.type: Easing.InOutQuart
                        }
                    }

                    displaced: Transition {
                        NumberAnimation {
                            properties: "x,y"
                            duration: Kirigami.Units.longDuration
                            easing.type: Easing.InOutQuart
                        }
                    }

                    move: Transition {
                        NumberAnimation {
                            properties: "x,y"
                            duration: Kirigami.Units.longDuration
                            easing.type: Easing.InOutQuart
                        }
                    }

                    moveDisplaced: Transition {
                        NumberAnimation {
                            properties: "x,y"
                            duration: Kirigami.Units.longDuration
                            easing.type: Easing.InOutQuart
                        }
                    }

                    remove: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: 1.0
                            to: 0.0
                            duration: Kirigami.Units.longDuration
                            easing.type: Easing.InQuart
                        }
                    }

                    removeDisplaced: Transition {
                        NumberAnimation {
                            properties: "x,y"
                            duration: Kirigami.Units.longDuration
                            easing.type: Easing.InOutQuart
                        }
                    }

                    clip: true
                    model: noteBooksModel
                    delegate: NotebookDelegate {
                        model: noteBooksModel
                    }
                }
            }
        }
    }

    Components.BottomDrawer {
        id: bottomDrawer

        headerContentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Heading { text: i18n("Your Notebooks") }
            Item { Layout.fillWidth: true }
            Controls.ToolButton {
                icon.name: "list-add"
                onClicked: {
                    newNotebookAction.trigger();
                    bottomDrawer.close()
                }
            }
        }

        drawerContentItem: ColumnLayout {
            Repeater {
                model: noteBooksModel
                delegate: Delegates.RoundedItemDelegate {
                    id: drawerDelegateItem
                    required property int index
                    required property string name
                    required property string path
                    required property string iconName
                    required property string color

                    Layout.fillWidth: true

                    contentItem: RowLayout {
                        Kirigami.Icon {
                            isMask: true
                            source: iconName
                            implicitHeight: Kirigami.Units.gridUnit * 1.2
                        }
                        Controls.Label { text: name }
                        Item { Layout.fillWidth: true }
                        Controls.ToolButton {
                            display: Controls.AbstractButton.IconOnly
                            action: NotebookDeleteAction {
                                path: drawerDelegateItem.path
                                name: drawerDelegateItem.name
                                model: noteBooksModel
                            }
                        }
                    }

                    onClicked: {
                        bottomDrawer.close()
                        Kirigami.Theme.highlightColor = drawerDelegateItem.color
                        NavigationController.notebookPath = drawerDelegateItem.path
                        pageStack.clear()
                        safePush("org.kde.marknote", "NotesPage");
                    }
                }
            }
            Item { implicitHeight: Kirigami.Units.largeSpacing * 3 }
        }
    }
}
