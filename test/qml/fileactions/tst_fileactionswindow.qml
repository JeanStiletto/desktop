/*
 * SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick
import QtTest

import "../../../src/gui/integration"

Item {
    id: testRoot

    width: 100
    height: 100

    Component {
        id: windowComponent

        FileActionsWindow {
            shortLocalPath: "report.odt"
        }
    }

    TestCase {
        name: "FileActionsWindow"
        when: windowShown

        property var window
        property var view
        property var model

        function init() {
            window = createTemporaryObject(windowComponent, testRoot)
            verify(window)
            window.requestActivate()
            tryCompare(window, "active", true)
            view = findChild(window.contentItem, "fileActionsView")
            model = findChild(window, "fileActionsModel")
            verify(view)
            verify(model)
            tryCompare(view, "count", 2)
        }

        function test_buttonsAreNamed() {
            compare(findChild(window.contentItem, "fileActionsCloseButton").Accessible.name, "Close")
            compare(findChild(window.contentItem, "fileActionsResponseButton").Accessible.name, "Request sent")
        }

        function test_responseNameWithoutMarkup() {
            model.responseLabel = "<b>Summary</b> saved in <a href=\"https://example.com\">Documents</a>"
            compare(findChild(window.contentItem, "fileActionsResponseButton").Accessible.name, "Summary saved in Documents")
        }

        // ItemDelegate entries are never tab stops, so the list itself has to be one.
        function test_listIsNamedTabStop() {
            verify(view.activeFocusOnTab)
            compare(view.Accessible.name, "Actions")
            view.forceActiveFocus(Qt.TabFocusReason)
            tryVerify(() => view.currentItem !== null && view.currentItem.activeFocus)
            compare(view.currentIndex, 0)
            keyClick(Qt.Key_Down)
            compare(view.currentIndex, 1)
            verify(view.currentItem.activeFocus)
        }

        function test_spaceTriggersAction() {
            view.forceActiveFocus(Qt.TabFocusReason)
            tryVerify(() => view.currentItem !== null && view.currentItem.activeFocus)
            keyClick(Qt.Key_Down)
            keyClick(Qt.Key_Space)
            compare(model.lastRequest, 1)
        }

        function test_closeButtonReactsToSpace() {
            const button = findChild(window.contentItem, "fileActionsCloseButton")
            const closedSpy = createTemporaryObject(signalSpyComponent, testRoot, { target: window, signalName: "closing" })
            button.forceActiveFocus(Qt.TabFocusReason)
            keyClick(Qt.Key_Space)
            compare(closedSpy.count, 1)
        }

        function test_responseButtonReactsToSpace() {
            const button = findChild(window.contentItem, "fileActionsResponseButton")
            const closedSpy = createTemporaryObject(signalSpyComponent, testRoot, { target: window, signalName: "closing" })
            button.forceActiveFocus(Qt.TabFocusReason)
            keyClick(Qt.Key_Space)
            compare(closedSpy.count, 1)
        }
    }

    Component {
        id: signalSpyComponent

        SignalSpy {}
    }
}
