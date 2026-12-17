import Foundation

public enum BuiltInSources {
    public static let weebCentralJS = """
    var source = {
      id: "src-weebcentral",
      name: "WeebCentral",
      baseUrl: "https://weebcentral.com",
      language: "EN",
      version: "2.3.0",
      isNSFW: false,

      getFilters: function() {
        var html = genesis.httpGet(this.baseUrl + "/search", { "Referer": this.baseUrl + "/" });
        if (!html) return null;
        function extractValues(attrName) {
          var hits = genesis.matchAll(html, 'name="' + attrName + '"[^>]*value="([^"]+)"');
          var out = [];
          var seen = {};
          for (var i = 0; i < hits.length; i++) {
            var v = genesis.decodeHTML(hits[i][1] || "").trim();
            if (!v || seen[v.toLowerCase()]) continue;
            seen[v.toLowerCase()] = true;
            out.push(v);
          }
          return out;
        }
        var tags = extractValues("included_tag").sort();
        var statuses = extractValues("included_status");
        var types = extractValues("included_type");
        if (!tags.length) return null;
        return {
          statuses: statuses,
          types: types,
          supportsDemographics: false,
          supportsContentRating: true,
          supportsAuthor: false,
          supportsYear: false,
          supportsTagLogic: false,
          supportsCustomTagInput: true,
          sections: [
            {
              id: "wc-tags",
              title: "WeebCentral Tags",
              subtitle: "Live from WeebCentral · tap once = + Include · twice = − Exclude",
              defaultExpanded: true,
              tags: tags.map(function(t) { return { name: t, value: t }; })
            }
          ]
        };
      },

      getPopular: function(page, filters) {
        var offset = (Math.max(1, page || 1) - 1) * 24;
        var extra = this._buildFilterParams(filters, "Popularity");
        return this._fetch(this.baseUrl + "/search/data?limit=24&offset=" + offset + "&display_mode=Full%20Display" + extra);
      },

      getLatest: function(page, filters) {
        var offset = (Math.max(1, page || 1) - 1) * 24;
        var extra = this._buildFilterParams(filters, "Latest%20Updates");
        return this._fetch(this.baseUrl + "/search/data?limit=24&offset=" + offset + "&display_mode=Full%20Display" + extra);
      },

      search: function(query, page, filters) {
        var offset = (Math.max(1, page || 1) - 1) * 24;
        var q = genesis.encodeURIComponent(query || "");
        var extra = this._buildFilterParams(filters, q ? "Best%20Match" : "Popularity");
        var url = this.baseUrl + "/search/data?limit=24&offset=" + offset + "&display_mode=Full%20Display&text=" + q + extra;
        return this._fetch(url);
      },

      _buildFilterParams: function(filters, defaultSort) {
        var f = filters || {};
        var sort = defaultSort || "Popularity";
        if (f.sortBy === "latest" || f.sortBy === "recentlyAdded") sort = "Latest%20Updates";
        else if (f.sortBy === "titleAsc") sort = "Alphabetical";
        else if (f.sortBy === "popular") sort = "Popularity";
        var order = (f.sortBy === "titleAsc") ? "Ascending" : "Descending";
        var qs = "&sort=" + sort + "&order=" + order;
        if (f.includeNSFW === false) qs += "&adult=False";
        if (f.statuses && f.statuses.length) {
          for (var i = 0; i < f.statuses.length; i++) {
            qs += "&included_status=" + genesis.encodeURIComponent(f.statuses[i]);
          }
        }
        if (f.types && f.types.length) {
          for (var i = 0; i < f.types.length; i++) {
            if (f.types[i] === "Webtoon") continue;
            qs += "&included_type=" + genesis.encodeURIComponent(f.types[i]);
          }
        }
        var incTags = (f.includedTagValues && f.includedTagValues.length) ? f.includedTagValues : f.includedTags;
        if (incTags && incTags.length) {
          for (var i = 0; i < incTags.length; i++) {
            qs += "&included_tag=" + genesis.encodeURIComponent(incTags[i]);
          }
        }
        var excTags = (f.excludedTagValues && f.excludedTagValues.length) ? f.excludedTagValues : f.excludedTags;
        if (excTags && excTags.length) {
          for (var i = 0; i < excTags.length; i++) {
            qs += "&excluded_tag=" + genesis.encodeURIComponent(excTags[i]);
          }
        }
        return qs;
      },

      _fetch: function(url) {
        var html = genesis.httpGet(url, { "Referer": this.baseUrl + "/" });
        if (!html) return [];
        var cards = html.split('<article class="bg-base-300');
        var out = [];
        var seen = {};
        for (var i = 1; i < cards.length; i++) {
          var block = cards[i];
          var linkHits = genesis.matchAll(block, 'href="(https://weebcentral\\\\.com/series/([A-Z0-9]+)/([^"]+))"');
          if (!linkHits.length) continue;
          var seriesUrl = linkHits[0][1];
          var sid = linkHits[0][2];
          if (seen[sid]) continue;
          seen[sid] = true;

          var slugTitle = linkHits[0][3].replace(/-/g, " ");
          var titleHits = genesis.matchAll(block, 'alt="([^"]+) cover"');
          var rawTitle = titleHits.length ? genesis.decodeHTML(titleHits[0][1]) : slugTitle;
          var imgHits = genesis.matchAll(block, 'src="(https://temp\\\\.compsci88\\\\.com/cover/[^"]+)"');
          var cover = imgHits.length ? imgHits[0][1] : ("https://temp.compsci88.com/cover/fallback/" + sid + ".jpg");
          var statusHits = genesis.matchAll(block, '<strong>Status:</strong>[\\\\s\\\\S]*?<span>([^<]+)</span>');
          var status = statusHits.length ? genesis.decodeHTML(statusHits[0][1]).trim() : "Ongoing";
          var author = "WeebCentral";
          var authorSec = genesis.matchAll(block, '<strong>Author\\\\(s\\\\):[\\\\s\\\\S]*?</div>');
          if (authorSec.length) {
            var aHits = genesis.matchAll(authorSec[0][0], '<a[^>]*>([^<]+)</a>');
            if (aHits.length) author = genesis.decodeHTML(aHits[0][1]).trim();
          }
          var genres = [];
          var tagSec = genesis.matchAll(block, '<strong>Tag\\\\(s\\\\):[\\\\s\\\\S]*?</div>');
          if (tagSec.length) {
            var tHits = genesis.matchAll(tagSec[0][0], '<span>([^<]+)</span>');
            for (var t = 0; t < tHits.length; t++) {
              var g = genesis.decodeHTML(tHits[t][1]).replace(/,+$/, "").trim();
              if (g) genres.push(g);
            }
          }

          out.push({
            id: sid,
            url: seriesUrl,
            siteUrl: seriesUrl,
            title: rawTitle,
            coverUrl: cover,
            author: author,
            status: status,
            genres: genres
          });
        }
        return out;
      },

      getChapters: function(mangaUrl, mangaId) {
        var sid = String(mangaId || "").split("::").pop();
        if (!sid || sid.indexOf("http") === 0) {
          var m = genesis.matchAll(mangaUrl || "", "/series/([A-Z0-9]+)");
          if (m.length) sid = m[0][1];
        }
        var chListUrl = this.baseUrl + "/series/" + sid + "/full-chapter-list";
        var html = genesis.httpGet(chListUrl, { "Referer": mangaUrl || (this.baseUrl + "/") });
        var hits = genesis.matchAll(html, 'href="(/chapters/[A-Z0-9]+)"[^>]*>[\\\\s\\\\S]*?<span[^>]*>([^<]+)</span>');
        var out = [];
        for (var i = 0; i < hits.length; i++) {
          var path = hits[i][1];
          var label = genesis.stripTags(hits[i][2]) || ("Chapter " + (hits.length - i));
          var numHits = label.match(/([0-9]+(?:\\.[0-9]+)?)/);
          out.push({
            id: path.replace("/chapters/", ""),
            url: this.baseUrl + path,
            name: label,
            chapterNumber: numHits ? parseFloat(numHits[1]) : (hits.length - i),
            scanlator: "WeebCentral"
          });
        }
        return out;
      },

      getPages: function(chapterUrl, chapterId) {
        var base = chapterUrl && chapterUrl.indexOf("http") === 0 ? chapterUrl : (this.baseUrl + "/chapters/" + chapterId);
        var cleanBase = base.replace(/\\/+$/, "");
        var imgFeed = cleanBase + "/images?is_prev=False&current_page=1&reading_style=long_strip";
        var html = genesis.httpGet(imgFeed, { "Referer": cleanBase });
        var tags = genesis.matchAll(html, "<img[^>]+>");
        var out = [];
        var seen = {};
        for (var i = 0; i < tags.length; i++) {
          var tag = tags[i][0];
          var m = genesis.matchAll(tag, 'data-src="([^"]+)"');
          if (!m.length) m = genesis.matchAll(tag, 'src="([^"]+)"');
          if (!m.length) m = genesis.matchAll(tag, "data-src='([^']+)'");
          if (!m.length) m = genesis.matchAll(tag, "src='([^']+)'");
          if (!m.length) continue;
          var imgUrl = m[0][1];
          if (imgUrl.indexOf("//") === 0) imgUrl = "https:" + imgUrl;
          else if (imgUrl.indexOf("/") === 0) imgUrl = this.baseUrl + imgUrl;
          if (imgUrl.indexOf("http") !== 0) continue;
          if (imgUrl.indexOf("/static/") !== -1 || imgUrl.indexOf("broken_image") !== -1 || imgUrl.indexOf("logo") !== -1) continue;
          if (seen[imgUrl]) continue;
          seen[imgUrl] = true;
          out.push({
            index: out.length + 1,
            imageUrl: imgUrl,
            headers: { "Referer": cleanBase }
          });
        }
        return out;
      }
    };
    """

