// SPDX-FileCopyrightText: 2026 Prayag Jain <prayagjain2@gmail.com>
// SPDX-License-Identifier: LGPL-3.0-or-later

#include "edittext.h"

EditTextCommand::EditTextCommand(TreeItem *block,
                                 const QString &oldText,
                                 const QString &newText,
                                 int oldCursorPosition,
                                 int newCursorPosition,
                                 MDTreeModel *model,
                                 QUndoCommand *parent)
    : QUndoCommand(parent)
    , m_model(model)
    , m_block(block)
    , m_oldText(oldText)
    , m_newText(newText)
    , m_oldCursorPosition(oldCursorPosition)
    , m_newCursorPosition(newCursorPosition)
    , m_isFirstTime(true)
{
}

EditTextCommand::~EditTextCommand()
{
}

void EditTextCommand::setCommitImmediately(bool enabled)
{
    m_commitImmediately = enabled;
}

void EditTextCommand::undo()
{
    m_model->setItemMD(m_block, m_oldText);
    if (m_commitImmediately) {
        m_block->commitUnparsedMarkdown();
    }
    m_model->requestFocus(m_block, m_oldCursorPosition);
}

void EditTextCommand::redo()
{
    m_model->setItemMD(m_block, m_newText);
    if (m_commitImmediately) {
        m_block->commitUnparsedMarkdown();
    }

    if (!m_isFirstTime) {
        m_model->requestFocus(m_block, m_newCursorPosition);
    }

    m_isFirstTime = false;
}
