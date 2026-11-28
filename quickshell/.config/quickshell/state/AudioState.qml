pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    signal osdRequested(string icon, real ratio, string label)

    property bool _ready: false
    property real _lastVolume: -1
    property bool _lastMuted: false

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool ready: sink !== null && sink !== undefined && sink.audio !== null && sink.audio !== undefined
    readonly property real volume: ready ? sink.audio.volume : 0
    readonly property int percent: Math.round(volume * 100)
    readonly property bool muted: ready ? sink.audio.muted : false

    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool sourceReady: source !== null && source !== undefined && source.audio !== null && source.audio !== undefined
    readonly property real sourceVolume: sourceReady ? source.audio.volume : 0
    readonly property int sourcePercent: Math.round(sourceVolume * 100)
    readonly property bool sourceMuted: sourceReady ? source.audio.muted : false

    readonly property var allNodes: {
        if (!Pipewire.nodes)
            return [];
        const vals = Pipewire.nodes.values;
        return vals ? vals : [];
    }

    readonly property var sinks: {
        const out = [];
        for (let i = 0; i < allNodes.length; i++) {
            const n = allNodes[i];
            if (!n)
                continue;
            if (n.type === PwNodeType.AudioSink)
                out.push(n);
        }
        return out;
    }

    readonly property var sources: {
        const out = [];
        for (let i = 0; i < allNodes.length; i++) {
            const n = allNodes[i];
            if (!n)
                continue;
            if (n.type === PwNodeType.AudioSource) {
                const nm = n.name || "";
                if (nm.indexOf(".monitor") !== -1)
                    continue;
                out.push(n);
            }
        }
        return out;
    }

    readonly property var streams: {
        const out = [];
        for (let i = 0; i < allNodes.length; i++) {
            const n = allNodes[i];
            if (!n)
                continue;
            if (n.type === PwNodeType.AudioOutStream)
                out.push(n);
        }
        return out;
    }

    readonly property var trackedObjects: {
        const out = [];
        if (sink) out.push(sink);
        if (source) out.push(source);
        for (let i = 0; i < sinks.length; i++) out.push(sinks[i]);
        for (let i = 0; i < sources.length; i++) out.push(sources[i]);
        for (let i = 0; i < streams.length; i++) out.push(streams[i]);
        return out;
    }

    readonly property string icon: {
        if (muted || percent === 0) return "󰝟";
        if (percent < 35) return "";
        if (percent < 70) return "";
        return "";
    }

    readonly property string sourceIcon: {
        if (!sourceReady || sourceMuted || sourcePercent === 0) return "󰍭";
        return "󰍬";
    }

    PwObjectTracker {
        objects: root.trackedObjects
    }

    onVolumeChanged: {
        if (!ready) return;
        if (_ready && Math.abs(volume - _lastVolume) > 0.005) {
            osdRequested(icon, Math.min(1.0, volume), muted ? "Muted" : (percent + "%"));
        }
        _lastVolume = volume;
        _ready = true;
    }

    onMutedChanged: {
        if (!ready) return;
        if (_ready && muted !== _lastMuted) {
            osdRequested(icon, muted ? 0 : Math.min(1.0, volume), muted ? "Muted" : (percent + "%"));
        }
        _lastMuted = muted;
        _ready = true;
    }

    function nodeLabel(node): string {
        if (!node) return "Unknown";
        const props = node.properties || {};
        if (node.isStream) {
            const app = props["application.name"] || "";
            const media = props["media.name"] || "";
            if (app && media && media !== app)
                return app + " - " + media;
            if (app) return app;
        }
        return node.nickname || node.description || node.name || "Unknown";
    }

    function setVolume(nextVolume: real): void {
        if (!ready) return;
        const clamped = Math.max(0.0, Math.min(1.5, nextVolume));
        sink.audio.volume = clamped;
    }

    function stepVolume(delta: real): void {
        setVolume(volume + delta);
    }

    function toggleMute(): void {
        if (!ready) return;
        sink.audio.muted = !sink.audio.muted;
    }

    function setSourceVolume(nextVolume: real): void {
        if (!sourceReady) return;
        const clamped = Math.max(0.0, Math.min(1.5, nextVolume));
        source.audio.volume = clamped;
    }

    function stepSourceVolume(delta: real): void {
        setSourceVolume(sourceVolume + delta);
    }

    function toggleSourceMute(): void {
        if (!sourceReady) return;
        source.audio.muted = !source.audio.muted;
    }

    function setDefaultSink(node): void {
        if (!node) return;
        Pipewire.preferredDefaultAudioSink = node;
    }

    function setDefaultSource(node): void {
        if (!node) return;
        Pipewire.preferredDefaultAudioSource = node;
    }

    function setNodeVolume(node, nextVolume: real): void {
        if (!node || !node.audio) return;
        node.audio.volume = Math.max(0.0, Math.min(1.5, nextVolume));
    }

    function toggleNodeMute(node): void {
        if (!node || !node.audio) return;
        node.audio.muted = !node.audio.muted;
    }
}