    public static let mangaPillJS = """
    var source = {
      id: "src-mangapill",
      name: "MangaPill",
      baseUrl: "https://mangapill.com",
      language: "EN",
      version: "2.1.0",
      isNSFW: false,

      getPopular: function(page) {
        var all = this._parseGrid(this.baseUrl + "/mangas/new");
        var p = Math.max(1, page || 1);
        var start = (p - 1) * 25;
        return all.slice(start, start + 25);
      },

      getLatest: function(page) {
        var all = this._parseGrid(this.baseUrl + "/mangas/new");
        var p = Math.max(1, page || 1);
        var start = (p - 1) * 25;
        return all.slice(start, start + 25);
      },

      search: function(query, page) {
        var q = genesis.encodeURIComponent(query || "");
        if (!q) return this.getPopular(page);
        var all = this._parseGrid(this.baseUrl + "/search?q=" + q);
        var p = Math.max(1, page || 1);
        var start = (p - 1) * 25;
        return all.slice(start, start + 25);
      },

      _parseGrid: function(url) {
        var html = genesis.httpGet(url, { "Referer": this.baseUrl + "/" });
        if (!html) return [];
        var hits = genesis.matchAll(
          html,
          '<a href="(/manga/[^"]+)"[^>]*class="relative block">[\\\\s\\\\S]*?data-src="([^"]+)"[\\\\s\\\\S]*?<div class="mt-3 font-black[^>]*>([^<]+)</div>'
        );
        var out = [];
        var seen = {};
        for (var i = 0; i < hits.length; i++) {
          var path = hits[i][1];
          if (seen[path]) continue;
          seen[path] = true;
          out.push({
            id: path,
            url: this.baseUrl + path,
            siteUrl: this.baseUrl + path,
            title: genesis.decodeHTML(hits[i][3]).trim(),
            coverUrl: hits[i][2],
            author: "MangaPill",
            status: "Ongoing",
            genres: []
          });
        }
        return out;
      },

      getChapters: function(mangaUrl, mangaId) {
        var target = mangaUrl && mangaUrl.indexOf("http") === 0 ? mangaUrl : (this.baseUrl + mangaId);
        var html = genesis.httpGet(target, { "Referer": this.baseUrl + "/" });
        var hits = genesis.matchAll(html, 'href="(/chapters/[^"]+)"[^>]*>([^<]+)</a>');
        var out = [];
        var seen = {};
        for (var i = 0; i < hits.length; i++) {
          var path = hits[i][1];
          if (seen[path]) continue;
          seen[path] = true;
          var label = genesis.decodeHTML(hits[i][2]).trim() || ("Chapter " + (hits.length - i));
          var numHits = label.match(/([0-9]+(?:\\.[0-9]+)?)/);
          out.push({
            id: path,
            url: this.baseUrl + path,
            name: label,
            chapterNumber: numHits ? parseFloat(numHits[1]) : (hits.length - i),
            scanlator: "MangaPill"
          });
        }
        return out;
      },

      getPages: function(chapterUrl, chapterId) {
        var target = chapterUrl && chapterUrl.indexOf("http") === 0 ? chapterUrl : (this.baseUrl + chapterId);
        var html = genesis.httpGet(target, { "Referer": this.baseUrl + "/" });
        var tags = genesis.matchAll(html, "<img[^>]+>");
        var out = [];
        var seen = {};
        for (var i = 0; i < tags.length; i++) {
          var tag = tags[i][0];
          var m = genesis.matchAll(tag, 'data-src="([^"]+)"');
          if (!m.length) m = genesis.matchAll(tag, 'src="([^"]+)"');
          if (!m.length) m = genesis.matchAll(tag, "data-src='([^']+)'");
          if (!m.length) m = genesis.matchAll(tag, "src='([^']+)'");
          if (!m.length) continue;
          var imgUrl = m[0][1];
          if (imgUrl.indexOf("http") !== 0) continue;
          if (imgUrl.indexOf("/static/") !== -1 || imgUrl.indexOf("logo") !== -1 || imgUrl.indexOf("avatar") !== -1) continue;
          if (seen[imgUrl]) continue;
          seen[imgUrl] = true;
          out.push({
            index: out.length + 1,
            imageUrl: imgUrl,
            headers: { "Referer": target }
          });
        }
        return out;
      }
    };
    """

