import QtQuick

// off means off, the module is not even created
Repeater {
    property bool isOn: true

    model: isOn ? 1 : 0
}
