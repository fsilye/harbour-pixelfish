import QtQuick 2.0
import Sailfish.Silica 1.0
import Amber.Web.Authorization 1.0
import "../lib/API.js" as Logic




Page {
     property bool debug: false
     property string pendingInstance: ""

    id: loginPage
    // The effective value will be restricted by ApplicationWindow.allowedOrientations
    allowedOrientations: Orientation.All

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        VerticalScrollDecorator {}

        Column {
            id: column
            width: parent.width
            PageHeader {
                title: qsTr("Login")
            }

            SectionHeader {
                text: qsTr("Pixelfed server")
            }

            // Logs in through the phone's own web browser, never a view inside the app
            OAuth2Ac {
                id: mastodonOAuth
                authorizationEndpoint: instance.text + "/oauth/authorize"
                tokenEndpoint: instance.text + "/oauth/token"
                scopes: ["read", "write", "follow"]
                redirectListener.port: 7538

                // Pixelfed refuses the redirect_uri Amber sends by default; it
                // wants the registered address as redirect_uris instead
                redirectUri: " "
                customParameters: ({ redirect_uris: "http://127.0.0.1:7538" })

                onErrorOccurred: console.log("OAuth2 Error: " + error.code + " = " + error.message + " : " + error.httpCode)

                onReceivedAuthorizationCode: {
                    console.log("Got auth code, about to request token.")
                }

                onReceivedAccessToken: {
                    console.log("Got access token")
                    // Kept as an account, like the start-up does with old settings:
                    // the feeds read the active account, and other settings stay
                    if (!Logic.conf.accounts)
                        Logic.conf.accounts = []
                    Logic.conf.accounts.push({
                                                 instance: loginPage.pendingInstance,
                                                 api_user_token: token.access_token,
                                                 login: true,
                                                 type: 1
                                             })
                    Logic.setActiveAccount(Logic.conf.accounts.length - 1)
                    // The first login: the welcome page, once, over the main page
                    var welcome = !Logic.conf['welcomeShown']
                    Logic.conf['welcomeShown'] = true
                    Logic.saveData()
                    pageStack.replace(Qt.resolvedUrl("MainPage.qml"), { showWelcome: welcome })
                }
            }

            TextField {
                id: instance
                focus: true
                label: qsTr("Server address")
                text: "https://"
                width: parent.width
                validator: RegExpValidator { regExp: /^(ftp|http|https):\/\/[^ "]+$/ }
                EnterKey.enabled: instance.acceptableInput;
                EnterKey.highlighted: instance.acceptableInput;
                EnterKey.iconSource: "image://theme/icon-m-accept"
                EnterKey.onClicked: {
                    Logic.api = Logic.mastodonAPI({ instance: instance.text, api_user_token: "" });
                    Logic.api.registerApplication("PixelFish",
                                                  "http://127.0.0.1:7538",
                                                  ["read", "write", "follow"], //scopes
                                                  "https://github.com/fsilye/harbour-pixelfish#readme", //website on the login screen
                                                  function(data) {

                                                      if (debug) console.log(data)
                                                      // Not put in place of Logic.conf: that dropped the
                                                      // accounts and settings, and the feeds stayed empty
                                                      var conf = JSON.parse(data)
                                                      loginPage.pendingInstance = instance.text
                                                      // we got our application

                                                      mastodonOAuth.clientId = conf["client_id"]
                                                      mastodonOAuth.clientSecret = conf["client_secret"];

                                                      // Pixelfed: the listener does not start by itself
                                                      mastodonOAuth.redirectListener.startListening()
                                                      mastodonOAuth.authorizeInBrowser()
                                                  }
                                                  );
                }
            }

            Label {
                id: serviceDescr
                text: qsTr("Enter the address of your Pixelfed server, e.g. https://pixelfed.social.\n\nPixelfed is a free, open-source and ad-free network for sharing photos. It is decentralized: pick a server you trust, and you can still follow and share with people on every other Pixelfed server, and in the rest of the Fediverse. Your photos are not sold or shown to you by an algorithm.")
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.highlightColor
                wrapMode: Text.WordWrap
                width: parent.width
                anchors {
                    topMargin: Theme.paddingMedium
                    left: parent.left
                    leftMargin: Theme.horizontalPageMargin
                    right: parent.right
                    rightMargin: Theme.horizontalPageMargin
                }
            }
        }
    }
}
