.pragma library
.import QtQuick.LocalStorage 2.0 as LS
.import "Twemoji.js" as Twemoji

var debug = false;
var db = LS.LocalStorage.openDatabaseSync("pixelfish", "", "harbour-pixelfish", 100000);
var conf = {};
var mediator = (function(){
    var subscribe = function(channel, fn){
        if(!mediator.channels[channel]) mediator.channels[channel] = [];
        mediator.channels[channel].push({ context : this, callback : fn });
        return this;
    };

    var publish = function(channel){
        if(!mediator.channels[channel]) return false;
        var args = Array.prototype.slice.call(arguments, 1);
        for(var i = 0, l = mediator.channels[channel].length; i < l; i++){
            var subscription = mediator.channels[channel][i];
            subscription.callback.apply(subscription.context, args);
        };
        return this;
    };

    return {
        channels : {},
        publish : publish,
        subscribe : subscribe,
        installTo : function(obj){
            obj.subscribe = subscribe;
            obj.publish = publish;
        }
    };
}());

function getActiveAccount() {
    // not sure if this can be used for dynamic qobject properties
    return conf.accounts[conf.activeAccount] || {}
}

function setActiveAccount(index) {
    var account = conf.accounts[index]
    conf.activeAccount = index

    api.setConfig("instance", account.instance)
    api.setConfig("api_user_token", account.api_user_token)

    clearModels()
}

function removeActiveAccount() {
    // returns true if login page must be shown
    conf.accounts.splice(conf.activeAccount, 1)
    if (conf.accounts.length)
        setActiveAccount(0)
    else {
        conf.activeAccount = null
        return true
    }
    return false
}

var init = function(){
    if (debug) console.log("db.version: "+db.version);
    if(db.version === '') {
        db.transaction(function(tx) {
            tx.executeSql('CREATE TABLE IF NOT EXISTS settings ('
                          + ' key TEXT UNIQUE, '
                          + ' value TEXT '
                          + ');');
            //tx.executeSql('INSERT INTO settings (key, value) VALUES (?, ?)', ["conf", "{}"]);
        });
        db.changeVersion('', '0.1', function(tx) {

        });
    }
    db.transaction(function(tx) {
        var rs = tx.executeSql('SELECT * FROM settings;');
        if (debug) console.log("READING CONF FROM DB")
        for (var i = 0; i < rs.rows.length; i++) {
            //var json = JSON.parse(rs.rows.item(i).value);
            if (debug) console.log(rs.rows.item(i).key+" \t > \t "+rs.rows.item(i).value)
            conf[rs.rows.item(i).key] = JSON.parse(rs.rows.item(i).value)
        }
        if (debug) console.log("END OF READING")
        if (debug) console.log(JSON.stringify(conf));
        mediator.publish('confLoaded', { loaded: true});
    });
};

function saveData() {
    if (debug) console.log("SAVING CONF TO DB")
    db.transaction(function(tx) {
        for (var key in conf) {
            if (conf.hasOwnProperty(key)){
                if (debug) console.log(key + "\t>\t"+JSON.stringify(conf[key]));
                if (typeof conf[key] === "object" && conf[key] === null) {
                    tx.executeSql('DELETE FROM settings WHERE key=? ', [key])
                } else {
                    tx.executeSql('INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?) ', [key, JSON.stringify(conf[key])])
                }
            }
        }
        if (debug) console.log("END OF SAVING")
    });
}

var tootParser = function(data){
    if (debug) console.log(data)
    var ret = {};
    ret.id = data.id
    ret.content = data.content
    ret.created_at = data.created_at
    ret.in_reply_to_account_id = data.in_reply_to_account_id
    ret.in_reply_to_id = data.in_reply_to_id

    ret.user_id = data.account.id
    ret.user_locked = data.account.locked
    ret.username = data.account.username
    ret.display_name = data.account.display_name
    ret.avatar_static = data.account.avatar_static

    ret.favourited = data.favourited ? true : false
    ret.status_favourites_count = data.favourites_count ? data.favourites_count : 0

    ret.reblog = data.reblog ? true : false
    ret.reblogged = data.reblogged ? true : false
    ret.status_reblogs_count = data.reblogs_count ? data.reblogs_count : false

    ret.bookmarked = data.bookmarked ? true : false

    ret.muted = data.muted ? true : false
    ret.sensitive = data.sensitive ? true : false
    ret.visibility = data.visibility ? data.visibility : false

    if (debug) console.log(ret)
}

