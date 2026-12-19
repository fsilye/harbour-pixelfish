.pragma library
.import "TwemojiCodes.js" as Data

/*
 * Shows emoji as Twemoji pictures (https://github.com/jdecked/twemoji,
 * graphics CC-BY 4.0) instead of the system font. The pictures are
 * downloaded when the user turns emoji on in Settings, and come from the
 * phone afterwards, through image://twemoji (src/twemoji.cpp).
 *
 * Only the text shown is changed: the toots in the models keep their
 * emoji as text, for copying, editing and previews.
 */

var base = "image://twemoji/"

var known = null    // file names, e.g. "1f469-200d-1f4bb"
var starts = null   // the first code point of each
var maxLength = 1   // the most code points in one emoji

// Text that may have an emoji: a quick test before looking closer
var maybe = /[©®‼-㊙\ud83c-\ud83e]|[#*0-9]️?⃣/
// Where an emoji may start
var candidate = /[©®‼-㊙\ud83c-\ud83e]|[#*0-9](?=️?⃣)/g

function init() {
    known = {}
    starts = {}
    Data.codes.split(" ").forEach(function(code) {
        known[code] = true
        var parts = code.split("-")
        starts[parts[0]] = true
        if (parts.length > maxLength) maxLength = parts.length
    })
}

function codePointAt(text, i) {
    var c = text.charCodeAt(i)
    if (c >= 0xd800 && c < 0xdc00 && i + 1 < text.length) {
        var d = text.charCodeAt(i + 1)
        if (d >= 0xdc00 && d < 0xe000) return (c - 0xd800) * 0x400 + (d - 0xdc00) + 0x10000
    }
    return c
}

/*
 * The emoji that starts at i: { code, end }, or null. The longest one
 * wins, so a family or a flag is one picture, not several.
 */
function emojiAt(text, i) {
    var first = codePointAt(text, i)
    if (!starts[first.toString(16)]) return null
    var points = [], ends = [], j = i
    while (j < text.length && points.length < maxLength) {
        var cp = codePointAt(text, j)
        j += cp > 0xffff ? 2 : 1
        points.push(cp)
        ends.push(j)
    }
    for (var n = points.length; n > 0; n--) {
        var seq = points.slice(0, n)
        var hasVariant = seq.indexOf(0xfe0f) !== -1
        // Twemoji names leave out U+FE0F, except in sequences with a joiner
        var plain = seq.filter(function(p) { return p !== 0xfe0f })
        var code = null
        if (seq.indexOf(0x200d) !== -1 && known[hex(seq)]) code = hex(seq)
        else if (known[hex(plain)]) code = hex(plain)
        if (!code) continue
        // Asked to show as text
        if (n < points.length && points[n] === 0xfe0e) return null
        // © ® ™ stay text unless asked to show as emoji
        if (!hasVariant && (code === "a9" || code === "ae" || code === "2122")) return null
        var end = ends[n - 1]
        if (n < points.length && points[n] === 0xfe0f) end = ends[n]
        return { code: code, end: end }
    }
    return null
}

function hex(points) {
    return points.map(function(p) { return p.toString(16) }).join("-")
}

function picture(code, size) {
    return '<img src="' + base + code + "@" + size + '" width="' + size + '" height="' + size + '" align="middle">'
}

/* Rich or styled text (HTML) with its emoji as pictures of the given size */
function emojify(html, size) {
    if (!html || !maybe.test(html)) return html || ""
    if (!known) init()
    var parts = String(html).split(/(<[^>]*>)/)
    for (var p = 0; p < parts.length; p += 2) {
        var text = parts[p]
        if (!text || !maybe.test(text)) continue
        var out = ""
        var from = 0
        var m
        candidate.lastIndex = 0
        while ((m = candidate.exec(text)) !== null) {
            var found = emojiAt(text, m.index)
            if (!found) continue
            out += text.substring(from, m.index) + picture(found.code, size)
            from = found.end
            candidate.lastIndex = from
        }
        parts[p] = out + text.substring(from)
    }
    return parts.join("")
}

/* Plain text (e.g. a name) as styled text, with its emoji as pictures */
function emojifyText(text, size) {
    var html = String(text || "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    return emojify(html, size)
}

/* The picture of one emoji, or "" when there is none */
function url(glyph) {
    if (!known) init()
    var found = emojiAt(glyph, 0)
    return found ? base + found.code : ""
}
