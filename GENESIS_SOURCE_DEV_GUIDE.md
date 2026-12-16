# Genesis Custom Source Developer Guide

Genesis runs **any** external manga, webtoon, or comic site without rebuilding the iOS app. Every source is either:
1. A **JavaScript plugin (`.js`)** executed natively via iOS `JavaScriptCore`,
2. A **Remote Repo Catalog (`index.json`)** pointing to one or more `.js` plugins hosted on GitHub / any HTTPS server, or
3. A built-in **MangaDex API v5** or **OPDS** feed.

---

## 1. Quick-Start `.js` Plugin Template

Every Genesis `.js` plugin defines one top-level `var source = { ... }` object with 5 methods:

```javascript
var source = {
  name: "My Manga Site",
  baseUrl: "https://example.org",
  language: "EN",
  version: "1.0.0",
  isNSFW: false,

  // 1. Trending / Popular list (returns array of manga objects)
  getPopular: function(page) {
    return this.search("", page);
  },

  // 2. Latest updates list (returns array of manga objects)
  getLatest: function(page) {
    return this.search("", page);
  },

  // 3. Search by query string (returns array of manga objects)
  search: function(query, page) {
    var url = this.baseUrl + "/search?q=" + genesis.encodeURIComponent(query || "") + "&page=" + (page || 1);
    var html = genesis.httpGet(url, { "Referer": this.baseUrl + "/" });

    var hits = genesis.matchAll(
      html,
      '<a[^>]*href="([^"]+)"[^>]*title="([^"]+)"[^>]*>.*?<img[^>]*src="([^"]+)"'
    );

    return hits.map(function(m) {
      return {
        id: m[1],
        url: m[1].indexOf("http") === 0 ? m[1] : (source.baseUrl + m[1]),
        title: genesis.decodeHTML(m[2]),
        coverUrl: m[3],
        author: "Unknown",
        status: "Ongoing",
        genres: ["Action"]
      };
    });
  },

  // 4. Fetch chapters for a selected manga
  getChapters: function(mangaUrl, mangaId) {
    var html = genesis.httpGet(mangaUrl, { "Referer": this.baseUrl + "/" });
    var hits = genesis.matchAll(html, '<a[^>]*class="chapter-link"[^>]*href="([^"]+)"[^>]*>(.*?)</a>');

    return hits.map(function(m, idx) {
      var cleanName = genesis.stripTags(m[2]);
      var num = cleanName.match(/([0-9]+(?:\.[0-9]+)?)/);
      return {
        id: m[1],
        url: m[1].indexOf("http") === 0 ? m[1] : (source.baseUrl + m[1]),
        name: cleanName || ("Chapter " + (idx + 1)),
        chapterNumber: num ? parseFloat(num[1]) : (hits.length - idx),
        scanlator: source.name
      };
    });
  },

  // 5. Return ordered page image URLs (+ optional Referer header for CDN hotlink protection)
  getPages: function(chapterUrl, chapterId) {
    var html = genesis.httpGet(chapterUrl, { "Referer": this.baseUrl + "/" });
    var hits = genesis.matchAll(html, '<img[^>]*class="page-img"[^>]*src="([^"]+)"');

    return hits.map(function(m, idx) {
      return {
        index: idx + 1,
        imageUrl: m[1],
        headers: { "Referer": chapterUrl }
      };
    });
  }
};
```

> **Tip for JSON-based sites:** If the site has a REST JSON endpoint (e.g. WordPress REST, Madara JSON, custom API), call `var data = JSON.parse(genesis.httpGet(apiUrl));` instead of regex!

---

## 2. Built-In `genesis.*` Helper Bridge

Available globally inside every JS source:

| Helper | Description |
| :--- | :--- |
| `genesis.httpGet(url, headersObj)` | Performs an HTTP GET with a mobile iPhone `User-Agent` and returns the UTF-8 response string. |
| `genesis.httpPost(url, bodyString, headersObj)` | Performs an HTTP POST and returns the UTF-8 response string. |
| `genesis.matchAll(text, regexPattern)` | Runs `NSRegularExpression` (dot matches newlines) and returns an array of match arrays `[fullMatch, group1, group2, ...]`. |
| `genesis.stripTags(html)` | Removes `<script>`, `<style>`, and HTML tags, decodes entities, and normalizes whitespace. |
| `genesis.decodeHTML(text)` | Decodes `&amp;`, `&lt;`, `&gt;`, `&quot;`, `&#39;`, `&nbsp;`. |
| `genesis.encodeURIComponent(str)` | URL-encodes query parameters safely. |
| `genesis.log(msg)` | Logs debug output to the console. |

---

## 3. Hosting Your Own Source Repo (`index.json`)

You can host a static `index.json` + `.js` files on **GitHub Pages** or raw GitHub URLs and paste the `index.json` URL into **Search → Sources → Add**:

```json
{
  "name": "My Personal Sources",
  "sources": [
    {
      "id": "src-my-site",
      "name": "My Manga Site",
      "baseUrl": "https://example.org",
      "language": "EN",
      "version": "1.0.0",
      "isNSFW": false,
      "accentHex": "#FF3B5C",
      "scriptUrl": "https://raw.githubusercontent.com/<user>/<repo>/main/my-site.js",
      "runtime": "GenesisJS"
    }
  ]
}
```

Whenever a website changes its layout, update your `.js` file on GitHub (or edit it directly inside **Sources → Add → Write / Paste Custom JS Source**) — **you never have to re-sideload Genesis.**
