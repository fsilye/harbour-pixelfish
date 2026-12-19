/*
 * Twemoji for Tooter, see twemoji.h. GPL-3.0-or-later, as Tooter.
 */

#include "twemoji.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFutureWatcher>
#include <QMutexLocker>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegExp>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTextStream>
#include <QtConcurrent>
#include <zlib.h>

namespace {

const char *Version = "17.0.3";
const char *DefaultUrl = "https://codeload.github.com/jdecked/twemoji/tar.gz/refs/tags/v17.0.3";
// SHA-256 of that archive: anything else is not installed
const char *Sha256 = "a0855654b633045ae2337537e77f1bb4361162f7fcd910e613eaab1d6d9c5fca";
// Its size, for the progress when the server does not tell it
const qint64 ExpectedSize = 5923421;

// gunzip: the whole archive in memory (about 20 MB unpacked)
bool gunzip(const QByteArray &in, QByteArray *out)
{
    z_stream z;
    memset(&z, 0, sizeof(z));
    if (inflateInit2(&z, 16 + MAX_WBITS) != Z_OK)
        return false;
    z.next_in = reinterpret_cast<Bytef *>(const_cast<char *>(in.constData()));
    z.avail_in = in.size();
    char buffer[65536];
    int result = Z_OK;
    while (result == Z_OK) {
        z.next_out = reinterpret_cast<Bytef *>(buffer);
        z.avail_out = sizeof(buffer);
        result = inflate(&z, Z_NO_FLUSH);
        if (result != Z_OK && result != Z_STREAM_END)
            break;
        out->append(buffer, sizeof(buffer) - z.avail_out);
    }
    inflateEnd(&z);
    return result == Z_STREAM_END;
}

qint64 octal(const char *field, int length)
{
    qint64 value = 0;
    for (int i = 0; i < length && field[i]; i++) {
        if (field[i] < '0' || field[i] > '7')
            continue;
        value = value * 8 + (field[i] - '0');
    }
    return value;
}

/*
 * Unpacks the 72x72 pictures and the graphics license from the archive
 * into a new folder: pack file, index and license. "" when it went well.
 */
QString unpack(QByteArray archive, QString folder)
{
    QByteArray tar;
    if (!gunzip(archive, &tar))
        return QStringLiteral("The download could not be unpacked");
    archive.clear();

    QDir().mkpath(folder);
    QSaveFile pack(folder + "/emoji.pack");
    QSaveFile index(folder + "/emoji.index");
    if (!pack.open(QIODevice::WriteOnly) || !index.open(QIODevice::WriteOnly))
        return QStringLiteral("Could not write to %1").arg(folder);
    QTextStream indexOut(&index);

    const QRegExp picture("^[^/]+/assets/72x72/([0-9a-f]+(-[0-9a-f]+)*)\\.png$");
    QString longName;   // from a pax header, for the next entry
    qint64 offset = 0;
    int count = 0;
    qint64 pos = 0;
    while (pos + 512 <= tar.size()) {
        const char *header = tar.constData() + pos;
        if (header[0] == 0)
            break;   // end of the archive
        qint64 size = octal(header + 124, 12);
        char type = header[156];
        qint64 dataPos = pos + 512;
        if (dataPos + size > tar.size())
            return QStringLiteral("The download is broken");
        QByteArray data = QByteArray::fromRawData(tar.constData() + dataPos, size);

        QString name;
        if (!longName.isEmpty()) {
            name = longName;
            longName.clear();
        } else {
            QByteArray prefix(header + 345, qstrnlen(header + 345, 155));
            QByteArray base(header, qstrnlen(header, 100));
            name = QString::fromUtf8(prefix.isEmpty() ? base : prefix + "/" + base);
        }

        if (type == 'x') {
            // pax header: "<length> path=<name>\n" records
            foreach (const QByteArray &record, data.split('\n')) {
                int at = record.indexOf(" path=");
                if (at > 0)
                    longName = QString::fromUtf8(record.mid(at + 6));
            }
        } else if (type == '0' || type == 0) {
            if (picture.indexIn(name) == 0) {
                pack.write(data);
                indexOut << picture.cap(1) << ' ' << offset << ' ' << size << '\n';
                offset += size;
                count++;
            } else if (name.endsWith("/LICENSE-GRAPHICS") && name.count('/') == 1) {
                QSaveFile license(folder + "/LICENSE-GRAPHICS");
                if (license.open(QIODevice::WriteOnly)) {
                    license.write(data);
                    license.commit();
                }
            }
        }
        pos = dataPos + ((size + 511) / 512) * 512;
    }

    if (count < 1000)
        return QStringLiteral("The download has no emoji");
    indexOut.flush();
    if (!pack.commit() || !index.commit())
        return QStringLiteral("Could not write to %1").arg(folder);
    QSaveFile version(folder + "/version");
    if (version.open(QIODevice::WriteOnly)) {
        version.write(Version);
        version.commit();
    }
    return QString();
}

} // namespace

TwemojiManager::TwemojiManager(QObject *parent, const QUrl &url)
    : QObject(parent)
    , m_url(url.isEmpty() ? QUrl(DefaultUrl) : url)
    , m_network(new QNetworkAccessManager(this))
    , m_reply(nullptr)
    , m_busy(false)
    , m_progress(0)
    , m_pack(nullptr)
    , m_data(nullptr)
{
    load();
}

TwemojiManager::~TwemojiManager()
{
    unload();
}

QString TwemojiManager::folder() const
{
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + "/twemoji";
}

