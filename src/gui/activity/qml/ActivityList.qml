/*
 * SPDX-FileCopyrightText: 2021 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls

import Style
import com.nextcloud.desktopclient as NC
import "../../tray"

ScrollView {
    id: controlRoot
    property alias model: sortedActivityList.sourceModel
    property alias count: activityList.count
    property alias atYBeginning : activityList.atYBeginning
    property bool isFileActivityList: false
    property int iconSize: Style.trayListItemIconSize
    property color accentColor: Style.accentColor

    property bool scrollingToTop: false

    function scrollToTop() {
        // Triggers activation of repeating upward flick timer
        scrollingToTop = true
    }

    function positionAtTop() {
        scrollingToTop = false
        activityList.currentIndex = -1
        activityList.positionViewAtBeginning()
    }

    signal openFile(string filePath)
    signal activityItemClicked(int index)

    contentWidth: availableWidth
    leftPadding: 0
    topPadding: 0
    bottomPadding: 0
    rightPadding: ScrollBar.vertical.width
    
    focus: false

    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    ScrollBar.vertical.policy: ScrollBar.AsNeeded
    ScrollBar.vertical.width: Math.max(ScrollBar.vertical.implicitWidth, Style.minimumScrollBarWidth)
    ScrollBar.vertical.minimumSize: Style.minimumScrollBarThumbSize

    ListView {
        id: activityList
        objectName: "activityListView"

        Accessible.role: Accessible.List
        Accessible.name: qsTr("Activity list")
        Accessible.description: count === 0 ? placeholderLabel.text : ""
        activeFocusOnTab: true
        // Entering the list focuses an entry so screen readers announce it.
        onActiveFocusChanged: {
            if (activeFocus && currentIndex < 0 && count > 0) {
                currentIndex = 0
            }
        }

        keyNavigationEnabled: true
        clip: true
        spacing: 0
        currentIndex: -1
        interactive: true

        // Entries also move under a resting pointer, for example when a menu closes or the list
        // scrolls by keyboard. Hovering only makes an entry current after the pointer or the
        // wheel was used, so it does not take the keyboard focus away from the entry the user is on.
        property bool keyboardInUse: false
        property point lastPointerPosition: Qt.point(-1, -1)

        Keys.onPressed: event => {
            keyboardInUse = true
            event.accepted = false
        }
        Keys.onShortcutOverride: event => {
            keyboardInUse = true
            event.accepted = false
        }

        function makeHoveredEntryCurrent(index) {
            // When we set the currentIndex the list view will scroll...
            // unless we tamper with the preferred highlight points to stop this.
            const savedPreferredHighlightBegin = preferredHighlightBegin
            const savedPreferredHighlightEnd = preferredHighlightEnd
            // Set overkill values to make sure no scroll happens when we hover with mouse
            preferredHighlightBegin = -controlRoot.height
            preferredHighlightEnd = controlRoot.height * 2

            currentIndex = index

            // Reset original values so keyboard navigation makes list view scroll
            preferredHighlightBegin = savedPreferredHighlightBegin
            preferredHighlightEnd = savedPreferredHighlightEnd

            currentItem.forceActiveFocus()
        }

        HoverHandler {
            onPointChanged: {
                const position = point.scenePosition
                if (position.x === activityList.lastPointerPosition.x && position.y === activityList.lastPointerPosition.y) {
                    return
                }
                activityList.lastPointerPosition = position
                if (activityList.keyboardInUse) {
                    activityList.keyboardInUse = false
                    // The entry under the pointer was hovered while the keyboard was still in use.
                    const contentPosition = activityList.contentItem.mapFromItem(null, position.x, position.y)
                    const index = activityList.indexAt(contentPosition.x, contentPosition.y)
                    if (index >= 0) {
                        activityList.makeHoveredEntryCurrent(index)
                    }
                }
            }
        }

        WheelHandler {
            target: null
            blocking: false
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

            onWheel: {
                // The entry under the pointer becomes current after scrolling, also right after key presses.
                activityList.keyboardInUse = false
                if (controlRoot.scrollingToTop) {
                    controlRoot.scrollingToTop = false
                    activityList.cancelFlick()
                }
            }
        }

        Timer {
            id: repeatUpFlickTimer
            interval: Style.activityListScrollToTopTimerInterval
            running: controlRoot.scrollingToTop
            repeat: true
            onTriggered: {
                if (!activityList.atYBeginning) {
                    activityList.flick(0, Style.activityListScrollToTopVelocity)
                } else {
                    controlRoot.scrollingToTop = false
                }
            }
        }

        highlight: Rectangle {
            id: activityHover
            anchors.fill: activityList.currentItem
            anchors.leftMargin: Style.standardSpacing
            anchors.rightMargin: anchors.leftMargin
            color: palette.highlight
            radius: Style.slightlyRoundedButtonRadius
            visible: activityList.activeFocus && activityList.currentItem !== null
        }

        highlightFollowsCurrentItem: true
        highlightMoveDuration: 0
        highlightResizeDuration: 0
        highlightRangeMode: ListView.ApplyRange
        preferredHighlightBegin: 0
        preferredHighlightEnd: controlRoot.height

        model: NC.SortedActivityListModel {
            id: sortedActivityList
        }

        delegate: ActivityItem {
            id: activityItem

            width: activityList.contentItem.width
            background: ActivityItemBackground {
                delegate: activityItem
                row: index
            }

            isFileActivityList: controlRoot.isFileActivityList
            accentColor: controlRoot.accentColor
            activityModel: controlRoot.model
            iconSize: controlRoot.iconSize
            flickable: activityList
            onHoveredChanged: if (hovered && !activityList.keyboardInUse) {
                activityList.makeHoveredEntryCurrent(index)
            }
            onClicked: {
                if (model.isCurrentUserFileActivity && model.openablePath) {
                    openFile("file://" + model.openablePath);
                } else {
                    activityItemClicked(model.activityIndex)
                }
            }
        }

        Button {
            id: scrollToTopButton

            anchors.bottom: parent.bottom
            anchors.right: parent.right

            hoverEnabled: true
            padding: Style.smallSpacing

            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Scroll to top")
            Accessible.onPressAction: scrollToTopButton.clicked()

            icon.source: "image://svgimage-custom-color/chevron-double-up.svg/" + palette.buttonText
            icon.width: Style.activityListButtonIconSize
            icon.height: Style.activityListButtonIconSize

            onClicked: controlRoot.scrollToTop()

            visible: !controlRoot.atYBeginning && controlRoot.contentHeight > controlRoot.height
        }

        Column {
            id: placeholderColumn
            width: parent.width * 0.8
            anchors.centerIn: parent
            visible: activityList.count === 0
            spacing: Style.standardSpacing

            Image {
                width: parent.width
                verticalAlignment: Image.AlignVCenter
                horizontalAlignment: Image.AlignHCenter
                fillMode: Image.PreserveAspectFit
                source: "image://svgimage-custom-color/activity.svg/" + palette.windowText
            }

            EnforcedPlainTextLabel {
               id: placeholderLabel
               width: parent.width
               text: qsTr("No activities yet")
               font.bold: true
               wrapMode: Text.Wrap
               horizontalAlignment: Text.AlignHCenter
               verticalAlignment: Text.AlignVCenter
            }
        }
    }
}
