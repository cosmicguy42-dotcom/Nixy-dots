//@ pragma UseQApplication
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "./components"

ShellRoot {
    // Constant 38px top-edge strut so tiled windows always start below the resting #000000 island
    // while keeping left/right 100% pure wallpaper and 0% window reflow when popups expand.
    Variants {
        model: Quickshell.screens
        delegate: PanelWindow {
            required property var modelData
            screen: modelData
            visible: Services.islandVisible
            color: "transparent"

            WlrLayershell.namespace: "maxy-top-reserve"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors {
                top: true
                left: true
                right: true
            }
            exclusionMode: Services.islandVisible ? ExclusionMode.Normal : ExclusionMode.Ignore
            exclusiveZone: Services.islandVisible ? 38 : 0
            implicitHeight: 38
            mask: Region {}
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: DynamicIsland {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: OsdOverlay {
            required property var modelData
            screen: modelData
        }
    }

    SpotlightOverlay {}

    IpcHandler {
        target: "island"
        function toggle(): string { return Services.toggleIslandMode("hub"); }
        function toggleMode(mode: string): string { return Services.toggleIslandMode(mode); }
        function open(mode: string): string { return Services.openIsland(mode); }
        function close(): string { return Services.closeIsland(); }
        function state(): string { return Services.islandStateJson(); }
        function pushCavaFrame(line: string): string { return Services.processCavaLine(line); }
    }

    IpcHandler {
        target: "spotlight"
        function toggle(): string { return Services.toggleSpotlight(); }
        function open(): string { return Services.openSpotlight(); }
        function close(): string { return Services.closeSpotlight(); }
        function state(): string { return Services.spotlightStateJson(); }
    }
}
