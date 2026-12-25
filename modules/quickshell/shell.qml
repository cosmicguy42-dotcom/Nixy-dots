//@ pragma UseQApplication

import QtQuick
import Quickshell
import "./components"

ShellRoot {
    Variants {
        model: Quickshell.screens

        delegate: BarWindow {
            required property var modelData
            screen: modelData
        }
    }
}
