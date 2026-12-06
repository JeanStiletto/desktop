/*
 * SPDX-FileCopyrightText: 2025 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

#include <QtTest>
#include <QStandardPaths>
#include <QAbstractItemModelTester>

#include "accountstate.h"
#include "folderman.h"
#include "folderstatusdelegate.h"
#include "folderstatusmodel.h"
#include "logger.h"
#include "syncenginetestutils.h"
#include "testhelper.h"

using namespace OCC;
using namespace OCC::Utility;
using namespace Qt::StringLiterals;

class TestFolderStatusModel : public QObject
{
    Q_OBJECT

    QPointer<FolderMan> _folderMan;

    // Adds the fake folder as sync folder of a connected account; nullptr on failure.
    static FakeAccountState *addSyncFolder(FakeFolder &fakeFolder)
    {
        const auto account = fakeFolder.account();
        account->setCredentials(new FakeCredentials{fakeFolder.networkAccessManager()});
        account->setUrl(QUrl(u"owncloud://somehost/owncloud"_s));
        const auto accountState = new FakeAccountState(account);

        auto folderDef = folderDefinition(fakeFolder.localPath());
        folderDef.targetPath = "";
        return FolderMan::instance()->addFolder(accountState, folderDef) ? accountState : nullptr;
    }

private Q_SLOTS:
    void initTestCase()
    {
        Logger::instance()->setLogFlush(true);
        Logger::instance()->setLogDebug(true);

        QStandardPaths::setTestModeEnabled(true);

        _folderMan = FolderMan::instance();
    }

    void cleanup()
    {
        FolderMan::instance()->unloadAndDeleteAllFolders();
    }

    void startModel()
    {
        FakeFolder fakeFolder{FileInfo::A12_B12_C12_S12()};

        const auto account = fakeFolder.account();
        const auto capabilities = QVariantMap {
                                              {QStringLiteral("end-to-end-encryption"), QVariantMap {
                                                                                            {QStringLiteral("enabled"), true},
                                                                                            {QStringLiteral("api-version"), QString::number(2.0)},
                                                                                            }},
                                              };
        account->setCapabilities(capabilities);
        const auto accountState = addSyncFolder(fakeFolder);
        QVERIFY(accountState);
        QVERIFY(accountState->isConnected());

        FolderStatusModel test;
        test.setAccountState(accountState);

        QSKIP("Initial test implementation is known to be broken");
        QAbstractItemModelTester modeltester(&test);

        test.fetchMore({});
    }

    void namesCustomPaintedRows()
    {
        FakeFolder fakeFolder{FileInfo::A12_B12_C12_S12()};
        const auto accountState = addSyncFolder(fakeFolder);
        QVERIFY(accountState);

        FolderStatusModel model;
        model.setAccountState(accountState);
        QCOMPARE(model.rowCount(), 2);

        const auto folderRow = model.index(0, 0);
        const auto name = model.data(folderRow, Qt::AccessibleTextRole).toString();
        const auto header = model.data(folderRow, FolderStatusDelegate::HeaderRole).toString();
        const auto path = model.data(folderRow, FolderStatusDelegate::FolderPathRole).toString();
        QCOMPARE(name, u"%1, %2"_s.arg(header, path));

        const auto status = model.data(folderRow, Qt::ToolTipRole).toString().section(u'\n', 0, 0);
        QVERIFY(!status.isEmpty());
        QCOMPARE(model.data(folderRow, Qt::AccessibleDescriptionRole).toString().section(u'\n', 0, 0), status);

        const auto addFolderRow = model.index(1, 0);
        QVERIFY(model.data(addFolderRow, FolderStatusDelegate::AddButton).toBool());
        QCOMPARE(model.data(addFolderRow, Qt::AccessibleTextRole).toString(), u"Add Folder Sync Connection"_s);
    }
};

QTEST_MAIN(TestFolderStatusModel)
#include "testfolderstatusmodel.moc"
