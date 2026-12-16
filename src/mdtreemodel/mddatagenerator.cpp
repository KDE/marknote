// SPDX-FileCopyrightText: 2026 Prayag Jain <prayagjain2@gmail.com>
// SPDX-License-Identifier: LGPL-3.0-or-later

#include "mddatagenerator.h"
#include "mdoptions/mdoptions.h"
#include <QDir>
#include <QImageReader>
#include <QRegularExpression>
#include <QUrl>
#include <md4qt/html.h>
using namespace Qt::StringLiterals;

namespace MDDataGenerator
{
namespace
{
constexpr int maxImageWidth = 512;

// Qt rich text stretches wide images to the full width of the text. Cap their
// size and keep the aspect ratio.
QString capImageWidth(const QString &html)
{
    static const QRegularExpression imgRe(u"<img\\b[^>]*>"_s);
    static const QRegularExpression srcRe(u"\\bsrc=\"([^\"]*)\""_s);

    QString result;
    qsizetype last = 0;
    auto it = imgRe.globalMatch(html);
    while (it.hasNext()) {
        const auto match = it.next();
        const auto srcMatch = srcRe.match(match.captured());
        if (!srcMatch.hasMatch()) {
            continue;
        }

        const QUrl url(srcMatch.captured(1));
        if (!url.isLocalFile()) {
            continue;
        }

        const QSize size = QImageReader(url.toLocalFile()).size();
        if (size.width() <= maxImageWidth) {
            continue;
        }

        const int height = qRound(size.height() * double(maxImageWidth) / size.width());
        result += QStringView(html).mid(last, match.capturedStart() - last);
        result += u"<img width=\"%1\" height=\"%2\""_s.arg(maxImageWidth).arg(height);
        result += QStringView(html).mid(match.capturedStart() + 4, match.capturedLength() - 4);
        last = match.capturedEnd();
    }
    result += QStringView(html).mid(last);
    return result;
}
// md4qt turns image paths that exist on disk into bare absolute paths. QML resolves those
// against its qrc base URL and cannot load them, so turn them into file URLs.
QString imagePathsToFileUrls(const QString &html)
{
    static const QRegularExpression srcRe(u"<img\\b[^>]*\\bsrc=\"([^\"]*)\""_s);

    QString result;
    qsizetype last = 0;
    auto it = srcRe.globalMatch(html);
    while (it.hasNext()) {
        const auto match = it.next();
        const QString src = match.captured(1);
        if (!QDir::isAbsolutePath(src)) {
            continue;
        }

        result += QStringView(html).mid(last, match.capturedStart(1) - last);
        result += QUrl::fromLocalFile(src).toString();
        last = match.capturedEnd(1);
    }
    result += QStringView(html).mid(last);
    return result;
}
} // namespace

void applyIntermediateData(QSharedPointer<MD::Document> to, QSharedPointer<MD::Document> from)
{
    if (!from) {
        return;
    }

    if ((to->items().isEmpty() || to->items().first()->type() != MD::ItemType::Anchor) && !from->items().isEmpty()
        && from->items().first()->type() == MD::ItemType::Anchor) {
        to->insertItem(0, from->items().at(0));
    }

    to->setAuxLabelsMap(from->auxLabelsMap());
    to->setFootnotesMap(from->footnotesMap());
    to->setLabeledHeadings(from->labeledHeadings());
    to->setLabeledLinks(from->labeledLinks());
}

QString toHtml(const QSharedPointer<MD::Item> &item, QSharedPointer<MD::Document> fullDoc)
{
    auto doc = QSharedPointer<MD::Document>::create();
    doc->appendItem(item);
    applyIntermediateData(doc, fullDoc);

    return capImageWidth(imagePathsToFileUrls(MD::toHtml(doc, false, {}, false)));
}

QString toMd(const QSharedPointer<MD::Item> &item)
{
    if (!item) {
        return QString();
    }

    QString md;
    QTextStream stream(&md);
    MD::SerialiseHelper helper;
    item->write(stream, &helper);

    while (md.endsWith(u'\n')) {
        md.chop(1);
    }

    return md;
}

QVariantMap fromHeading(const QSharedPointer<MD::Item> &item, QSharedPointer<MD::Document> fullDoc)
{
    QVariantMap map;

    const auto heading = item.dynamicCast<MD::Heading>();

    map[u"type"_s] = QVariant::fromValue(MDOptions::ElementType::Heading);
    map[u"level"_s] = heading->level();
    map[u"html"_s] = toHtml(item, fullDoc);
    map[u"md"_s] = toMd(item);

    return map;
}

QVariantMap fromParagraph(const QSharedPointer<MD::Item> &item, QSharedPointer<MD::Document> fullDoc)
{
    QVariantMap map;

    if (const auto paragraph = item.dynamicCast<MD::Paragraph>()) {
        QSharedPointer<MD::Math> displayMath;
        bool onlyDisplayMath = true;

        for (const auto &child : paragraph->items()) {
            if (child->type() == MD::ItemType::Math) {
                auto mathItem = child.dynamicCast<MD::Math>();
                if (mathItem && !mathItem->isInline() && !displayMath) {
                    displayMath = mathItem;
                    continue;
                }
                onlyDisplayMath = false;
                break;
            }
            if (child->type() == MD::ItemType::Text) {
                auto textItem = child.dynamicCast<MD::Text>();
                if (textItem && textItem->text().trimmed().isEmpty()) {
                    continue;
                }
            }
            if (child->type() == MD::ItemType::LineBreak) {
                continue;
            }
            onlyDisplayMath = false;
            break;
        }

        if (onlyDisplayMath && displayMath) {
            map[u"type"_s] = QVariant::fromValue(MDOptions::ElementType::Math);
            map[u"expr"_s] = displayMath->expr();
            map[u"md"_s] = toMd(item);
            return map;
        }
    }

    map[u"type"_s] = QVariant::fromValue(MDOptions::ElementType::Paragraph);
    map[u"html"_s] = toHtml(item, fullDoc);
    map[u"md"_s] = toMd(item);

    return map;
}

QVariantMap fromBlockquote(const QSharedPointer<MD::Item> &item)
{
    QVariantMap map;
    map[u"type"_s] = QVariant::fromValue(MDOptions::ElementType::Blockquote);
    return map;
}

QVariantMap fromListItem(const QSharedPointer<MD::Item> &item)
{
    QVariantMap map;
    map[u"type"_s] = QVariant::fromValue(MDOptions::ElementType::ListItem);

    const auto listItem = item.dynamicCast<MD::ListItem>();
    if (listItem->isTaskList()) {
        map[u"listType"_s] = QVariant::fromValue(MDOptions::ListType::TaskList);
        map[u"isChecked"_s] = QVariant::fromValue(listItem->isChecked());
    } else {
        if (listItem->listType() == MD::ListItem::Ordered) {
            map[u"listType"_s] = QVariant::fromValue(MDOptions::ListType::OrderedList);
            map[u"listIndex"_s] = QVariant::fromValue(listItem->startNumber());
        } else {
            map[u"listType"_s] = QVariant::fromValue(MDOptions::ListType::UnorderedList);
        }
    }

    return map;
}

QVariantMap fromList(const QSharedPointer<MD::Item> &item)
{
    QVariantMap map;
    map[u"type"_s] = QVariant::fromValue(MDOptions::ElementType::List);
    return map;
}

QVariantMap fromCodeBlock(const QSharedPointer<MD::Item> &item)
{
    QVariantMap map;
    map[u"type"_s] = QVariant::fromValue(MDOptions::ElementType::Code);

    const auto code = item.dynamicCast<MD::Code>();

    map[u"lang"_s] = QVariant::fromValue(code->syntax());
    map[u"text"_s] = QVariant::fromValue(code->text());

    return map;
}

QVariantMap fromTable(const QSharedPointer<MD::Item> &item, QSharedPointer<MD::Document> fullDoc)
{
    QVariantMap map;
    map[u"type"_s] = QVariant::fromValue(MDOptions::ElementType::Table);

    auto table = item.dynamicCast<MD::Table>();

    map[u"rowCount"_s] = QVariant::fromValue(table->rows().size());
    map[u"columnCount"_s] = QVariant::fromValue(table->columnsCount());

    QList<QVariantList> htmlData;
    QList<QVariantList> mdData;

    for (const auto &row : table->rows()) {
        QVariantList rowHtmlData;
        QVariantList rowMdData;

        for (const auto &cell : row->cells()) {
            // toHtml does not work for tableCells
            // so we need a paragraph instead
            auto p = QSharedPointer<MD::Paragraph>::create();

            for (const auto &item : cell->items()) {
                p->appendItem(item);
            }

            QString cellHtml = toHtml(p, fullDoc);
            QString cellMd = toMd(p);
            cellMd.replace(QRegularExpression(u"<br\\s*/?>"_s), u"\n"_s);

            rowHtmlData.append(cellHtml);
            rowMdData.append(cellMd);
        }

        htmlData.append(rowHtmlData);
        mdData.append(rowMdData);
    }

    map[u"htmlData"_s] = QVariant::fromValue(htmlData);
    map[u"mdData"_s] = QVariant::fromValue(mdData);

    return map;
}

QVariantMap fromFootnote(const QSharedPointer<MD::Item> &item)
{
    QVariantMap map;
    map[u"type"_s] = QVariant::fromValue(MDOptions::ElementType::Footnote);
    return map;
}

QVariantMap fromDocument(const QSharedPointer<MD::Item> &item)
{
    QVariantMap map;
    map[u"type"_s] = QVariant::fromValue(MDOptions::ElementType::Document);
    return map;
}

QVariantMap fromPageBreak(const QSharedPointer<MD::Item> &item)
{
    QVariantMap map;
    map[u"type"_s] = QVariant::fromValue(MDOptions::ElementType::PageBreak);
    return map;
}

QVariantMap fromAnchor(const QSharedPointer<MD::Item> &item)
{
    QVariantMap map;
    map[u"type"_s] = QVariant::fromValue(MDOptions::ElementType::Anchor);
    return map;
}

QVariantMap fromHorizontalLine(const QSharedPointer<MD::Item> &item)
{
    QVariantMap map;
    map[u"type"_s] = QVariant::fromValue(MDOptions::ElementType::HorizontalLine);
    return map;
}
}; // namespace MDDataGenerator
