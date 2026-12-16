// SPDX-FileCopyrightText: 2026 Prayag Jain <prayagjain2@gmail.com>
// SPDX-License-Identifier: LGPL-3.0-or-later

#ifndef TREEITEM_H
#define TREEITEM_H

#include "mdoptions/mdoptions.h"
#include <QObject>
#include <QVariant>
#include <md4qt/doc.h>

class TreeItem : public QObject
{
    Q_OBJECT

    Q_PROPERTY(QVariantMap data READ data NOTIFY dataChanged)
    Q_PROPERTY(TreeItem *parent READ parent CONSTANT)
    Q_PROPERTY(QList<TreeItem *> children READ children CONSTANT)

public:
    explicit TreeItem(QSharedPointer<MD::Document> doc, TreeItem *parent = nullptr, QObject *parentObject = nullptr);
    ~TreeItem();

    void appendChild(TreeItem *child);
    void insertChild(int childRow, TreeItem *child);
    TreeItem *removeChild(int childRow);

    QList<TreeItem *> takeChildren(int startIndex, int count = -1);
    void insertChildren(int startIndex, const QList<TreeItem *> &children);
    void removeChildren(int startIndex, int count = -1);
    void moveChildren(int sourceRow, int count, TreeItem *destination, int destRow);

    TreeItem *child(int childRow);
    int childCount() const;

    int columnCount() const;
    TreeItem *parent();
    int row() const;

    QVariantMap data() const;
    MDOptions::ElementType type() const;

    QSharedPointer<MD::Item> item() const;
    void setItem(const QSharedPointer<MD::Item> &item);

    template<typename T>
    QSharedPointer<T> itemAs() const
    {
        return m_item ? m_item.dynamicCast<T>() : QSharedPointer<T>();
    }

    QList<TreeItem *> children() const;
    bool isDescendantOf(TreeItem *other) const;

    static TreeItem *buildTree(const QSharedPointer<MD::Item> &item, QSharedPointer<MD::Document> doc);
    static QSharedPointer<MD::Item> createMDItem(MDOptions::ElementType type, const QString &text = QString());
    static TreeItem *createTreeItem(MDOptions::ElementType type, QSharedPointer<MD::Document> doc, const QString &text = QString());
    static QList<TreeItem *> fromMarkdown(const QString &markdown, QSharedPointer<MD::Document> doc);

    bool isParsed() const;
    void setUnparsedMarkdown(const QString &text);
    QString unparsedMarkdown() const;
    void clearUnparsedMarkdown();
    void commitUnparsedMarkdown();

    void setUnparsedMarkdownForTable(const QString &text, int row, int col);
    void clearUnparsedTableMarkdown();

    void setCode(const QString &text, const QString &lang);
    void setMath(const QString &expr);
    void setTableCellMarkdown(int row, int col, const QString &markdown);

    void insertRowInTable(int row, QSharedPointer<MD::TableRow> rowToInsert = nullptr, const QList<QString> &unparsedMdRow = {});
    void insertColInTable(int col, const QList<QSharedPointer<MD::TableCell>> &colToInsert = {}, const QList<QString> &unparsedMdCol = {});
    void removeRowFromTable(int row);
    void removeColFromTable(int col);

    QSharedPointer<MD::Document> doc() const;

    Q_SIGNAL
    void dataChanged();

private:
    void replaceItemInParentBlock();

    QSharedPointer<MD::Document> m_doc;
    QSharedPointer<MD::Item> m_item;
    QString m_unparsedMd;
    std::unique_ptr<QList<QList<QString>>> m_unparsedTableMd;

    TreeItem *m_parent;
    QList<TreeItem *> m_children;
};

#endif // TREEITEM_H
