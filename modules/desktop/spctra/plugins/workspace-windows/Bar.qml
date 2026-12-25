pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Spectra

// This monitor's active workspace number, then every window on that
// workspace grouped by x position: each a glyph with a short label
// underneath, the workspace's last active window highlighted.
Item {
    id: root

    property var plugin
    readonly property var look: Spectra.look
    readonly property var theme: Spectra.theme
    readonly property string monitor: plugin?.monitor ?? ""
    readonly property int workspace: Spectra.activeWorkspace(monitor)
    readonly property var wins: Spectra.windowsOn(workspace)

    property var geometry: ({})
    property var lastWindow: ({})
    property bool refreshing: false
    property bool again: false
    property string lastError: ""

    property bool ready: false
    property bool snapNext: false
    property bool highlightShown: false
    property real highlightY: 0
    property real highlightH: 0
    property real targetY: 0
    property real targetH: 0
    property bool hovered: false
    property real originY: 0

    onHoveredChanged: {
        if (root.hovered)
            root.originY = root.mapToItem(null, 0, 0).y;
    }

    readonly property bool barAtRight: {
        let p = root.parent;
        while (p) {
            if (p.atRight !== undefined)
                return p.atRight;
            p = p.parent;
        }
        return false;
    }

    TextMetrics {
        id: numberMetrics
        text: "0"
        font.family: root.look.fontFamily
        font.pixelSize: root.look.type.headline.size
        font.weight: Font.Bold
    }

    TextMetrics {
        id: captionMetrics
        text: "Ag"
        font.family: root.look.fontFamily
        font.pixelSize: root.look.type.caption.size
    }

    readonly property real groupPad: look.space.xs
    readonly property real tilePad: look.space.xs
    readonly property real groupGap: look.space.xs
    readonly property real captionHeight: Math.ceil(captionMetrics.height)
    readonly property real numberGroupHeight: Math.ceil(numberMetrics.height) + 2 * groupPad
    readonly property real tileHeight: look.barIconSize + captionHeight + 2 * tilePad

    readonly property var items: {
        const geo = root.geometry;
        const last = root.lastWindow;
        const list = root.wins.slice();
        list.sort((a, b) => {
            const ca = geo[root.normAddress(a.id)];
            const cb = geo[root.normAddress(b.id)];
            const ax = ca ? Number(ca.x) : Number.MAX_SAFE_INTEGER;
            const bx = cb ? Number(cb.x) : Number.MAX_SAFE_INTEGER;
            if (ax !== bx)
                return ax - bx;
            const ay = ca ? Number(ca.y) : 0;
            const by = cb ? Number(cb.y) : 0;
            return ay - by;
        });
        const activeId = last[String(root.workspace)] ?? "";
        const sharing = Spectra.sharing.on;
        const built = list.map(w => {
            const geoEntry = geo[root.normAddress(w.id)] ?? ({});
            const cls = String(w.class ?? "");
            const rule = root.ruleFor(cls);
            const title = sharing ? "" : String(geoEntry.t ?? "").trim();
            const full = title !== "" ? title : (cls !== "" ? cls : "?");
            let short = String(rule?.short ?? "").trim();
            if (short === "")
                short = full;
            return {
                id: w.id,
                icon: String(rule?.icon ?? "").trim() !== "" ? String(rule.icon).trim() : (w.icon || "terminal"),
                short: short.slice(0, 5),
                full: full,
                focused: w.focused === true,
                active: false
            };
        });
        let activeKey = activeId;
        if (activeKey === "" || !built.some(it => root.normAddress(it.id) === activeKey)) {
            const focused = built.find(it => it.focused);
            activeKey = focused ? root.normAddress(focused.id) : "";
        }
        for (const it of built) {
            it.active = activeKey !== "" && root.normAddress(it.id) === activeKey;
        }
        return built;
    }

    readonly property var groups: {
        const out = [];
        for (const it of root.items) {
            const geoEntry = root.geometry[root.normAddress(it.id)];
            const hasX = geoEntry !== undefined && !isNaN(Number(geoEntry.x));
            const key = hasX ? "x:" + Number(geoEntry.x) : "i:" + it.id;
            const last = out.length > 0 ? out[out.length - 1] : null;
            if (last && last.key === key)
                last.items.push(it);
            else
                out.push({
                    key: key,
                    items: [it]
                });
        }
        return out;
    }

    readonly property var activeGeom: root.computeActiveGeom()
    readonly property var nameRows: root.computeNameRows()

    readonly property int refreshInterval: Math.max(250, Number(plugin?.settings?.refresh_ms ?? 1000))

    implicitWidth: look.barPillWidth
    implicitHeight: Math.max(look.barPillWidth, baseContent.implicitHeight + 2 * look.space.xs)

    function normAddress(addr: var): string {
        return String(addr ?? "").toLowerCase().replace(/^0x/, "");
    }

    function ruleFor(cls: string): var {
        const rules = root.plugin?.settings?.rules ?? [];
        for (const r of rules) {
            if (!r || !r.match)
                continue;
            try {
                if (new RegExp(String(r.match), "i").test(cls))
                    return r;
            } catch (e) {
                // Ignore an invalid rule pattern.
            }
        }
        return null;
    }

    function groupHeight(group: var): real {
        return group.items.length * root.tileHeight + 2 * root.groupPad;
    }

    function computeActiveGeom(): var {
        let y = root.look.space.xs + root.numberGroupHeight + root.groupGap;
        for (const g of root.groups) {
            const idx = g.items.findIndex(it => it.active);
            if (idx >= 0) {
                return {
                    y: y + idx * root.tileHeight,
                    height: root.tileHeight + 2 * root.groupPad
                };
            }
            y += root.groupHeight(g) + root.groupGap;
        }
        return null;
    }

    function computeNameRows(): var {
        const rows = [];
        let y = root.look.space.xs + root.numberGroupHeight + root.groupGap;
        for (const g of root.groups) {
            let gy = y + root.groupPad;
            for (const it of g.items) {
                rows.push({
                    text: it.full,
                    centerY: gy + root.tilePad + root.look.barIconSize / 2,
                    active: it.active
                });
                gy += root.tileHeight;
            }
            y += root.groupHeight(g) + root.groupGap;
        }
        return rows;
    }

    function setHighlight(g: var, animate: bool): void {
        if (!g) {
            root.highlightShown = false;
            return;
        }
        const snap = !root.highlightShown || !animate;
        root.highlightShown = true;
        if (!snap && root.targetY === g.y && root.targetH === g.height)
            return;
        root.targetY = g.y;
        root.targetH = g.height;
        if (snap) {
            moveAnim.stop();
            resizeAnim.stop();
            root.highlightY = g.y;
            root.highlightH = g.height;
            return;
        }
        moveAnim.stop();
        moveAnim.to = g.y;
        moveAnim.start();
        resizeAnim.stop();
        resizeAnim.to = g.height;
        resizeAnim.start();
    }

    function noteError(text: string): void {
        if (text !== root.lastError) {
            root.lastError = text;
            root.plugin?.log(text);
        }
    }

    function refresh(): void {
        if (!root.plugin)
            return;
        if (root.refreshing) {
            root.again = true;
            return;
        }
        root.refreshing = true;
        root.again = false;
        const self = root;
        let pending = 2;
        const finished = () => {
            pending -= 1;
            if (pending > 0)
                return;
            self.refreshing = false;
            if (self.again)
                self.refresh();
        };
        const outputOf = (lines) => Array.isArray(lines) ? lines.join("\n") : String(lines ?? "");
        self.plugin.run("hyprctl clients -j | jq -c 'map({a: .address, x: .at[0], y: .at[1], t: .title})'", (code, lines, error) => {
            const out = outputOf(lines);
            if (code === 0 && out !== "") {
                try {
                    const map = ({});
                    for (const c of JSON.parse(out)) {
                        map[self.normAddress(c.a)] = c;
                    }
                    self.geometry = map;
                    self.lastError = "";
                } catch (e) {
                    self.noteError("clients: " + e);
                }
            } else {
                self.noteError("clients: " + (error || "exit " + code));
            }
            finished();
        });
        self.plugin.run("hyprctl workspaces -j | jq -c 'map({id: .id, last: .lastwindow})'", (code, lines, error) => {
            const out = outputOf(lines);
            if (code === 0 && out !== "") {
                try {
                    const map = ({});
                    for (const w of JSON.parse(out)) {
                        map[String(w.id)] = self.normAddress(w.last);
                    }
                    self.lastWindow = map;
                    self.lastError = "";
                } catch (e) {
                    self.noteError("workspaces: " + e);
                }
            } else {
                self.noteError("workspaces: " + (error || "exit " + code));
            }
            finished();
        });
    }

    onActiveGeomChanged: {
        if (!root.ready)
            return;
        const animate = !root.snapNext;
        root.snapNext = false;
        root.setHighlight(root.activeGeom, animate);
    }

    onWorkspaceChanged: {
        root.snapNext = true;
        root.refresh();
    }

    Component.onCompleted: {
        root.ready = true;
        root.snapNext = false;
        root.setHighlight(root.activeGeom, false);
        root.refresh();
    }

    Connections {
        target: Spectra
        function onWindowsChanged(): void {
            root.refresh();
        }
        function onWorkspacesChanged(): void {
            root.refresh();
        }
    }

    Timer {
        interval: root.refreshInterval
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    HoverHandler {
        id: entryHover
        onHoveredChanged: root.hovered = hovered
    }

    PanelWindow {
        id: namesWindow

        readonly property bool live: root.hovered && root.nameRows.length > 0
        readonly property real fullWidth: Math.max(120, namesItem.childrenRect.x + namesItem.childrenRect.width + root.look.space.md)
        readonly property real growRoom: Math.ceil(fullWidth * 0.21)
        readonly property real bodyWidth: Math.max(0, Math.min(width, fullWidth * progress))
        property real progress: 0

        function animate(): void {
            grow.stop();
            shrink.stop();
            if (live)
                grow.start();
            else
                shrink.start();
        }

        onLiveChanged: animate()
        Component.onCompleted: if (live)
            progress = 1

        visible: live || progress > 0
        screen: Quickshell.screens.find(s => s.name === root.monitor) ?? null
        anchors {
            top: true
            left: !root.barAtRight
            right: root.barAtRight
        }
        margins.top: root.originY - root.look.radiusNormal
        implicitWidth: fullWidth + growRoom
        implicitHeight: root.height + 2 * root.look.radiusNormal
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "spectra-workspace-windows-names"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"
        mask: Region {}

        NumberAnimation {
            id: grow
            target: namesWindow
            property: "progress"
            to: 1
            duration: root.look.reducedMotion ? 200 : 500
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.38, 1.21, 0.22, 1, 1, 1]
        }

        NumberAnimation {
            id: shrink
            target: namesWindow
            property: "progress"
            to: 0
            duration: 200
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
        }

        Item {
            id: namesClip
            x: root.barAtRight ? namesWindow.width - namesWindow.bodyWidth : 0
            y: 0
            width: namesWindow.bodyWidth
            height: namesWindow.height
            clip: true

            HoverSurface {
                anchors.fill: parent
                atRight: root.barAtRight
                bodyY: root.look.radiusNormal
                bodyHeight: root.height
            }

            Item {
                id: namesItem
                x: root.barAtRight ? 0 : namesWindow.bodyWidth - namesWindow.fullWidth
                y: 0
                width: namesWindow.fullWidth
                height: namesWindow.height

                Repeater {
                    model: root.nameRows

                    Text {
                        required property var modelData

                        x: root.look.space.md
                        y: root.look.radiusNormal + modelData.centerY - height / 2
                        width: implicitWidth
                        height: implicitHeight
                        text: modelData.text
                        color: modelData.active ? root.theme.primary : root.theme.onSurface
                        font.family: root.look.fontFamily
                        font.pixelSize: root.look.type.body.size
                        font.weight: modelData.active ? root.look.type.bodyStrong.weight : root.look.type.body.weight
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.look.radiusFull
        color: root.look.surfaceColor("high")
    }

    WorkspaceContent {
        id: baseContent
        x: 0
        y: root.look.space.xs
        width: root.width
        groups: root.groups
        workspace: root.workspace
        inverted: false
        groupWidth: root.look.barWsSlot
        groupPad: root.groupPad
        tilePad: root.tilePad
        tileHeight: root.tileHeight
        numberGroupHeight: root.numberGroupHeight
        captionHeight: root.captionHeight
        groupGap: root.groupGap
    }

    Rectangle {
        id: highlight
        visible: root.highlightShown
        x: (root.width - width) / 2
        y: root.highlightY
        width: root.look.barWsSlot
        height: root.highlightH
        radius: root.look.radiusFull
        color: root.theme.primary
        clip: true

        NumberAnimation {
            id: moveAnim
            target: highlight
            property: "y"
            duration: root.look.reducedMotion ? 200 : 500
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.38, 1.21, 0.22, 1, 1, 1]
        }

        NumberAnimation {
            id: resizeAnim
            target: highlight
            property: "height"
            duration: root.look.reducedMotion ? 200 : 500
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.38, 1.21, 0.22, 1, 1, 1]
        }

        WorkspaceContent {
            x: -highlight.x
            y: root.look.space.xs - highlight.y
            width: root.width
            groups: root.groups
            workspace: root.workspace
            inverted: true
            groupWidth: root.look.barWsSlot
            groupPad: root.groupPad
            tilePad: root.tilePad
            tileHeight: root.tileHeight
            numberGroupHeight: root.numberGroupHeight
            captionHeight: root.captionHeight
            groupGap: root.groupGap
        }
    }
}