bool TwemojiManager::installed() const
{
    QMutexLocker lock(&m_mutex);
    return m_data != nullptr;
}

QString TwemojiManager::version() const
{
    return QString::fromLatin1(Version);
}

qint64 TwemojiManager::size() const
{
    QMutexLocker lock(&m_mutex);
    return m_pack ? m_pack->size() : 0;
}

void TwemojiManager::load()
{
    QMutexLocker lock(&m_mutex);
    QFile index(folder() + "/emoji.index");
    QFile *pack = new QFile(folder() + "/emoji.pack");
    if (!index.open(QIODevice::ReadOnly) || !pack->open(QIODevice::ReadOnly)) {
        delete pack;
        return;
    }
    const uchar *data = pack->map(0, pack->size());
    if (!data) {
        delete pack;
        return;
    }
    QHash<QString, QPair<qint64, qint64> > entries;
    QTextStream in(&index);
    QString code;
    qint64 offset, size;
    while (true) {
        in >> code >> offset >> size;
        if (in.status() != QTextStream::Ok || code.isEmpty())
            break;
        if (offset >= 0 && size > 0 && offset + size <= pack->size())
            entries.insert(code, qMakePair(offset, size));
    }
    if (entries.isEmpty()) {
        delete pack;
        return;
    }
    m_pack = pack;
    m_data = data;
    m_index = entries;
}

void TwemojiManager::unload()
{
    QMutexLocker lock(&m_mutex);
    m_index.clear();
    m_data = nullptr;
    delete m_pack;   // unmaps it
    m_pack = nullptr;
}

QImage TwemojiManager::image(const QString &code)
{
    QMutexLocker lock(&m_mutex);
    if (!m_data || !m_index.contains(code))
        return QImage();
    QPair<qint64, qint64> entry = m_index.value(code);
    return QImage::fromData(m_data + entry.first, entry.second, "PNG");
}

void TwemojiManager::install()
{
    if (m_busy)
        return;
    setError(QString());
    setProgress(0);
    setBusy(true);
    QNetworkRequest request(m_url);
    request.setAttribute(QNetworkRequest::FollowRedirectsAttribute, true);
    m_reply = m_network->get(request);
    connect(m_reply, &QNetworkReply::downloadProgress, this, [this](qint64 received, qint64 total) {
        // The last tenth is for unpacking
        setProgress(0.9 * received / qMax<qint64>(total > 0 ? total : ExpectedSize, received));
    });
    connect(m_reply, &QNetworkReply::finished, this, &TwemojiManager::downloaded);
}

void TwemojiManager::cancel()
{
    if (m_reply)
        m_reply->abort();
}

void TwemojiManager::downloaded()
{
    QNetworkReply *reply = m_reply;
    m_reply = nullptr;
    reply->deleteLater();
    if (reply->error() != QNetworkReply::NoError) {
        setError(reply->error() == QNetworkReply::OperationCanceledError ? QString() : reply->errorString());
        setBusy(false);
        return;
    }
    QByteArray archive = reply->readAll();
    QByteArray sum = QCryptographicHash::hash(archive, QCryptographicHash::Sha256).toHex();
    if (sum != Sha256) {
        setError(tr("The download was not the expected Twemoji release"));
        setBusy(false);
        return;
    }
    setProgress(0.9);
    // Unpacked in a new folder, which replaces the old one when it went well
    QFutureWatcher<QString> *watcher = new QFutureWatcher<QString>(this);
    connect(watcher, &QFutureWatcher<QString>::finished, this, &TwemojiManager::unpacked);
    QDir(folder() + ".new").removeRecursively();
    watcher->setFuture(QtConcurrent::run(unpack, archive, folder() + ".new"));
}

void TwemojiManager::unpacked()
{
    QFutureWatcher<QString> *watcher = static_cast<QFutureWatcher<QString> *>(sender());
    QString result = watcher->result();
    watcher->deleteLater();
    if (!result.isEmpty()) {
        QDir(folder() + ".new").removeRecursively();
        setError(result);
        setBusy(false);
        return;
    }
    unload();
    QDir(folder()).removeRecursively();
    QDir().rename(folder() + ".new", folder());
    load();
    setProgress(1);
    setBusy(false);
    emit installedChanged();
}

void TwemojiManager::remove()
{
    cancel();
    unload();
    QDir(folder()).removeRecursively();
    QDir(folder() + ".new").removeRecursively();
    emit installedChanged();
}

void TwemojiManager::setBusy(bool busy)
{
    if (m_busy == busy)
        return;
    m_busy = busy;
    emit busyChanged();
}

void TwemojiManager::setProgress(qreal progress)
{
    if (qFuzzyCompare(m_progress + 1, progress + 1))
        return;
    m_progress = progress;
    emit progressChanged();
}

void TwemojiManager::setError(const QString &error)
{
    if (m_error == error)
        return;
    m_error = error;
    emit errorChanged();
}

TwemojiProvider::TwemojiProvider(TwemojiManager *manager)
    : QQuickImageProvider(QQuickImageProvider::Image)
    , m_manager(manager)
{
}

// id: "<code>" or "<code>@<size in pixels>"
QImage TwemojiProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize)
{
    QString code = id.section('@', 0, 0);
    int pixels = id.section('@', 1, 1).toInt();
    QImage image = m_manager->image(code);
    QSize wanted = requestedSize.isValid() ? requestedSize : QSize(pixels, pixels);
    if (!image.isNull() && wanted.width() > 0 && wanted.height() > 0 && wanted != image.size())
        image = image.scaled(wanted, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    if (size)
        *size = image.size();
    return image;
}