    public static let mangaKatanaJS = """
    var source = {
      id: "src-mangakatana",
      name: "MangaKatana",
      baseUrl: "https://mangakatana.com",
      language: "EN",
      version: "2.3.0",
      isNSFW: false,

      getFilters: function() {
        var html = genesis.httpGet(this.baseUrl + "/genres", { "Referer": this.baseUrl + "/" });
        if (!html) return null;
        var hits = genesis.matchAll(html, 'href="https?://mangakatana\\\\.com/genre/([^"/]+)"[^>]*>([^<]+)</a>');
        var tags = [];
        var seen = {};
        for (var i = 0; i < hits.length; i++) {
          var slug = (hits[i][1] || "").trim();
          var label = genesis.decodeHTML(hits[i][2] || "").trim();
          if (!slug || !label || seen[slug.toLowerCase()]) continue;
          seen[slug.toLowerCase()] = true;
          tags.push({ name: label, value: slug });
        }
        if (!tags.length) return null;
        tags.sort(function(a, b) { return a.name.localeCompare(b.name); });
        return {
          supportsCustomTagInput: true,
          sections: [
            {
              id: "mk-genres",
              title: "MangaKatana Genres",
              subtitle: "Live from MangaKatana",
              defaultExpanded: true,
              tags: tags
            }
          ]
        };
      },

      getPopular: function(page) {
        return this._parseList(this.baseUrl + "/manga/page/" + (page || 1));
      },

      getLatest: function(page) {
        return this._parseList(this.baseUrl + "/latest/page/" + (page || 1));
      },

      search: function(query, page) {
        var q = genesis.encodeURIComponent(query || "");
        if (!q) return this.getPopular(page);
        return this._parseList(this.baseUrl + "/?search=" + q + "&search_by=book_name&page=" + (page || 1));
      },

      _parseList: function(url) {
        var html = genesis.httpGet(url, { "Referer": this.baseUrl + "/" });
        if (!html) return [];
        var items = html.split('<div class="item" data-genre=');
        var out = [];
        for (var i = 1; i < items.length; i++) {
          var block = items[i];
          var linkHits = genesis.matchAll(block, '<h3 class="title">[\\\\s\\\\S]*?<a href="(https://mangakatana\\\\.com/manga/[^"]+)"[^>]*>([^<]+)</a>');
          if (!linkHits.length) continue;
          var mangaUrl = linkHits[0][1];
          var title = genesis.decodeHTML(linkHits[0][2]).trim();
          var imgHits = genesis.matchAll(block, '<img[^>]*src="(https://mangakatana\\\\.com/imgs/cover/[^"]+)"');
          var cover = imgHits.length ? imgHits[0][1] : "";
          var status = block.indexOf("status completed") !== -1 ? "Completed" : "Ongoing";
          var chHits = genesis.matchAll(block, 'Chapter\\\\s+([0-9]+(?:\\\\.[0-9]+)?)');
          if (!chHits.length) chHits = genesis.matchAll(block, '/c([0-9]+(?:\\\\.[0-9]+)?)');
          var lastCh = chHits.length ? parseFloat(chHits[0][1]) : null;
          out.push({
            id: mangaUrl.replace(this.baseUrl + "/manga/", ""),
            url: mangaUrl,
            siteUrl: mangaUrl,
            title: title,
            coverUrl: cover,
            author: "MangaKatana",
            status: status,
            genres: [],
            lastChapter: lastCh
          });
        }
        return out;
      },

      getChapters: function(mangaUrl, mangaId) {
        var target = mangaUrl && mangaUrl.indexOf("http") === 0 ? mangaUrl : (this.baseUrl + "/manga/" + mangaId);
        var html = genesis.httpGet(target, { "Referer": this.baseUrl + "/" });
        var hits = genesis.matchAll(html, '<a href="(https://mangakatana\\\\.com/manga/[^"/]+/c[^"]+)"[^>]*>([^<]+)</a>');
        var out = [];
        var seen = {};
        for (var i = 0; i < hits.length; i++) {
          var chUrl = hits[i][1];
          if (seen[chUrl]) continue;
          seen[chUrl] = true;
          var label = genesis.decodeHTML(hits[i][2]).trim() || ("Chapter " + (hits.length - i));
          var numHits = label.match(/([0-9]+(?:\\.[0-9]+)?)/);
          out.push({
            id: chUrl,
            url: chUrl,
            name: label,
            chapterNumber: numHits ? parseFloat(numHits[1]) : (hits.length - i),
            scanlator: "MangaKatana"
          });
        }
        return out;
      },

      getPages: function(chapterUrl, chapterId) {
        var html = genesis.httpGet(chapterUrl, { "Referer": this.baseUrl + "/" });
        if (!html) return [];
        var arrHits = genesis.matchAll(html, "var\\\\s+(?:thzq|ytaw|htnc|images)\\\\s*=\\\\s*\\\\[([^\\\\]]+)\\\\]");
        var bestUrls = [];
        for (var a = 0; a < arrHits.length; a++) {
          var body = arrHits[a][1] || "";
          var urlHits = genesis.matchAll(body, "'(https?://[^']+)'");
          if (!urlHits.length) {
            urlHits = genesis.matchAll(body, '"(https?://[^"]+)"');
          }
          var candidate = [];
          for (var i = 0; i < urlHits.length; i++) {
            var u = urlHits[i][1];
            if (u.indexOf("coming_soon") !== -1) continue;
            candidate.push(u);
          }
          if (candidate.length > bestUrls.length) {
            bestUrls = candidate;
          }
        }
        var out = [];
        for (var k = 0; k < bestUrls.length; k++) {
          out.push({
            index: k + 1,
            imageUrl: bestUrls[k],
            headers: { "Referer": this.baseUrl + "/" }
          });
        }
        return out;
      }
    };
    """

