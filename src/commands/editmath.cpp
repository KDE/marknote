// SPDX-FileCopyrightText: 2026 Partha Pratim Gogoi
// SPDX-License-Identifier: LGPL-3.0-or-later

#include "editmath.h"

EditMathCommand::EditMathCommand(TreeItem *block,
                                 const QString &oldExpr,
                                 const QString &newExpr,
                                 int oldCursorPosition,
                                 int newCursorPosition,
                                 MDTreeModel *model,
                                 QUndoCommand *parent)
    : QUndoCommand(parent)
    , m_model(model)
    , m_block(block)
    , m_oldExpr(oldExpr)
    , m_newExpr(newExpr)
    , m_oldCursorPosition(oldCursorPosition)
    , m_newCursorPosition(newCursorPosition)
    , m_isFirstTime(true)
{
}

EditMathCommand::~EditMathCommand() = default;

void EditMathCommand::undo()
{
    m_model->setItemMath(m_block, m_oldExpr);
    m_model->requestFocus(m_block, m_oldCursorPosition);
}

void EditMathCommand::redo()
{
    m_model->setItemMath(m_block, m_newExpr);

    if (!m_isFirstTime) {
        m_model->requestFocus(m_block, m_newCursorPosition);
    }

    m_isFirstTime = false;
}
