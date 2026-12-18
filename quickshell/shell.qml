import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    // --- Centralized Constants ---
    readonly property string ctl: "/home/lilpaws/.local/bin/web-stash-ctl"
    readonly property string openSound: "/home/lilpaws/.config/quickshell/web-stash/assets/thwip.wav"
    readonly property string uiFont: Qt.fontFamilies().indexOf("Inter") !== -1 ? "Inter" : "sans-serif"
    readonly property string accentRed: "#E23636"
    readonly property int webSeed: 133742
    readonly property int maxWebDiam: 860
    readonly property real webHeightFrac: 0.86
    readonly property int maxRankSlots: 10
    readonly property int maxPinSlots: 8
    readonly property int minSlotDist: 110
    readonly property int spideyScale: 5
    readonly property int spideyW: 19 * spideyScale
    readonly property int spideyH: 29 * spideyScale
    readonly property real spideyAttachX: 9.5 * spideyScale
    readonly property real spideyAttachY: 8.5 * spideyScale
    readonly property real spideyClearRx: 88
    readonly property real spideyClearRy: 113
    readonly property int debounceMs: 100
    readonly property var rankPalette: [
        { bg: "#FFD60A", hi: "#FFE654", lo: "#D1AF08", fg: "#0B0B10" },
        { bg: "#FF9F0A", hi: "#FFBC54", lo: "#D18208", fg: "#0B0B10" },
        { bg: "#0A84FF", hi: "#54A9FF", lo: "#086CD1", fg: "#FFFFFF" },
        { bg: "#FF453A", hi: "#FF7D75", lo: "#D13930", fg: "#FFFFFF" },
        { bg: "#30D158", hi: "#6EDF8A", lo: "#27AB48", fg: "#0B0B10" },
        { bg: "#BF5AF2", hi: "#D28CF6", lo: "#9D4AC7", fg: "#FFFFFF" },
        { bg: "#64D2FF", hi: "#93E0FF", lo: "#52ACD1", fg: "#0B0B10" },
        { bg: "#FF6B9D", hi: "#FF97BA", lo: "#D15881", fg: "#0B0B10" },
        { bg: "#A8E10C", hi: "#C2EA55", lo: "#8AB80A", fg: "#0B0B10" },
        { bg: "#2DD4BF", hi: "#6CE1D2", lo: "#25AE9D", fg: "#0B0B10" }
    ]

    // --- State ---
    property bool isOpen: false
    property bool closing: false
    property bool openDone: false
    property bool webCached: false
    property bool nodesRevealed: false
    property bool keyboardMode: false
    property bool searchMode: false
    property bool confirmClear: false
    property bool pendingNew: false
    property string lastTopId: ""
    property string toastText: ""
    property string removingKey: ""
    property string selectedKey: ""
    property string nodeHoveredKey: ""
    property bool peekHovered: false
    property string query: ""
    property var allItems: []
    property var pinnedItems: []
    property var thumbQueue: []
    property var occupiedWraps: []
    property string occupiedSig: ""

    // --- Open / Close Animation Progress ---
    property real spideyT: 0.0
    property real spideyOvershoot: 0.0
    property real radialProgress: 0.0
    property real spiralProgress: 0.0
    property real anchorProgress: 0.0

    // --- Precomputed Restored Web Geometry (built once per screen size) ---
    property int builtW: 0
    property int builtH: 0
    property real hubX: 0
    property real hubY: 0
    property real webRadius: 0
    property var radials: []
    property var spiralSegs: []
    property var anchorsList: []
    property var dewDots: []
    property var nodeSlots: []
    property var pinSlots: []

    // --- Active Peek Card State ---
    property bool peekVisible: false
    property string peekKey: ""
    property bool peekIsPinned: false
    property int peekRank: 0
    property string peekRankBg: "#FFFFFF"
    property bool peekIsImage: false
    property string peekText: ""
    property string peekFullThumb: ""
    property int peekChars: 0
    property int peekImgW: 0
    property int peekImgH: 0
    property string peekAgeText: ""
    property real peekAnchorX: 0
    property real peekAnchorY: 0

    // --- Independent Floating Full-Content Viewer State ---
    property bool viewerOpen: false
    property string viewerKey: ""
    property bool viewerIsPinned: false
    property int viewerRank: 0
    property string viewerRankBg: "#FFFFFF"
    property bool viewerIsImage: false
    property string viewerText: ""
    property string viewerImageUrl: ""
    property int viewerChars: 0
    property int viewerImgW: 0
    property int viewerImgH: 0
    property string viewerAgeText: ""

    ListModel { id: nodeModel }

    function formatAgo(age) {
        if (!age || age === "now") return "just now"
        return age + " ago"
    }

    function makeRng(seed) {
        var s = seed >>> 0
        return function() {
            s = (s + 0x6D2B79F5) >>> 0
            var t = Math.imul(s ^ (s >>> 15), 1 | s)
            t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
            return ((t ^ (t >>> 14)) >>> 0) / 4294967296
        }
    }

    function rayToScreenEdge(ox, oy, ang, w, h) {
        var dx = Math.cos(ang)
        var dy = Math.sin(ang)
        var best = 99999
        if (Math.abs(dx) > 1e-5) {
            var tx = dx > 0 ? (w - ox) / dx : (0 - ox) / dx
            if (tx > 0 && tx < best) best = tx
        }
        if (Math.abs(dy) > 1e-5) {
            var ty = dy > 0 ? (h - oy) / dy : (0 - oy) / dy
            if (ty > 0 && ty < best) best = ty
        }
        return { x: ox + dx * best, y: oy + dy * best }
    }

    function quadPt(seg, t) {
        var u = 1.0 - t
        return {
            x: u * u * seg.x0 + 2 * u * t * seg.cx + t * t * seg.x1,
            y: u * u * seg.y0 + 2 * u * t * seg.cy + t * t * seg.y1
        }
    }

    function ensureGeometry(w, h) {
        var iw = Math.round(w)
        var ih = Math.round(h)
        if (iw <= 0 || ih <= 0) return
        if (builtW === iw && builtH === ih && nodeSlots.length > 0) return
        builtW = iw
        builtH = ih
        hubX = iw * 0.5
        hubY = ih * 0.5
        webRadius = Math.min(ih * webHeightFrac, maxWebDiam) * 0.5

        // Restored pre-polish web geometry verbatim (seed 133742)
        var rand = makeRng(webSeed)
        var radList = []
        for (var i = 0; i < 12; i++) {
            var jitterDeg = (rand() * 8.0) - 4.0
            var ang = (i * 30.0 + jitterDeg) * Math.PI / 180.0
            var len = webRadius * (0.94 + rand() * 0.12)
            radList.push({
                angle: ang,
                len: len,
                ex: hubX + Math.cos(ang) * len,
                ey: hubY + Math.sin(ang) * len
            })
        }
        radials = radList

        var turns = 6
        var totalPts = turns * 12 + 1
        var rStart = Math.max(46, webRadius * 0.14)
        var rEnd = webRadius * 0.88
        var pts = []
        for (var k = 0; k < totalPts; k++) {
            var frac = k / (totalPts - 1)
            var ri = k % 12
            var r = rStart + (rEnd - rStart) * Math.pow(frac, 0.94)
            var a = radList[ri].angle
            pts.push({
                x: hubX + Math.cos(a) * r,
                y: hubY + Math.sin(a) * r,
                r: r,
                ri: ri,
                idx: k,
                turn: Math.floor(k / 12)
            })
        }

        var segs = []
        for (var s = 0; s < pts.length - 1; s++) {
            var p0 = pts[s]
            var p1 = pts[s + 1]
            var mx = (p0.x + p1.x) * 0.5
            var my = (p0.y + p1.y) * 0.5
            var segLen = Math.hypot(p1.x - p0.x, p1.y - p0.y)
            var dx = hubX - mx
            var dy = hubY - my
            var dist = Math.hypot(dx, dy) || 1
            segs.push({
                x0: p0.x, y0: p0.y,
                cx: mx + (dx / dist) * segLen * 0.10,
                cy: my + (dy / dist) * segLen * 0.10,
                x1: p1.x, y1: p1.y
            })
        }
        spiralSegs = segs

        var anchorIdx = [0, 1, 3, 4, 6, 7, 9, 10]
        var aList = []
        for (var ai = 0; ai < anchorIdx.length; ai++) {
            var rIdx = anchorIdx[ai]
            var outerPt = pts[(turns - 1) * 12 + rIdx]
            var edge = rayToScreenEdge(outerPt.x, outerPt.y, radList[rIdx].angle, iw, ih)
            aList.push({ x0: outerPt.x, y0: outerPt.y, x1: edge.x, y1: edge.y })
        }
        anchorsList = aList

        var dew = []
        var usedDew = {}
        for (var d = 0; d < 10; d++) {
            var pick = 12 + Math.floor(rand() * (totalPts - 16))
            if (!usedDew[pick]) {
                usedDew[pick] = true
                dew.push({ x: pts[pick].x, y: pts[pick].y, r: 1.0 + rand() * 0.5 })
            }
        }
        dewDots = dew

        // Helper: 3-4 static silk strands anchored directly to real restored web threads
        function buildCrossingWraps(cp) {
            var rd = radList[cp.ri]
            var arr = []
            var rIn = Math.max(rStart, cp.r - (26 + rand() * 14))
            var rOut = Math.min(rd.len, cp.r + (26 + rand() * 14))
            arr.push({
                tx: hubX + Math.cos(rd.angle) * rIn,
                ty: hubY + Math.sin(rd.angle) * rIn,
                bend: (rand() - 0.5) * 4.0
            })
            arr.push({
                tx: hubX + Math.cos(rd.angle) * rOut,
                ty: hubY + Math.sin(rd.angle) * rOut,
                bend: (rand() - 0.5) * 4.0
            })
            if (cp.idx > 0) {
                var qIn = quadPt(segs[cp.idx - 1], 0.62 + rand() * 0.16)
                arr.push({ tx: qIn.x, ty: qIn.y, bend: (rand() - 0.5) * 4.0 })
            }
            if (cp.idx < segs.length && rand() > 0.35) {
                var qOut = quadPt(segs[cp.idx], 0.22 + rand() * 0.16)
                arr.push({ tx: qOut.x, ty: qOut.y, bend: (rand() - 0.5) * 4.0 })
            }
            return arr
        }

        // Recompute 10 node slots from restored crossings (>=110px apart, clear of spider ellipse & edges)
        var candidates = []
        for (var c = 12; c < totalPts - 4; c++) {
            var cp = pts[c]
            var ex = (cp.x - hubX) / (spideyClearRx + 24)
            var ey = (cp.y - hubY) / (spideyClearRy + 20)
            if (ex * ex + ey * ey >= 1.0 && cp.r <= webRadius * 0.85) {
                candidates.push(cp)
            }
        }
        for (var sh = candidates.length - 1; sh > 0; sh--) {
            var sw = Math.floor(rand() * (sh + 1))
            var tmp = candidates[sh]
            candidates[sh] = candidates[sw]
            candidates[sw] = tmp
        }

        var chosen = []
        var minDists = [minSlotDist, 96, 82]
        for (var pass = 0; pass < minDists.length && chosen.length < maxRankSlots; pass++) {
            var minD = minDists[pass]
            for (var ci = 0; ci < candidates.length && chosen.length < maxRankSlots; ci++) {
                var cand = candidates[ci]
                var jAng = rand() * Math.PI * 2
                var jMag = rand() * 8.0
                var sx = cand.x + Math.cos(jAng) * jMag
                var sy = cand.y + Math.sin(jAng) * jMag
                if (sx < 76 || sx > iw - 76 || sy < 72 || sy > ih - 96) continue
                var nx = (sx - hubX) / (spideyClearRx + 20)
                var ny = (sy - hubY) / (spideyClearRy + 16)
                if (nx * nx + ny * ny < 1.0) continue
                var ok = true
                for (var ch = 0; ch < chosen.length; ch++) {
                    if (Math.hypot(sx - chosen[ch].x, sy - chosen[ch].y) < minD) {
                        ok = false
                        break
                    }
                }
                if (ok) {
                    chosen.push({
                        x: sx,
                        y: sy,
                        wraps: buildCrossingWraps(cand)
                    })
                }
            }
        }
        nodeSlots = chosen

        // Recompute 8 pinned slots on outermost ring of restored radials
        var pinRadIdx = [0, 2, 3, 5, 6, 8, 9, 11]
        var pSlots = []
        for (var pi = 0; pi < pinRadIdx.length; pi++) {
            var pri = pinRadIdx[pi]
            var pr = radList[pri]
            var pDist = Math.min(pr.len * 0.96, webRadius * 0.94)
            var px = hubX + Math.cos(pr.angle) * pDist
            var py = hubY + Math.sin(pr.angle) * pDist
            var outerCross = pts[(turns - 1) * 12 + pri]
            var pWraps = [
                {
                    tx: hubX + Math.cos(pr.angle) * Math.max(rStart, pDist - 34),
                    ty: hubY + Math.sin(pr.angle) * Math.max(rStart, pDist - 34),
                    bend: (rand() - 0.5) * 3.5
                },
                {
                    tx: outerCross.x,
                    ty: outerCross.y,
                    bend: (rand() - 0.5) * 4.0
                }
            ]
            if (outerCross.idx < segs.length) {
                var pq = quadPt(segs[outerCross.idx], 0.28)
                pWraps.push({ tx: pq.x, ty: pq.y, bend: (rand() - 0.5) * 4.0 })
            }
            pSlots.push({ x: px, y: py, wraps: pWraps })
        }
        pinSlots = pSlots
    }

    function showPopup() {
        closing = false
        openDone = false
        webCached = false
        confirmClear = false
        query = ""
        searchMode = false
        keyboardMode = false
        selectedKey = ""
        nodeHoveredKey = ""
        peekHovered = false
        removingKey = ""
        nodesRevealed = false
        peekVisible = false
        viewerOpen = false
        isOpen = true
        reloadList()
        Quickshell.execDetached(["pw-play", "--volume=0.35", openSound])
        if (overlayLoader.item) overlayLoader.item.startOpen()
    }

    function hidePopup() {
        if (!isOpen && !closing) return
        peekHideTimer.stop()
        confirmClear = false
        searchMode = false
        keyboardMode = false
        selectedKey = ""
        nodeHoveredKey = ""
        peekHovered = false
        peekVisible = false
        viewerOpen = false
        nodesRevealed = false
        openDone = false
        webCached = false
        isOpen = false
        closing = true
        if (overlayLoader.item) overlayLoader.item.startClose()
        else closing = false
    }

    function togglePopup() {
        if (isOpen) hidePopup(); else showPopup()
    }

    function reloadList() {
        if (!listProc.running) listProc.running = true
    }

    function showToast(msg) {
        toastText = msg
        toastTimer.restart()
    }

    function triggerPaste(key, plain) {
        if (!key) return
        hidePopup()
        Quickshell.execDetached([ctl, "paste", key, plain ? "plain" : "normal"])
    }

    function triggerPin(key) {
        if (!key) return
        pinProc.command = [ctl, "toggle-pin", key]
        pinProc.running = true
    }

    function triggerDelete(key) {
        if (!key || removingKey !== "") return
        removingKey = key
        if (selectedKey === key) {
            selectedKey = ""
            nodeHoveredKey = ""
            peekHovered = false
            updatePeek()
        }
        if (viewerOpen && viewerKey === key) {
            closeViewer()
        }
        showToast("Cut")
        deleteTimer.targetKey = key
        deleteTimer.restart()
    }

    function triggerClearAll() {
        confirmClear = false
        Quickshell.execDetached([ctl, "clear"])
        allItems = []
        selectedKey = ""
        keyboardMode = false
        if (viewerOpen && !viewerIsPinned) closeViewer()
        syncNodes(false)
    }

    function queueThumb(key) {
        if (!key) return
        if (thumbQueue.indexOf(key) === -1) thumbQueue.push(key)
        runNextThumb()
    }

    function runNextThumb() {
        if (thumbProc.running || thumbQueue.length === 0) return
        var k = thumbQueue.shift()
        thumbProc.activeKey = k
        thumbProc.command = [ctl, "thumb", k]
        thumbProc.running = true
    }

    function requestFullImage(key) {
        if (!key) return
        if (fullImgProc.running) fullImgProc.running = false
        fullImgProc.activeKey = key
        fullImgProc.command = [ctl, "full", key]
        fullImgProc.running = true
    }

    function requestViewerText(key) {
        if (!key) return
        if (viewerTextProc.running) viewerTextProc.running = false
        viewerTextProc.activeKey = key
        viewerTextProc.command = [ctl, "text", key]
        viewerTextProc.running = true
    }

    function openViewer(key) {
        if (!key) return
        var found = null
        for (var i = 0; i < nodeModel.count; i++) {
            var it = nodeModel.get(i)
            if (it.itemKey === key) {
                found = it
                break
            }
        }
        if (!found) return

        var sameKey = (viewerOpen && viewerKey === key)
        viewerKey = found.itemKey
        viewerIsPinned = found.isPinned
        viewerRank = found.num
        viewerRankBg = found.rankBg
        viewerIsImage = found.isImage
        viewerChars = found.charCount
        viewerImgW = found.imgW
        viewerImgH = found.imgH
        viewerAgeText = formatAgo(found.age)
        viewerOpen = true

        if (found.isImage) {
            if (peekKey === key && peekFullThumb !== "") {
                viewerImageUrl = peekFullThumb
            } else if (!sameKey || viewerImageUrl === "") {
                viewerImageUrl = ""
                requestFullImage(key)
            }
        } else {
            if (!sameKey || viewerText === "") {
                viewerText = found.preview
                requestViewerText(key)
            }
        }
    }

    function closeViewer() {
        viewerOpen = false
        viewerKey = ""
        viewerImageUrl = ""
        viewerText = ""
    }

    function syncNodes(isNewArrival) {
        if (nodeSlots.length === 0) return

        var q = query.trim().toLowerCase()
        var nonPinned = []
        for (var i = 0; i < allItems.length; i++) {
            if (!allItems[i].pinned) nonPinned.push(allItems[i])
        }

        var chosenItems = []
        if (q === "") {
            var lim = Math.min(maxRankSlots, nonPinned.length, nodeSlots.length)
            for (var j = 0; j < lim; j++) chosenItems.push(nonPinned[j])
        } else {
            var prefixMatches = []
            var subMatches = []
            for (var k = 0; k < nonPinned.length; k++) {
                var it = nonPinned[k]
                var hay = it.isImage ? "image" : it.preview.toLowerCase()
                var pos = hay.indexOf(q)
                if (pos === 0) prefixMatches.push(it)
                else if (pos > 0) subMatches.push(it)
            }
            var combined = prefixMatches.concat(subMatches)
            var mLim = Math.min(maxRankSlots, combined.length, nodeSlots.length)
            for (var m = 0; m < mLim; m++) chosenItems.push(combined[m])
        }

        var desired = []
        var wrapsArr = []
        var sigParts = []

        for (var s = 0; s < chosenItems.length; s++) {
            var item = chosenItems[s]
            var sl = nodeSlots[s]
            var pal = rankPalette[s] || rankPalette[0]
            desired.push({
                slotId: "r" + s,
                itemKey: item.key,
                preview: item.preview,
                isImage: item.isImage,
                thumb: item.thumb,
                charCount: item.charCount || item.preview.length,
                imgW: item.imgW || 0,
                imgH: item.imgH || 0,
                age: item.age,
                isPinned: false,
                num: s + 1,
                rankBg: pal.bg,
                rankHi: pal.hi,
                rankLo: pal.lo,
                rankFg: pal.fg,
                slotX: sl.x,
                slotY: sl.y,
                staggerMs: s * 35,
                matches: true,
                freshSeq: (isNewArrival && s === 0) ? (Date.now() % 1000000) : 0
            })
            wrapsArr.push({ x: sl.x, y: sl.y, rx: item.isImage ? 44 : 17, ry: item.isImage ? 32 : 17, wraps: sl.wraps })
            sigParts.push("r" + s + ":" + (item.isImage ? 1 : 0))
        }

        var pinCount = Math.min(maxPinSlots, pinnedItems.length, pinSlots.length)
        for (var p = 0; p < pinCount; p++) {
            var pit = pinnedItems[p]
            var psl = pinSlots[p]
            var pMatch = (q === "" || (!pit.isImage && pit.preview.toLowerCase().indexOf(q) !== -1) || (pit.isImage && "image".indexOf(q) !== -1))
            desired.push({
                slotId: "p" + p,
                itemKey: pit.key,
                preview: pit.preview,
                isImage: pit.isImage,
                thumb: pit.thumb,
                charCount: pit.charCount || pit.preview.length,
                imgW: pit.imgW || 0,
                imgH: pit.imgH || 0,
                age: pit.age,
                isPinned: true,
                num: 0,
                rankBg: "#FFFFFF",
                rankHi: "#FFFFFF",
                rankLo: "#D8DCE6",
                rankFg: "#0B0B10",
                slotX: psl.x,
                slotY: psl.y,
                staggerMs: chosenItems.length * 35 + p * 35,
                matches: pMatch,
                freshSeq: 0
            })
            wrapsArr.push({ x: psl.x, y: psl.y, rx: pit.isImage ? 44 : 17, ry: pit.isImage ? 32 : 17, wraps: psl.wraps })
            sigParts.push("p" + p + ":" + (pit.isImage ? 1 : 0))
        }

        var wantBySlot = {}
        for (var d = 0; d < desired.length; d++) wantBySlot[desired[d].slotId] = desired[d]

        for (var r = nodeModel.count - 1; r >= 0; r--) {
            if (!wantBySlot[nodeModel.get(r).slotId]) nodeModel.remove(r)
        }

        var existingIdx = {}
        for (var ex = 0; ex < nodeModel.count; ex++) existingIdx[nodeModel.get(ex).slotId] = ex

        for (var a = 0; a < desired.length; a++) {
            var obj = desired[a]
            if (existingIdx[obj.slotId] !== undefined) {
                var idx = existingIdx[obj.slotId]
                var cur = nodeModel.get(idx)
                var keyChanged = (cur.itemKey !== obj.itemKey)
                // Update isImage and thumb BEFORE itemKey so delegates always see accurate image state
                nodeModel.setProperty(idx, "isImage", obj.isImage)
                if (obj.thumb !== "" || keyChanged) nodeModel.setProperty(idx, "thumb", obj.thumb)
                nodeModel.setProperty(idx, "preview", obj.preview)
                nodeModel.setProperty(idx, "charCount", obj.charCount)
                nodeModel.setProperty(idx, "imgW", obj.imgW)
                nodeModel.setProperty(idx, "imgH", obj.imgH)
                nodeModel.setProperty(idx, "age", obj.age)
                nodeModel.setProperty(idx, "isPinned", obj.isPinned)
                nodeModel.setProperty(idx, "num", obj.num)
                nodeModel.setProperty(idx, "rankBg", obj.rankBg)
                nodeModel.setProperty(idx, "rankHi", obj.rankHi)
                nodeModel.setProperty(idx, "rankLo", obj.rankLo)
                nodeModel.setProperty(idx, "rankFg", obj.rankFg)
                nodeModel.setProperty(idx, "slotX", obj.slotX)
                nodeModel.setProperty(idx, "slotY", obj.slotY)
                nodeModel.setProperty(idx, "staggerMs", obj.staggerMs)
                nodeModel.setProperty(idx, "matches", obj.matches)
                nodeModel.setProperty(idx, "itemKey", obj.itemKey)
                if (obj.freshSeq > 0) nodeModel.setProperty(idx, "freshSeq", obj.freshSeq)
            } else {
                nodeModel.append(obj)
            }

            // Guarantee thumbnail decoding for every visible image slot regardless of rank shift
            if (obj.isImage && obj.thumb === "" && isOpen) {
                queueThumb(obj.itemKey)
            }
        }

        var newSig = sigParts.join(",")
        occupiedWraps = wrapsArr
        if (newSig !== occupiedSig) {
            occupiedSig = newSig
            if (overlayLoader.item && nodesRevealed && !closing) {
                overlayLoader.item.repaintWebOnce()
            }
        }

        if (selectedKey !== "") {
            var keys = orderedMatchingKeys()
            if (keys.indexOf(selectedKey) === -1) {
                selectedKey = keyboardMode && keys.length > 0 ? keys[0] : ""
                if (selectedKey === "") keyboardMode = false
            }
        }
        updatePeek()
    }

    function orderedMatchingKeys() {
        var numbered = []
        var pins = []
        for (var i = 0; i < nodeModel.count; i++) {
            var it = nodeModel.get(i)
            if (!it.matches) continue
            if (it.isPinned) pins.push({ key: it.itemKey, order: 1000 + i })
            else numbered.push({ key: it.itemKey, order: it.num })
        }
        numbered.sort(function(a, b) { return a.order - b.order })
        var res = []
        for (var n = 0; n < numbered.length; n++) res.push(numbered[n].key)
        for (var p = 0; p < pins.length; p++) res.push(pins[p].key)
        return res
    }

    function stepByRank(delta) {
        var keys = orderedMatchingKeys()
        if (keys.length === 0) return
        keyboardMode = true
        var cur = keys.indexOf(selectedKey)
        if (cur === -1) selectedKey = delta >= 0 ? keys[0] : keys[keys.length - 1]
        else selectedKey = keys[(cur + delta + keys.length) % keys.length]
        updatePeek()
    }

    function moveSpatial(dx, dy) {
        if (selectedKey === "") return
        var cur = null
        var cands = []
        for (var i = 0; i < nodeModel.count; i++) {
            var it = nodeModel.get(i)
            if (!it.matches) continue
            if (it.itemKey === selectedKey) cur = it
            else cands.push(it)
        }
        if (!cur || cands.length === 0) return

        var bestKey = ""
        var bestDist = 1e9
        for (var c = 0; c < cands.length; c++) {
            var n = cands[c]
            var vx = n.slotX - cur.slotX
            var vy = n.slotY - cur.slotY
            var dist = Math.hypot(vx, vy)
            if (dist < 1) continue
            if ((vx * dx + vy * dy) / dist >= 0.5 && dist < bestDist) {
                bestDist = dist
                bestKey = n.itemKey
            }
        }

        if (bestKey === "") {
            var bestOppProj = -1e9
            for (var w = 0; w < cands.length; w++) {
                var wn = cands[w]
                var wvx = wn.slotX - cur.slotX
                var wvy = wn.slotY - cur.slotY
                var wdist = Math.hypot(wvx, wvy)
                if (wdist < 1) continue
                if ((wvx * dx + wvy * dy) / wdist <= -0.5) {
                    var oppProj = -(wvx * dx + wvy * dy)
                    if (oppProj > bestOppProj) {
                        bestOppProj = oppProj
                        bestKey = wn.itemKey
                    }
                }
            }
        }

        if (bestKey === "") {
            var minProj = 1e9
            for (var f = 0; f < cands.length; f++) {
                var fn = cands[f]
                var proj = fn.slotX * dx + fn.slotY * dy
                if (proj < minProj) {
                    minProj = proj
                    bestKey = fn.itemKey
                }
            }
        }

        if (bestKey !== "") {
            keyboardMode = true
            selectedKey = bestKey
            updatePeek()
        }
    }

    function pasteByNumber(num) {
        for (var i = 0; i < nodeModel.count; i++) {
            var it = nodeModel.get(i)
            if (!it.isPinned && it.num === num && it.matches) {
                triggerPaste(it.itemKey, false)
                return
            }
        }
    }

    function updatePeek() {
        if (!selectedKey || !isOpen || closing) {
            peekVisible = false
            return
        }
        for (var i = 0; i < nodeModel.count; i++) {
            var it = nodeModel.get(i)
            if (it.itemKey === selectedKey && it.matches) {
                var changedKey = (peekKey !== it.itemKey)
                peekKey = it.itemKey
                peekIsPinned = it.isPinned
                peekRank = it.num
                peekRankBg = it.rankBg
                peekIsImage = it.isImage
                peekText = it.preview
                peekChars = it.charCount
                peekImgW = it.imgW
                peekImgH = it.imgH
                peekAgeText = formatAgo(it.age)
                peekAnchorX = it.slotX
                peekAnchorY = it.slotY
                if (it.isImage) {
                    if (changedKey || peekFullThumb === "") {
                        peekFullThumb = ""
                        requestFullImage(it.itemKey)
                    }
                } else {
                    peekFullThumb = ""
                }
                peekVisible = true
                return
            }
        }
        peekVisible = false
    }

    IpcHandler {
        target: "stash"
        function toggle(): void { root.togglePopup() }
        function show(): void { root.showPopup() }
        function hide(): void { root.hidePopup() }
        function notifyNew(): void {
            if (root.isOpen) {
                root.pendingNew = true
                notifyDebounceTimer.restart()
            }
        }
        function toast(msg: string): void {
            root.showToast(msg)
        }
    }

    Timer {
        id: notifyDebounceTimer
        interval: root.debounceMs
        onTriggered: root.reloadList()
    }

    Timer {
        id: peekHideTimer
        interval: 120
        onTriggered: {
            if (!root.keyboardMode && !root.peekHovered && root.nodeHoveredKey === "") {
                root.selectedKey = ""
                root.updatePeek()
            }
        }
    }

    Process {
        id: listProc
        command: [root.ctl, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text || "{}")
                    var incomingTop = data.topId || ""
                    var isNewTop = root.pendingNew && incomingTop !== "" && incomingTop !== root.lastTopId
                    root.lastTopId = incomingTop
                    root.pendingNew = false
                    root.pinnedItems = data.pins || []
                    root.allItems = data.items || []
                    root.syncNodes(isNewTop && root.isOpen && root.nodesRevealed)
                } catch (e) {}
            }
        }
    }

    Process {
        id: pinProc
        stdout: StdioCollector {
            onStreamFinished: {
                var res = (this.text || "").trim()
                if (res === "LIMIT") root.showToast("Max 8 stuck")
                else if (res === "PINNED") root.showToast("Stuck")
                else if (res === "UNPINNED") root.showToast("Unstuck")
                root.reloadList()
            }
        }
    }

    Process {
        id: thumbProc
        property string activeKey: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var res = JSON.parse(this.text || "{}")
                    var url = res.url || ""
                    var w = res.w || 0
                    var h = res.h || 0
                    for (var i = 0; i < nodeModel.count; i++) {
                        if (nodeModel.get(i).itemKey === thumbProc.activeKey) {
                            if (url !== "") nodeModel.setProperty(i, "thumb", url)
                            if (w > 0) {
                                nodeModel.setProperty(i, "imgW", w)
                                nodeModel.setProperty(i, "imgH", h)
                                if (root.peekKey === thumbProc.activeKey) {
                                    root.peekImgW = w
                                    root.peekImgH = h
                                }
                                if (root.viewerKey === thumbProc.activeKey) {
                                    root.viewerImgW = w
                                    root.viewerImgH = h
                                }
                            }
                        }
                    }
                    for (var a = 0; a < root.allItems.length; a++) {
                        if (root.allItems[a].key === thumbProc.activeKey) {
                            if (url !== "") root.allItems[a].thumb = url
                            if (w > 0) { root.allItems[a].imgW = w; root.allItems[a].imgH = h }
                        }
                    }
                    for (var p = 0; p < root.pinnedItems.length; p++) {
                        if (root.pinnedItems[p].key === thumbProc.activeKey) {
                            if (url !== "") root.pinnedItems[p].thumb = url
                            if (w > 0) { root.pinnedItems[p].imgW = w; root.pinnedItems[p].imgH = h }
                        }
                    }
                } catch (e) {}
                root.runNextThumb()
            }
        }
    }

    Process {
        id: fullImgProc
        property string activeKey: ""
        stdout: StdioCollector {
            onStreamFinished: {
                var url = (this.text || "").trim()
                if (url !== "") {
                    if (root.peekKey === fullImgProc.activeKey) root.peekFullThumb = url
                    if (root.viewerKey === fullImgProc.activeKey) root.viewerImageUrl = url
                }
            }
        }
    }

    Process {
        id: viewerTextProc
        property string activeKey: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.viewerOpen && root.viewerKey === viewerTextProc.activeKey) {
                    if (this.text && this.text.length > 0) root.viewerText = this.text
                }
            }
        }
    }

    Timer {
        id: deleteTimer
        property string targetKey: ""
        interval: 155
        onTriggered: {
            var k = targetKey
            root.removingKey = ""
            Quickshell.execDetached([root.ctl, "delete", k])
            if (k.indexOf("pin:") === 0) {
                var removedSrc = ""
                var keptPins = []
                for (var p = 0; p < root.pinnedItems.length; p++) {
                    if (root.pinnedItems[p].key === k) removedSrc = root.pinnedItems[p].srcId || ""
                    else keptPins.push(root.pinnedItems[p])
                }
                root.pinnedItems = keptPins
                if (removedSrc !== "") {
                    root.allItems = root.allItems.filter(function(it) { return it.key !== removedSrc })
                }
            } else {
                root.allItems = root.allItems.filter(function(it) { return it.key !== k })
                root.pinnedItems = root.pinnedItems.filter(function(p) { return p.srcId !== k })
            }
            root.syncNodes(false)
        }
    }

    Timer {
        id: toastTimer
        interval: 1600
        onTriggered: root.toastText = ""
    }

    // Unloads the entire overlay window + Canvas FBO when closed
    LazyLoader {
        id: overlayLoader
        active: root.isOpen || root.closing || root.toastText !== ""

        PanelWindow {
            id: win
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "web-stash"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            readonly property real spideyFinalY: Math.round(height * 0.5 - root.spideyH * 0.5)

            function startOpen() {
                closeSeq.stop()
                if (width > 0 && height > 0) {
                    root.ensureGeometry(width, height)
                    root.syncNodes(false)
                }
                openSeq.restart()
                Qt.callLater(function() { keyFocus.forceActiveFocus() })
            }

            function startClose() {
                openSeq.stop()
                closeSeq.restart()
            }

            function repaintWebOnce() {
                root.webCached = false
                webCanvas.requestPaint()
            }

            Component.onCompleted: {
                if (width > 0 && height > 0) root.ensureGeometry(width, height)
                if (root.isOpen) startOpen()
            }

            onWidthChanged: {
                if (width > 0 && height > 0) {
                    root.ensureGeometry(width, height)
                    if (root.isOpen) {
                        root.syncNodes(false)
                        repaintWebOnce()
                    }
                }
            }
            onHeightChanged: {
                if (width > 0 && height > 0) {
                    root.ensureGeometry(width, height)
                    if (root.isOpen) {
                        root.syncNodes(false)
                        repaintWebOnce()
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: root.isOpen
                onClicked: root.hidePopup()
            }

            Item {
                id: keyFocus
                focus: root.isOpen
                Keys.onPressed: function(ev) {
                    if (!root.isOpen) return

                    var hasCtrl = (ev.modifiers & Qt.ControlModifier) !== 0
                    var hasAlt = (ev.modifiers & Qt.AltModifier) !== 0
                    var hasShift = (ev.modifiers & Qt.ShiftModifier) !== 0
                    var hasMeta = (ev.modifiers & Qt.MetaModifier) !== 0

                    if (ev.key === Qt.Key_Escape) {
                        if (root.confirmClear) {
                            root.confirmClear = false
                        } else if (root.searchMode || root.query !== "") {
                            root.query = ""
                            root.searchMode = false
                            root.syncNodes(false)
                        } else if (root.selectedKey !== "" || root.keyboardMode) {
                            root.keyboardMode = false
                            root.selectedKey = ""
                            root.updatePeek()
                        } else {
                            root.hidePopup()
                        }
                        ev.accepted = true
                        return
                    }

                    if (root.confirmClear) {
                        if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                            root.triggerClearAll()
                            ev.accepted = true
                        }
                        return
                    }

                    if (hasAlt && ev.key >= Qt.Key_1 && ev.key <= Qt.Key_9) {
                        root.pasteByNumber(ev.key - Qt.Key_0)
                        ev.accepted = true
                        return
                    }

                    if (hasAlt && ev.key === Qt.Key_0) {
                        root.pasteByNumber(10)
                        ev.accepted = true
                        return
                    }

                    if (ev.key === Qt.Key_Delete && hasCtrl) {
                        root.confirmClear = true
                        ev.accepted = true
                        return
                    }

                    if (ev.key === Qt.Key_Delete) {
                        if (root.selectedKey !== "") root.triggerDelete(root.selectedKey)
                        ev.accepted = true
                        return
                    }

                    if (ev.key === Qt.Key_Tab && !hasShift) {
                        root.stepByRank(1)
                        ev.accepted = true
                        return
                    }

                    if (ev.key === Qt.Key_Backtab || (ev.key === Qt.Key_Tab && hasShift)) {
                        root.stepByRank(-1)
                        ev.accepted = true
                        return
                    }

                    if (root.keyboardMode || root.selectedKey !== "") {
                        if (ev.key === Qt.Key_Right) { root.moveSpatial(1, 0); ev.accepted = true; return }
                        if (ev.key === Qt.Key_Left) { root.moveSpatial(-1, 0); ev.accepted = true; return }
                        if (ev.key === Qt.Key_Down) { root.moveSpatial(0, 1); ev.accepted = true; return }
                        if (ev.key === Qt.Key_Up) { root.moveSpatial(0, -1); ev.accepted = true; return }
                    }

                    if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                        if (root.selectedKey !== "") root.triggerPaste(root.selectedKey, hasShift)
                        ev.accepted = true
                        return
                    }

                    if (ev.key === Qt.Key_Backspace) {
                        if (root.query.length > 0) {
                            root.query = root.query.slice(0, -1)
                            if (root.query === "") root.searchMode = false
                            root.syncNodes(false)
                        } else if (root.searchMode) {
                            root.searchMode = false
                        }
                        ev.accepted = true
                        return
                    }

                    if (!hasCtrl && !hasAlt && !hasMeta && !root.searchMode && root.query === "" && ev.key === Qt.Key_X) {
                        if (root.keyboardMode) {
                            root.keyboardMode = false
                            root.selectedKey = ""
                            root.updatePeek()
                        } else {
                            var keys = root.orderedMatchingKeys()
                            if (keys.length > 0) {
                                root.keyboardMode = true
                                root.selectedKey = keys[0]
                                root.updatePeek()
                            }
                        }
                        ev.accepted = true
                        return
                    }

                    if (ev.key === Qt.Key_P && root.selectedKey !== "" && (hasCtrl || (!hasAlt && !hasMeta && !root.searchMode && root.query === ""))) {
                        root.triggerPin(root.selectedKey)
                        ev.accepted = true
                        return
                    }

                    if (!hasCtrl && !hasAlt && !hasMeta && !root.searchMode && root.query === "" && ev.text === "/") {
                        root.searchMode = true
                        root.keyboardMode = false
                        root.selectedKey = ""
                        root.updatePeek()
                        ev.accepted = true
                        return
                    }

                    if (!hasCtrl && !hasAlt && !hasMeta && ev.text && ev.text.length > 0) {
                        var ch = ev.text.charCodeAt(0)
                        if (ch >= 32 && ch !== 127) {
                            root.searchMode = true
                            root.keyboardMode = false
                            root.selectedKey = ""
                            root.query += ev.text
                            root.syncNodes(false)
                            ev.accepted = true
                        }
                    }
                }
            }

            // Open choreography (unchanged entry animation; static after completion)
            ParallelAnimation {
                id: openSeq
                NumberAnimation { target: root; property: "spideyT"; from: 0.0; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
                SequentialAnimation {
                    NumberAnimation { target: root; property: "spideyOvershoot"; from: 0.0; to: 6.0; duration: 220; easing.type: Easing.InQuad }
                    NumberAnimation { target: root; property: "spideyOvershoot"; from: 6.0; to: 0.0; duration: 90; easing.type: Easing.OutCubic }
                }
                SequentialAnimation {
                    PauseAnimation { duration: 200 }
                    NumberAnimation { target: root; property: "radialProgress"; from: 0.0; to: 1.0; duration: 320; easing.type: Easing.Linear }
                }
                SequentialAnimation {
                    PauseAnimation { duration: 400 }
                    NumberAnimation { target: root; property: "spiralProgress"; from: 0.0; to: 1.0; duration: 420; easing.type: Easing.OutCubic }
                }
                SequentialAnimation {
                    PauseAnimation { duration: 740 }
                    NumberAnimation { target: root; property: "anchorProgress"; from: 0.0; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
                }
                SequentialAnimation {
                    PauseAnimation { duration: 850 }
                    ScriptAction {
                        script: {
                            root.nodesRevealed = true
                            webCanvas.requestPaint()
                        }
                    }
                }
                onFinished: {
                    root.openDone = true
                    webCanvas.requestPaint()
                }
            }

            // Close choreography: nodes shrink & web contracts (0..190ms), then Spider-Man climbs fully off top (220ms InCubic, no fade)
            ParallelAnimation {
                id: closeSeq
                NumberAnimation { target: root; property: "spideyOvershoot"; to: 0.0; duration: 60; easing.type: Easing.InCubic }
                NumberAnimation { target: root; property: "anchorProgress"; to: 0.0; duration: 100; easing.type: Easing.InCubic }
                NumberAnimation { target: root; property: "spiralProgress"; to: 0.0; duration: 170; easing.type: Easing.InCubic }
                NumberAnimation { target: root; property: "radialProgress"; to: 0.0; duration: 190; easing.type: Easing.InCubic }
                SequentialAnimation {
                    PauseAnimation { duration: 190 }
                    NumberAnimation { target: root; property: "spideyT"; to: 0.0; duration: 220; easing.type: Easing.InCubic }
                }
                onFinished: {
                    root.closing = false
                }
            }

            // Restored pre-polish irregular orb web Canvas (cached as texture once open completes; zero idle repaints)
            Canvas {
                id: webCanvas
                visible: root.isOpen || root.closing
                anchors.fill: parent
                renderStrategy: Canvas.Threaded
                renderTarget: Canvas.FramebufferObject
                layer.enabled: root.webCached

                Connections {
                    target: root
                    function onRadialProgressChanged() { webCanvas.requestPaint() }
                    function onSpiralProgressChanged() { webCanvas.requestPaint() }
                    function onAnchorProgressChanged() { webCanvas.requestPaint() }
                }

                onPainted: {
                    if (root.openDone && !root.closing && !openSeq.running) {
                        root.webCached = true
                    }
                }

                onPaint: {
                    if (width <= 0 || height <= 0 || root.radials.length === 0) return
                    var ctx = getContext("2d")
                    ctx.resetTransform()
                    ctx.clearRect(0, 0, width, height)
                    ctx.lineCap = "round"
                    ctx.lineJoin = "round"

                    var hubX = root.hubX
                    var hubY = root.hubY
                    var radials = root.radials
                    var spiralSegs = root.spiralSegs
                    var anchorsList = root.anchorsList
                    var dewDots = root.dewDots

                    function strokeGlowAndCrisp(drawFn, crispWidth, crispAlpha) {
                        ctx.beginPath()
                        drawFn()
                        ctx.strokeStyle = "rgba(236, 242, 255, 0.07)"
                        ctx.lineWidth = 3.0
                        ctx.stroke()

                        ctx.beginPath()
                        drawFn()
                        ctx.strokeStyle = "rgba(236, 242, 255, " + crispAlpha + ")"
                        ctx.lineWidth = crispWidth
                        ctx.stroke()
                    }

                    // 1. 12 irregular radials staggered 18ms each across 320ms
                    if (root.radialProgress > 0.001) {
                        var elapsedMs = root.radialProgress * 320.0
                        strokeGlowAndCrisp(function() {
                            for (var i = 0; i < radials.length; i++) {
                                var localT = Math.max(0.0, Math.min(1.0, (elapsedMs - i * 18.0) / 122.0))
                                if (localT <= 0.0) continue
                                var eased = 1.0 - Math.pow(1.0 - localT, 3)
                                var r = radials[i]
                                ctx.moveTo(hubX, hubY)
                                ctx.lineTo(hubX + (r.ex - hubX) * eased, hubY + (r.ey - hubY) * eased)
                            }
                        }, 1.4, 0.85)
                    }

                    // 2. Continuous 6-turn scalloped spiral
                    if (root.spiralProgress > 0.001 && spiralSegs.length > 0) {
                        var total = spiralSegs.length
                        var prog = root.spiralProgress * total
                        var fullCount = Math.floor(prog)
                        var partT = prog - fullCount
                        strokeGlowAndCrisp(function() {
                            var s0 = spiralSegs[0]
                            ctx.moveTo(s0.x0, s0.y0)
                            for (var s = 0; s < fullCount && s < total; s++) {
                                var seg = spiralSegs[s]
                                ctx.quadraticCurveTo(seg.cx, seg.cy, seg.x1, seg.y1)
                            }
                            if (fullCount < total && partT > 0.001) {
                                var ps = spiralSegs[fullCount]
                                var q0x = ps.x0 + (ps.cx - ps.x0) * partT
                                var q0y = ps.y0 + (ps.cy - ps.y0) * partT
                                var q1x = ps.cx + (ps.x1 - ps.cx) * partT
                                var q1y = ps.cy + (ps.y1 - ps.cy) * partT
                                var rx = q0x + (q1x - q0x) * partT
                                var ry = q0y + (q1y - q0y) * partT
                                ctx.quadraticCurveTo(q0x, q0y, rx, ry)
                            }
                        }, 1.0, 0.70)
                    }

                    // 3. 8 long fading anchor threads toward screen edges
                    if (root.anchorProgress > 0.001) {
                        var at = root.anchorProgress
                        for (var a = 0; a < anchorsList.length; a++) {
                            var an = anchorsList[a]
                            var tx = an.x0 + (an.x1 - an.x0) * at
                            var ty = an.y0 + (an.y1 - an.y0) * at

                            var gGlow = ctx.createLinearGradient(an.x0, an.y0, an.x1, an.y1)
                            gGlow.addColorStop(0.0, "rgba(236, 242, 255, 0.07)")
                            gGlow.addColorStop(1.0, "rgba(236, 242, 255, 0.0)")
                            ctx.beginPath()
                            ctx.moveTo(an.x0, an.y0)
                            ctx.lineTo(tx, ty)
                            ctx.strokeStyle = gGlow
                            ctx.lineWidth = 3.0
                            ctx.stroke()

                            var gCrisp = ctx.createLinearGradient(an.x0, an.y0, an.x1, an.y1)
                            gCrisp.addColorStop(0.0, "rgba(236, 242, 255, 0.72)")
                            gCrisp.addColorStop(0.75, "rgba(236, 242, 255, 0.18)")
                            gCrisp.addColorStop(1.0, "rgba(236, 242, 255, 0.0)")
                            ctx.beginPath()
                            ctx.moveTo(an.x0, an.y0)
                            ctx.lineTo(tx, ty)
                            ctx.strokeStyle = gCrisp
                            ctx.lineWidth = 1.1
                            ctx.stroke()
                        }
                    }

                    // 4. Static silk strands anchoring each occupied node to real restored web threads
                    if (root.nodesRevealed && root.occupiedWraps.length > 0) {
                        strokeGlowAndCrisp(function() {
                            for (var n = 0; n < root.occupiedWraps.length; n++) {
                                var ow = root.occupiedWraps[n]
                                for (var w = 0; w < ow.wraps.length; w++) {
                                    var st = ow.wraps[w]
                                    var dx = st.tx - ow.x
                                    var dy = st.ty - ow.y
                                    var dist = Math.hypot(dx, dy)
                                    if (dist < 4) continue
                                    var ux = dx / dist
                                    var uy = dy / dist
                                    var x0 = ow.x + ux * ow.rx
                                    var y0 = ow.y + uy * ow.ry
                                    var cx = (x0 + st.tx) * 0.5 - uy * st.bend
                                    var cy = (y0 + st.ty) * 0.5 + ux * st.bend
                                    ctx.moveTo(x0, y0)
                                    ctx.quadraticCurveTo(cx, cy, st.tx, st.ty)
                                }
                            }
                        }, 0.85, 0.60)
                    }

                    // 5. 10 seeded dew dots at crossings
                    if (root.spiralProgress > 0.85) {
                        var dewAlpha = Math.min(1.0, (root.spiralProgress - 0.85) / 0.15) * 0.5
                        ctx.fillStyle = "rgba(236, 242, 255, " + dewAlpha + ")"
                        for (var d = 0; d < dewDots.length; d++) {
                            ctx.beginPath()
                            ctx.arc(dewDots[d].x, dewDots[d].y, dewDots[d].r, 0, Math.PI * 2)
                            ctx.fill()
                        }
                    }
                }
            }

            // Vertical silk drop string from top edge down to Spider-Man attach point (shortens cleanly off top on exit)
            Item {
                visible: (root.isOpen || root.closing) && (spideyCenter.y + root.spideyAttachY) > 0
                anchors.fill: parent

                Rectangle {
                    x: spideyCenter.x + root.spideyAttachX - 1.5
                    y: 0
                    width: 3.0
                    height: Math.max(0, spideyCenter.y + root.spideyAttachY)
                    color: Qt.rgba(236 / 255, 242 / 255, 255 / 255, 0.07)
                }

                Rectangle {
                    x: spideyCenter.x + root.spideyAttachX - 0.7
                    y: 0
                    width: 1.4
                    height: Math.max(0, spideyCenter.y + root.spideyAttachY)
                    color: Qt.rgba(236 / 255, 242 / 255, 255 / 255, 0.85)
                }
            }

            // Upside-down hanging pixel Spider-Man at exact 5x integer scale (95x145); full opacity on slide-out exit
            Item {
                id: spideyCenter
                visible: root.isOpen || root.closing
                width: root.spideyW
                height: root.spideyH
                x: Math.round(win.width * 0.5 - root.spideyAttachX)
                y: -(root.spideyH + 4) + (win.spideyFinalY + root.spideyH + 4) * root.spideyT + root.spideyOvershoot
                opacity: 1.0

                Image {
                    anchors.fill: parent
                    source: Qt.resolvedUrl("assets/hanging/spidey_hanging_1x.png")
                    fillMode: Image.PreserveAspectFit
                    smooth: false
                    mipmap: false
                    onStatusChanged: if (status === Image.Error) console.error("Web Stash image error:", source)
                }
            }

            // Empty state centered under Spider-Man
            Text {
                visible: root.isOpen && root.nodesRevealed && nodeModel.count === 0
                anchors.horizontalCenter: parent.horizontalCenter
                y: win.spideyFinalY + root.spideyH + 14
                text: "Nothing stuck to the web yet."
                font.family: root.uiFont
                font.pixelSize: 14
                font.weight: Font.Medium
                color: Qt.rgba(1, 1, 1, 0.82)
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.6)
            }

            // Trapped clipboard nodes (fixed slots; glossy beads & bordered image cards)
            Item {
                id: nodesLayer
                visible: root.isOpen || root.closing
                anchors.fill: parent

                Repeater {
                    model: nodeModel
                    delegate: Item {
                        id: nodeItem
                        required property string slotId
                        required property string itemKey
                        required property string preview
                        required property bool isImage
                        required property string thumb
                        required property int charCount
                        required property int imgW
                        required property int imgH
                        required property string age
                        required property bool isPinned
                        required property int num
                        required property string rankBg
                        required property string rankHi
                        required property string rankLo
                        required property string rankFg
                        required property real slotX
                        required property real slotY
                        required property int staggerMs
                        required property bool matches
                        required property int freshSeq

                        property bool poppedIn: false
                        property string prevItemKey: ""
                        property real swapOpacity: 1.0
                        property real popScale: 1.0

                        readonly property bool isRemoving: root.removingKey === itemKey
                        readonly property bool isFocused: matches && root.selectedKey === itemKey

                        x: Math.round(slotX)
                        y: Math.round(slotY)
                        width: 1
                        height: 1
                        z: isFocused ? 20 : 1

                        onItemKeyChanged: {
                            if (prevItemKey !== "" && prevItemKey !== itemKey && root.nodesRevealed) {
                                if (!isPinned && num === 1) freshPopAnim.restart()
                                else slotFadeAnim.restart()
                            }
                            prevItemKey = itemKey
                            if (isImage && thumb === "" && root.isOpen) root.queueThumb(itemKey)
                        }

                        onIsImageChanged: {
                            if (isImage && thumb === "" && root.isOpen) root.queueThumb(itemKey)
                        }

                        onFreshSeqChanged: {
                            if (freshSeq > 0 && root.nodesRevealed && !isPinned && num === 1) {
                                freshPopAnim.restart()
                            }
                        }

                        NumberAnimation {
                            id: freshPopAnim
                            target: nodeItem
                            property: "popScale"
                            from: 0.6
                            to: 1.0
                            duration: 180
                            easing.type: Easing.OutCubic
                        }

                        NumberAnimation {
                            id: slotFadeAnim
                            target: nodeItem
                            property: "swapOpacity"
                            from: 0.25
                            to: 1.0
                            duration: 120
                            easing.type: Easing.OutCubic
                        }

                        Timer {
                            id: popTimer
                            interval: nodeItem.staggerMs
                            onTriggered: nodeItem.poppedIn = true
                        }

                        Connections {
                            target: root
                            function onNodesRevealedChanged() {
                                if (root.nodesRevealed) {
                                    if (nodeItem.staggerMs <= 0) nodeItem.poppedIn = true
                                    else popTimer.restart()
                                } else {
                                    popTimer.stop()
                                    nodeItem.poppedIn = false
                                }
                            }
                        }

                        Component.onCompleted: {
                            prevItemKey = itemKey
                            if (isImage && thumb === "" && root.isOpen) root.queueThumb(itemKey)
                            if (root.nodesRevealed) poppedIn = true
                        }

                        opacity: (isRemoving ? 0.0 : (!poppedIn ? 0.0 : (matches ? 1.0 : 0.12))) * swapOpacity
                        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                        Item {
                            id: nodeBody
                            width: nodeItem.isImage ? 88 : 34
                            height: nodeItem.isImage ? 64 : 34
                            x: -width * 0.5
                            y: -height * 0.5
                            scale: (nodeItem.isRemoving ? 0.2 : (!nodeItem.poppedIn ? 0.0 : (nodeItem.isFocused ? 1.12 : 1.0))) * nodeItem.popScale

                            Behavior on scale {
                                NumberAnimation {
                                    duration: nodeItem.isRemoving ? 150 : (nodeItem.isFocused ? 120 : 240)
                                    easing.type: (!nodeItem.isRemoving && !nodeItem.isFocused && nodeItem.poppedIn) ? Easing.OutBack : Easing.OutCubic
                                    easing.overshoot: 1.25
                                }
                            }

                            // Selection 2px white halo ring 5px outside node (static, no pulse)
                            Rectangle {
                                visible: nodeItem.isFocused
                                anchors.fill: parent
                                anchors.margins: -7
                                radius: nodeItem.isImage ? 19 : 24
                                color: "transparent"
                                border.width: 2
                                border.color: "#FFFFFF"
                            }

                            // Cheap contact shadow (offset 0, 3; no GPU effect)
                            Rectangle {
                                x: 0
                                y: 3
                                width: parent.width
                                height: parent.height
                                radius: nodeItem.isImage ? 12 : 17
                                color: Qt.rgba(0, 0, 0, 0.35)
                            }

                            // TEXT NODE: 34px glossy bead
                            Rectangle {
                                visible: !nodeItem.isImage
                                anchors.fill: parent
                                radius: 17
                                color: nodeItem.rankLo

                                Rectangle {
                                    x: 0.5
                                    y: 0.5
                                    width: 31
                                    height: 31
                                    radius: 15.5
                                    color: nodeItem.rankBg
                                }

                                Rectangle {
                                    x: 2.5
                                    y: 2.5
                                    width: 21
                                    height: 21
                                    radius: 10.5
                                    color: nodeItem.rankHi
                                    opacity: 0.72
                                }

                                Rectangle {
                                    x: 6
                                    y: 4.5
                                    width: 9
                                    height: 3.5
                                    radius: 1.75
                                    rotation: -28
                                    color: "#FFFFFF"
                                    opacity: 0.68
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 17
                                    color: "transparent"
                                    border.width: 1.5
                                    border.color: Qt.rgba(1, 1, 1, 0.55)
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: nodeItem.isPinned ? "★" : String(nodeItem.num)
                                    color: nodeItem.rankFg
                                    font.family: root.uiFont
                                    font.pixelSize: 15
                                    font.weight: Font.ExtraBold
                                    font.features: ({ "tnum": 1 })
                                }
                            }

                            // IMAGE NODE: 88x64 r=12 opaque thumbnail (clipped cleanly) + 3px border + 1px inner dark ring + 24px badge
                            Item {
                                visible: nodeItem.isImage
                                anchors.fill: parent

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 12
                                    color: "#0A0A10"
                                }

                                Image {
                                    x: 4
                                    y: 4
                                    width: 80
                                    height: 56
                                    clip: true
                                    source: nodeItem.thumb
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    smooth: true
                                    mipmap: true
                                    sourceSize: Qt.size(176, 128)
                                    onStatusChanged: if (status === Image.Error) console.error("Web Stash thumb error:", source)
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    radius: 9
                                    color: "transparent"
                                    border.width: 1
                                    border.color: Qt.rgba(0, 0, 0, 0.4)
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 12
                                    color: "transparent"
                                    border.width: 3
                                    border.color: nodeItem.rankBg
                                }

                                Rectangle {
                                    x: -9
                                    y: -9
                                    width: 24
                                    height: 24
                                    radius: 12
                                    color: nodeItem.rankBg
                                    border.width: 2
                                    border.color: "#FFFFFF"

                                    Text {
                                        anchors.centerIn: parent
                                        text: nodeItem.isPinned ? "★" : String(nodeItem.num)
                                        color: nodeItem.rankFg
                                        font.family: root.uiFont
                                        font.pixelSize: 13
                                        font.weight: Font.ExtraBold
                                        font.features: ({ "tnum": 1 })
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: nodeItem.isImage ? -6 : -4
                                enabled: root.isOpen && nodeItem.matches && !nodeItem.isRemoving
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    peekHideTimer.stop()
                                    root.nodeHoveredKey = nodeItem.itemKey
                                    root.keyboardMode = false
                                    root.selectedKey = nodeItem.itemKey
                                    root.updatePeek()
                                }
                                onExited: {
                                    if (root.nodeHoveredKey === nodeItem.itemKey) {
                                        root.nodeHoveredKey = ""
                                    }
                                    if (!root.keyboardMode && !root.peekHovered) {
                                        peekHideTimer.restart()
                                    }
                                }
                                onClicked: function(mouse) {
                                    if (mouse.button === Qt.RightButton) {
                                        root.triggerPin(nodeItem.itemKey)
                                    } else if (mouse.button === Qt.MiddleButton) {
                                        root.triggerDelete(nodeItem.itemKey)
                                    } else {
                                        root.triggerPaste(nodeItem.itemKey, (mouse.modifiers & Qt.ShiftModifier) !== 0)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 100% Opaque Peek Card (reachable with 120ms hover grace, clickable Stick/Cut/Plain + click content to open floating viewer)
            Item {
                id: peekCard
                z: 100
                readonly property real pad: 14
                readonly property real imgBoxW: {
                    if (!root.peekIsImage) return 0
                    if (root.peekImgW > 0 && root.peekImgH > 0) {
                        var sc = Math.min(360.0 / root.peekImgW, 240.0 / root.peekImgH)
                        return Math.max(140, Math.min(360, Math.round(root.peekImgW * sc)))
                    }
                    return 320
                }
                readonly property real imgBoxH: {
                    if (!root.peekIsImage) return 0
                    if (root.peekImgW > 0 && root.peekImgH > 0) {
                        var sc = Math.min(360.0 / root.peekImgW, 240.0 / root.peekImgH)
                        return Math.max(100, Math.min(240, Math.round(root.peekImgH * sc)))
                    }
                    return 200
                }
                readonly property real bodyW: root.peekIsImage ? imgBoxW : Math.max(250, Math.min(360, peekTextLbl.implicitWidth))

                width: Math.min(360 + pad * 2, Math.max(278, bodyW + pad * 2))
                height: peekCol.implicitHeight + pad * 2

                readonly property real nodeScreenX: root.peekAnchorX
                readonly property real nodeScreenY: root.peekAnchorY
                readonly property real nodeHalfW: (root.peekIsImage ? 44 : 17) * 1.12 + 12
                readonly property bool canRight: (nodeScreenX + nodeHalfW + 14 + width) <= (win.width - 16)
                readonly property bool canLeft: (nodeScreenX - nodeHalfW - 14 - width) >= 16

                x: canRight ? (nodeScreenX + nodeHalfW + 14)
                 : (canLeft ? (nodeScreenX - nodeHalfW - 14 - width)
                 : Math.max(16, Math.min(win.width - width - 16, nodeScreenX - width * 0.5)))
                y: {
                    if (!canRight && !canLeft) {
                        var halfH = (root.peekIsImage ? 32 : 17) * 1.12 + 16
                        var above = nodeScreenY - halfH - height
                        if (above >= 16) return above
                        return Math.min(win.height - height - 68, nodeScreenY + halfH)
                    }
                    return Math.max(16, Math.min(win.height - height - 68, nodeScreenY - height * 0.5))
                }

                visible: opacity > 0.01
                opacity: (root.peekVisible && root.nodesRevealed && !root.closing) ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                HoverHandler {
                    enabled: peekCard.visible
                    onHoveredChanged: {
                        root.peekHovered = hovered
                        if (hovered) {
                            peekHideTimer.stop()
                        } else if (!root.keyboardMode && root.nodeHoveredKey === "") {
                            peekHideTimer.restart()
                        }
                    }
                }

                // 3-layer soft shadow (pure shapes, zero GPU blur)
                Rectangle { anchors.fill: parent; anchors.margins: -6; y: 8; radius: 24; color: Qt.rgba(0, 0, 0, 0.16) }
                Rectangle { anchors.fill: parent; anchors.margins: -3; y: 5; radius: 21; color: Qt.rgba(0, 0, 0, 0.24) }
                Rectangle { anchors.fill: parent; anchors.margins: -1; y: 2; radius: 19; color: Qt.rgba(0, 0, 0, 0.34) }

                // Solid 100% opaque #11111A card
                Rectangle {
                    anchors.fill: parent
                    radius: 18
                    color: "#11111A"
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.14)

                    // Absorb clicks on card chrome so clicking card never closes popup
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.AllButtons
                        onClicked: function(mouse) { mouse.accepted = true }
                    }

                    Column {
                        id: peekCol
                        x: peekCard.pad
                        y: peekCard.pad
                        width: peekCard.width - peekCard.pad * 2
                        spacing: 10

                        // Header: rank dot, #rank, type info, right-aligned age
                        Item {
                            width: parent.width
                            height: 18

                            Row {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 7

                                Rectangle {
                                    width: 10
                                    height: 10
                                    radius: 5
                                    color: root.peekRankBg
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: root.peekIsPinned ? "★" : ("#" + root.peekRank)
                                    font.family: root.uiFont
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                    font.features: ({ "tnum": 1 })
                                    color: "#FFFFFF"
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: root.peekIsImage
                                        ? (root.peekImgW > 0 ? ("Image · " + root.peekImgW + "×" + root.peekImgH) : "Image")
                                        : ("Text · " + root.peekChars + " chars")
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    color: Qt.rgba(1, 1, 1, 0.60)
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.peekAgeText
                                font.family: root.uiFont
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                font.features: ({ "tnum": 1 })
                                color: Qt.rgba(1, 1, 1, 0.60)
                            }
                        }

                        // 1px divider at 8% white
                        Rectangle {
                            width: parent.width
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.08)
                        }

                        // Clickable Text Body -> opens full content in independent floating window
                        Rectangle {
                            visible: !root.peekIsImage
                            width: parent.width
                            height: peekTextLbl.implicitHeight + 6
                            radius: 8
                            color: textBodyMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent"

                            Text {
                                id: peekTextLbl
                                x: 3
                                y: 3
                                width: parent.width - 6
                                text: root.peekText
                                wrapMode: Text.Wrap
                                maximumLineCount: 9
                                elide: Text.ElideRight
                                font.family: root.uiFont
                                font.pixelSize: 14
                                font.weight: Font.Medium
                                lineHeight: 1.45
                                color: Qt.rgba(1, 1, 1, 0.94)
                            }

                            MouseArea {
                                id: textBodyMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(mouse) {
                                    mouse.accepted = true
                                    root.openViewer(root.peekKey)
                                }
                            }
                        }

                        // Clickable Image Body -> opens full proportional image in independent floating window
                        Rectangle {
                            visible: root.peekIsImage
                            width: peekCard.imgBoxW
                            height: peekCard.imgBoxH
                            radius: 10
                            color: "#0A0A10"
                            border.width: imgBodyMouse.containsMouse ? 1 : 0
                            border.color: Qt.rgba(1, 1, 1, 0.25)
                            anchors.horizontalCenter: parent.horizontalCenter
                            clip: true

                            Image {
                                anchors.fill: parent
                                source: root.peekFullThumb
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                cache: true
                                smooth: true
                                mipmap: true
                                sourceSize: Qt.size(720, 480)
                                visible: status === Image.Ready
                            }

                            MouseArea {
                                id: imgBodyMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(mouse) {
                                    mouse.accepted = true
                                    root.openViewer(root.peekKey)
                                }
                            }
                        }

                        // Visible Action Buttons Row (Stick/Unstick, Cut, Plain for text)
                        Row {
                            spacing: 8

                            // Stick / Unstick pill button
                            Rectangle {
                                height: 30
                                width: stickRow.implicitWidth + 22
                                radius: 15
                                color: stickMouse.containsMouse ? "#24243A" : "#1A1A24"
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.14)

                                Row {
                                    id: stickRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    // Monochrome geometric pin icon (zero emoji)
                                    Item {
                                        width: 12
                                        height: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        Item {
                                            anchors.centerIn: parent
                                            width: 10
                                            height: 10
                                            rotation: 45
                                            Rectangle { x: 2; y: 0; width: 6; height: 2; radius: 1; color: "#FFFFFF" }
                                            Rectangle { x: 3; y: 2; width: 4; height: 3.5; color: "#FFFFFF" }
                                            Rectangle { x: 1.5; y: 5; width: 7; height: 1.5; radius: 0.75; color: "#FFFFFF" }
                                            Rectangle { x: 4.4; y: 6.5; width: 1.2; height: 3.5; color: "#FFFFFF" }
                                        }
                                    }

                                    Text {
                                        text: root.peekIsPinned ? "Unstick" : "Stick"
                                        font.family: root.uiFont
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        color: "#FFFFFF"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: stickMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(mouse) {
                                        mouse.accepted = true
                                        root.triggerPin(root.peekKey)
                                    }
                                }
                            }

                            // Cut pill button (soft red)
                            Rectangle {
                                height: 30
                                width: cutRow.implicitWidth + 22
                                radius: 15
                                color: cutMouse.containsMouse ? "#2A1618" : "#1A1A24"
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.14)

                                Row {
                                    id: cutRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    // Monochrome geometric trash icon (zero emoji)
                                    Item {
                                        width: 11
                                        height: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        Rectangle { x: 3.5; y: 0.5; width: 4; height: 1.3; radius: 0.5; color: root.accentRed }
                                        Rectangle { x: 1; y: 2.2; width: 9; height: 1.3; radius: 0.5; color: root.accentRed }
                                        Rectangle {
                                            x: 2; y: 4; width: 7; height: 7.5; radius: 1.2
                                            color: "transparent"
                                            border.width: 1.2
                                            border.color: root.accentRed
                                        }
                                        Rectangle { x: 4.2; y: 5.8; width: 1; height: 4; color: root.accentRed }
                                        Rectangle { x: 6.0; y: 5.8; width: 1; height: 4; color: root.accentRed }
                                    }

                                    Text {
                                        text: "Cut"
                                        font.family: root.uiFont
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        color: root.accentRed
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: cutMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(mouse) {
                                        mouse.accepted = true
                                        root.triggerDelete(root.peekKey)
                                    }
                                }
                            }

                            // Plain pill button (text items only: paste as plain text)
                            Rectangle {
                                visible: !root.peekIsImage
                                height: 30
                                width: plainTxt.implicitWidth + 24
                                radius: 15
                                color: plainMouse.containsMouse ? "#24243A" : "#1A1A24"
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.14)

                                Text {
                                    id: plainTxt
                                    anchors.centerIn: parent
                                    text: "Plain"
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: Qt.rgba(1, 1, 1, 0.90)
                                }

                                MouseArea {
                                    id: plainMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(mouse) {
                                        mouse.accepted = true
                                        root.triggerPaste(root.peekKey, true)
                                    }
                                }
                            }
                        }

                        // Footer mini keycaps
                        Row {
                            spacing: 6
                            opacity: 0.55

                            Repeater {
                                model: [
                                    { k: "Enter", lbl: "paste" },
                                    { k: "P", lbl: "stick" },
                                    { k: "Del", lbl: "cut" }
                                ]
                                delegate: Row {
                                    required property var modelData
                                    required property int index
                                    spacing: 5
                                    Text {
                                        visible: index > 0
                                        text: "·"
                                        font.family: root.uiFont
                                        font.pixelSize: 11
                                        color: "#FFFFFF"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Rectangle {
                                        height: 18
                                        width: fkTxt.implicitWidth + 10
                                        radius: 4
                                        color: "transparent"
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.45)
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text {
                                            id: fkTxt
                                            anchors.centerIn: parent
                                            text: modelData.k
                                            font.family: root.uiFont
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                            color: "#FFFFFF"
                                        }
                                    }
                                    Text {
                                        text: modelData.lbl
                                        font.family: root.uiFont
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        color: "#FFFFFF"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Independent Opaque Floating Window for Full Clipboard Content (reused on repeated clicks, z: 200 above web & peek card)
            Item {
                id: viewerCard
                z: 200
                visible: root.viewerOpen && root.isOpen && !root.closing

                property real dragOffX: 0
                property real dragOffY: 0

                readonly property real maxW: Math.min(Math.round(win.width * 0.72), 820)
                readonly property real maxH: Math.min(Math.round(win.height * 0.72), 620)
                readonly property real bodyMaxH: maxH - 76

                readonly property real fitImgW: {
                    if (!root.viewerIsImage) return 0
                    if (root.viewerImgW > 0 && root.viewerImgH > 0) {
                        var sc = Math.min((maxW - 32) / root.viewerImgW, bodyMaxH / root.viewerImgH, 1.0)
                        return Math.max(240, Math.round(root.viewerImgW * sc))
                    }
                    return Math.min(maxW - 32, 680)
                }
                readonly property real fitImgH: {
                    if (!root.viewerIsImage) return 0
                    if (root.viewerImgW > 0 && root.viewerImgH > 0) {
                        var sc = Math.min((maxW - 32) / root.viewerImgW, bodyMaxH / root.viewerImgH, 1.0)
                        return Math.max(180, Math.round(root.viewerImgH * sc))
                    }
                    return Math.min(bodyMaxH, 460)
                }

                width: root.viewerIsImage ? Math.max(360, fitImgW + 32) : Math.min(maxW, 640)
                height: root.viewerIsImage
                    ? Math.min(maxH, fitImgH + 76)
                    : Math.min(maxH, Math.max(200, viewerFullText.implicitHeight + 88))

                x: Math.max(16, Math.min(win.width - width - 16, Math.round((win.width - width) * 0.5) + dragOffX))
                y: Math.max(16, Math.min(win.height - height - 16, Math.round((win.height - height) * 0.5) + dragOffY))

                // 3-layer cheap shadow
                Rectangle { anchors.fill: parent; anchors.margins: -8; y: 10; radius: 26; color: Qt.rgba(0, 0, 0, 0.22) }
                Rectangle { anchors.fill: parent; anchors.margins: -4; y: 6; radius: 22; color: Qt.rgba(0, 0, 0, 0.30) }
                Rectangle { anchors.fill: parent; anchors.margins: -1; y: 2; radius: 19; color: Qt.rgba(0, 0, 0, 0.40) }

                Rectangle {
                    anchors.fill: parent
                    radius: 18
                    color: "#11111A"
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.18)

                    // Absorb background clicks inside floating window
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.AllButtons
                        onClicked: function(mouse) { mouse.accepted = true }
                    }

                    // Draggable header bar with clear × close button
                    Item {
                        id: viewerHeader
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 46

                        MouseArea {
                            anchors.fill: parent
                            property real startX: 0
                            property real startY: 0
                            cursorShape: Qt.SizeAllCursor
                            onPressed: function(mouse) {
                                startX = mouse.x
                                startY = mouse.y
                            }
                            onPositionChanged: function(mouse) {
                                if (pressed) {
                                    viewerCard.dragOffX += (mouse.x - startX)
                                    viewerCard.dragOffY += (mouse.y - startY)
                                }
                            }
                        }

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: 16
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Rectangle {
                                width: 10
                                height: 10
                                radius: 5
                                color: root.viewerRankBg
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: root.viewerIsPinned ? "★" : ("#" + root.viewerRank)
                                font.family: root.uiFont
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                font.features: ({ "tnum": 1 })
                                color: "#FFFFFF"
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: root.viewerIsImage
                                    ? (root.viewerImgW > 0 ? ("Image · " + root.viewerImgW + "×" + root.viewerImgH) : "Image")
                                    : ("Text · " + root.viewerChars + " chars")
                                font.family: root.uiFont
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: Qt.rgba(1, 1, 1, 0.62)
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "· " + root.viewerAgeText
                                font.family: root.uiFont
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                font.features: ({ "tnum": 1 })
                                color: Qt.rgba(1, 1, 1, 0.48)
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle {
                            z: 2
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 28
                            height: 28
                            radius: 14
                            color: closeBtnMouse.containsMouse ? "#24243A" : "#1A1A24"
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.16)

                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                font.family: root.uiFont
                                font.pixelSize: 16
                                font.weight: Font.Bold
                                color: "#FFFFFF"
                            }

                            MouseArea {
                                id: closeBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(mouse) {
                                    mouse.accepted = true
                                    root.closeViewer()
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.top: viewerHeader.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 1
                        color: Qt.rgba(1, 1, 1, 0.10)
                    }

                    // Full Image View (proportional, uncropped, solid #0A0A10 backing)
                    Rectangle {
                        visible: root.viewerIsImage
                        anchors.top: viewerHeader.bottom
                        anchors.topMargin: 14
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 16
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        radius: 12
                        color: "#0A0A10"
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: root.viewerImageUrl
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: true
                            smooth: true
                            mipmap: true
                            sourceSize: Qt.size(1920, 1080)
                            visible: status === Image.Ready
                        }
                    }

                    // Full Text View (complete text, wrapped & scrollable)
                    Item {
                        visible: !root.viewerIsImage
                        anchors.top: viewerHeader.bottom
                        anchors.topMargin: 14
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 16
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.right: parent.right
                        anchors.rightMargin: 16

                        Flickable {
                            id: viewerFlick
                            anchors.fill: parent
                            anchors.rightMargin: contentHeight > height ? 10 : 0
                            clip: true
                            contentWidth: width
                            contentHeight: viewerFullText.implicitHeight
                            boundsBehavior: Flickable.StopAtBounds
                            flickableDirection: Flickable.VerticalFlick

                            Text {
                                id: viewerFullText
                                width: viewerFlick.width
                                text: root.viewerText
                                wrapMode: Text.Wrap
                                font.family: root.uiFont
                                font.pixelSize: 14
                                font.weight: Font.Normal
                                lineHeight: 1.5
                                color: Qt.rgba(1, 1, 1, 0.94)
                            }
                        }

                        // Thin static scroll indicator when text overflows
                        Rectangle {
                            visible: viewerFlick.contentHeight > viewerFlick.height
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 4
                            radius: 2
                            color: Qt.rgba(1, 1, 1, 0.08)

                            Rectangle {
                                width: parent.width
                                radius: 2
                                color: Qt.rgba(1, 1, 1, 0.35)
                                height: Math.max(24, parent.height * (viewerFlick.height / Math.max(1, viewerFlick.contentHeight)))
                                y: (parent.height - height) * (viewerFlick.contentY / Math.max(1, viewerFlick.contentHeight - viewerFlick.height))
                            }
                        }
                    }
                }
            }

            // Frameless search readout (shadowed Inter 18px, blinking caret ONLY while typing)
            Column {
                z: 110
                visible: root.isOpen && (root.searchMode || root.query !== "") && !root.confirmClear
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 50
                spacing: 4

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 2
                    Text {
                        id: searchReadout
                        text: root.query
                        font.family: root.uiFont
                        font.pixelSize: 18
                        font.weight: Font.Medium
                        color: Qt.rgba(1, 1, 1, 0.96)
                        style: Text.Raised
                        styleColor: Qt.rgba(0, 0, 0, 0.6)
                    }
                    Rectangle {
                        id: searchCaret
                        property bool caretOn: true
                        width: 1.5
                        height: 20
                        color: Qt.rgba(1, 1, 1, 0.92)
                        opacity: caretOn ? 1.0 : 0.0
                        anchors.verticalCenter: parent.verticalCenter
                        Timer {
                            interval: 500
                            repeat: true
                            running: root.isOpen && (root.searchMode || root.query !== "") && !root.confirmClear
                            onTriggered: searchCaret.caretOn = !searchCaret.caretOn
                            onRunningChanged: if (running) searchCaret.caretOn = true
                        }
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(96, searchReadout.implicitWidth + 24)
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.45)
                }
            }

            // Ctrl+Delete inline confirmation
            Text {
                z: 110
                visible: root.isOpen && root.confirmClear
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 52
                text: "Cut all loose threads?  Enter confirm · Esc cancel"
                font.family: root.uiFont
                font.pixelSize: 14
                font.weight: Font.Medium
                color: root.accentRed
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.6)
            }

            // Keycap bottom hint (no container, shadowed over any background)
            Row {
                z: 110
                visible: root.isOpen && !root.confirmClear
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18
                spacing: 8

                Repeater {
                    model: [
                        { k: "X", lbl: "select" },
                        { k: "Enter", lbl: "paste" },
                        { k: "P", lbl: "stick" },
                        { k: "Del", lbl: "cut" },
                        { k: "Esc", lbl: "close" }
                    ]
                    delegate: Row {
                        required property var modelData
                        required property int index
                        spacing: 6

                        Text {
                            visible: index > 0
                            text: "·"
                            font.family: root.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: Qt.rgba(1, 1, 1, 0.55)
                            style: Text.Raised
                            styleColor: Qt.rgba(0, 0, 0, 0.6)
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: capTxt.implicitHeight + 4
                            width: capTxt.implicitWidth + 12
                            radius: 5
                            color: "transparent"
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.40)
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                id: capTxt
                                anchors.centerIn: parent
                                text: modelData.k
                                font.family: root.uiFont
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: Qt.rgba(1, 1, 1, 0.88)
                                style: Text.Raised
                                styleColor: Qt.rgba(0, 0, 0, 0.6)
                            }
                        }

                        Text {
                            text: modelData.lbl
                            font.family: root.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: Qt.rgba(1, 1, 1, 0.70)
                            style: Text.Raised
                            styleColor: Qt.rgba(0, 0, 0, 0.6)
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }

            // Feedback toast ("Stuck", "Unstuck", "Cut", "Max 8 stuck", "Copied")
            Rectangle {
                z: 220
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 84
                height: 30
                width: toastLbl.implicitWidth + 26
                radius: 15
                color: "#11111A"
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.16)
                visible: root.toastText !== ""
                Text {
                    id: toastLbl
                    anchors.centerIn: parent
                    text: root.toastText
                    font.family: root.uiFont
                    font.pixelSize: 12
                    color: Qt.rgba(1, 1, 1, 0.92)
                }
            }
        }
    }
}