    public static let dynastyScansJS = """
    var source = {
      id: "src-dynastyscans",
      name: "DynastyScans",
      baseUrl: "https://dynasty-scans.com",
      language: "EN",
      version: "2.2.0",
      isNSFW: false,

      getFilters: function() {
        var raw = genesis.httpGet(this.baseUrl + "/tags.json", { "Accept": "application/json" });
        var tags = [];
        var seen = {};
        if (raw) {
          try {
            var data = JSON.parse(raw);
            var list = Array.isArray(data) ? data : (data.tags || []);
            for (var i = 0; i < list.length && tags.length < 150; i++) {
              var t = list[i];
              var name = (typeof t === "string") ? t : (t.name || "");
              var val = (typeof t === "string") ? t : (t.permalink || name);
              if (!name || seen[name.toLowerCase()]) continue;
              seen[name.toLowerCase()] = true;
              tags.push({ name: name, value: val, count: t.count || null });
            }
          } catch (e) {}
        }
        if (!tags.length) {
          var html = genesis.httpGet(this.baseUrl + "/tags", { "Referer": this.baseUrl + "/" });
          var hits = genesis.matchAll(html || "", 'href="/tags/([^"]+)"[^>]*>([^<]+)</a>');
          for (var j = 0; j < hits.length && tags.length < 150; j++) {
            var slug = (hits[j][1] || "").trim();
            var label = genesis.decodeHTML(hits[j][2] || "").trim();
            if (!slug || !label || seen[slug.toLowerCase()]) continue;
            seen[slug.toLowerCase()] = true;
            tags.push({ name: label, value: slug });
          }
        }
        if (!tags.length) return null;
        return {
          supportsCustomTagInput: true,
          sections: [
            {
              id: "ds-tags",
              title: "DynastyScans Tags",
              subtitle: "Live from DynastyScans",
              defaultExpanded: true,
              tags: tags
            }
          ]
        };
      },

      getPopular: function(page) {
        return this.getLatest(page);
      },

      getLatest: function(page) {
        var raw = genesis.httpGet(this.baseUrl + "/chapters/added.json", { "Accept": "application/json" });
        if (!raw) return [];
        var data = JSON.parse(raw);
        var chapters = data.chapters || [];
        var all = [];
        var seen = {};
        for (var i = 0; i < chapters.length; i++) {
          var ch = chapters[i];
          var seriesTag = null;
          var tags = ch.tags || [];
          for (var j = 0; j < tags.length; j++) {
            if (tags[j].type === "Series") {
              seriesTag = tags[j];
              break;
            }
          }
          var slug = seriesTag ? seriesTag.permalink : null;
          var title = seriesTag ? seriesTag.name : ch.series;
          if (!slug || !title || seen[slug]) continue;
          seen[slug] = true;
          all.push({
            id: slug,
            url: this.baseUrl + "/series/" + slug + ".json",
            siteUrl: this.baseUrl + "/series/" + slug,
            title: title,
            coverUrl: "",
            author: "DynastyScans",
            status: "Ongoing",
            genres: ["Yuri"]
          });
        }
        var p = Math.max(1, page || 1);
        var start = (p - 1) * 25;
        return all.slice(start, start + 25);
      },

      search: function(query, page) {
        var q = (query || "").toLowerCase().trim();
        if (!q) return this.getLatest(page);
        var raw = genesis.httpGet(this.baseUrl + "/series.json", { "Accept": "application/json" });
        if (!raw) return [];
        var data = JSON.parse(raw);
        var buckets = data.tags || [];
        var out = [];
        for (var b = 0; b < buckets.length && out.length < 25; b++) {
          var bucket = buckets[b];
          var keys = Object.keys(bucket);
          for (var k = 0; k < keys.length && out.length < 25; k++) {
            var arr = bucket[keys[k]] || [];
            for (var i = 0; i < arr.length && out.length < 25; i++) {
              var s = arr[i];
              if (!s.name || s.name.toLowerCase().indexOf(q) === -1) continue;
              out.push({
                id: s.permalink,
                url: this.baseUrl + "/series/" + s.permalink + ".json",
                siteUrl: this.baseUrl + "/series/" + s.permalink,
                title: s.name,
                coverUrl: "",
                author: "DynastyScans",
                status: "Ongoing",
                genres: []
              });
            }
          }
        }
        return out;
      },

      getChapters: function(mangaUrl, mangaId) {
        var slug = String(mangaId || "").split("::").pop();
        var jsonUrl = (mangaUrl && mangaUrl.indexOf(".json") !== -1) ? mangaUrl : (this.baseUrl + "/series/" + slug + ".json");
        var raw = genesis.httpGet(jsonUrl, { "Accept": "application/json" });
        if (!raw) return [];
        var data = JSON.parse(raw);
        var items = data.taggings || [];
        var out = [];
        var counter = 0;
        for (var i = items.length - 1; i >= 0; i--) {
          var t = items[i];
          if (!t.permalink) continue;
          counter++;
          var label = t.title || ("Chapter " + (items.length - i));
          var numHits = label.match(/([0-9]+(?:\\.[0-9]+)?)/);
          out.push({
            id: t.permalink,
            url: this.baseUrl + "/chapters/" + t.permalink + ".json",
            name: label,
            chapterNumber: numHits ? parseFloat(numHits[1]) : (items.length - i),
            scanlator: "DynastyScans"
          });
        }
        return out;
      },

      getPages: function(chapterUrl, chapterId) {
        var slug = String(chapterId || "").split("::").pop();
        var jsonUrl = (chapterUrl && chapterUrl.indexOf(".json") !== -1) ? chapterUrl : (this.baseUrl + "/chapters/" + slug + ".json");
        var raw = genesis.httpGet(jsonUrl, { "Accept": "application/json" });
        if (!raw) return [];
        var data = JSON.parse(raw);
        var pages = data.pages || [];
        var base = this.baseUrl;
        return pages.map(function(p, idx) {
          var u = p.url || "";
          return {
            index: idx + 1,
            imageUrl: u.indexOf("http") === 0 ? u : (base + u),
            headers: { "Referer": base + "/" }
          };
        });
      }
    };
    """

