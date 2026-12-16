// SPDX-FileCopyrightText: 2026 Partha Pratim Gogoi
// SPDX-License-Identifier: LGPL-3.0-or-later

#include <QStandardPaths>
#include <QSvgRenderer>
#include <QTest>
#include <md4qt/parser.h>

#include "commands/commandmanager.h"
#include "math/mathhelper.h"
#include "mdoptions/mdoptions.h"
#include "mdtreemodel/mdtreemodel.h"
#include "mdtreemodel/treeitem.h"
#include "mermaid/jsenginemermaidrenderer.h"
#include "mermaid/mermaidcssflattener.h"

using namespace Qt::Literals::StringLiterals;

class MathBlockTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        Q_INIT_RESOURCE(pele);
    }

    void testParseDisplayVsInlineMath();
    void testEditMathUndoRedoAndRoundTrip();
    void testRenderDisplayMathSvg();
    void testMathHelperCacheKey();
};

void MathBlockTest::testParseDisplayVsInlineMath()
{
    auto doc = QSharedPointer<MD::Document>::create();

    const QList<TreeItem *> displayItems = TreeItem::fromMarkdown(u"$$\nE = mc^2\n$$"_s, doc);
    QCOMPARE(displayItems.size(), 1);
    QCOMPARE(displayItems.first()->type(), MDOptions::ElementType::Math);
    QCOMPARE(displayItems.first()->data().value(u"expr"_s).toString().trimmed(), u"E = mc^2"_s);
    qDeleteAll(displayItems);

    const QList<TreeItem *> inlineItems = TreeItem::fromMarkdown(u"Energy is $E = mc^2$ here."_s, doc);
    QCOMPARE(inlineItems.size(), 1);
    QCOMPARE(inlineItems.first()->type(), MDOptions::ElementType::Paragraph);
    qDeleteAll(inlineItems);
}

void MathBlockTest::testEditMathUndoRedoAndRoundTrip()
{
    QByteArray utf8 = QByteArrayLiteral("$$\nE = mc^2\n$$\n");
    QTextStream stream(utf8);
    MD::Parser parser;
    auto doc = parser.parse(stream, QString(), QString());

    MDTreeModel model;
    model.setDocument(doc);

    TreeItem *mathBlock = nullptr;
    for (int i = 0; i < model.rootItem()->childCount(); ++i) {
        if (model.rootItem()->child(i)->type() != MDOptions::ElementType::Anchor) {
            mathBlock = model.rootItem()->child(i);
            break;
        }
    }
    QVERIFY(mathBlock != nullptr);
    QCOMPARE(mathBlock->type(), MDOptions::ElementType::Math);

    CommandManager manager;
    manager.setModel(&model);

    const QString oldExpr = mathBlock->data().value(u"expr"_s).toString();
    const QString newExpr = u"\\int_0^\\infty e^{-x^2}\\,dx = \\frac{\\sqrt{\\pi}}{2}"_s;

    manager.editMath(mathBlock, oldExpr, newExpr, 0, newExpr.size());
    QCOMPARE(mathBlock->data().value(u"expr"_s).toString(), newExpr);
    QVERIFY(model.toMarkdown().contains(u"$$"_s));
    QVERIFY(model.toMarkdown().contains(u"\\frac{\\sqrt{\\pi}}{2}"_s));

    manager.undo();
    QCOMPARE(mathBlock->data().value(u"expr"_s).toString(), oldExpr);

    manager.redo();
    QCOMPARE(mathBlock->data().value(u"expr"_s).toString(), newExpr);

    TreeItem *para = TreeItem::createTreeItem(MDOptions::ElementType::Paragraph, doc);
    model.insertItem(model.rootItem(), model.rootItem()->childCount(), para);
    const int paraRow = para->row();
    manager.transformToMath(para);

    TreeItem *blankMath = model.rootItem()->child(paraRow);
    QVERIFY(blankMath != nullptr);
    QCOMPARE(blankMath->type(), MDOptions::ElementType::Math);
    QVERIFY(blankMath->data().value(u"expr"_s).toString().isEmpty());

    manager.undo();
    QCOMPARE(model.rootItem()->child(paraRow)->type(), MDOptions::ElementType::Paragraph);

    // Move to existing block below when present
    manager.moveToNextBlock(mathBlock, newExpr, 0, true);
    QCOMPARE(model.focusedBlock(), model.rootItem()->child(paraRow));

    // Create a new paragraph below when the math block is last
    TreeItem *lastBlock = model.rootItem()->child(paraRow);
    const int countBefore = model.rootItem()->childCount();
    manager.moveToNextBlock(lastBlock, QString(), 0, true);
    QCOMPARE(model.rootItem()->childCount(), countBefore + 1);
    QCOMPARE(model.focusedBlock(), model.rootItem()->child(countBefore));
}

void MathBlockTest::testRenderDisplayMathSvg()
{
    const QString latex = u"\\int_0^\\infty e^{-x^2}\\,dx = \\frac{\\sqrt{\\pi}}{2}"_s;
    const MermaidRenderResult lightRes = JsEngineMermaidRenderer::instance()->renderMathSync(latex, 12.0, u"#232629"_s);
    QVERIFY2(lightRes.success, qPrintable(lightRes.errorString));
    QVERIFY(!lightRes.svg.isEmpty());
    QVERIFY(lightRes.naturalSize.isValid());

    const QString flatLight = MermaidCssFlattener::flattenSvg(lightRes.svg, {}, false);
    QVERIFY(flatLight.contains(u"#232629"_s));
    QSvgRenderer lightRenderer(flatLight.toUtf8());
    QVERIFY2(lightRenderer.isValid(), "QSvgRenderer rejected flattened light math SVG");

    const MermaidRenderResult darkRes =
        JsEngineMermaidRenderer::instance()->renderMathSync(u"\\begin{pmatrix} a & b \\\\ c & d \\end{pmatrix}"_s, 14.0, u"#eff0f1"_s);
    QVERIFY2(darkRes.success, qPrintable(darkRes.errorString));
    const QString flatDark = MermaidCssFlattener::flattenSvg(darkRes.svg, {}, false);
    QVERIFY(flatDark.contains(u"#eff0f1"_s));
    QSvgRenderer darkRenderer(flatDark.toUtf8());
    QVERIFY2(darkRenderer.isValid(), "QSvgRenderer rejected flattened dark matrix SVG");
}

void MathBlockTest::testMathHelperCacheKey()
{
    MathHelper helper;
    QVERIFY(helper.mathId(u"   "_s, u"#000000"_s, 12.0).isEmpty());

    const QString id1 = helper.mathId(u"x^2 + y^2 = z^2"_s, u"#000000"_s, 12.0);
    const QString id2 = helper.mathId(u"x^2 + y^2 = z^2"_s, u"#ffffff"_s, 12.0);
    const QString id3 = helper.mathId(u"x^2 + y^2 = z^2"_s, u"#000000"_s, 16.0);
    QVERIFY(id1.startsWith(u"math_"_s));
    QVERIFY(id1 != id2);
    QVERIFY(id1 != id3);
}

QTEST_MAIN(MathBlockTest)
#include "mathblocktest.moc"
