#include "imageuploader.h"

#include <QtNetwork/QNetworkAccessManager>
#include <QtNetwork/QNetworkRequest>
#include <QtNetwork/QNetworkReply>
#include <QtNetwork/QHttpMultiPart>

#include <QtCore/QBuffer>
#include <QtCore/QFile>
#include <QtCore/QFileInfo>
#include <QtCore/QJsonDocument>
#include <QtCore/QJsonObject>
#include <QtCore/QUrl>
#include <QtConcurrent/QtConcurrent>
#include <QtGui/QImage>
#include <QtGui/QImageReader>
#include <QtGui/QImageWriter>

ImageUploader::ImageUploader(QObject *parent)
    : QObject(parent), m_progress(0), m_cleanImages(true), m_preparing(false),
      m_networkAccessManager(nullptr), m_reply(nullptr) {
    m_networkAccessManager = new QNetworkAccessManager(this);
    connect(&m_watcher, SIGNAL(finished()), this, SLOT(imagePrepared()));
}

ImageUploader::~ImageUploader() {
    m_watcher.waitForFinished();
    stop();
}

void ImageUploader::setFile(const QString &fileName) {
    m_fileName = fileName;
}
void ImageUploader::setMime(const QString &mimeType) {
    m_mimeType = mimeType;
}

void ImageUploader::setCleanImages(bool clean) {
    if (m_cleanImages == clean) return;
    m_cleanImages = clean;
    emit cleanImagesChanged();
}

void ImageUploader::setParameters(const QString &album, const QString &title, const QString &description) {
    postdata.append(QString("album=").toUtf8());
    postdata.append(QUrl::toPercentEncoding(album));
    if (!title.isEmpty()) {
        postdata.append(QString("&title=").toUtf8());
        postdata.append(QUrl::toPercentEncoding(title));
    }
    if (!description.isEmpty()) {
        postdata.append(QString("&description=").toUtf8());
        postdata.append(QUrl::toPercentEncoding(description));
    }
}

void ImageUploader::setAuthorizationHeader(const QString &authorizationHeader) {
    m_authorizationHeader = "Bearer "+authorizationHeader.toUtf8();
}

void ImageUploader::setUploadUrl(const QString &UrlString) {
    m_uploadUrl = UrlString;
}

// The file as a path; the pickers give file:// URLs, others plain paths
QString ImageUploader::localPath() const {
    QUrl url(m_fileName);
    return url.isLocalFile() ? url.toLocalFile() : m_fileName;
}

// Photos whose metadata is removed. GIF keeps its animation and is sent as
// it is; it has no EXIF. Videos and audio are sent as they are.
static bool isCleanable(const QString &mimeType) {
    static const QStringList types = { "image/jpeg", "image/jpg", "image/png", "image/webp",
                                       "image/bmp", "image/tiff", "image/heic", "image/heif" };
    return types.contains(mimeType.toLower());
}

PreparedImage ImageUploader::prepareImage(const QString &path, const QString &mimeType) {
    PreparedImage out;
    QImageReader reader(path);
    // Turns the picture the way the camera's orientation tag says, since
    // the tag goes away with the rest of the metadata
    reader.setAutoTransform(true);
    QImage image = reader.read();
    if (image.isNull()) {
        out.error = tr("The photo could not be read: %1").arg(reader.errorString());
        return out;
    }
    if (qMax(image.width(), image.height()) > MaxSide)
        image = image.scaled(MaxSide, MaxSide, Qt::KeepAspectRatio, Qt::SmoothTransformation);

    // PNG with transparency stays PNG; everything else becomes JPEG.
    // QImageWriter writes the pixels only: no EXIF, XMP or IPTC
    const bool png = mimeType.toLower() == "image/png" && image.hasAlphaChannel();
    if (!png && image.format() != QImage::Format_RGB32)
        image = image.convertToFormat(QImage::Format_RGB32);

    QBuffer buffer(&out.data);
    buffer.open(QIODevice::WriteOnly);
    QImageWriter writer(&buffer, png ? "png" : "jpeg");
    if (!png)
        writer.setQuality(90);
    if (!writer.write(image)) {
        out.error = tr("The photo could not be prepared: %1").arg(writer.errorString());
        out.data.clear();
        return out;
    }
    out.mimeType = png ? "image/png" : "image/jpeg";
    out.fileName = QFileInfo(path).completeBaseName() + (png ? ".png" : ".jpg");
    return out;
}

