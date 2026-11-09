/*
 * SPDX-FileCopyrightText: 2022 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls

import com.nextcloud.desktopclient
import com.nextcloud.desktopclient as NC
import Style
import "../common"
import "../tray"

NCContextMenuTextField {
    id: root

    signal shareeSelected(var sharee)

    property var accountState: ({})
    property bool shareItemIsFolder: false
    property var shareeBlocklist: ({})
    property bool isShareeFetchOngoing: shareeModel.fetchOngoing
    property ShareeModel shareeModel: ShareeModel {
        accountState: root.accountState
        shareItemIsFolder: root.shareItemIsFolder
        searchString: root.text
        shareeBlocklist: root.shareeBlocklist
    }

    readonly property int horizontalPaddingOffset: Style.trayHorizontalMargin
    readonly property double iconsScaleFactor: 0.6

    function triggerSuggestionsVisibility() {
        shareeListView.count > 0 ? suggestionsPopup.open() : suggestionsPopup.close();
    }

    placeholderText: enabled ? qsTr("Search for users or groups…") : qsTr("Sharing is not available for this folder")
    Accessible.name: placeholderText
    verticalAlignment: Qt.AlignVCenter
    implicitHeight: Math.max(Style.talkReplyTextFieldPreferredHeight, contentHeight)

    onActiveFocusChanged: triggerSuggestionsVisibility()
    onTextChanged: triggerSuggestionsVisibility()
    Keys.onPressed: {
        shareeListView.keyboardInUse = true;
        if(suggestionsPopup.visible) {
            switch(event.key) {
            case Qt.Key_Escape:
                suggestionsPopup.close();
                shareeListView.currentIndex = -1;
                event.accepted = true;
                break;

            case Qt.Key_Up:
                shareeListView.decrementCurrentIndex();
                event.accepted = true;
                break;

            case Qt.Key_Down:
                shareeListView.incrementCurrentIndex();
                event.accepted = true;
                break;

            case Qt.Key_Enter:
            case Qt.Key_Return:
                if(shareeListView.currentIndex > -1) {
                    shareeListView.itemAtIndex(shareeListView.currentIndex).selectItem();
                    event.accepted = true;
                    break;
                }
            }
        } else {
            switch(event.key) {
            case Qt.Key_Down:
                triggerSuggestionsVisibility();
                event.accepted = true;
                break;
            }
        }
    }

    leftPadding: searchIcon.width + searchIcon.anchors.leftMargin + horizontalPaddingOffset
    rightPadding: clearTextButton.width + clearTextButton.anchors.rightMargin + horizontalPaddingOffset

    Image {
        id: searchIcon
        anchors {
            top: parent.top
            left: parent.left
            bottom: parent.bottom
            margins: 4
        }

        width: height

        smooth: true
        antialiasing: true
        mipmap: true
        fillMode: Image.PreserveAspectFit
        horizontalAlignment: Image.AlignLeft

        source: "image://svgimage-custom-color/search.svg" + "/" + palette.placeholderText
        sourceSize: Qt.size(parent.height * root.iconsScaleFactor, parent.height * root.iconsScaleFactor)

        visible: !root.shareeModel.fetchOngoing
    }

    NCBusyIndicator {
        id: busyIndicator

        anchors {
            top: parent.top
            left: parent.left
            bottom: parent.bottom
        }

        width: height
        color: palette.placeholderText
        visible: root.shareeModel.fetchOngoing
        running: visible
    }

    ToolButton {
        id: clearTextButton

        objectName: "clearShareeSearchButton"

        anchors {
            top: parent.top
            right: parent.right
            bottom: parent.bottom
            margins: 4
        }

        width: height
        padding: 0
        flat: true

        icon.source: "image://svgimage-custom-color/clear.svg" + "/" + palette.placeholderText
        icon.width: parent.height * root.iconsScaleFactor
        icon.height: parent.height * root.iconsScaleFactor

        visible: root.text.length > 0

        Accessible.name: qsTr("Clear search")

        onClicked: root.clear()
    }

    Popup {
        id: suggestionsPopup

        width: root.width
        y: root.height

        contentItem: ScrollView {
            id: suggestionsScrollView

            clip: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ScrollBar.vertical.policy: shareeListView.contentHeight > shareeListView.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff

            // need to take the popup's padding in account for the max height
            // remove bottomPadding twice to leave some space between the window border
            implicitHeight: Math.min(Window.height - parent.y - parent.topPadding - parent.bottomPadding * 2, contentHeight)

            ListView {
                id: shareeListView

                // Suggestions also move under a resting pointer while the list scrolls or reloads.
                // Hovering only selects a suggestion after the pointer or the wheel was used, so
                // Enter does not pick a different suggestion than the one chosen with the arrow keys.
                property bool keyboardInUse: false
                property point lastPointerPosition: Qt.point(-1, -1)

                function makeHoveredEntryCurrent(index) {
                    // When we set the currentIndex the list view will scroll...
                    // unless we tamper with the preferred highlight points to stop this.
                    const savedPreferredHighlightBegin = preferredHighlightBegin;
                    const savedPreferredHighlightEnd = preferredHighlightEnd;
                    // Set overkill values to make sure no scroll happens when we hover with mouse
                    preferredHighlightBegin = -suggestionsScrollView.height;
                    preferredHighlightEnd = suggestionsScrollView.height * 2;

                    currentIndex = index;

                    // Reset original values so keyboard navigation makes list view scroll
                    preferredHighlightBegin = savedPreferredHighlightBegin;
                    preferredHighlightEnd = savedPreferredHighlightEnd;
                }

                HoverHandler {
                    onPointChanged: {
                        const position = point.scenePosition;
                        if (position.x === shareeListView.lastPointerPosition.x && position.y === shareeListView.lastPointerPosition.y) {
                            return;
                        }
                        shareeListView.lastPointerPosition = position;
                        if (shareeListView.keyboardInUse) {
                            shareeListView.keyboardInUse = false;
                            // The suggestion under the pointer was hovered while the keyboard was still in use.
                            const contentPosition = shareeListView.contentItem.mapFromItem(null, position.x, position.y);
                            const index = shareeListView.indexAt(contentPosition.x, contentPosition.y);
                            if (index >= 0) {
                                shareeListView.makeHoveredEntryCurrent(index);
                            }
                        }
                    }
                }

                WheelHandler {
                    target: null
                    blocking: false
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

                    // The suggestion under the pointer becomes current after scrolling, also right after key presses.
                    onWheel: shareeListView.keyboardInUse = false;
                }

                spacing: 0
                currentIndex: -1
                interactive: true

                highlight: Rectangle {
                    anchors.fill: shareeListView.currentItem
                    color: palette.highlight
                }
                highlightFollowsCurrentItem: true
                highlightMoveDuration: 0
                highlightResizeDuration: 0
                highlightRangeMode: ListView.ApplyRange
                preferredHighlightBegin: 0
                preferredHighlightEnd: suggestionsScrollView.height

                onCountChanged: root.triggerSuggestionsVisibility()

                model: root.shareeModel
                delegate: ShareeDelegate {
                    width: shareeListView.contentItem.width

                    enabled: model.type !== NC.sharee.LookupServerSearchResults
                    hoverEnabled: model.type !== NC.sharee.LookupServerSearchResults

                    function selectSharee() {
                        root.shareeSelected(model.sharee);
                        suggestionsPopup.close();

                        root.clear();
                    }

                    function selectItem() {
                        if (model.type === NC.sharee.LookupServerSearch) {
                            shareeListView.currentIndex = -1
                            root.shareeModel.searchGlobally()
                        } else {
                            selectSharee()
                        }
                    }

                    onHoveredChanged: if (hovered && !shareeListView.keyboardInUse) {
                        shareeListView.makeHoveredEntryCurrent(index);
                    }
                    onClicked: selectItem()
                }
            }
        }
    }
}
