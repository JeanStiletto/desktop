/*
 * SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls
import QtTest
import QtQuick.Window

import "../../../src/gui/activity/qml"

Item {
    id: testRoot

    width: 200
    height: 100

    Window {
        id: focusStealingWindow

        width: 100
        height: 100
        flags: Qt.Tool
    }

    // Pointer tests need the list inside a visible window.
    Window {
        id: pointerWindow

        width: 400
        height: 300

        ActivityList {
            id: pointerActivityList

            anchors.fill: parent
            model: fakeActivityModel
        }

        TestCase {
            name: "ActivityListPointer"
            when: windowShown

            function init()
            {
                pointerWindow.show();
                pointerWindow.requestActivate();
                tryCompare(pointerWindow, "active", true);
            }

            function cleanup()
            {
                pointerWindow.hide();
            }

            // Entries also get hovered under a resting pointer, for example when a menu window above
            // the list closes; that must not take the keyboard focus from the entry the user is on.
            function test_restingPointerDoesNotTakeKeyboardFocus()
            {
                const view = findChild(pointerActivityList, "activityListView");
                verify(view);
                tryCompare(view, "count", fakeActivityModel.count);
                view.forceActiveFocus(Qt.TabFocusReason);
                tryVerify(() => view.currentItem !== null && view.currentItem.activeFocus);
                // The offscreen test platform turns hover effects off for controls.
                for (let index = 0; index < 3; ++index) {
                    view.itemAtIndex(index).hoverEnabled = true;
                }
                const secondEntry = view.itemAtIndex(1);
                const pointer = secondEntry.mapToItem(view, secondEntry.width / 2, secondEntry.height / 2);

                // A real pointer movement still makes the hovered entry current, even right after keys.
                mouseMove(view, pointer.x, pointer.y);
                tryCompare(view, "currentIndex", 1);

                keyClick(Qt.Key_Up);
                compare(view.currentIndex, 0);

                // The pointer has not moved; the entry below it reports being hovered again.
                mouseMove(view, pointer.x, pointer.y);
                secondEntry.hoveredChanged();
                compare(view.currentIndex, 0);
                verify(view.currentItem.activeFocus);

                // Scrolling with the wheel still makes the entry that ends up under the resting pointer current.
                for (let index = 0; index < view.count; ++index) {
                    const entry = view.itemAtIndex(index);
                    if (entry) {
                        entry.hoverEnabled = true;
                    }
                }
                const startY = view.contentY;
                mouseWheel(view, pointer.x, pointer.y, 0, -120);
                tryVerify(() => view.contentY > startY && !view.moving);
                const entryBelowPointer = view.indexAt(view.contentX + pointer.x, view.contentY + pointer.y);
                verify(entryBelowPointer > 1);
                tryCompare(view, "currentIndex", entryBelowPointer);
            }
        }
    }

    QtObject {
        id: fakeActivityModel

        readonly property int count: 40
        readonly property int maxActionButtons: 3
        readonly property bool hasSyncConflicts: false
        readonly property var allConflicts: []

        signal interactiveActivityReceived()
    }

    QtObject {
        id: fakeSyncStatusModel

        readonly property url syncIcon: ""
        readonly property string syncStatusString: ""
        readonly property string syncStatusDetailString: ""
        readonly property bool syncing: false
        readonly property int totalFiles: 0
        readonly property real syncProgress: 0
        readonly property bool needsSandboxReapproval: false
    }

    Component {
        id: activitiesWindowComponent

        ActivitiesWindow {
            activityModel: fakeActivityModel
            syncStatusModel: fakeSyncStatusModel
        }
    }

    TestCase {
        id: testCase

        name: "ActivitiesWindow"
        when: windowShown

        property ActivitiesWindow activitiesWindow
        property var activityList
        property var activityListView
        property var newActivitiesButtonLoader

        function init()
        {
            activitiesWindow = createTemporaryObject(activitiesWindowComponent, testRoot);
            verify(activitiesWindow);

            activityList = findChild(activitiesWindow, "activityList");
            activityListView = findChild(activitiesWindow, "activityListView");
            newActivitiesButtonLoader = findChild(activitiesWindow, "newActivitiesButtonLoader");
            verify(activityList);
            verify(activityListView);
            verify(newActivitiesButtonLoader);

            activitiesWindow.show();
            tryCompare(activitiesWindow, "visible", true);
            tryCompare(activityListView, "count", fakeActivityModel.count);
            activityListView.forceLayout();
            tryVerify(() => activityListView.contentHeight > activityListView.height);
        }

        function cleanup()
        {
            focusStealingWindow.hide();
        }

        function positionAtEnd()
        {
            activityListView.currentIndex = activityListView.count - 1;
            activityListView.positionViewAtEnd();
            compare(activityListView.currentIndex, activityListView.count - 1);
            tryCompare(activityList, "atYBeginning", false);
        }

        function test_reopeningResetsViewport()
        {
            positionAtEnd();

            activitiesWindow.hide();
            tryCompare(activitiesWindow, "visible", false);
            activitiesWindow.show();
            tryCompare(activitiesWindow, "visible", true);
            compare(activityListView.currentIndex, -1);
            tryCompare(activityList, "atYBeginning", true);
        }

        function test_activationResetsViewport()
        {
            positionAtEnd();

            focusStealingWindow.show();
            tryCompare(focusStealingWindow, "visible", true);
            tryCompare(focusStealingWindow, "active", true);

            if (activitiesWindow.active) {
                skip("The test platform does not transfer activation between windows");
                return;
            }

            tryCompare(activitiesWindow, "active", false);

            activitiesWindow.requestActivate();
            tryCompare(activitiesWindow, "active", true);
            compare(activityListView.currentIndex, -1);
            tryCompare(activityList, "atYBeginning", true);
        }

        function test_highlightIsHiddenWithoutCurrentItem()
        {
            activityListView.currentIndex = 0;
            tryVerify(() => activityListView.currentItem !== null);
            tryVerify(() => activityListView.highlightItem !== null);
            verify(activityListView.highlightItem.width < activityListView.currentItem.width);

            activitiesWindow.requestActivate();
            activityListView.forceActiveFocus();
            tryVerify(() => activityListView.activeFocus);

            activitiesWindow.resetActivityList();

            compare(activityListView.currentItem, null);
            tryVerify(() => activityListView.highlightItem === null || !activityListView.highlightItem.visible);
        }

        function test_mouseWheelScrollsActivityList()
        {
            verify(waitForPolish(activitiesWindow), "Activities window layout did not settle");
            tryCompare(activityListView, "atYBeginning", true);

            const x = activityListView.width / 2;
            const y = activityListView.height / 2;
            tryVerify(() => activityListView.indexAt(activityListView.contentX + x, activityListView.contentY + y) >= 0);
            const startY = activityListView.contentY;
            mouseWheel(activityListView, x, y, 0, -120);
            tryVerify(() => activityListView.contentY > startY);
        }

        function test_listViewIsTheOnlyTabStop()
        {
            verify(!activityList.activeFocusOnTab);
            verify(activityListView.activeFocusOnTab);
        }

        function test_liveActivityDoesNotResetViewport()
        {
            positionAtEnd();

            fakeActivityModel.interactiveActivityReceived();

            tryCompare(activityListView, "atYEnd", true);
            tryCompare(activityList, "atYBeginning", false);
            tryCompare(newActivitiesButtonLoader, "active", true);
        }
    }

    ListModel {
        id: accessibilityActivityModel

        function addActivity(properties)
        {
            append(Object.assign({
                type: "Notification",
                subject: "",
                message: "",
                path: "",
                displayPath: "",
                displayLocation: "",
                objectType: "",
                conversationToken: "",
                messageSent: "",
                isDismissable: false,
                showFileDetails: false,
                dateTime: "",
                icon: "",
                openablePath: "",
                serverHasIntegration: false,
                displayActions: false,
                linksForActionButtons: [],
                linksContextMenu: []
            }, properties));
        }

        Component.onCompleted: {
            addActivity({ subject: "You missed a call" });
            addActivity({ subject: "Patrik sent you a message", message: "Hello" });
            addActivity({ type: "Activity", subject: "You changed report.odt", path: "/report.odt", displayPath: "report.odt", isDismissable: true, showFileDetails: true });
            addActivity({ subject: "Patrik mentioned you", objectType: "chat", conversationToken: "token", isDismissable: true });
        }
    }

    ListView {
        id: accessibilityActivityView

        width: 400
        height: 600
        model: accessibilityActivityModel
        delegate: ActivityItem {
            width: ListView.view.width
            activityModel: fakeActivityModel
        }
    }

    TestCase {
        name: "ActivityItemAccessibility"
        when: windowShown

        function test_activityItemAnnouncesVisibleText_data()
        {
            return [
                { tag: "subject only", index: 0, name: "You missed a call", description: "" },
                { tag: "subject and message", index: 1, name: "Patrik sent you a message, Hello", description: "" },
                { tag: "local file", index: 2, name: "You changed report.odt", description: "Open report.odt locally. 2 action(s)" }
            ];
        }

        function test_activityItemAnnouncesVisibleText(data)
        {
            tryVerify(() => accessibilityActivityView.itemAtIndex(data.index) !== null);
            const item = accessibilityActivityView.itemAtIndex(data.index);
            compare(item.Accessible.name, data.name);
            compare(item.Accessible.description, data.description);
        }

        function test_dismissButtonHasAccessibleName()
        {
            tryVerify(() => accessibilityActivityView.itemAtIndex(2) !== null);
            const dismissButton = findChild(accessibilityActivityView.itemAtIndex(2), "dismissActionButton");
            verify(dismissButton);
            verify(dismissButton.visible);
            compare(dismissButton.Accessible.name, "Dismiss");
        }

        function test_fileDetailsButtonHasAccessibleName()
        {
            tryVerify(() => accessibilityActivityView.itemAtIndex(2) !== null);
            const fileDetailsButton = findChild(accessibilityActivityView.itemAtIndex(2), "fileDetailsButton");
            verify(fileDetailsButton);
            verify(fileDetailsButton.visible);
            compare(fileDetailsButton.Accessible.name, "Open file details");
        }

        // The buttons of an entry are reached through its context menu, not as tab stops of their own.
        function test_entryButtonsAreNotTabStops()
        {
            tryVerify(() => accessibilityActivityView.itemAtIndex(2) !== null);
            const item = accessibilityActivityView.itemAtIndex(2);
            compare(findChild(item, "dismissActionButton").focusPolicy, Qt.NoFocus);
            compare(findChild(item, "fileDetailsButton").focusPolicy, Qt.NoFocus);
        }

        function test_contextMenuOffersEntryActions()
        {
            tryVerify(() => accessibilityActivityView.itemAtIndex(2) !== null);
            const item = accessibilityActivityView.itemAtIndex(2);
            const menu = item.ContextMenu.menu;
            verify(menu);
            compare(menu.count, 2);
            compare(menu.itemAt(0).text, "File details");
            compare(menu.itemAt(1).text, "Dismiss");
            // An entry without actions has no menu.
            compare(accessibilityActivityView.itemAtIndex(0).ContextMenu.menu, null);

            testRoot.Window.window.requestActivate();
            item.forceActiveFocus();
            tryVerify(() => item.activeFocus);
            keyClick(Qt.Key_F10, Qt.ShiftModifier);
            tryCompare(menu, "opened", true);
            compare(menu.parent, item);
            compare(menu.x, 0);
            compare(menu.y, item.height);
            compare(menu.currentIndex, 0);
            verify(menu.itemAt(0).activeFocus);
            menu.close();
            tryCompare(menu, "opened", false);
        }

        function test_textFieldInEntryKeepsShiftF10()
        {
            tryVerify(() => accessibilityActivityView.itemAtIndex(3) !== null);
            const item = accessibilityActivityView.itemAtIndex(3);
            const menu = item.ContextMenu.menu;
            verify(menu);
            item.isTalkReplyOptionVisible = true;
            const replyField = findChild(item, "talkReplyTextFieldLoader").item;
            verify(replyField);
            tryVerify(() => replyField.visible);

            // On the offscreen platform, a closed popup window of an earlier test stays the focus window.
            testRoot.Window.window.requestActivate();
            replyField.forceActiveFocus();
            tryVerify(() => replyField.activeFocus);
            keyClick(Qt.Key_F10, Qt.ShiftModifier);
            verify(!menu.visible);
            item.isTalkReplyOptionVisible = false;
        }
    }

    QtObject {
        id: emptyActivityModel

        readonly property int count: 0
        readonly property int maxActionButtons: 3
    }

    ActivityList {
        id: keyboardActivityList

        y: 600
        width: 400
        height: 300
        model: fakeActivityModel
    }

    ActivityList {
        id: emptyActivityList

        y: 900
        width: 400
        height: 300
        model: emptyActivityModel
    }

    SignalSpy {
        id: activityItemClickedSpy

        target: keyboardActivityList
        signalName: "activityItemClicked"
    }

    TestCase {
        name: "ActivityListKeyboard"
        when: windowShown

        property var view

        function init()
        {
            // Windows of earlier tests can still be active.
            testRoot.Window.window.requestActivate();
            tryVerify(() => testRoot.Window.active);
            view = findChild(keyboardActivityList, "activityListView");
            verify(view);
            tryCompare(view, "count", fakeActivityModel.count);
            view.currentIndex = -1;
            testRoot.forceActiveFocus();
            verify(!view.activeFocus);
        }

        function test_enteringListFocusesEntry()
        {
            verify(view.activeFocusOnTab);
            view.forceActiveFocus(Qt.TabFocusReason);
            compare(view.currentIndex, 0);
            tryVerify(() => view.currentItem !== null && view.currentItem.activeFocus);

            keyClick(Qt.Key_Down);
            compare(view.currentIndex, 1);
            verify(view.currentItem.activeFocus);
        }

        // Registering Shift+F10 keeps Qt from passing it on to Windows, which would enter the window menu mode.
        function test_focusedEntryOwnsShiftF10()
        {
            view.forceActiveFocus(Qt.TabFocusReason);
            tryVerify(() => view.currentItem !== null && view.currentItem.activeFocus);
            const shortcut = findChild(view.currentItem, "activityActionsShortcut");
            verify(shortcut);
            compare(shortcut.sequence, "Shift+F10");
            verify(shortcut.enabled);
            verify(!findChild(view.itemAtIndex(1), "activityActionsShortcut").enabled);
        }

        function test_spaceActivatesFocusedEntry()
        {
            activityItemClickedSpy.clear();
            view.forceActiveFocus(Qt.TabFocusReason);
            tryVerify(() => view.currentItem !== null && view.currentItem.activeFocus);

            keyClick(Qt.Key_Space);
            compare(activityItemClickedSpy.count, 1);
        }

        // Without a tab stop, an empty activity list sounds the same as a broken one.
        function test_emptyListIsNamedTabStop()
        {
            const emptyView = findChild(emptyActivityList, "activityListView");
            verify(emptyView);
            compare(emptyView.count, 0);
            verify(emptyView.activeFocusOnTab);
            compare(emptyView.Accessible.description, "No activities yet");
            emptyView.forceActiveFocus(Qt.TabFocusReason);
            compare(emptyView.currentIndex, -1);
        }
    }
}
