pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root

    property int selectedIndex: -1
    property real position: 0

    readonly property var players: Mpris.players.values
    readonly property bool hasPlayer: players.length > 0

    readonly property var activePlayer: {
        const list = root.players;
        if (!list || list.length === 0)
            return null;
        if (root.selectedIndex >= 0 && root.selectedIndex < list.length)
            return list[root.selectedIndex];
        for (let i = 0; i < list.length; i++) {
            if (list[i].playbackState === MprisPlaybackState.Playing)
                return list[i];
        }
        return list[0];
    }

    readonly property bool playing: activePlayer !== null && activePlayer.playbackState === MprisPlaybackState.Playing
    readonly property string identity: activePlayer ? (activePlayer.identity || "Media") : ""
    readonly property string title: activePlayer ? (activePlayer.trackTitle || activePlayer.identity || "Unknown track") : ""
    readonly property string artist: activePlayer ? (activePlayer.trackArtist || "") : ""
    readonly property string album: activePlayer ? (activePlayer.trackAlbum || "") : ""
    readonly property string artUrl: activePlayer ? (activePlayer.trackArtUrl || "") : ""
    readonly property real length: activePlayer && activePlayer.length > 0 ? activePlayer.length : 0
    readonly property bool canSeek: activePlayer !== null && activePlayer.canSeek && length > 0
    readonly property bool canGoNext: activePlayer !== null && activePlayer.canGoNext
    readonly property bool canGoPrevious: activePlayer !== null && activePlayer.canGoPrevious
    readonly property bool canTogglePlaying: activePlayer !== null && activePlayer.canTogglePlaying

    onActivePlayerChanged: syncPosition()

    function syncPosition(): void {
        if (!activePlayer) {
            root.position = 0;
            return;
        }
        root.position = Math.max(0, activePlayer.position || 0);
    }

    function selectPlayer(idx: int): void {
        if (idx >= 0 && idx < root.players.length) {
            root.selectedIndex = idx;
            syncPosition();
        }
    }

    function cyclePlayer(): void {
        const len = root.players.length;
        if (len <= 1)
            return;
        const cur = root.players.indexOf(root.activePlayer);
        root.selectedIndex = (cur + 1) % len;
        syncPosition();
    }

    function togglePlaying(): void {
        if (activePlayer && activePlayer.canTogglePlaying)
            activePlayer.togglePlaying();
    }

    function next(): void {
        if (activePlayer && activePlayer.canGoNext)
            activePlayer.next();
    }

    function previous(): void {
        if (activePlayer && activePlayer.canGoPrevious)
            activePlayer.previous();
    }

    function seekTo(sec: real): void {
        if (!activePlayer || !root.canSeek)
            return;
        const clamped = Math.max(0, Math.min(root.length, sec));
        activePlayer.position = clamped;
        root.position = clamped;
    }

    function formatTime(sec: real): string {
        const s = Math.max(0, Math.floor(sec));
        const mins = Math.floor(s / 60);
        const rem = s % 60;
        return mins + ":" + (rem < 10 ? "0" + rem : rem);
    }

    Timer {
        interval: 1000
        running: root.hasPlayer && (root.playing || DrawerState.mediaOpen)
        repeat: true
        onTriggered: {
            if (root.activePlayer) {
                root.activePlayer.positionChanged();
                root.syncPosition();
            }
        }
    }
}
