// SPDX-FileCopyrightText: 2026 Prayag Jain <prayagjain2@gmail.com>
// SPDX-License-Identifier: LGPL-3.0-or-later

#include "removeblockscommand.h"
#include <QSet>
#include <utility>

RemoveBlocksCommand::RemoveBlocksCommand(const QList<TreeItem *> &blocks, MDTreeModel *model, QUndoCommand *parent)
    : QUndoCommand(parent)
    , m_model(model)
    , m_blocksToRemove(blocks)
    , m_firstTime(true)
{
}

RemoveBlocksCommand::~RemoveBlocksCommand()
{
}

void RemoveBlocksCommand::redo()
{
    if (m_firstTime) {
        m_firstTime = false;

        QSet<TreeItem *> selected(m_blocksToRemove.cbegin(), m_blocksToRemove.cend());
        QSet<TreeItem *> toRemove;
        for (TreeItem *block : std::as_const(selected)) {
            if (!block || !block->parent()) {
                continue;
            }
            bool hasSelectedAncestor = false;
            for (TreeItem *p = block->parent(); p; p = p->parent()) {
                if (selected.contains(p)) {
                    hasSelectedAncestor = true;
                    break;
                }
            }
            if (!hasSelectedAncestor) {
                toRemove.insert(block);
            }
        }

        m_model->clearSelection();

        for (TreeItem *p = m_model->focusedBlock(); p; p = p->parent()) {
            if (toRemove.contains(p)) {
                m_model->clearFocus();
                break;
            }
        }

        while (!toRemove.isEmpty()) {
            TreeItem *parent = (*toRemove.cbegin())->parent();
            const QList<TreeItem *> children = parent->children();

            int runEnd = -1;
            for (int i = children.size() - 1; i >= 0; --i) {
                if (toRemove.remove(children[i])) {
                    if (runEnd == -1) {
                        runEnd = i;
                    }
                } else if (runEnd != -1) {
                    const int start = i + 1;
                    m_removals.append({m_model->takeItems(parent, start, runEnd - start + 1), parent, start});
                    runEnd = -1;
                }
            }
            if (runEnd != -1) {
                m_removals.append({m_model->takeItems(parent, 0, runEnd + 1), parent, 0});
            }

            if (parent->childCount() == 0 && parent->parent()) {
                toRemove.insert(parent);
            } else if (parent->type() == MDOptions::ElementType::List) {
                m_model->updateListNumbers(parent, false);
            }
        }
    } else {
        m_model->clearSelection();
        for (int i = 0; i < m_removals.size(); ++i) {
            const Removal &r = m_removals[i];
            m_model->takeItems(r.parent, r.index, r.items.size());
            if (r.parent->childCount() > 0 && r.parent->type() == MDOptions::ElementType::List) {
                m_model->updateListNumbers(r.parent, false);
            }
        }
    }
}

void RemoveBlocksCommand::undo()
{
    for (int i = m_removals.size() - 1; i >= 0; --i) {
        const Removal &r = m_removals[i];
        m_model->insertItems(r.parent, r.index, r.items);
        if (r.parent->type() == MDOptions::ElementType::List) {
            m_model->updateListNumbers(r.parent, false);
        }
    }
}
