/*
 * SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls.Basic as BasicControls
import QtQuick.Layouts
import Style
import "../../tray"

BasicControls.AbstractButton {
    id: root

    property alias title: titleLabel.text
    property alias description: descriptionLabel.text
    property string iconSource: ""
    property bool selected: false
    readonly property color primaryTextColor: Style.wizardPrimaryText
    readonly property color hintTextColor: Style.wizardSecondaryText

    // Arrow keys stay inside the group and only move focus: activating a row can open a dialog.
    function focusNeighbour(forward) {
        const next = root.nextItemInFocusChain(forward)
        if (next && next.parent === root.parent) {
            next.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason)
        }
    }

    implicitHeight: descriptionLabel.text === ""
        ? 42
        : Math.max(56, 2 * root.padding + titleLabel.implicitHeight + descriptionLabel.implicitHeight)
    padding: 10
    // AbstractButton reports checked to assistive technology. The row is not checkable, so a click does not toggle it.
    checked: root.selected

    Accessible.role: Accessible.RadioButton
    Accessible.name: root.title
    Accessible.description: root.description
    Accessible.checkable: true
    Accessible.checked: root.selected

    Keys.onUpPressed: root.focusNeighbour(false)
    Keys.onDownPressed: root.focusNeighbour(true)

    background: Rectangle {
        radius: 6
        border.width: root.visualFocus ? Style.thickBorderWidth : Style.normalBorderWidth
        border.color: !root.enabled ? Style.wizardRowDisabledBorder
            : root.visualFocus ? Style.ncBlue
            : root.selected ? Style.wizardSelectedBorder
            : Style.wizardRowBorder
        color: !root.enabled ? Style.wizardRowDisabledBackground : root.selected
            ? Style.wizardSelectedBackground
            : Style.wizardRowBackground
    }

    contentItem: RowLayout {
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18
            Layout.alignment: Qt.AlignVCenter
            radius: width / 2
            border.width: 2
            border.color: root.enabled ? Style.wizardRadioAccent : Style.wizardRadioDisabled
            color: "transparent"

            Rectangle {
                anchors.centerIn: parent
                width: 8
                height: 8
                radius: width / 2
                color: Style.wizardRadioAccent
                visible: root.selected && root.enabled
            }
        }

        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter

            EnforcedPlainTextLabel {
                id: titleLabel
                Layout.fillWidth: true
                color: root.enabled ? root.primaryTextColor : root.hintTextColor
                font.bold: true
                font.pixelSize: Style.pixelSize + 1
                elide: Text.ElideRight
            }

            EnforcedPlainTextLabel {
                id: descriptionLabel
                visible: text !== ""
                Layout.fillWidth: true
                color: root.hintTextColor
                font.pixelSize: Style.pixelSize
                wrapMode: Text.WordWrap
                maximumLineCount: 4
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
}
