/*
    SPDX-License-Identifier: GPL-2.0-or-later
    SPDX-FileCopyrightText: 2021 Mathis Brüchert <mbb-mail@gmx.de>
    SPDX-FileCopyrightText: 2026 Valentyn Bondarenko <bondarenko@vivaldi.net>
*/

#include <KAboutData>
#ifdef HAVE_KCRASH
#include <KCrash>
#endif
#include <KIconTheme>
#include <KLocalizedContext>
#include <KLocalizedString>
#if defined(Q_OS_LINUX) && !defined(Q_OS_ANDROID)
#include <KWindowEffects>
#endif
#include <KirigamiAppDefaults>
#ifndef Q_OS_ANDROID
#include <QApplication>
#endif
#include <QCommandLineParser>
#include <QFile>
#include <QFontDatabase>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QUrl>
#include <QtSystemDetection>

#include "../marknote-version.h"
#include "colorschemer.h"
#include "sketchhistory.h"
#include <marknotesettings.h>

#include "commands/commandmanager.h"
#include "mdtreemodel/treeitem.h"
#include "mermaid/jsenginemermaidrenderer.h"
#include "mermaid/mermaidimageprovider.h"

#include <md4qt/config-md4qt.h>

#ifdef HAVE_KRUNNER
#include "runner.h"
#include <QDBusConnection>
#include <QDBusError>
#endif

#include <KLocalizedQmlContext>

#ifdef Q_OS_WINDOWS
#include <Windows.h>
#endif

#ifdef WITH_BREEZEICONS_LIB
#include <BreezeIcons>
#endif

using namespace Qt::Literals::StringLiterals;

void setupAboutAuthors(KAboutData &about)
{
    about.addAuthor(i18n("Mathis Brüchert"),
                    i18n("Maintainer"),
                    u"mbb@kaidan.im"_s,
                    u"https://invent.kde.org/mbruchert"_s,
                    QUrl(u"https://gravatar.com/avatar/f9c35f242fe79337bf8746ca9fccc189?size=256.png"_s));

    about.addAuthor(i18n("Carl Schwan"), i18n("Maintainer"), u"carl@carlschwan.eu"_s, u"https://carlschwan.eu"_s, QUrl(u"https://carlschwan.eu/avatar.png"_s));

    about.addAuthor(i18n("Valentyn Bondarenko"),
                    i18n("Maintainer"),
                    u"bondarenko@vivaldi.net"_s,
                    u"https://invent.kde.org/hunterx"_s,
                    QUrl(u"https://invent.kde.org/uploads/-/system/user/avatar/14675/avatar.png?width=256"_s));
}

void setupAboutCredits(KAboutData &about)
{
    about.addCredit(i18n("Justin Zobel"),
                    i18n("Flatpak support"),
                    u"justin.zobel@gmail.com"_s,
                    u"https://invent.kde.org/justinzobel"_s,
                    QUrl(u"https://invent.kde.org/uploads/-/system/user/avatar/1157/avatar.png?width=256"_s));

    about.addCredit(i18n("Shubham Shinde"),
                    i18n("Table of Contents"),
                    u"shindeshubham0520@gmail.com"_s,
                    u"https://invent.kde.org/shub"_s,
                    QUrl(u"https://invent.kde.org/uploads/-/system/user/avatar/17419/avatar.png?width=256"_s));

    about.addCredit(i18n("Siddharth Chopra"),
                    i18n("Source Mode"),
                    u"contact.sid.chopra@gmail.com"_s,
                    u"https://invent.kde.org/users/siddharthc"_s,
                    QUrl(u"https://invent.kde.org/uploads/-/system/user/avatar/22002/avatar.png?width=256"_s));

    about.addCredit(i18n("Prayag Jain"),
                    i18n("Block Editor"),
                    u"prayagjain2@gmail.com"_s,
                    u"https://invent.kde.org/prayag"_s,
                    QUrl(u"https://invent.kde.org/uploads/-/system/user/avatar/4468/avatar.png?width=256"_s));

    about.addCredit(i18n("Joshua Goins"),
                    i18n("Bug fixes"),
                    u"josh@redstrate.com"_s,
                    u"https://invent.kde.org/redstrate"_s,
                    QUrl(u"https://invent.kde.org/uploads/-/system/user/avatar/5782/avatar.png?width=256"_s));

    about.addCredit(i18n("Laurent Montel"), i18n("Bug fixes"), u"montel@kde.org"_s, u"https://invent.kde.org/mlaurent"_s);

    about.addCredit(i18n("Divyanshu"), i18n("Mermaid diagram support"), u"divyanshuchandra9027@gmail.com"_s, u"https://invent.kde.org/DivyanshuVortex"_s);
}

