// SPDX-FileCopyrightText: 2026 Partha Pratim Gogoi
// SPDX-License-Identifier: LGPL-3.0-or-later

#ifndef EDITMATH_H
#define EDITMATH_H

#include "mdtreemodel/mdtreemodel.h"
#include <QUndoCommand>

class EditMathCommand : public QUndoCommand
{
public:
    EditMathCommand(TreeItem *block,
                    const QString &oldExpr,
                    const QString &newExpr,
                    int oldCursorPosition,
                    int newCursorPosition,
                    MDTreeModel *model,
                    QUndoCommand *parent = nullptr);
    ~EditMathCommand() override;

    void undo() override;
    void redo() override;

private:
    MDTreeModel *m_model;
    TreeItem *m_block;
    QString m_oldExpr;
    QString m_newExpr;
    int m_oldCursorPosition;
    int m_newCursorPosition;
    bool m_isFirstTime;
};

#endif // EDITMATH_H
