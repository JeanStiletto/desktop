/*
 * SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick
import QtTest

import "../../../src/gui"

Item {
    id: testRoot

    width: 400
    height: 100

    Component {
        id: fileInfoComponent

        ConflictItemFileInfo {
            width: 400
            height: 80
            itemVersionLabel: "Local version"
            itemDateLabel: "today"
            itemFileSizeLabel: "12 KB"
        }
    }

    TestCase {
        name: "ConflictItemFileInfo"
        when: windowShown

        function test_selectionCheckBoxIsNamedAfterVersion() {
            const fileInfo = createTemporaryObject(fileInfoComponent, testRoot)
            verify(fileInfo)
            const checkBox = findChild(fileInfo, "conflictVersionCheckBox")
            verify(checkBox)
            compare(checkBox.Accessible.name, "Local version")
            compare(checkBox.Accessible.description, "today, 12 KB")
        }
    }
}
