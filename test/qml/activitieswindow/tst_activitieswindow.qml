/*
 * SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick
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
        }
    }

    ListView {
        id: accessibilityActivityView

        width: 400
        height: 600
        model: accessibilityActivityModel
        delegate: ActivityItem {
            width: ListView.view.width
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
                { tag: "local file", index: 2, name: "You changed report.odt", description: "Open report.odt locally" }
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
    }
}