void ImageUploader::upload() {
    if (!m_networkAccessManager) {
        qWarning("ImageUploader::upload(): networkAccessManager not set");
        return;
    }
    stop();
    setProgress(0);

    const QString path = localPath();
    if (!QFileInfo(path).isFile()) {
        emit failure(-1, tr("The file %1 does not exist").arg(path));
        return;
    }

    if (m_cleanImages && isCleanable(m_mimeType)) {
        setPreparing(true);
        m_watcher.setFuture(QtConcurrent::run(&ImageUploader::prepareImage, path, m_mimeType));
        return;
    }

    QFile *file = new QFile(path);
    if (!file->open(QIODevice::ReadOnly)) {
        emit failure(-1, tr("The file %1 could not be opened").arg(path));
        delete file;
        return;
    }
    send(file, m_mimeType, QFileInfo(path).fileName());
}

void ImageUploader::imagePrepared() {
    setPreparing(false);
    PreparedImage image = m_watcher.result();
    if (!image.error.isEmpty()) {
        emit failure(-1, image.error);
        return;
    }
    QBuffer *buffer = new QBuffer();
    buffer->setData(image.data);
    buffer->open(QIODevice::ReadOnly);
    send(buffer, image.mimeType, image.fileName);
}

void ImageUploader::send(QIODevice *body, const QString &mimeType, const QString &fileName) {
    QHttpMultiPart *multiPart = new QHttpMultiPart(QHttpMultiPart::FormDataType);
    QHttpPart imagePart;
    imagePart.setHeader(QNetworkRequest::ContentTypeHeader, QVariant(mimeType));
    imagePart.setHeader(QNetworkRequest::ContentDispositionHeader,
                        QVariant(QString("form-data; name=\"file\"; filename=\"%1\"").arg(fileName).toUtf8()));
    imagePart.setBodyDevice(body);
    body->setParent(multiPart);
    multiPart->append(imagePart);

    QNetworkRequest request{QUrl(m_uploadUrl)};
    request.setRawHeader("Authorization", m_authorizationHeader);
    m_reply = m_networkAccessManager->post(request, multiPart);
    multiPart->setParent(m_reply);
    connect(m_reply, SIGNAL(uploadProgress(qint64,qint64)), this, SLOT(uploadProgress(qint64,qint64)));
    connect(m_reply, SIGNAL(finished()), this, SLOT(replyFinished()));
}

void ImageUploader::stop() {
    if (m_reply != nullptr) {
        QNetworkReply *reply = m_reply;
        m_reply = nullptr;
        reply->disconnect(this);
        reply->abort();
        reply->deleteLater();
    }
}

qreal ImageUploader::progress() const {
    return m_progress;
}

void ImageUploader::setProgress(qreal progress) {
    if (m_progress != progress) {
        m_progress = progress;
        emit progressChanged();
    }
}

void ImageUploader::setPreparing(bool preparing) {
    if (m_preparing != preparing) {
        m_preparing = preparing;
        emit preparingChanged();
    }
}

void ImageUploader::uploadProgress(qint64 bytesSent, qint64 bytesTotal) {
    if (bytesTotal > 0)
        setProgress(qreal(bytesSent) / qreal(bytesTotal));
}

void ImageUploader::replyFinished() {
    QNetworkReply *reply = m_reply;
    m_reply = nullptr;
    if (!reply) return;
    if (!reply->error()) {
        emit success(QString::fromUtf8(reply->readAll()));
    }
    else {
        int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        QString statusText = reply->errorString();
        // Pixelfed says why a photo was refused, e.g. too large
        QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        if (doc.isObject() && doc.object().value("error").isString())
            statusText = doc.object().value("error").toString();
        emit failure(status, statusText);
    }
    reply->deleteLater();
    postdata.clear();
}