var test = 1;

Qt.include("Mastodon.js")

var modelTLhome = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles: true }', Qt.application, 'InternalQmlObject');
var modelTLpublic = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles: true }', Qt.application, 'InternalQmlObject');
var modelTLlocal = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles: true }', Qt.application, 'InternalQmlObject');
// Notifications about comments show the photo commented on: fetched once
var parentThumbs = {};
var modelTLnotifications = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles: true }', Qt.application, 'InternalQmlObject');
var modelTLsearch = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles: true }', Qt.application, 'InternalQmlObject');
var modelTLbookmarks = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles: true }', Qt.application, 'InternalQmlObject');

/*
 * Split an emoji at the start of a title from the rest, e.g. "🐘 Friends"
 * gives { emoji: "🐘", text: "Friends" }. 
 */
function splitLeadingEmoji(title) {
    var s = String(title || "")
    var re = /^((?:[\uD800-\uDBFF][\uDC00-\uDFFF]|[©®‼⁉™ℹ←-⇿⌚-⏿Ⓜ■-➿⤴⤵⬀-⯿〰〽㊗㊙]|[#*0-9](?=️?⃣))(?:️|⃣|\uD83C[\uDFFB-\uDFFF])*(?:\uD83C[\uDDE6-\uDDFF])?(?:‍(?:[\uD800-\uDBFF][\uDC00-\uDFFF]|[☀-➿])(?:️|\uD83C[\uDFFB-\uDFFF])*)*)\s*/
    var m = re.exec(s)
    if (!m)
        return { emoji: "", text: s }
    var rest = s.substring(m[0].length)
    return { emoji: m[1], text: rest.length ? rest : s }
}

/*
 * The text of a toot for a short preview, as StyledText without links, line
 * breaks or pictures. A content warning is shown instead of the text.
 */
function plainPreview(content, spoiler) {
    if (spoiler)
        return String(spoiler).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    return String(content || "").replace(/<br\s*\/?>|<\/p>/gi, " ").replace(/<[^>]*>/g, "")
                                .replace(/\s+/g, " ").trim()
}

/*
* Adds notifications (newest first) to the list, with one row per toot for
* likes and boosts: the latest of them. A new like or boost on a toot that
* already has a row moves the row to the top. Returns the number of rows added.
*/
function addNotifications(model, mode, items) {
    var likeKey = function(item) {
        return (item.type === "favourite" || item.type === "reblog") && item.status_id
                ? String(item.status_id) : ""
    }
    var ids = {}
    var liked = {}
    var i, key
    for (i = 0; i < model.count; i++) {
        var row = model.get(i)
        ids[row.id] = true
        key = likeKey(row)
        if (key && mode === "append") liked[key] = true
    }

    var rows = []
    for (i = 0; i < items.length; i++) {
        if (ids[items[i].id]) continue
        key = likeKey(items[i])
        if (key) {
            // A newer like or boost on the same toot is shown already
            if (liked[key]) continue
            liked[key] = true
        }
        rows.push(items[i])
    }

    if (mode === "append") {
        for (i = 0; i < rows.length; i++) model.append(rows[i])
    } else {
        for (i = rows.length - 1; i >= 0; i--) model.insert(0, rows[i])
        // The rows these likes had before
        for (i = model.count - 1; i >= rows.length; i--) {
            key = likeKey(model.get(i))
            if (key && liked[key]) model.remove(i)
        }
    }
    return rows.length
}

/*
 * A copy of a toot in a list, to add to another list. The attachments are a
 * list of their own in the model: they are copied too, because the two lists
 * would otherwise share it, and it would be gone when one of them is.
 */
function copyRow(row) {
    var copy = {}
    for (var key in row) {
        if (key !== "objectName" && key !== "attachments" && typeof row[key] !== "function")
            copy[key] = row[key]
    }
    copy.attachments = []
    for (var i = 0; row.attachments && i < row.attachments.count; i++) {
        var a = row.attachments.get(i)
        copy.attachments.push({ id: a.id, type: a.type, url: a.url,
                                preview_url: a.preview_url, description: a.description })
    }
    return copy
}

/*
 * The feeds on the main page, in their order, by slug. Those in requiredFeeds
 * are always shown; the others can be hidden in Settings (conf.hiddenFeeds).
 */
var feeds = ["home", "notifications", "local", "federated", "bookmarks", "hashtags", "collections", "stories", "search"]
var requiredFeeds = ["home", "notifications", "local", "search"]

function feedShown(slug) {
    if (requiredFeeds.indexOf(slug) !== -1) return true
    var hidden = conf.hiddenFeeds || []
    return hidden.indexOf(slug) === -1
}

function shownFeeds() {
    return feeds.filter(feedShown)
}

function setFeedShown(slug, shown) {
    if (requiredFeeds.indexOf(slug) !== -1) return
    var hidden = (conf.hiddenFeeds || []).filter(function(s) { return s !== slug })
    if (!shown) hidden.push(slug)
    conf.hiddenFeeds = hidden
    saveData()
}

/*
 * Shows an edited toot (item, from parseToot) in the lists: the timelines
 * here and the extra models given, e.g. the list the toot was edited from.
 */
function updateStatus(item, extraModels) {
    var keys = ["content", "status_spoiler_text", "status_sensitive", "poll_json", "card_url",
                "card_title", "card_description", "card_image", "card_type", "card_provider",
                "status_mentions", "status_visibility", "status_language", "status_edited_at"]
    var models = [modelTLhome, modelTLpublic, modelTLlocal, modelTLnotifications,
                  modelTLsearch, modelTLbookmarks].concat(extraModels || [])
    models.forEach(function(model) {
        if (!model || typeof model.count === "undefined") return
        for (var i = 0; i < model.count; i++) {
            if (String(model.get(i).status_id) !== String(item.status_id)) continue
            for (var k = 0; k < keys.length; k++)
                if (typeof item[keys[k]] !== "undefined") model.setProperty(i, keys[k], item[keys[k]])
            setAttachments(model, i, item.attachments || [])
        }
    })
}

/*
 * Emoji as Twemoji pictures, a little larger than the text around them.
 * pixelSize: the text's font size; on: appWindow.twemoji, so the text
 * changes when Twemoji is turned on or off.
 */
function emojify(html, pixelSize, on) {
    return on ? Twemoji.emojify(html, Math.round(pixelSize * 1.2)) : (html || "")
}

/* Plain text, e.g. a name, as styled text, with Twemoji pictures when on */
function emojifyText(text, pixelSize, on) {
    if (on) return Twemoji.emojifyText(text, Math.round(pixelSize * 1.2))
    return String(text || "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
}

/* The Twemoji picture of one emoji, or "" */
function emojiUrl(glyph) {
    return Twemoji.url(glyph)
}

/*
 * Puts the attachments into the row's own list of them: a list given with
 * setProperty would not replace that list, and the toot kept the old media.
 */
function setAttachments(model, i, attachments) {
    var list = model.get(i).attachments
    if (!list || typeof list.clear !== "function") {
        model.setProperty(i, "attachments", attachments)
        return
    }
    list.clear()
    attachments.forEach(function(a) {
        var row = {}
        for (var k in a)
            if (a[k] !== null && typeof a[k] !== "object") row[k] = a[k]
        list.append(row)
    })
}

/*
 * The length of a toot as Mastodon counts it: a link counts as 23
 * characters, and @user@server as @user.
 */
function tootLength(text) {
    return String(text || "")
        .replace(/https?:\/\/[^\s]+/g, "xxxxxxxxxxxxxxxxxxxxxxx")
        .replace(/(^|[^\w])@(\w+)@[\w.-]+\w/g, "$1@$2")
        .length
}

/*
 * Languages a toot can be written in (ISO 639-1), with their own names.
 * Used when the server does not list its languages (before Mastodon 4.0).
 */
var languages = [
    ["ar", "العربية"], ["bg", "Български"], ["ca", "Català"], ["cs", "Čeština"],
    ["cy", "Cymraeg"], ["da", "Dansk"], ["de", "Deutsch"], ["el", "Ελληνικά"],
    ["en", "English"], ["eo", "Esperanto"], ["es", "Español"], ["et", "Eesti"],
    ["eu", "Euskara"], ["fa", "فارسی"], ["fi", "Suomi"], ["fr", "Français"],
    ["fy", "Frysk"], ["ga", "Gaeilge"], ["gl", "Galego"], ["he", "עברית"],
    ["hi", "हिन्दी"], ["hr", "Hrvatski"], ["hu", "Magyar"], ["id", "Bahasa Indonesia"],
    ["is", "Íslenska"], ["it", "Italiano"], ["ja", "日本語"], ["ko", "한국어"],
    ["lt", "Lietuvių"], ["lv", "Latviešu"], ["nb", "Norsk bokmål"], ["nl", "Nederlands"],
    ["nn", "Norsk nynorsk"], ["pl", "Polski"], ["pt", "Português"], ["ro", "Română"],
    ["ru", "Русский"], ["se", "Davvisámegiella"], ["sk", "Slovenčina"], ["sl", "Slovenščina"],
    ["sr", "Српски"], ["sv", "Svenska"], ["th", "ไทย"], ["tr", "Türkçe"],
    ["uk", "Українська"], ["vi", "Tiếng Việt"], ["zh", "中文"]
].map(function(l) { return { code: l[0], name: l[1] } })

function languageName(code, list) {
    var all = languages.concat(list || [])
    for (var i = 0; i < all.length; i++)
        if (all[i].code === code) return all[i].name
    return code
}

/* The language of a new toot: the last one chosen, else the phone's */
function postLanguage() {
    if (conf.postLanguage) return conf.postLanguage
    var code = Qt.locale().name.split("_")[0]
    return code === "no" ? "nb" : code
}

/* Remembers the language chosen, and keeps the 5 last used first in the list */
function setPostLanguage(code) {
    if (!code) return
    conf.postLanguage = code
    conf.recentLanguages = [code].concat((conf.recentLanguages || []).filter(function(c) {
        return c !== code
    })).slice(0, 5)
    saveData()
}

function clearModels() {
    [modelTLhome, modelTLpublic, modelTLlocal, modelTLnotifications, modelTLsearch, modelTLbookmarks]
        .forEach(function(m) { m.clear() })
}

var notificationsList = []

var notificationGenerator = function(item){
    var notification;
    switch (item.urgency){
    case "normal":
        notification = Qt.createQmlObject('import org.nemomobile.notifications 1.0;  Notification {  category: "x-harbour.pixelfish.activity";  appName: "Tooter β"; itemCount: 1; remoteActions: [  { "name": "default", "displayName": "Do something", "icon": "icon-s-certificates",  "service": "org.sailfishos.fileservice",  "path": "/",  "iface": "org.sailfishos.fileservice",  "method": "openUrl", "arguments": [ "'+item.key+'" ] }];  urgency: Notification.Normal;  }', Qt.application, 'InternalQmlObject');
        break;
    case "critical":
        notification = Qt.createQmlObject('import org.nemomobile.notifications 1.0; Notification { appName: "Tooter β"; itemCount: 1; remoteActions: [ { "name": "default", "displayName": "Do something", "icon": "icon-s-certificates", "service": "org.sailfishos.fileservice", "path": "/", "iface": "org.sailfishos.fileservice", "method": "openUrl", "arguments": [ "'+item.key+'" ] }]; urgency: Notification.Critical;  }', Qt.application, 'InternalQmlObject');
        break;
    default:
        notification = Qt.createQmlObject('import org.nemomobile.notifications 1.0; Notification { category: "x-harbour.pixelfish.activity"; appName: "Tooter β"; itemCount: 1; remoteActions: [ { "name": "default", "displayName": "Do something", "icon": "icon-s-certificates", "service": "org.sailfishos.fileservice", "path": "/", "iface": "org.sailfishos.fileservice", "method": "openUrl", "arguments": [  "'+item.key+'" ] }]; urgency: Notification.Low;  }', Qt.application, 'InternalQmlObject');
    }

    notification.timestamp = item.timestamp
    notification.summary = item.summary
    notification.body = item.body
    if(item.previewBody)
        notification.previewBody = item.previewBody;
    else
        notification.previewBody = item.body;
    if(item.previewSummary)
        notification.previewSummary = item.previewSummary;
    else
        notification.previewSummary = item.summary
    if(notification.replacesId){ notification.replacesId = 0 }
    notification.publish()
}

var notifier = function(item){

 /* do not process messages older than 12 hours*/
 var today = new Date();
 var itemDate = item.created_at;
 if (Date.parse(today) - Date.parse(itemDate) > 43200000 ) {
     return;
 }

    item.content = item.content.replace(/(<([^>]+)>)/ig,"").replaceAll("&quot;", "\"")

    var msg;
    switch (item.type){
    case "favourite":
        msg = {
            urgency: "normal",
            timestamp: item.created_at,
            summary: (item.reblog_account_display_name !== "" ? item.reblog_account_display_name : '@'+item.reblog_account_username) + ' ' + qsTr("favourited"),
            body: item.content,
            service: 'toot',
            key: item.status_url
        }
        break;

    case "follow":
        msg = {
            urgency: "critical",
            timestamp: item.created_at,
            summary: (item.account_display_name !== "" ? item.account_display_name : '@'+item.account_username),
            body: qsTr("followed you"),
            service: 'profile',
            key: item.account_username
        }
        break;

    case "reblog":
        msg = {
            urgency: "low",
            timestamp: item.created_at,
            summary: (item.reblog_account_display_name !== "" ? item.reblog_account_display_name : '@'+item.reblog_account_username) + ' ' + qsTr("boosted"),
            body: item.content,
            service: 'toot',
            key: item.status_url
        }
        break;

    case "mention":
        msg = {
            urgency: "critical",
            timestamp: item.created_at,
            summary: (item.account_display_name !== "" ? item.account_display_name : '@'+item.account_username) + ' ' + qsTr("said"),
            body: item.content,
            previewBody: (item.account_display_name !== "" ? item.account_display_name : '@'+item.account_username) + ' ' + qsTr("said") + ': ' + item.content,
            service: 'toot',
            key: item.status_url
        }
        break;

    default:
        //console.log(JSON.stringify(messageObject.data))
        return;
    }
    notificationGenerator(msg)
}


var api;

function func() {
    if (debug) console.log(api)
}

/**
 * Parse a URL to detect if it's a Mastodon resource (status, profile, tag)
 * Returns: { type: "status"|"profile"|"tag"|"unknown", data: {...} }
 *
 * Supported patterns:
 * - Status: https://instance.tld/@username/123456789
 * - Status (alt): https://instance.tld/users/username/statuses/123456789
 * - Profile: https://instance.tld/@username
 * - Profile (alt): https://instance.tld/users/username
 * - Tag: https://instance.tld/tags/tagname, /tag/tagname or /discover/tags/tagname
 */
function parseMastodonUrl(url) {
    if (!url || typeof url !== "string") {
        return { type: "unknown", url: url }
    }

    // Ensure it's an HTTP(S) URL
    if (!url.match(/^https?:\/\//i)) {
        return { type: "unknown", url: url }
    }

    // Normalize: leave out ?query and #fragment (Pixelfed's hashtag links
    // end in "?src=hash"), and trailing slash(es), before parsing
    var normalizedUrl = url.split(/[?#]/)[0].replace(/\/+$/, '')

    var parts = normalizedUrl.split("/")
   if (debug) console.log("logging parts");
   if (debug) console.log(parts);
   parts[0] = "https:";
   parts[1] = "";
   parts[2] = "instance.tld";
    //, parts[3] = path

    /*if (parts.length < 4) {
        return { type: "unknown", url: url }
    }*/

    var instance = parts[2]
    var pathPart1 = parts[3]
    var pathPart2 = parts.length > 4 ? parts[4] : null
    var pathPart3 = parts.length > 5 ? parts[5] : null
    var pathPart4 = parts.length > 6 ? parts[6] : null


    // Tag patterns: /tags/tagname or /tag/tagname
    if (parts.length === 5 && (pathPart1 === "tags" || pathPart1 === "tag")) {
        return {
            type: "tag",
            instance: instance,
            tag: decodeURIComponent(pathPart2),
            url: url
        }
    }

    // Pixelfed's tag pattern: /discover/tags/tagname
    if (parts.length === 6 && pathPart1 === "discover" && pathPart2 === "tags") {
        return {
            type: "tag",
            instance: instance,
            tag: decodeURIComponent(pathPart3),
            url: url
        }
    }

    // Profile pattern: /@username (length 4, starts with @)
    if (parts.length === 4 && pathPart1 && pathPart1[0] === "@") {
        return {
            type: "profile",
            instance: instance,
            username: pathPart1.substring(1),  // Remove the @
            acct: pathPart1.substring(1) + "@" + instance,
            url: url
        }
    }

    // Status pattern: /@username/123456789 (length 5, starts with @, numeric ID)
    if (parts.length === 5 && pathPart1 && pathPart1[0] === "@" && /^\d+$/.test(pathPart2)) {
        return {
            type: "status",
            instance: instance,
            username: pathPart1.substring(1),
            statusId: pathPart2,
            url: url
        }
    }

    // Alternative profile pattern: /users/username (length 5)
    if (parts.length === 5 && pathPart1 === "users") {
        return {
            type: "profile",
            instance: instance,
            username: pathPart2,
            acct: pathPart2 + "@" + instance,
            url: url
        }
    }

    // Alternative status pattern: /users/username/statuses/123456789 (length 7)
    if (parts.length === 7 && pathPart1 === "users" && pathPart3 === "statuses" && /^\d+$/.test(pathPart4)) {
        return {
            type: "status",
            instance: instance,
            username: pathPart2,
            statusId: pathPart4,
            url: url
        }
    }

    return { type: "unknown", url: url }
}

// seqDecode(str) -> decoded string
// Decodes %XX sequences (UTF-8 aware). Invalid % sequences are kept as-is.
function seqDecode(input) {
        if (typeof input !== "string")
            return input;
        // Decode an array of bytes (0-255) as UTF-8, falling back to raw chars
        function utf8ToString(bytes) {
            var s = "";
            var i = 0;
            while (i < bytes.length) {
                var b1 = bytes[i];
                var code, need;
                if (b1 < 0x80)       { code = b1;            need = 0; }
                else if (b1 < 0xC0)  { code = b1;            need = 0; } // stray continuation byte
                else if (b1 < 0xE0)  { code = b1 & 0x1F;     need = 1; }
                else if (b1 < 0xF0)  { code = b1 & 0x0F;     need = 2; }
                else if (b1 < 0xF8)  { code = b1 & 0x07;     need = 3; }
                else                 { code = b1;            need = 0; } // invalid lead byte

                var ok = true;
                for (var k = 1; k <= need; ++k) {
                    if (i + k >= bytes.length || (bytes[i + k] & 0xC0) !== 0x80) {
                        ok = false;
                        break;
                    }
                    code = (code << 6) | (bytes[i + k] & 0x3F);
                }

                if (!ok) {
                    s += String.fromCharCode(b1);   // keep raw byte, skip one
                    i += 1;
                } else {
                    if (code > 0xFFFF) {            // astral char -> surrogate pair
                        code -= 0x10000;
                        s += String.fromCharCode(0xD800 + (code >> 10), 0xDC00 + (code & 0x3F));
                    } else {
                        s += String.fromCharCode(code);
                    }
                    i += 1 + need;
                }
            }
            return s;
        }

        var out = "";
        var bytes = [];
        var i = 0;
        var n = input.length;

        function flush() {
            if (bytes.length) {
                out += utf8ToString(bytes);
                bytes = [];
            }
        }

        while (i < n) {
            var c = input.charAt(i);
            if (c === "%" && i + 2 < n) {
                var hex = input.substring(i + 1, i + 3);
                if (/^[0-9A-Fa-f]{2}$/.test(hex)) {
                    bytes.push(parseInt(hex, 16));
                    i += 3;
                    continue;
                }
            }
            flush();
            out += c;
            i += 1;
        }
        flush();

        return out;
}


/**
 * A row for a ListModel from a Starter Kit as Pixelfed sends it (summary:
 * covers, faces, account). Lists become text with one address per line,
 * since a ListModel cannot hold them. A kit marked sensitive shows no photos.
 */
function starterKitRow(k, ownerAcct) {
    var hide = k.sensitive === true || k.sensitive_by_staff === true
    var covers = []
    var list = k.covers || []
    for (var i = 0; !hide && i < list.length && covers.length < 3; i++) {
        if (!list[i] || list[i].sensitive) continue
        var u = list[i].preview_url || list[i].url
        if (u) covers.push(String(u))
    }
    var faces = []
    var f = k.faces || []
    for (var j = 0; j < f.length && faces.length < 4; j++)
        if (f[j] && f[j].avatar) faces.push(String(f[j].avatar))
    return {
        "kitId": String(k.id),
        "name": k.name || "",
        "acct": k.account && k.account.acct ? String(k.account.acct) : (ownerAcct || ""),
        "itemCount": k.item_count || 0,
        "covers": covers.join("\n"),
        "faces": faces.join("\n"),
        "sensitive": hide
    }
}
