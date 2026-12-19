import QtQuick 2.0
import Sailfish.Silica 1.0
import "../../lib/API.js" as Logic


Item {
    id: miniHeader
    height: lblName.height
    width: parent.width

    Label {
        id: lblName
        text: Logic.emojifyText(model.account_display_name ? model.account_display_name : model.account_username.split('@')[0], font.pixelSize, appWindow.twemoji)
        textFormat: Text.StyledText
        font.weight: Font.Bold
        font.pixelSize: Theme.fontSizeSmall
        color: if ( myList.type === "notifications" && ( model.type === "favourite" || model.type === "reblog" )) {
                   ( pressed ? Theme.secondaryHighlightColor : (!highlight ? Theme.secondaryColor : Theme.secondaryHighlightColor ))
               } else ( pressed ? Theme.highlightColor : ( !highlight ? Theme.primaryColor : Theme.secondaryColor ))
        truncationMode: TruncationMode.Fade
        // At most half the width, and never over the time
        width: myList.type !== "follow" ? Math.min(contentWidth, parent.width / 2,
                                                   lblDate.x - Theme.paddingMedium * 2) : parent.width - Theme.paddingMedium
        anchors {
            left: parent.left
            leftMargin: Theme.paddingMedium
        }
    }

    Label {
        id: lblScreenName
        // Hidden when a long name leaves no room for it
        visible: model.type !== "follow" && width > Theme.iconSizeSmall
        text: '@'+account_username
        font.pixelSize: Theme.fontSizeExtraSmall
        color: ( pressed ? Theme.secondaryHighlightColor : Theme.secondaryColor )
        truncationMode: TruncationMode.Fade
        anchors {
            left: lblName.right
            leftMargin: Theme.paddingMedium
            right: lblDate.left
            rightMargin: Theme.paddingMedium
            verticalCenter: lblName.verticalCenter
        }
    }

    Label {
        id: lblScreenNameFollow
        visible: model.type === "follow"
        text: '@'+account_username
        font.pixelSize: Theme.fontSizeExtraSmall
        color: ( pressed ? Theme.secondaryHighlightColor : Theme.secondaryColor )
        width: parent.width - Theme.paddingMedium
        truncationMode: TruncationMode.Fade
        anchors {
            top: lblName.bottom
            left: parent.left
            leftMargin: Theme.paddingMedium
        }
    }

    Label {
        id: lblDate
        text: Format.formatDate(created_at, Formatter.DurationElapsedLong )
              //: After the time of a toot that has been edited
              + (model.status_edited_at ? " · " + qsTr("edited") : "")
        //text: Format.formatDate(created_at, new Date() - created_at < 60*60*1000 ? Formatter.DurationElapsedLong : Formatter.TimeValueTwentyFourHours)
        font.pixelSize: Theme.fontSizeExtraSmall
        color: ( pressed ? Theme.highlightColor : Theme.secondaryColor )
        horizontalAlignment: Text.AlignRight
        anchors {
            right: parent.right
            rightMargin: Theme.horizontalPageMargin
            verticalCenter: lblName.verticalCenter
        }
    }
}
