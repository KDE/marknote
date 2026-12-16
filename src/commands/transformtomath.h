// SPDX-FileCopyrightText: 2026 Partha Pratim Gogoi
// SPDX-License-Identifier: LGPL-3.0-or-later

#ifndef TRANSFORMTOMATH_H
#define TRANSFORMTOMATH_H

#include "mdtreemodel/mdtreemodel.h"
#include <QUndoCommand>

class TransformToMathCommand : public QUndoCommand
{
public:
    TransformToMathCommand(TreeItem *block, const QString &expr, MDTreeModel *model, QUndoCommand *parent = nullptr);
    ~TransformToMathCommand() override;

    void undo() override;
    void redo() override;

private:
    MDTreeModel *m_model;
    TreeItem *m_originalParent;
    int m_originalRow;
    TreeItem *m_originalBlock;
    TreeItem *m_mathBlock;
};

#endif // TRANSFORMTOMATH_H
