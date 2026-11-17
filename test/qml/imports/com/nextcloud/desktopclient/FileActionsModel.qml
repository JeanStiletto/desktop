/*
 * SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQml.Models

ListModel {
    objectName: "fileActionsModel"

    property var accountState
    property string localPath
    property var fileId
    property string remoteItemPath
    property string fileIcon
    property string responseLabel: "Request sent"
    property string responseUrl
    property int lastRequest: -1

    function createRequest(row) {
        lastRequest = row
    }

    ListElement { name: "Convert to PDF"; actionIcon: "" }
    ListElement { name: "Summarize"; actionIcon: "" }
}