int main(int argc, char *argv[])
{
#ifdef Q_OS_ANDROID
    QGuiApplication app(argc, argv);
#else
    QApplication app(argc, argv);
#endif

    KirigamiAppDefaults::apply(&app);

#ifdef WITH_BREEZEICONS_LIB
    BreezeIcons::initIcons();
#endif

    KLocalizedString::setApplicationDomain("marknote");
    QGuiApplication::setWindowIcon(QIcon::fromTheme(u"org.kde.marknote"_s));

    KAboutData about(u"marknote"_s,
                     i18nc("Application name", "Marknote"),
                     QStringLiteral(MARKNOTE_VERSION_STRING),
                     i18n("Note taking application"),
                     KAboutLicense::GPL_V2,
                     i18n("© 2023–2026 Mathis Brüchert"));

    setupAboutAuthors(about);
    setupAboutCredits(about);

    about.addComponent(u"md4qt"_s,
                       i18n("Markdown parsing library"),
                       QStringLiteral(MD4QT_VERSION_STRING),
                       u"https://invent.kde.org/libraries/md4qt"_s,
                       KAboutLicense::MIT);

    about.addComponent(u"Pele"_s, i18n("Diagram rendering library"), u"1.13.0"_s, u"https://github.com/obsidianmd/pele"_s, KAboutLicense::MIT);
    about.addComponent(u"MathJax"_s, i18n("Mathematical notation rendering library"), u"3.2.2"_s, u"https://www.mathjax.org"_s, KAboutLicense::Apache_V2);

    KAboutData::setApplicationData(about);

#ifdef HAVE_KCRASH
    KCrash::initialize();
#endif

    ColorSchemer colorScheme;
    if (!Config::self()->colorScheme().isEmpty()) {
        colorScheme.apply(Config::self()->colorScheme());
    }

    QCommandLineParser parser;
    about.setupCommandLine(&parser);
    parser.process(app);
    about.processCommandLine(&parser);

    QQmlApplicationEngine engine;
    KLocalization::setupLocalizedContext(&engine);
    JsEngineMermaidRenderer::instance();
    engine.addImageProvider(u"mermaid"_s, new MermaidImageProvider());
    engine.addImageProvider(u"math"_s, new MermaidImageProvider());

    qRegisterMetaType<Stroke>("Stroke");
    qmlRegisterUncreatableType<TreeItem>("org.kde.marknote", 1, 0, "TreeItem", u"TreeItem should not be created in QML"_s);

    engine.rootContext()->setContextProperty(u"appFontList"_s, QFontDatabase::families());

    CommandManager commandManager;
    qmlRegisterSingletonInstance<CommandManager>("org.kde.marknote", 1, 0, "CommandManager", &commandManager);

#ifdef HAVE_KRUNNER
    qmlRegisterType<Runner>("org.kde.marknote", 1, 0, "Runner");
    Runner *runner = new Runner(&app);
    qmlRegisterSingletonInstance<Runner>("org.kde.marknote", 1, 0, "KRunner", runner);

#if !defined(Q_OS_ANDROID)
    if (QDBusConnection::sessionBus().registerService(u"org.kde.marknote"_s)) {
        QDBusConnection::sessionBus().registerObject(u"/NotebookRunner"_s, u"org.kde.krunner1"_s, runner, QDBusConnection::ExportAllContents);
    }
#endif
#endif

    if (parser.positionalArguments().length() > 0) {
        QUrl url(parser.positionalArguments()[0]);
        const auto path = url.isLocalFile() ? url.toLocalFile() : parser.positionalArguments()[0];

        if (QFile::exists(path)) {
            engine.rootContext()->setContextProperty(u"cliNoteName"_s, path.split(QLatin1Char('/')).last().replace(u".md"_s, QString{}));
            engine.rootContext()->setContextProperty(u"cliNoteFullPath"_s, QUrl::fromLocalFile(path));
        }
        engine.loadFromModule(u"org.kde.marknote"_s, u"MainEditor"_s);
    } else {
        engine.loadFromModule(u"org.kde.marknote"_s, u"Main"_s);
    }

    if (engine.rootObjects().isEmpty()) {
        return -1;
    }

    QWindow *window = qobject_cast<QWindow *>(engine.rootObjects().first());
    if (window) {
#if defined(Q_OS_LINUX) && !defined(Q_OS_ANDROID)
        KWindowEffects::enableBlurBehind(window, Config::useTranslucentBackground());

        QObject::connect(Config::self(), &Config::useTranslucentBackgroundChanged, window, [window]() {
            KWindowEffects::enableBlurBehind(window, Config::useTranslucentBackground());
        });
#endif
    }

    return app.exec();
}
