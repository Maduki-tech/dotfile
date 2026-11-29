pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool loading: false
    property var entries: []

    readonly property string cacheDir: "/tmp/quickshell-cliphist"

    function refresh(): void {
        if (listProc.running)
            return;
        root.loading = true;
        listProc.running = true;
    }

    function copyEntry(entryId: string): void {
        if (!entryId)
            return;
        actionProc.running = false;
        actionProc.command = ["bash", "-c", "cliphist decode \"$1\" | wl-copy", "_", entryId];
        actionProc.running = true;
    }

    function deleteEntry(rawLine: string, entryId: string): void {
        if (!rawLine)
            return;
        deleteProc.running = false;
        deleteProc.command = [
            "bash", "-c",
            "printf '%s\\n' \"$1\" | cliphist delete; rm -f /tmp/quickshell-cliphist/\"$2\".*",
            "_", rawLine, entryId
        ];
        deleteProc.running = true;
    }

    function wipe(): void {
        wipeProc.running = false;
        wipeProc.command = ["bash", "-c", "cliphist wipe && rm -rf /tmp/quickshell-cliphist"];
        wipeProc.running = true;
    }

    Process {
        id: listProc
        command: [
            "python3", "-c",
            "import json, os, re, subprocess\n" +
            "cache = '/tmp/quickshell-cliphist'\n" +
            "os.makedirs(cache, exist_ok=True)\n" +
            "res = subprocess.run(['cliphist', 'list'], capture_output=True, text=True)\n" +
            "items = []\n" +
            "img_re = re.compile(r'^\\[\\[ binary data .+ (png|jpg|jpeg|webp|bmp|gif) .*\\]\\]$', re.I)\n" +
            "for line in res.stdout.splitlines()[:100]:\n" +
            "    if '\\t' not in line:\n" +
            "        continue\n" +
            "    cid, preview = line.split('\\t', 1)\n" +
            "    m = img_re.match(preview.strip())\n" +
            "    is_img = bool(m)\n" +
            "    img_path = ''\n" +
            "    if is_img:\n" +
            "        ext = m.group(1).lower()\n" +
            "        img_path = os.path.join(cache, f'{cid}.{ext}')\n" +
            "        if not os.path.exists(img_path):\n" +
            "            dec = subprocess.run(['cliphist', 'decode', cid], capture_output=True)\n" +
            "            if dec.returncode == 0:\n" +
            "                with open(img_path, 'wb') as f:\n" +
            "                    f.write(dec.stdout)\n" +
            "            else:\n" +
            "                img_path = ''\n" +
            "    items.append({'id': cid, 'preview': preview, 'rawLine': line, 'isImage': is_img, 'imagePath': img_path})\n" +
            "print(json.dumps(items))\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                const raw = text.trim();
                if (!raw) {
                    root.entries = [];
                    return;
                }
                try {
                    root.entries = JSON.parse(raw);
                } catch (err) {
                    console.warn("ClipboardState: failed to parse cliphist list:", err);
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0)
                root.loading = false;
        }
    }

    Process {
        id: actionProc
    }

    Process {
        id: deleteProc
        onExited: (code, status) => root.refresh()
    }

    Process {
        id: wipeProc
        onExited: (code, status) => {
            root.entries = [];
            root.refresh();
        }
    }
}
