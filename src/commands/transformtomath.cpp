// SPDX-FileCopyrightText: 2026 Partha Pratim Gogoi
// SPDX-License-Identifier: LGPL-3.0-or-later

#include "transformtomath.h"

TransformToMathCommand::TransformToMathCommand(TreeItem *block, const QString &expr, MDTreeModel *model, QUndoCommand *parent)
    : QUndoCommand(parent)
    , m_model(model)
    , m_originalParent(block->parent())
    , m_originalRow(block->row())
    , m_originalBlock(block)
    , m_mathBlock(TreeItem::createTreeItem(MDOptions::ElementType::Math, block->doc(), expr))
{
}

TransformToMathCommand::~TransformToMathCommand() = default;

void TransformToMathCommand::undo()
{
    m_model->takeItem(m_originalParent, m_originalRow);
    m_model->insertItem(m_originalParent, m_originalRow, m_originalBlock);
    m_model->requestFocus(m_originalBlock);
}

void TransformToMathCommand::redo()
{
    m_model->takeItem(m_originalParent, m_originalRow);
    m_model->insertItem(m_originalParent, m_originalRow, m_mathBlock);
    m_model->requestFocus(m_mathBlock, 0);
}
