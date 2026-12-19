/*
 * Twemoji for Tooter: downloads the Twemoji pictures once, when the user
 * asks for them in Settings, and shows them from the phone afterwards.
 *
 * The pictures (72x72 PNG) are kept in one pack file with an index, in
 * Tooter's data folder, and reach QML as image://twemoji/<code>@<size>.
 *
 * Twemoji graphics: Twitter, Inc and other contributors, jdecked/twemoji,
 * licensed under CC-BY 4.0. This file: GPL-3.0-or-later, as Tooter.
 */

#ifndef TWEMOJI_H
#define TWEMOJI_H

#include <QObject>
#include <QHash>
#include <QPair>
#include <QMutex>
#include <QUrl>
#include <QImage>
#include <QQuickImageProvider>

class QFile;
class QNetworkAccessManager;
class QNetworkReply;

class TwemojiManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool installed READ installed NOTIFY installedChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(qreal progress READ progress NOTIFY progressChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(QString version READ version CONSTANT)
    Q_PROPERTY(qint64 size READ size NOTIFY installedChanged)

public:
    // url: where the Twemoji release is downloaded from (tests use a local copy)
    explicit TwemojiManager(QObject *parent = nullptr, const QUrl &url = QUrl());
    ~TwemojiManager();

    bool installed() const;
    bool busy() const { return m_busy; }
    qreal progress() const { return m_progress; }
    QString error() const { return m_error; }
    QString version() const;
    qint64 size() const;

    // Downloads and installs the pictures
    Q_INVOKABLE void install();
    // Stops a download
    Q_INVOKABLE void cancel();
    // Deletes the pictures
    Q_INVOKABLE void remove();

    // The picture of an emoji, e.g. "1f600", or a null image. Thread safe.
    QImage image(const QString &code);

signals:
    void installedChanged();
    void busyChanged();
    void progressChanged();
    void errorChanged();

private slots:
    void downloaded();
    void unpacked();

private:
    QString folder() const;
    void load();
    void unload();
    void setBusy(bool busy);
    void setProgress(qreal progress);
    void setError(const QString &error);

    QUrl m_url;
    QNetworkAccessManager *m_network;
    QNetworkReply *m_reply;
    bool m_busy;
    qreal m_progress;
    QString m_error;

    mutable QMutex m_mutex;
    QFile *m_pack;
    const uchar *m_data;
    QHash<QString, QPair<qint64, qint64> > m_index;
};

class TwemojiProvider : public QQuickImageProvider
{
public:
    explicit TwemojiProvider(TwemojiManager *manager);
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;

private:
    TwemojiManager *m_manager;
};

#endif // TWEMOJI_H
