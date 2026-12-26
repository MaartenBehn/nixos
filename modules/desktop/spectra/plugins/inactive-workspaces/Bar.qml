pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Spectra

// Workspaces not shown on any monitor, with their windows in x-order
// stacks and each workspace's last active window in grey.
Item {
    id: root

    property var plugin
    readonly property var look: Spectra.look
    readonly property var theme: Spectra.theme
    readonly property string monitor: plugin?.monitor ?? ""

    property var geometry: ({})
    property var lastWindow: ({})
    property bool refreshing: false
    property bool again: false
    property string lastError: ""

    property bool hovered: false
    property real originY: 0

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

    readonly property real groupPad: root.look.space.xs
    readonly property real tilePad: root.look.space.xs
    readonly property real groupGap: root.look.space.xs
    readonly property real sectionGap: root.look.space.sm
    readonly property real captionHeight: Math.ceil(captionMetrics.height)
    readonly property real numberGroupHeight: Math.ceil(numberMetrics.height) + 2 * root.groupPad
    readonly property real tileHeight: root.look.barIconSize + root.captionHeight + 2 * root.tilePad

    readonly property int refreshInterval: Math.max(250, Number(plugin?.settings?.refresh_ms ?? 1000))

    readonly property var sections: root.buildSections()
    readonly property var nameRows: root.computeNameRows()
    readonly property bool empty: root.sections.length === 0

    implicitWidth: root.look.barPillWidth
    implicitHeight: root.empty ? 0 : Math.max(root.look.barPillWidth, content.implicitHeight + 2 * root.look.space.xs)

    readonly property bool barAtRight: {
        let p = root.parent;
        while (p) {
            if (p.atRight !== undefined)
                return p.atRight;
            p = p.parent;
        }
        return false;
    }

    function normAddress(addr: var): string {
        return String(addr ?? "").toLowerCase().replace(/^0x/, "");
    }

    function lua(s: var): string {
        return String(s ?? "").replace(/\\/g, "\\\\").replace(/"/g, "\\\"");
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

    function sectionHeight(groups: var): real {
        let h = root.numberGroupHeight;
        for (const g of groups)
            h += root.groupGap + root.groupHeight(g);
        return h;
    }

    function buildSections(): var {
        const workspaces = (Spectra.workspaces ?? []).filter(w => {
            const id = Number(w?.id ?? 0);
            return id > 0 && w?.special !== true && w?.active !== true;
        });
        const seen = new Set();
        workspaces.sort((a, b) => Number(a.id) - Number(b.id));
        const sharing = Spectra.sharing.on;
        const out = [];
        let top = root.look.space.xs;
        for (const w of workspaces) {
            const id = Number(w.id);
            if (seen.has(id))
                continue;
            seen.add(id);
            const list = (Spectra.windows ?? []).filter(win => Number(win?.workspace) === id).slice();
            list.sort((a, b) => {
                const ca = root.geometry[root.normAddress(a?.id)];
                const cb = root.geometry[root.normAddress(b?.id)];
                const ax = ca ? Number(ca.x) : Number.MAX_SAFE_INTEGER;
                const bx = cb ? Number(cb.x) : Number.MAX_SAFE_INTEGER;
                if (ax !== bx)
                    return ax - bx;
                const ay = ca ? Number(ca.y) : 0;
                const by = cb ? Number(cb.y) : 0;
                return ay - by;
            });
            const built = list.map(win => {
                const geoEntry = root.geometry[root.normAddress(win.id)] ?? ({});
                const cls = String(win.class ?? "");
                const rule = root.ruleFor(cls);
                const title = sharing ? "" : String(geoEntry.t ?? "").trim();
                const full = title !== "" ? title : (cls !== "" ? cls : "?");
                let short = String(rule?.short ?? "").trim();
                if (short === "")
                    short = full;
                return {
                    id: win.id,
                    icon: String(rule?.icon ?? "").trim() !== "" ? String(rule.icon).trim() : (win.icon || "terminal"),
                    short: short.slice(0, 5),
                    full: full,
                    focused: win.focused === true,
                    active: false
                };
            });
            const lastId = root.lastWindow[String(id)] ?? "";
            let activeKey = lastId;
            if (activeKey === "" || !built.some(it => root.normAddress(it.id) === activeKey)) {
                const focused = built.find(it => it.focused);
                activeKey = focused ? root.normAddress(focused.id) : "";
            }
            for (const it of built)
                it.active = activeKey !== "" && root.normAddress(it.id) === activeKey;

            const groups = [];
            for (const it of built) {
                const geoEntry = root.geometry[root.normAddress(it.id)];
                const hasX = geoEntry !== undefined && !isNaN(Number(geoEntry.x));
                const key = hasX ? "x:" + Number(geoEntry.x) : "i:" + it.id;
                const last = groups.length > 0 ? groups[groups.length - 1] : null;
                if (last && last.key === key)
                    last.items.push(it);
                else
                    groups.push({ key: key, items: [it] });
            }
            const height = root.sectionHeight(groups);
            out.push({
                id: id,
                name: String(w.name ?? id),
                monitor: String(w.monitor ?? ""),
                label: String(id),
                groups: groups,
                top: top,
                height: height
            });
            top += height + root.sectionGap;
        }
        return out;
    }

    function computeNameRows(): var {
        const rows = [];
        for (const sec of root.sections) {
            let groupTop = sec.top + root.numberGroupHeight + root.groupGap;
            for (const g of sec.groups) {
                let tileY = groupTop + root.groupPad;
                for (const it of g.items) {
                    rows.push({
                        text: it.full,
                        centerY: tileY + root.tilePad + root.look.barIconSize / 2,
                        active: it.active
                    });
                    tileY += root.tileHeight;
                }
                groupTop += root.groupHeight(g) + root.groupGap;
            }
        }
        return rows;
    }

    function hitAt(y: real): var {
        for (const sec of root.sections) {
            if (y < sec.top || y >= sec.top + sec.height)
                continue;
            if (y < sec.top + root.numberGroupHeight)
                return { kind: "workspace", section: sec };
            let groupTop = sec.top + root.numberGroupHeight + root.groupGap;
            for (const g of sec.groups) {
                const gh = root.groupHeight(g);
                if (y >= groupTop && y < groupTop + gh) {
                    const idx = Math.floor((y - groupTop - root.groupPad) / root.tileHeight);
                    if (idx >= 0 && idx < g.items.length)
                        return { kind: "window", section: sec, item: g.items[idx] };
                    return { kind: "workspace", section: sec };
                }
                groupTop += gh + root.groupGap;
            }
            return { kind: "workspace", section: sec };
        }
        return null;
    }

    function runAll(cmds: var, index: int, done: var): void {
        if (!root.plugin || index >= cmds.length) {
            if (done)
                done();
            return;
        }
        root.plugin.run(cmds[index], (code, lines, error) => {
            if (code !== 0)
                root.plugin?.log("dispatch " + cmds[index].join(" ") + ": " + (error || "exit " + code));
            root.runAll(cmds, index + 1, done);
        });
    }

    function activate(hit: var): void {
        if (!root.plugin || !hit)
            return;
        const section = hit.section;
        const cmds = [];
        if (section) {
            const mon = root.monitor !== "" ? ', monitor = "' + root.lua(root.monitor) + '"' : "";
            cmds.push(["hyprctl", "dispatch", 'hl.dsp.focus({ workspace = "' + root.lua(section.name) + '"' + mon + ' })']);
        }
        if (hit.kind === "window" && hit.item)
            cmds.push(["hyprctl", "dispatch", 'hl.dsp.focus({ window = "address:0x' + root.lua(root.normAddress(hit.item.id)) + '" })']);
        root.runAll(cmds, 0, null);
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
                    for (const c of JSON.parse(out))
                        map[self.normAddress(c.a)] = c;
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
                    for (const w of JSON.parse(out))
                        map[String(w.id)] = self.normAddress(w.last);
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

    Component.onCompleted: root.refresh()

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

    Rectangle {
        anchors.fill: parent
        visible: !root.empty
        radius: root.look.radiusFull
        color: root.look.surfaceColor("high")
    }

    Column {
        id: content
        visible: !root.empty
        x: 0
        y: root.look.space.xs
        width: root.width
        spacing: root.sectionGap

        Repeater {
            model: root.sections

            Section {
                required property var modelData

                width: root.width
                workspace: modelData.id
                groups: modelData.groups
                groupWidth: root.look.barWsSlot
                groupPad: root.groupPad
                tilePad: root.tilePad
                tileHeight: root.tileHeight
                numberGroupHeight: root.numberGroupHeight
                captionHeight: root.captionHeight
                groupGap: root.groupGap
                highlightColor: root.theme.onSurfaceVariant
                activeInk: root.theme.surface
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: !root.empty
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: root.hitAt(mouseY) !== null ? Qt.PointingHandCursor : Qt.ArrowCursor

        onContainsMouseChanged: {
            root.hovered = containsMouse;
            if (containsMouse)
                root.originY = root.mapToItem(null, 0, 0).y;
        }

        onClicked: root.activate(root.hitAt(mouseY))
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
        WlrLayershell.namespace: "spectra-inactive-workspaces-names"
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
                        color: root.theme.onSurface
                        font.family: root.look.fontFamily
                        font.pixelSize: root.look.type.body.size
                        font.weight: modelData.active ? root.look.type.bodyStrong.weight : root.look.type.body.weight
                    }
                }
            }
        }
    }
}
