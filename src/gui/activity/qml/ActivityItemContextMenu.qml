/*
 * SPDX-FileCopyrightText: 2022 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQml
import QtQuick
import QtQuick.Controls
import "../../tray"

AutoSizingMenu {
    id: root

    // The actions as { text, trigger } objects.
    property var actions: []

    // Keyboard users land on the first action instead of the unnamed menu.
    onOpened: currentIndex = 0

    Repeater {
        model: root.actions

        delegate: MenuItem {
            required property var modelData

            text: modelData.text
            onTriggered: modelData.trigger()
        }
    }
}
