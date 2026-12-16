// SPDX-FileCopyrightText: 2024 Carl Schwan <carl@carlschwan.eu>
// SPDX-FileCopyrightText: 2024 Gary Wang <opensource@blumia.net>
// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL

import QtCore
import QtQuick
import QtQml
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs

import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard

import org.kde.marknote

FormCard.FormCardPage {
    title: i18nc("@title:window", "General")

    FormCard.FormHeader {
        title: i18n("General theme")
    }

    FormCard.FormCard {
        FormCard.FormComboBoxDelegate {
            id: root

            text: i18n("Color theme")
            textRole: "display"
            valueRole: "display"
            model: ColorSchemer.model
            Component.onCompleted: currentIndex = ColorSchemer.indexForScheme(Config.colorScheme)
            onCurrentValueChanged: {
                ColorSchemer.apply(currentIndex);
                Config.colorScheme = ColorSchemer.nameForIndex(currentIndex);
                Config.save();
            }
        }

        FormCard.FormDelegateSeparator {
            visible: Qt.platform.os === 'linux'
        }

        FormCard.FormFolderDelegate {
            id: notesFolderDelegate
            label: i18nc("@label:textbox", "Notes Directory:")
            enabled: !Config.isStorageImmutable

            currentFolder: Config.storage || StandardPaths.writableLocation(StandardPaths.DocumentsLocation)

            onAccepted: {
                Config.storage = selectedFolder.toString().replace("file://", "");
                console.log(Config.storage);
                Config.save();
            }
        }

        FormCard.FormDelegateSeparator {
            visible: Qt.platform.os === 'linux'
        }

        FormCard.FormSwitchDelegate {
            id: translucentSwitch
            text: i18n("Use transparent editor page")
            description: i18n("The background behind the content is translucent, so you can see the wallpaper and the apps behind the window")
            checked: Config.useTranslucentBackground
            visible: Qt.platform.os === 'linux'

            onCheckedChanged: {
                if (Config.useTranslucentBackground !== checked) {
                    Config.useTranslucentBackground = checked;
                    Config.save();
                }
            }
        }

        FormCard.FormDelegateSeparator {
            visible: Qt.platform.os === 'linux'
        }

        FormCard.AbstractFormDelegate {
            id: opacityDelegate
            background: Item {}
            enabled: Config.useTranslucentBackground
            visible: Qt.platform.os === 'linux'

            contentItem: ColumnLayout {
                spacing: Kirigami.Units.smallSpacing
                RowLayout {
                    QQC2.Label {
                        text: i18nc("@label:slider", "Background opacity")
                        Layout.fillWidth: true
                    }

                    QQC2.Label {
                        text: i18nc("@label:slider Current opacity percentage. %1 is the numeric percentage value", "%1%", Math.round(opacitySlider.value))
                        Layout.fillWidth: true
                        opacity: 0.75
                        horizontalAlignment: Text.AlignRight

                    }
                }
                QQC2.Slider {
                    id: opacitySlider
                    from: 5
                    to: 100
                    Layout.fillWidth: true

                    // Map the backend 0.75-0.95 range to a UI value of 1%-100%
                    value: (Math.round((Config.backgroundOpacity - 0.75) * 1000))

                    onMoved: {
                        Config.backgroundOpacity = (0.75 + (value / 1000));
                        Config.save();
                    }
                }
            }
        }

        FormCard.FormDelegateSeparator {
        }

        FormCard.FormSwitchDelegate {
            id: compactSwitch
            text: i18n("Use compact notes list")
            description: i18n("Notes are displayed only with their titles and without dates in the notes list, and the margins are reduced")
            checked: Config.compactList

            onCheckedChanged: {
                if (Config.compactList !== checked) {
                    Config.compactList = checked;
                    Config.save();
                }
            }
        }

    }

    FormCard.FormHeader {
        title: i18n("Editor Settings")
    }

    FormCard.FormCard {

        FormCard.FormComboBoxDelegate {
            id: fontFamilyComboBox
            text: i18nc("@label:spinbox", "Font family:")
            enabled: !Config.isEditorFontImmutable

            model: appFontList

            Component.onCompleted: currentIndex = indexOfValue(Config.editorFont.family)

            onActivated: (index) => {
                if (index < 0) return;

                var tempFont = Config.editorFont;
                tempFont.family = currentValue;
                Config.editorFont = tempFont;
                Config.save();
            }
        }

        FormCard.FormDelegateSeparator {}

        FormCard.FormSpinBoxDelegate {
            id: fontSizeSpinbox
            from: 6
            to: 32
            value: Config.editorFont.pixelSize
            label: i18nc("@label:spinbox", "Font size:")
            enabled: !Config.isEditorFontImmutable
            onValueChanged: {
                Config.editorFont.pixelSize = value;
                Config.save();
            }

            Connections {
                target: Config
                function onEditorFontChanged() {
                    fontSizeSpinbox.value = Config.editorFont.pixelSize;
                }
            }
        }

        FormCard.FormDelegateSeparator {}

        FormCard.FormSwitchDelegate {
            text: i18nc("@option:check", "Show line numbers in code blocks")
            checked: Config.codeLineNumbers

            onToggled: {
                Config.codeLineNumbers = checked;
                Config.save();
            }
        }

        FormCard.FormDelegateSeparator {}

        FormCard.FormSwitchDelegate {
            text: i18nc("@option:check", "Show background of diagrams and math blocks")
            checked: Config.renderedItemBackground

            onToggled: {
                Config.renderedItemBackground = checked;
                Config.save();
            }
        }

        FormCard.FormDelegateSeparator {}

        FormCard.FormSwitchDelegate {
            id: fullWidthSwitch
            text: i18n("Use full editor width for the content")
            description: i18n("The entire width of the editor is used for the content of the notes, rather than limiting it to a specific width in the center")
            checked: Config.fullWidth

            onCheckedChanged: {
                if (Config.fullWidth !== checked) {
                    Config.fullWidth = checked;
                    Config.save();
                }
            }
        }

        FormCard.FormDelegateSeparator {}

        FormCard.AbstractFormDelegate {
            id: widthDelegate
            background: Item {}
            enabled: !Config.fullWidth

            contentItem: ColumnLayout {
                spacing: Kirigami.Units.smallSpacing
                RowLayout {
                    QQC2.Label {
                        text: i18nc("@label:slider", "Text Width")
                        Layout.fillWidth: true
                    }

                    QQC2.Label {
                        text: i18nc("@label:slider Current opacity percentage. %1 is the numeric percentage value", "%1 gU", Math.round(widthSlider.value))
                        Layout.fillWidth: true
                        opacity: 0.75
                        horizontalAlignment: Text.AlignRight

                    }
                }
                QQC2.Slider {
                    id: widthSlider
                    from: 10
                    to: 100
                    Layout.fillWidth: true

                    // Map the backend 0.75-0.95 range to a UI value of 1%-100%
                    value: Config.textWidth

                    onMoved: {
                        Config.textWidth = value;
                        Config.save();
                    }
                }
            }
        }

    }
}