    public static let rawKumaJS = """
    var source = {
      id: "src-rawkuma",
      name: "RawKuma (JP)",
      baseUrl: "https://rawkuma.net",
      language: "JA",
      version: "2.3.0",
      isNSFW: false,

      getPopular: function(page, filters) {
        return this._search("", page, "popular", filters);
      },

      getLatest: function(page, filters) {
        return this._search("", page, "updated", filters);
      },

      search: function(query, page, filters) {
        var f = filters || {};
        var order = (f.sortBy === "latest" || f.sortBy === "recentlyAdded") ? "updated" : "popular";
        return this._search(query, page, order, filters);
      },

      _search: function(query, page, order, filters) {
        var f = filters || {};
        var effectiveOrder = order || ((f.sortBy === "latest" || f.sortBy === "recentlyAdded") ? "updated" : "popular");
        var body = "action=advanced_search&page=" + Math.max(1, page || 1) + "&orderby=" + genesis.encodeURIComponent(effectiveOrder);
        var q = String(query || "").trim();
        if (q) {
          body += "&query=" + genesis.encodeURIComponent(q);
        }
        var html = genesis.httpPost(
          this.baseUrl + "/wp-admin/admin-ajax.php",
          body,
          { "Content-Type": "application/x-www-form-urlencoded", "Referer": this.baseUrl + "/library/" }
        );
        if (!html) return [];

        var cards = html.split('<div class="flex rounded-lg overflow-hidden');
        var out = [];
        var seen = {};
        for (var i = 1; i < cards.length; i++) {
          var block = cards[i];
          var linkHits = genesis.matchAll(block, 'href="(https://rawkuma\\\\.net/manga/([^/"]+)/)"');
          if (!linkHits.length) continue;
          var mangaUrl = linkHits[0][1];
          var slug = linkHits[0][2];
          if (!slug || seen[slug]) continue;
          seen[slug] = true;

          var title = "";
          var altHits = genesis.matchAll(block, 'alt="([^"]+)"');
          if (altHits.length) {
            title = genesis.decodeHTML(altHits[0][1]).trim();
          }
          if (!title) {
            var textHits = genesis.matchAll(block, 'href="https://rawkuma\\\\.net/manga/[^/"]+/"[^>]*>([^<]+)</a>');
            if (textHits.length) title = genesis.decodeHTML(textHits[0][1]).trim();
          }
          if (!title) title = slug.replace(/-/g, " ");

          var imgHits = genesis.matchAll(block, 'src="(https://rawkuma\\\\.net/wp-content/uploads/[^"]+)"');
          if (!imgHits.length) imgHits = genesis.matchAll(block, '<img[^>]*src="([^"]+)"');
          var cover = imgHits.length ? imgHits[0][1] : "";

          var chHits = genesis.matchAll(block, 'Chapter\\\\s+([0-9]+(?:\\\\.[0-9]+)?)');
          var lastCh = chHits.length ? parseFloat(chHits[0][1]) : null;

          var statusHits = genesis.matchAll(block, '<span[^>]*class="[^"]*bg-accent[^"]*"[^>]*>([^<]+)</span>');
          var status = statusHits.length ? genesis.decodeHTML(statusHits[0][1]).trim() : "Ongoing";

          out.push({
            id: slug,
            url: mangaUrl,
            siteUrl: mangaUrl,
            title: title,
            coverUrl: cover,
            author: "RawKuma (JP)",
            status: status,
            genres: [],
            lastChapter: lastCh
          });
        }
        return out;
      },

      getChapters: function(mangaUrl, mangaId) {
        var target = mangaUrl && mangaUrl.indexOf("http") === 0 ? mangaUrl : (this.baseUrl + "/manga/" + mangaId + "/");
        var html = genesis.httpGet(target, { "Referer": this.baseUrl + "/" });
        if (!html) return [];

        var idHits = genesis.matchAll(html, 'manga_id=([0-9]+)');
        if (!idHits.length) idHits = genesis.matchAll(html, 'data-manga-id="([0-9]+)"');
        var numericId = idHits.length ? idHits[0][1] : "";
        var out = [];
        var seen = {};

        if (numericId) {
          for (var page = 1; page <= 10; page++) {
            var ajaxUrl = this.baseUrl + "/wp-admin/admin-ajax.php?manga_id=" + numericId + "&page=" + page + "&action=chapter_list";
            var chunk = genesis.httpGet(ajaxUrl, { "Referer": target });
            if (!chunk || chunk.indexOf("href=") === -1) break;

            var rowHits = genesis.matchAll(chunk, 'data-chapter-number="([^"]+)"[\\\\s\\\\S]*?href="(https://rawkuma\\\\.net/manga/[^"]+)"');
            if (!rowHits.length) {
              var linkOnly = genesis.matchAll(chunk, 'href="(https://rawkuma\\\\.net/manga/[^"]*chapter-([0-9]+(?:\\\\.[0-9]+)?)[^"]*)"');
              var addedPlain = 0;
              for (var k = 0; k < linkOnly.length; k++) {
                var u = linkOnly[k][1];
                var n = parseFloat(linkOnly[k][2]);
                if (seen[u]) continue;
                seen[u] = true;
                addedPlain++;
                out.push({
                  id: u,
                  url: u,
                  name: "第" + linkOnly[k][2] + "話",
                  chapterNumber: n,
                  scanlator: "RawKuma (JP)"
                });
              }
              if (addedPlain === 0) break;
              continue;
            }

            var added = 0;
            for (var i = 0; i < rowHits.length; i++) {
              var numStr = rowHits[i][1].trim();
              var chUrl = rowHits[i][2];
              if (seen[chUrl]) continue;
              seen[chUrl] = true;
              added++;
              var parsedNum = parseFloat(numStr);
              out.push({
                id: chUrl,
                url: chUrl,
                name: "第" + numStr + "話",
                chapterNumber: isNaN(parsedNum) ? (out.length + 1) : parsedNum,
                scanlator: "RawKuma (JP)"
              });
            }
            if (added === 0) break;
          }
        }

        if (!out.length) {
          var fallbackHits = genesis.matchAll(html, 'href="(https://rawkuma\\\\.net/manga/[^"]*chapter-([0-9]+(?:\\\\.[0-9]+)?)[^"]*)"');
          for (var j = 0; j < fallbackHits.length; j++) {
            var fbUrl = fallbackHits[j][1];
            if (seen[fbUrl]) continue;
            seen[fbUrl] = true;
            out.push({
              id: fbUrl,
              url: fbUrl,
              name: "第" + fallbackHits[j][2] + "話",
              chapterNumber: parseFloat(fallbackHits[j][2]),
              scanlator: "RawKuma (JP)"
            });
          }
        }
        return out;
      },

      getPages: function(chapterUrl, chapterId) {
        var target = chapterUrl && chapterUrl.indexOf("http") === 0 ? chapterUrl : chapterId;
        var html = genesis.httpGet(target, { "Referer": this.baseUrl + "/" });
        if (!html) return [];

        var sectionHits = genesis.matchAll(html, '<section[^>]*data-image-data="1"[^>]*>([\\\\s\\\\S]*?)</section>');
        var scope = sectionHits.length ? sectionHits[0][1] : html;
        var imgHits = genesis.matchAll(scope, '<img[^>]*src="(https?://[^"]+)"');
        var out = [];
        var seen = {};
        for (var i = 0; i < imgHits.length; i++) {
          var imgUrl = imgHits[i][1];
          if (!sectionHits.length && imgUrl.indexOf("cdn.rawkuma.com") === -1) continue;
          if (imgUrl.indexOf("/wp-content/themes/") !== -1 || imgUrl.indexOf("logo") !== -1 || imgUrl.indexOf("avatar") !== -1) continue;
          if (seen[imgUrl]) continue;
          seen[imgUrl] = true;
          out.push({
            index: out.length + 1,
            imageUrl: imgUrl,
            headers: { "Referer": target }
          });
        }
        return out;
      }
    };
    """

