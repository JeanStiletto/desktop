/*
 * SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

#include "gui/activity/activitylistmodel.h"
#include "gui/activity/sortedactivitylistmodel.h"
#include "gui/fileactivitylistmodel.h"
#include "gui/filedetails/datefieldbackend.h"
#include "gui/filedetails/filedetails.h"
#include "gui/filedetails/shareemodel.h"
#include "gui/filedetails/sharemodel.h"
#include "gui/filedetails/sortedsharemodel.h"
#include "gui/sharee.h"
#include "gui/tray/svgimageprovider.h"
#include "gui/tray/usermodel.h"
#include "theme.h"

#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQmlExpression>
#include <QQuickItem>
#include <QStandardPaths>
#include <QTest>

#include <memory>

using namespace OCC;
using namespace Qt::StringLiterals;

/**
 * @brief Accessibility tests for the file details dialog, which is still used for
 * sharing when the server has no unified sharing capability.
 */
class TestFileDetailsAccessibility : public QObject
{
    Q_OBJECT

private:
    // Own engine, destroyed in cleanupTestCase(): images still loading when QApplication is
    // destroyed would abort the process, and the tray engine outlives the application.
    std::unique_ptr<QQmlEngine> _engine;

    // Reads a QML Accessible attached property of an item, e.g. "name" or "role".
    static QString accessibleProperty(QObject *object, const QString &property)
    {
        auto expression = QQmlExpression(qmlContext(object), object, u"Accessible."_s + property);
        const auto value = expression.evaluate();
        if (expression.hasError()) {
            qWarning() << expression.error();
        }
        return value.toString();
    }

private Q_SLOTS:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);

        Q_INIT_RESOURCE(resources);
        Q_INIT_RESOURCE(theme);
        // Same registrations as ownCloudGui for the types the file details QML uses.
        qmlRegisterSingletonInstance("com.nextcloud.desktopclient", 1, 0, "UserModel", UserModel::instance());
        qmlRegisterSingletonInstance("com.nextcloud.desktopclient", 1, 0, "Theme", Theme::instance());
        qmlRegisterType<ActivityListModel>("com.nextcloud.desktopclient", 1, 0, "ActivityListModel");
        qmlRegisterType<FileActivityListModel>("com.nextcloud.desktopclient", 1, 0, "FileActivityListModel");
        qmlRegisterType<SortedActivityListModel>("com.nextcloud.desktopclient", 1, 0, "SortedActivityListModel");
        qmlRegisterType<Quick::DateFieldBackend>("com.nextcloud.desktopclient", 1, 0, "DateFieldBackend");
        qmlRegisterType<FileDetails>("com.nextcloud.desktopclient", 1, 0, "FileDetails");
        qmlRegisterType<ShareModel>("com.nextcloud.desktopclient", 1, 0, "ShareModel");
        qmlRegisterType<ShareeModel>("com.nextcloud.desktopclient", 1, 0, "ShareeModel");
        qmlRegisterType<SortedShareModel>("com.nextcloud.desktopclient", 1, 0, "SortedShareModel");
        qmlRegisterUncreatableType<Sharee>("com.nextcloud.desktopclient", 1, 0, "sharee", u"Access to Type enum"_s);

        // Same import paths and icon provider as Systray::createTrayEngine().
        _engine = std::make_unique<QQmlEngine>();
        _engine->addImportPath(QCoreApplication::applicationDirPath() + u"/qml"_s);
        _engine->addImportPath(u"qrc:/qml/theme"_s);
        _engine->addImageProvider(u"svgimage-custom-color"_s, new Ui::SvgImageProvider);
    }

    void cleanupTestCase()
    {
        _engine.reset();
    }

    void namesShareLinkButtons_data()
    {
        QTest::addColumn<int>("shareType");
        QTest::addColumn<QString>("buttonObjectName");
        QTest::addColumn<QString>("expectedName");

        QTest::newRow("create link") << int(ShareModel::ShareTypePlaceholderLink) << u"createLinkShareButton"_s << u"Create a new share link"_s;
        QTest::newRow("copy link") << int(ShareModel::ShareTypeLink) << u"copyShareLinkButton"_s << u"Copy share link"_s;
        QTest::newRow("copy internal link") << int(ShareModel::ShareTypeInternalLink) << u"copyShareLinkButton"_s << u"Copy share link"_s;
        QTest::newRow("edit share") << int(ShareModel::ShareTypeLink) << u"shareDetailsButton"_s << u"Edit share"_s;
    }

    void namesShareLinkButtons()
    {
        QFETCH(int, shareType);
        QFETCH(QString, buttonObjectName);
        QFETCH(QString, expectedName);

        const auto engine = _engine.get();
        QQmlComponent component(engine, QUrl(u"qrc:/qml/src/gui/filedetails/ShareDelegate.qml"_s));
        QVERIFY2(!component.isError(), qPrintable(component.errorString()));

        // ShareDelegate reads its data through the "model" context property of its list view.
        QQmlContext context(engine->rootContext());
        context.setContextProperty(u"model"_s,
                                   QVariantMap{
                                       {u"shareType"_s, shareType},
                                       {u"display"_s, u"Share link"_s},
                                       {u"link"_s, u"https://cloud.example/s/token"_s},
                                   });
        const auto delegate = std::unique_ptr<QObject>(component.create(&context));
        QVERIFY2(delegate, qPrintable(component.errorString()));

        const auto button = delegate->findChild<QObject *>(buttonObjectName);
        QVERIFY(button);
        QVERIFY(button->property("visible").toBool());
        QCOMPARE(accessibleProperty(button, u"name"_s), expectedName);
    }

    void namesInputSubmitButtons_data()
    {
        QTest::addColumn<QString>("componentUrl");

        QTest::newRow("text field") << u"qrc:/qml/src/gui/filedetails/NCInputTextField.qml"_s;
        QTest::newRow("text area") << u"qrc:/qml/src/gui/filedetails/NCInputTextArea.qml"_s;
    }

    void namesInputSubmitButtons()
    {
        QFETCH(QString, componentUrl);

        QQmlComponent component(_engine.get(), QUrl(componentUrl));
        QVERIFY2(!component.isError(), qPrintable(component.errorString()));
        const auto input = std::unique_ptr<QObject>(component.create());
        QVERIFY2(input, qPrintable(component.errorString()));

        const auto submitButton = input->property("submitButton").value<QObject *>();
        QVERIFY(submitButton);
        QCOMPARE(accessibleProperty(submitButton, u"name"_s), u"Submit"_s);
    }

    void namesShareeSearchField()
    {
        QQmlComponent component(_engine.get(), QUrl(u"qrc:/qml/src/gui/filedetails/ShareeSearchField.qml"_s));
        QVERIFY2(!component.isError(), qPrintable(component.errorString()));
        const auto field = std::unique_ptr<QObject>(component.create());
        QVERIFY2(field, qPrintable(component.errorString()));

        const auto placeholder = field->property("placeholderText").toString();
        QVERIFY(!placeholder.isEmpty());
        QCOMPARE(accessibleProperty(field.get(), u"name"_s), placeholder);

        const auto clearButton = field->findChild<QObject *>(u"clearShareeSearchButton"_s);
        QVERIFY(clearButton);
        QCOMPARE(accessibleProperty(clearButton, u"name"_s), u"Clear search"_s);
        QVERIFY(clearButton->property("focusPolicy").toInt() & Qt::TabFocus);
    }

    void namesShareDetailsFields_data()
    {
        QTest::addColumn<QString>("fieldObjectName");
        QTest::addColumn<QString>("expectedName");

        QTest::newRow("label") << u"shareLabelField"_s << u"Share label"_s;
        QTest::newRow("password") << u"sharePasswordField"_s << u"Share password"_s;
        QTest::newRow("expiration date") << u"shareExpireDateField"_s << u"Expiration date"_s;
        QTest::newRow("note") << u"shareNoteField"_s << u"Enter a note for the recipient"_s;
    }

    void namesShareDetailsFields()
    {
        QFETCH(QString, fieldObjectName);
        QFETCH(QString, expectedName);

        QQmlComponent component(_engine.get(), QUrl(u"qrc:/qml/src/gui/filedetails/ShareDetailsPage.qml"_s));
        QVERIFY2(!component.isError(), qPrintable(component.errorString()));
        const auto page = std::unique_ptr<QObject>(component.create());
        QVERIFY2(page, qPrintable(component.errorString()));

        const auto field = page->findChild<QObject *>(fieldObjectName);
        QVERIFY(field);
        QCOMPARE(accessibleProperty(field, u"name"_s), expectedName);
    }

    void namesCloseButton()
    {
        QQmlComponent component(_engine.get(), QUrl(u"qrc:/qml/src/gui/filedetails/FileDetailsPage.qml"_s));
        QVERIFY2(!component.isError(), qPrintable(component.errorString()));
        const auto page = std::unique_ptr<QObject>(component.createWithInitialProperties({{u"showCloseButton"_s, true}}));
        QVERIFY2(page, qPrintable(component.errorString()));

        const auto closeButton = page->findChild<QObject *>(u"fileDetailsCloseButton"_s);
        QVERIFY(closeButton);
        QCOMPARE(accessibleProperty(closeButton, u"name"_s), u"Close"_s);
    }

    void pagesFollowTabBar()
    {
        QQmlComponent component(_engine.get(), QUrl(u"qrc:/qml/src/gui/filedetails/FileDetailsPage.qml"_s));
        QVERIFY2(!component.isError(), qPrintable(component.errorString()));
        const auto page = std::unique_ptr<QObject>(component.create());
        QVERIFY2(page, qPrintable(component.errorString()));

        // Only the page selected in the tab bar may be visible: controls of hidden pages would
        // otherwise stay in the tab order.
        const auto pageStack = qobject_cast<QQuickItem *>(page->findChild<QObject *>(u"fileDetailsPageStack"_s));
        QVERIFY(pageStack);
        const auto pages = pageStack->childItems();
        QCOMPARE(pages.size(), 2);

        // The tab bar's arrow key navigation only changes its current index, so the pages must follow it.
        // Only the current tab is a tab stop; the arrow keys reach the other one.
        const auto tabBar = page->findChild<QObject *>(u"fileDetailsTabBar"_s);
        QVERIFY(tabBar);
        for (const auto currentIndex : {0, 1}) {
            tabBar->setProperty("currentIndex", currentIndex);
            QCOMPARE(pages.at(currentIndex)->isVisible(), true);
            QCOMPARE(pages.at(1 - currentIndex)->isVisible(), false);

            QQuickItem *currentTab = nullptr;
            QMetaObject::invokeMethod(tabBar, "itemAt", qReturnArg(currentTab), currentIndex);
            QQuickItem *otherTab = nullptr;
            QMetaObject::invokeMethod(tabBar, "itemAt", qReturnArg(otherTab), 1 - currentIndex);
            QVERIFY(currentTab && otherTab);
            QVERIFY(currentTab->property("focusPolicy").toInt() & Qt::TabFocus);
            QVERIFY(!(otherTab->property("focusPolicy").toInt() & Qt::TabFocus));
        }
    }
};

QTEST_MAIN(TestFileDetailsAccessibility)
#include "testfiledetailsaccessibility.moc"
