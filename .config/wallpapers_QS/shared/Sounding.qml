import Quickshell
import Quickshell.Services.Pipewire
import QtQuick

// on — чи справді щось звучить: є жива лінія «програма → динаміки». Бачить і плеєри без MPRIS (гра, mpv, браузер).
// Короткі клацання інтерфейсу не рахуються, а між піснями хвиля не зникає.
Scope {
    id: q
    property bool on: false
    readonly property var groups: Pipewire.linkGroups.values || []
    PwObjectTracker { objects: q.groups }
    readonly property bool raw: groups.some(l => l.state === PwLinkState.Active && l.target && l.target.isSink && !l.target.isStream && l.source && l.source.isStream) === true
    onRawChanged: tm.restart()
    Timer { id: tm; interval: q.raw ? 450 : 2500; onTriggered: q.on = q.raw }
}