    public static let all: [SourceConfigRecord] = [
        SourceConfigRecord(
            id: "src-mangadex",
            name: "MangaDex",
            repoName: "Official API v5",
            language: "EN",
            version: "2.1.0",
            runtime: "MANGADEX",
            baseUrl: "https://mangadex.org",
            isNSFW: false,
            isMain: true,
            isInstalled: true,
            accentHex: "#E85D26"
        ),
        SourceConfigRecord(
            id: "src-weebcentral",
            name: "WeebCentral",
            repoName: "Genesis Built-in JS",
            language: "EN",
            version: "2.3.0",
            runtime: "GenesisJS",
            baseUrl: "https://weebcentral.com",
            isNSFW: false,
            isMain: false,
            isInstalled: true,
            accentHex: "#3B82F6",
            scriptBody: weebCentralJS
        ),
        SourceConfigRecord(
            id: "src-mangapill",
            name: "MangaPill",
            repoName: "Genesis Built-in JS",
            language: "EN",
            version: "2.1.0",
            runtime: "GenesisJS",
            baseUrl: "https://mangapill.com",
            isNSFW: false,
            isMain: false,
            isInstalled: true,
            accentHex: "#F59E0B",
            scriptBody: mangaPillJS
        ),
        SourceConfigRecord(
            id: "src-mangakatana",
            name: "MangaKatana",
            repoName: "Genesis Built-in JS",
            language: "EN",
            version: "2.3.0",
            runtime: "GenesisJS",
            baseUrl: "https://mangakatana.com",
            isNSFW: false,
            isMain: false,
            isInstalled: true,
            accentHex: "#EC4899",
            scriptBody: mangaKatanaJS
        ),
        SourceConfigRecord(
            id: "src-dynastyscans",
            name: "DynastyScans",
            repoName: "Genesis Built-in JS",
            language: "EN",
            version: "2.2.0",
            runtime: "GenesisJS",
            baseUrl: "https://dynasty-scans.com",
            isNSFW: false,
            isMain: false,
            isInstalled: true,
            accentHex: "#8B5CF6",
            scriptBody: dynastyScansJS
        ),
        SourceConfigRecord(
            id: "src-rawkuma",
            name: "RawKuma (JP)",
            repoName: "Genesis Built-in JS",
            language: "JA",
            version: "2.3.0",
            runtime: "GenesisJS",
            baseUrl: "https://rawkuma.net",
            isNSFW: false,
            isMain: false,
            isInstalled: true,
            accentHex: "#EF4444",
            scriptBody: rawKumaJS
        )
    ]
}
