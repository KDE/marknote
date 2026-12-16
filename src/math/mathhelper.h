// SPDX-FileCopyrightText: 2026 Partha Pratim Gogoi
// SPDX-License-Identifier: LGPL-3.0-or-later

#pragma once

#include <QObject>
#include <QString>
#include <QtQmlIntegration/qqmlintegration.h>

class MathHelper : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit MathHelper(QObject *parent = nullptr);

    Q_INVOKABLE QString mathId(const QString &expr, const QString &textColor, qreal fontSize);
};
