// SPDX-FileCopyrightText: 2026 Partha Pratim Gogoi
// SPDX-License-Identifier: LGPL-3.0-or-later

#include "mathhelper.h"
#include "mermaid/mermaidimageprovider.h"

#include <QCryptographicHash>
#include <QtMath>

using namespace Qt::StringLiterals;

MathHelper::MathHelper(QObject *parent)
    : QObject(parent)
{
}

QString MathHelper::mathId(const QString &expr, const QString &textColor, qreal fontSize)
{
    const QString trimmed = expr.trimmed();
    if (trimmed.isEmpty()) {
        return QString();
    }

    const QString hash = QString::fromLatin1(QCryptographicHash::hash(trimmed.toUtf8(), QCryptographicHash::Sha256).toHex().left(16));
    const QString safeColor = textColor.isEmpty() ? u"#000000"_s : textColor;
    const QString colorTag = QString::fromLatin1(QCryptographicHash::hash(safeColor.toUtf8(), QCryptographicHash::Sha256).toHex().left(8));
    const qreal effectiveSize = 0.5 * (fontSize > 0 ? fontSize : 12.0);

    const QString id = u"math_%1_%2_%3"_s.arg(hash, colorTag).arg(qRound(effectiveSize * 10.0));
    MermaidRenderContext ctx;
    ctx.fontSize = effectiveSize;
    ctx.textColor = safeColor;
    MermaidImageProvider::registerDiagram(hash, trimmed);
    MermaidImageProvider::registerRenderContext(id, ctx);
    return id;
}
