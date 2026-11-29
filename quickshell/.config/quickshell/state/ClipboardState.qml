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
            "privkey_re = re.compile(r'-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----')\n" +
            "jwt_re = re.compile(r'^eyJ[A-Za-z0-9_-]{10,}\\.eyJ[A-Za-z0-9_-]{10,}\\.[A-Za-z0-9_-]{10,}$')\n" +
            "apikey_re = re.compile(r'(?:sk-(?:ant-|proj-)?[A-Za-z0-9_-]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AIza[0-9A-Za-z_-]{30,}|AKIA[0-9A-Z]{16}|xox[baprs]-[0-9A-Za-z-]{10,}|glpat-[0-9A-Za-z_-]{20,}|hf_[A-Za-z0-9]{20,}|npm_[A-Za-z0-9]{20,}|[pr]k_(?:live|test)_[A-Za-z0-9]{16,}|Bearer\\s+[A-Za-z0-9._-]{20,})')\n" +
            "env_key_re = re.compile(r'^[A-Za-z0-9_]*(?:API_?KEY|SECRET|TOKEN|ACCESS_KEY)\\s*[:=]\\s*\\S{8,}', re.I)\n" +
            "env_pass_re = re.compile(r'^[A-Za-z0-9_]*(?:PASS(?:WORD|WD)?|PWD)\\s*[:=]\\s*\\S{4,}', re.I)\n" +
            "email_exact_re = re.compile(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$')\n" +
            "email_any_re = re.compile(r'(?<![\\w/])([A-Za-z0-9._%+-]+)@([A-Za-z0-9.-]+\\.[A-Za-z]{2,})(?!:)')\n" +
            "def classify(text):\n" +
            "    s = text.strip()\n" +
            "    if not s:\n" +
            "        return False, '', text\n" +
            "    if privkey_re.search(s):\n" +
            "        return True, 'Private Key', '••••••••••••••••••••••••'\n" +
            "    if jwt_re.match(s):\n" +
            "        return True, 'JWT', 'eyJ••••••••••••••••••••'\n" +
            "    if apikey_re.search(s) or env_key_re.match(s):\n" +
            "        tail = s[-4:] if len(s) >= 12 and ' ' not in s else ''\n" +
            "        return True, 'API Key', ('••••••••••••••••' + tail) if tail else '••••••••••••••••••••'\n" +
            "    if env_pass_re.match(s):\n" +
            "        return True, 'Password', '••••••••••••••••'\n" +
            "    if email_exact_re.match(s):\n" +
            "        local, dom = s.split('@', 1)\n" +
            "        masked = (local[0] if local else '') + '•••••@' + dom\n" +
            "        return True, 'Email', masked\n" +
            "    if len(s) <= 120 and email_any_re.search(s) and '://' not in s:\n" +
            "        masked = email_any_re.sub(lambda m: m.group(1)[:1] + '•••••@' + m.group(2), s)\n" +
            "        return True, 'Email', masked\n" +
            "    if 10 <= len(s) <= 64 and not any(c.isspace() for c in s):\n" +
            "        if not s.startswith(('http://', 'https://', '/', '~', './', '--')) and '/' not in s and '::' not in s:\n" +
            "            has_lo = any('a' <= c <= 'z' for c in s)\n" +
            "            has_up = any('A' <= c <= 'Z' for c in s)\n" +
            "            has_di = any('0' <= c <= '9' for c in s)\n" +
            "            has_sy = any(not c.isalnum() for c in s)\n" +
            "            classes = sum([has_lo, has_up, has_di, has_sy])\n" +
            "            if classes >= 3 and (has_di or has_sy):\n" +
            "                return True, 'Password', '••••••••••••••••'\n" +
            "    return False, '', text\n" +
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
            "        sensitive, stype, masked = False, '', preview\n" +
            "    else:\n" +
            "        sensitive, stype, masked = classify(preview)\n" +
            "    items.append({'id': cid, 'preview': preview, 'maskedPreview': masked, 'sensitive': sensitive, 'sensitiveType': stype, 'rawLine': line, 'isImage': is_img, 'imagePath': img_path})\n" +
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
