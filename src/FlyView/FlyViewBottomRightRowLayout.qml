import QtQuick
import QtQuick.Layouts

import QGroundControl
import QGroundControl.Controls
import QGroundControl.FlyView

RowLayout {
    property alias telemetryBar: _telemetryBar
    property var flightHealthController: null
    property bool showFlightHealth: false

    ColumnLayout {
        Layout.alignment:   Qt.AlignBottom | Qt.AlignRight
        spacing:            6

        FlightHealthStrip {
            id:                 flightHealthStrip
            Layout.alignment:   Qt.AlignRight
            controller:         flightHealthController
            visible:            showFlightHealth
        }

        TelemetryValuesBar {
            id:                     _telemetryBar
            Layout.alignment:       Qt.AlignRight
            extraWidth:             instrumentPanel.extraValuesWidth
            settingsGroup:          factValueGrid.telemetryBarSettingsGroup
            specificVehicleForCard: null // Tracks active vehicle
        }
    }

    FlyViewInstrumentPanel {
        id:                 instrumentPanel
        Layout.alignment:   Qt.AlignBottom
        visible:            QGroundControl.corePlugin.options.flyView.showInstrumentPanel && _showSingleVehicleUI
    }
}
