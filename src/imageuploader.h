#ifndef IMAGEUPLOADER_H
#define IMAGEUPLOADER_H

#include <QtCore/QObject>
#include <QtCore/QFutureWatcher>

class QNetworkAccessManager;
class QNetworkReply;

// What is sent for a photo: the picture saved again, without its metadata
struct PreparedImage {
    QByteArray data;
    QString mimeType;
    QString fileName;
    QString error;
};

class ImageUploader : public QObject
{
    Q_OBJECT
    Q_PROPERTY(qreal progress READ progress NOTIFY progressChanged)
    // Photos (JPEG, PNG, WebP, ...) are read and saved again before they are
    // sent: turned the right way up, made smaller when large, and without
    // location, camera or other metadata (EXIF, XMP, IPTC). On by default.
    Q_PROPERTY(bool cleanImages READ cleanImages WRITE setCleanImages NOTIFY cleanImagesChanged)
    // True while a photo is being prepared, before the upload starts
    Q_PROPERTY(bool preparing READ preparing NOTIFY preparingChanged)

public:
    explicit ImageUploader(QObject *parent = nullptr);
    ~ImageUploader();

    Q_INVOKABLE void setFile(const QString &fileName);
    Q_INVOKABLE void setMime(const QString &mimeType);
    Q_INVOKABLE void setAuthorizationHeader(const QString &authorizationHeader);
    Q_INVOKABLE void setUploadUrl(const QString &userAgent);
    Q_INVOKABLE void setParameters(const QString &album,  const QString &title, const QString &description);
    Q_INVOKABLE void upload();
    Q_INVOKABLE void stop();

    qreal progress() const;
    bool cleanImages() const { return m_cleanImages; }
    void setCleanImages(bool clean);
    bool preparing() const { return m_preparing; }

    // The longest side of a photo after it is prepared, in pixels
    static const int MaxSide = 2560;
    static PreparedImage prepareImage(const QString &path, const QString &mimeType);

signals:
    void success(const QString &replyData);
    void failure(const int status, const QString &statusText);
    void progressChanged();
    void cleanImagesChanged();
    void preparingChanged();

private slots:
    void uploadProgress(qint64 bytesSent, qint64 bytesTotal);
    void replyFinished();
    void imagePrepared();

private:
    QString localPath() const;
    void send(QIODevice *body, const QString &mimeType, const QString &fileName);
    void setProgress(qreal progress);
    void setPreparing(bool preparing);

    qreal m_progress;
    bool m_cleanImages;
    bool m_preparing;
    QNetworkAccessManager *m_networkAccessManager;
    QFutureWatcher<PreparedImage> m_watcher;

    QString m_fileName;
    QString m_mimeType;
    QByteArray m_authorizationHeader;
    QString m_uploadUrl;
    QByteArray postdata;
    QNetworkReply *m_reply;
};

#endif // IMAGEUPLOADER_H
