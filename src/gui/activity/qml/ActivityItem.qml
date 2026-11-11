/*
 * SPDX-FileCopyrightText: 2021 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQml
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Style

ItemDelegate {
    id: root

    property Flickable flickable

    property int iconSize: Style.trayListItemIconSize

    property var activityModel: null

    property color accentColor: Style.accentColor

    property bool isFileActivityList: false

    readonly property bool isChatActivity: model.objectType === "chat" || model.objectType === "room" || model.objectType === "call"
    readonly property bool isTalkReplyPossible: root.activityModel !== null && model.conversationToken !== ""
    property bool isTalkReplyOptionVisible: model.messageSent !== ""

    readonly property var entryActions: activityContent.entryActions
    //: Announced by screen readers on an activity entry. %n is the number of actions in the entry's context menu, e.g. "2 actions".
    readonly property string actionsText: entryActions.length > 0 ? qsTr("%n action(s)", "", entryActions.length) : ""

    padding: Style.standardSpacing
    horizontalPadding: Style.standardSpacing * 2

    function openActionsMenu() {
        if (entryActions.length > 0) {
            actionsMenu.popup(root, 0, root.height)
        }
    }

    Accessible.role: Accessible.ListItem
    Accessible.name: activityContent.accessibleText
    Accessible.description: [
        (model.path !== "" && model.displayPath !== "") ? qsTr("Open %1 locally").arg(model.displayPath) : "",
        actionsText
    ].filter(text => text !== "").join(". ")
    Accessible.onPressAction: root.clicked()

    ContextMenu.menu: entryActions.length > 0 ? actionsMenu : null

    // Without a registered shortcut, Qt passes Shift+F10 on to Windows, which then also enters the
    // window menu mode. Only enabled while the entry itself has focus, so a text field inside it
    // keeps its own Shift+F10.
    Shortcut {
        objectName: "activityActionsShortcut"
        sequence: "Shift+F10"
        enabled: root.Window.activeFocusItem === root
        onActivated: root.openActionsMenu()
    }

    ActivityItemContextMenu {
        id: actionsMenu

        objectName: "activityActionsMenu"
        title: qsTr("Actions")
        actions: root.entryActions
    }

    ToolTip {
        popupType: Qt.platform.os === "windows" ? Popup.Item : Popup.Native
        visible: root.hovered && !activityContent.childHovered && model.displayLocation !== ""
        text: qsTr("In %1").arg(model.displayLocation)
    }

    // TODO: the current style does not support customization of this control
    contentItem: ColumnLayout {
        spacing: Style.smallSpacing

        ActivityItemContent {
            id: activityContent

            adaptiveTextColor: root.activeFocus ? palette.highlightedText : palette.text
            secondaryTextColor: Style.secondaryTextColor(adaptiveTextColor, root.activeFocus)

            Layout.fillWidth: true
            Layout.minimumHeight: Style.minActivityHeight
            Layout.preferredWidth: parent.width

            showDismissButton: model.isDismissable

            iconSize: root.iconSize

            activityData: model
            activity: model.activity

            activityModel: root.activityModel

            onDismissButtonClicked: {
                if (root.activityModel) {
                    root.activityModel.slotTriggerDismiss(model.activityIndex)
                }
            }
        }

        Loader {
            id: talkReplyTextFieldLoader

            objectName: "talkReplyTextFieldLoader"
            active: root.isChatActivity && root.isTalkReplyPossible && model.messageSent === ""
            visible: root.isTalkReplyOptionVisible

            Layout.preferredWidth: Style.talkReplyTextFieldPreferredWidth
            Layout.preferredHeight: Style.talkReplyTextFieldPreferredHeight
            Layout.leftMargin: Style.trayListItemIconSize + Style.trayHorizontalMargin

            sourceComponent: TalkReplyTextField {
                accentColor: root.accentColor
                onSendReply: {
                    if (root.activityModel) {
                        root.activityModel.sendReplyMessage(model.activityIndex, model.conversationToken, reply, model.messageId)
                        talkReplyTextFieldLoader.visible = false
                    }
                }
            }
        }
    }
}
