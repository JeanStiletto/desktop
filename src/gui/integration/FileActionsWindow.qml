/*
 * SPDX-FileCopyrightText: 2025 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import com.nextcloud.desktopclient
import Style
import "./../tray"

ApplicationWindow {
    id: root
    height: Style.filesActionsHeight
    width: Style.filesActionsWidth
    flags: Systray.useNormalWindow ? Qt.Window : Qt.Dialog | Qt.FramelessWindowHint
    visible: true
    color: "transparent"

    property var accountState: ({})
    property string localPath: ""
    property string shortLocalPath: ""
    property string fileId: ""
    property string remoteItemPath: ""

    readonly property int windowRadius: Systray.useNormalWindow ? 0.0 : Style.trayWindowRadius

    title: qsTr("File actions for %1").arg(root.shortLocalPath)

    Shortcut {
        sequences: [StandardKey.Close, StandardKey.Cancel]
        onActivated: root.close()
    }

    FileActionsModel {
        id: fileActionModel
        accountState: root.accountState
        localPath: root.localPath
        fileId: root.fileId
        remoteItemPath: root.remoteItemPath
    }

    background: Rectangle {
        id: maskSource
        radius: root.windowRadius
        border.width: Style.trayWindowBorderWidth
        border.color: palette.dark
        color: palette.window
    }

    OpacityMask {
        anchors.fill: parent
        anchors.margins: Style.trayWindowBorderWidth
        source: maskSourceItem
        maskSource: maskSource
    }

    Rectangle {
        id: maskSourceItem
        anchors.fill: parent
        anchors.margins: Style.standardSpacing
        radius: root.windowRadius
        clip: true
        color: Style.colorWithoutTransparency(palette.base)

        ColumnLayout {
            id: windowContent
            anchors.fill: parent
            anchors.margins: Style.standardSpacing

            RowLayout {
                id: windowHeader
                Layout.fillWidth: true
                spacing: Style.standardSpacing

                Image {
                    source: fileActionModel.fileIcon + palette.windowText
                    Layout.preferredWidth: Style.minimumActivityItemHeight
                    Layout.preferredHeight: Style.minimumActivityItemHeight
                    Layout.alignment: Qt.AlignVCenter
                    Layout.margins: Style.extraSmallSpacing
                }

                EnforcedPlainTextLabel {
                    id: headerLocalPath
                    text: root.shortLocalPath
                    elide: Text.ElideRight
                    font.bold: true
                    font.pixelSize: Style.pixelSize
                    color: palette.text
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter | Qt.AlignLeft
                }

                Button {
                    id: closeButton
                    objectName: "fileActionsCloseButton"
                    flat: true
                    Accessible.name: qsTr("Close")
                    padding: Style.extraSmallSpacing
                    spacing: 0
                    icon.source: "image://svgimage-custom-color/close.svg/" + palette.windowText
                    icon.width: Style.extraSmallIconSize
                    icon.height: Style.extraSmallIconSize
                    Layout.alignment: Qt.AlignTop | Qt.AlignRight
                    Layout.rightMargin: Style.extraSmallSpacing
                    Layout.topMargin: Style.extraSmallSpacing
                    background: Rectangle {
                        color: "transparent"
                        radius: root.windowRadius
                        border.width: closeButton.hovered || closeButton.visualFocus ? Style.trayWindowBorderWidth : 0
                        border.color: palette.dark
                        anchors.fill: parent
                        Layout.margins: Style.extraSmallSpacing
                    }

                    onClicked: root.close()
                }
            }

            Rectangle {
                id: lineTop
                Layout.fillWidth: true
                Layout.minimumHeight: Style.extraExtraSmallSpacing
                color: palette.dark
            }

            ListView {
                id: fileActionsView
                objectName: "fileActionsView"
                model: fileActionModel
                Accessible.role: Accessible.List
                Accessible.name: qsTr("Actions")
                activeFocusOnTab: true
                keyNavigationEnabled: true
                clip: true
                spacing: Style.trayHorizontalMargin
                Layout.fillWidth: true
                Layout.fillHeight: true
                onActiveFocusChanged: {
                    if (activeFocus && currentIndex < 0 && count > 0) {
                        currentIndex = 0
                    }
                }
                delegate: ItemDelegate {
                    id: fileActionsDelegate

                    required property string name
                    required property int index
                    required property string actionIcon

                    Layout.fillWidth: true
                    height: implicitHeight
                    width: parent.width
                    implicitHeight: Style.activityListButtonHeight
                    padding: Style.standardSpacing

                    text: name
                    font.pixelSize: Style.defaultFontPtSize
                    Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                    icon {
                        source: actionIcon
                        color: palette.windowText
                        width: Style.minimumActivityItemHeight
                        height: Style.minimumActivityItemHeight
                        Layout.alignment: Qt.AlignHCenter | Qt.AlignBottom
                    }

                    background: Rectangle {
                        color: "transparent"
                        radius: root.windowRadius
                        border.width: fileActionsDelegate.hovered || fileActionsDelegate.activeFocus ? Style.trayWindowBorderWidth : 0
                        border.color: palette.dark
                        anchors.margins: Style.standardSpacing
                        height: parent.height
                        width: parent.width
                    }

                    onClicked: fileActionModel.createRequest(index)
                }
            }

            Button {
                id: responseButton
                objectName: "fileActionsResponseButton"
                visible: responseText.text !== ""
                // The label is shown as rich text and can come from the server; screen readers would read its tags.
                Accessible.name: fileActionModel.responseLabel.replace(/<[^>]*>/g, "")
                flat: true
                Layout.fillWidth: true
                implicitHeight: responseContent.implicitHeight

                padding: Style.standardSpacing
                leftPadding: Style.standardSpacing
                rightPadding: Style.standardSpacing
                spacing: Style.standardSpacing

                background: Rectangle {
                    id: responseBorder
                    radius: root.windowRadius
                    border.width: Style.trayWindowBorderWidth
                    border.color: palette.dark
                    color: palette.window
                    Layout.fillWidth: true
                }

                contentItem: RowLayout {
                    id: responseContent
                    anchors.fill: parent
                    anchors.margins: Style.smallSpacing
                    spacing: Style.standardSpacing
                    Layout.fillWidth: true
                    Layout.minimumHeight: Style.accountAvatarStateIndicatorSize

                    Image {
                        source: "image://svgimage-custom-color/backup.svg/" + palette.windowText
                        Layout.preferredWidth: Style.minimumActivityItemHeight
                        Layout.preferredHeight: Style.minimumActivityItemHeight
                        Layout.alignment: Qt.AlignLeft
                        Layout.bottomMargin: Style.standardSpacing
                    }

                    Text {
                        id: responseText
                        text: fileActionModel.responseLabel
                        textFormat: Text.RichText
                        color: palette.text
                        font.pointSize: Style.pixelSize
                        font.underline: true
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                        bottomPadding: Style.standardSpacing
                    }
                }

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }

                onClicked: {
                    Systray.openUrlInBrowser(fileActionModel.responseUrl)
                    root.close()
                }
            }
        }
    }
}
