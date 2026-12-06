/*
 * SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

#include "account.h"
#include "sslbutton.h"
#include "testhelper.h"

#include <QAccessible>
#include <QtTest>

using namespace OCC;
using namespace Qt::StringLiterals;

class TestSslButton : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void namesButtonAfterConnectionSecurity_data()
    {
        QTest::addColumn<QUrl>("url");
        QTest::addColumn<QString>("expectedNameStart");

        QTest::newRow("encrypted") << QUrl(u"https://cloud.example.com"_s) << u"This connection is encrypted"_s;
        QTest::newRow("not encrypted") << QUrl(u"http://cloud.example.com"_s) << u"This connection is NOT secure"_s;
    }

    void namesButtonAfterConnectionSecurity()
    {
        QFETCH(QUrl, url);
        QFETCH(QString, expectedNameStart);

        const auto account = Account::create();
        account->setUrl(url);
        FakeAccountState accountState(account);

        SslButton button;
        button.updateAccountState(&accountState);

        const auto accessible = QAccessible::queryAccessibleInterface(&button);
        QVERIFY(accessible);
        const auto name = accessible->text(QAccessible::Name);
        QVERIFY2(name.startsWith(expectedNameStart), qPrintable(name));
        QVERIFY2(!name.endsWith(u'\n'), qPrintable(name));
    }
};

QTEST_MAIN(TestSslButton)
#include "testsslbutton.moc"
