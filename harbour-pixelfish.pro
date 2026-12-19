# NOTICE:
#
# Application name defined in TARGET has a corresponding QML filename.
# If name defined in TARGET is changed, the following needs to be done
# to match new name:
#   - corresponding QML filename must be changed
#   - desktop icon filename must be changed
#   - desktop filename must be changed
#   - icon definition filename in desktop file must be changed
#   - translation filenames have to be changed

TARGET = harbour-pixelfish

CONFIG += sailfishapp

QT += network dbus sql
QT += multimedia
QT += concurrent
CONFIG += link_pkgconfig
PKGCONFIG += sailfishapp \
    nemonotifications-qt5 \
    zlib

DEFINES += "APPVERSION=\\\"$${SPECVERSION}\\\""
DEFINES += "APPNAME=\\\"$${TARGET}\\\""

DEFINES += "openrepos"

SOURCES += src/harbour-pixelfish.cpp \
    src/imageuploader.cpp \
    src/filedownloader.cpp \
    src/notifications.cpp \
    src/dbusAdaptor.cpp \
    src/twemoji.cpp

HEADERS += src/imageuploader.h \
    src/filedownloader.h \
    src/notifications.h \
    src/dbusAdaptor.h \
    src/twemoji.h

DISTFILES += qml/harbour-pixelfish.qml \
    qml/images/pixelfish-cover.svg \
    qml/images/pixelfish-cover-new.svg \
    qml/pages/ConversationPage.qml \
    qml/pages/ProfilePage.qml \
    qml/pages/AccountListPage.qml \
    qml/pages/CollectionPage.qml \
    qml/pages/StarterKitsPage.qml \
    qml/pages/StarterKitPage.qml \
    qml/pages/CollectionEditPage.qml \
    qml/pages/CollectionPickerPage.qml \
    qml/pages/NewCollectionDialog.qml \
    qml/pages/NewStoryPage.qml \
    qml/pages/StoryViewerPage.qml \
    qml/pages/components/StoriesList.qml \
    qml/pages/components/StoryAvatar.qml \
    qml/pages/components/CollectionsList.qml \
    qml/pages/SettingsPage.qml \
    qml/pages/components/HoldInteractionHint.qml \
    qml/pages/components/InfoBanner.qml \
    qml/pages/components/LinkPreviewCard.qml \
    qml/pages/components/MediaFullScreen.qml \
    qml/pages/components/MyMedia.qml \
    qml/pages/components/NavigationPanel.qml \
    qml/pages/components/PollContainer.qml \
    qml/pages/components/ProfileImage.qml \
    qml/pages/components/QuotedPost.qml \
    qml/pages/components/TootActionMenu.qml \
    qml/pages/components/TootActionRow.qml \
    qml/pages/components/VisualContainer.qml \
    qml/pages/components/MiniStatus.qml \
    qml/pages/components/MiniHeader.qml \
    qml/pages/components/ItemUser.qml \
    qml/pages/components/MyList.qml \
    qml/pages/components/ProfileHeader.qml \
    qml/pages/components/MediaBlock.qml \
    qml/pages/components/PhotoBlock.qml \
    qml/pages/components/MediaItem.qml \
    qml/cover/CoverPage.qml \
    qml/pages/MainPage.qml \
    qml/pages/HashtagPage.qml \
    qml/pages/FavouritedByPage.qml \
    qml/pages/LanguagePage.qml \
    qml/pages/components/EmojiCell.qml \
    qml/pages/WelcomePage.qml \
    qml/pages/ServerAccountDialog.qml \
    qml/pages/NewPostPage.qml \
    qml/pages/NewPostDetailsDialog.qml \
    qml/pages/PublishPage.qml \
    qml/pages/components/AltTextDialog.qml \
    qml/pages/components/PrivacyNote.qml \
    qml/pages/components/PersonRow.qml \
    qml/pages/components/HashtagList.qml \
    qml/pages/components/ProfileStat.qml \
    qml/pages/components/NotificationRow.qml \
    qml/pages/components/DiscoverView.qml \
    qml/pages/components/KitCover.qml \
    qml/pages/components/RoundAvatar.qml \
    qml/images/icon-m-hashtag.svg \
    qml/images/icon-m-stories.svg \
    qml/images/icon-m-collections.svg \
    qml/pages/LoginPage.qml \
    qml/pages/Browser.qml \
    qml/images/icon-s-following \
    qml/images/icon-s-bookmark \
    qml/images/icon-m-bookmark \
    qml/images/icon-m-emoji.svg \
    qml/images/icon-m-profile.svg \
    qml/images/icon-l-profile.svg \
    qml/lib/API.js \
    qml/lib/Mastodon.js \
    qml/lib/Worker.js \
    config/icon-lock-harbour-pixelfish.png \
    config/x-harbour.pixelfish.activity.conf \
    config/io.github.fsilye.harbour.pixelfish.service \
    rpm/harbour-pixelfish.changes.run \
    rpm/harbour-pixelfish.changes \
    rpm/harbour-pixelfish.spec \
    translations/*.ts \
    harbour-pixelfish.desktop \


# dbus releated
    config.path = /usr/share/$${TARGET}/config/
    config.files = config/icon-lock-harbour-pixelfish.png

    notification_categories.path = /usr/share/lipstick/notificationcategories
    notification_categories.files = config/x-harbour.pixelfish.activity.*

SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172

# to disable building translations every time, comment out the
# following CONFIG line
CONFIG += sailfishapp_i18n

TRANSLATIONS += translations/harbour-pixelfish.ts \
    translations/harbour-pixelfish-de.ts \
    translations/harbour-pixelfish-fi.ts \
    translations/harbour-pixelfish-nb.ts \
    translations/harbour-pixelfish-oc.ts \
    translations/harbour-pixelfish-sv.ts \
    translations/harbour-pixelfish-el.ts \
    translations/harbour-pixelfish-fr.ts \
    translations/harbour-pixelfish-nl_BE.ts \
    translations/harbour-pixelfish-pl.ts \
    translations/harbour-pixelfish-en.ts \
    translations/harbour-pixelfish-it.ts \
    translations/harbour-pixelfish-nl.ts \
    translations/harbour-pixelfish-ru.ts \
    translations/harbour-pixelfish-zh_CN.ts \
    translations/harbour-pixelfish-es.ts \
    translations/harbour-pixelfish-nb_NO.ts \
    translations/harbour-pixelfish-no.ts \
    translations/harbour-pixelfish-sr.ts \

# Opal modules
include(libs/opal.pri)

# Expose the version from spec
DEFINES += APP_VERSION=\\\"$$VERSION\\\"
DEFINES += APP_RELEASE=\\\"$$RELEASE\\\"
include(libs/opal-cached-defines.pri)
