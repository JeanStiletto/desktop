/*
 * SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

#include "account.h"
#include "caseclashfilenamedialog.h"
#include "common/vfs.h"
#include "conflictdialog.h"
#include "folder.h"
#include "selectivesyncdialog.h"
#include "syncenginetestutils.h"
#include "ui_foldercreationdialog.h"
#include "ui_invalidfilenamedialog.h"
#include "ui_passwordinputdialog.h"
#include "ui_proxyauthdialog.h"

#include <QAccessible>
#include <QDialog>
#include <QTemporaryDir>
#include <QToolButton>
#include <QTreeWidget>
#include <QtTest>

#include <memory>

using namespace OCC;
using namespace Qt::StringLiterals;

class TestDialogAccessibility : public QObject
{
    Q_OBJECT

private:
    static QString accessibleName(QWidget *widget)
    {
        const auto accessible = QAccessible::queryAccessibleInterface(widget);
        return accessible ? accessible->text(QAccessible::Name) : QString();
    }

    static void verifyName(const QWidget &parent, const QString &objectName, const QString &expectedName)
    {
        const auto widget = parent.findChild<QWidget *>(objectName);
        QVERIFY2(widget, qPrintable(objectName));
        QCOMPARE(accessibleName(widget), expectedName);
    }

    // For dialogs whose names come from the .ui form alone, the generated form is enough.
    template<typename Form>
    static void verifyFormName(const QString &objectName, const QString &expectedName)
    {
        QDialog dialog;
        Form form;
        form.setupUi(&dialog);
        verifyName(dialog, objectName, expectedName);
    }

private Q_SLOTS:
    void namesConflictDialogPreviewButtons()
    {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());

        ConflictDialog dialog;
        dialog.setBaseFilename(dir.filePath(u"report.txt"_s));
        dialog.setLocalVersionFilename(dir.filePath(u"report.txt"_s));
        dialog.setRemoteVersionFilename(dir.filePath(u"report (conflicted copy).txt"_s));

        verifyName(dialog, u"localVersionButton"_s, u"Open local version"_s);
        verifyName(dialog, u"remoteVersionButton"_s, u"Open server version"_s);
    }

    void namesCaseClashDialogControls()
    {
        QTemporaryDir localDir;
        QVERIFY(localDir.isValid());

        auto fakeQnam = std::make_unique<FakeQNAM>(FileInfo{});
        auto account = Account::create();
        account->setCredentials(new FakeCredentials{fakeQnam.get()});
        account->setUrl(QUrl(u"http://example.com/owncloud"_s));
        const auto accountState = AccountStatePtr(new FakeAccountState(account));

        FolderDefinition definition;
        definition.localPath = localDir.path();
        definition.journalPath = u"sync.db"_s;
        definition.targetPath = u"/"_s;
        definition.alias = u"folder"_s;
        Folder folder(definition, accountState.data(), createVfsFromPlugin(Vfs::Off));

        {
            CaseClashFilenameDialog dialog(account, &folder, folder.path() + u"Report.txt"_s, folder.path() + u"report (case clash).txt"_s);

            verifyName(dialog, u"localVersionButton"_s, u"Open existing file"_s);
            verifyName(dialog, u"remoteVersionButton"_s, u"Open clashing file"_s);
            verifyName(dialog, u"filenameLineEdit"_s, u"Please enter a new name for the clashing file:"_s);
        }

        QCoreApplication::sendPostedEvents(nullptr, QEvent::DeferredDelete);
        QCoreApplication::processEvents();
    }

    void namesInvalidFilenameField()
    {
        verifyFormName<Ui::InvalidFilenameDialog>(u"filenameLineEdit"_s, u"Please enter a new name for the file:"_s);
    }

    void namesFolderCreationField()
    {
        verifyFormName<Ui::FolderCreationDialog>(u"newFolderNameEdit"_s, u"Folder name"_s);
    }

    void namesSharePasswordField()
    {
        verifyFormName<Ui::PasswordInputDialog>(u"passwordLineEdit"_s, u"Please enter a password for your share:"_s);
    }

    void namesProxyAuthenticationFields()
    {
        verifyFormName<Ui::ProxyAuthDialog>(u"usernameEdit"_s, u"Username:"_s);
        verifyFormName<Ui::ProxyAuthDialog>(u"passwordEdit"_s, u"Password:"_s);
    }

    void namesSelectiveSyncFolderTree()
    {
        const auto account = Account::create();
        account->setUrl(QUrl(u"https://cloud.example.com"_s));

        SelectiveSyncWidget widget(account);
        const auto folderTree = widget.findChild<QTreeWidget *>();
        QVERIFY(folderTree);
        QCOMPARE(accessibleName(folderTree), u"Deselect remote folders you do not wish to synchronize."_s);
    }
};

QTEST_MAIN(TestDialogAccessibility)
#include "testdialogaccessibility.moc"
