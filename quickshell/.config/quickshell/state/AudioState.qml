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

    readonly property string icon: {
        if (muted || percent === 0) return "󰝟";
        if (percent < 35) return "";
        if (percent < 70) return "";
        return "";
    }

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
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
}
