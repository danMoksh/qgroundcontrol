import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import QGroundControl
import QGroundControl.Controls

/// Compact avionics health summary (Battery, GPS, Link) stacked above the telemetry bar.
Rectangle {
    id: root

    property var controller: null

    readonly property real _hPadding: 10
    readonly property real _vPadding: 6
    readonly property real _segmentSpacing: 8
    readonly property real _innerSpacing: 6
    readonly property real _segmentHPadding: 8
    readonly property real _segmentVPadding: 4
    readonly property real _segmentRadius: 4
    readonly property real _dotSize: 7
    readonly property real _labelPointSize: ScreenTools.smallFontPointSize
    readonly property real _valuePointSize: ScreenTools.defaultFontPointSize * 1.05

    implicitWidth: contentLayout.implicitWidth + (_hPadding * 2)
    implicitHeight: contentLayout.implicitHeight + (_vPadding * 2)
    width: implicitWidth
    height: implicitHeight
    color: Qt.rgba(0.08, 0.09, 0.11, 0.85)
    radius: 6
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.14)

    function _segmentColor(state) {
        if (state === FlightHealthController.Critical) {
            return Qt.rgba(0.94, 0.27, 0.27, 0.24)
        }
        if (state === FlightHealthController.Warning) {
            return Qt.rgba(0.96, 0.62, 0.04, 0.20)
        }
        return Qt.rgba(1, 1, 1, 0.04)
    }

    function _dotColor(state) {
        if (state === FlightHealthController.Critical) {
            return "#EF4444"
        }
        if (state === FlightHealthController.Warning) {
            return "#F59E0B"
        }
        return "#22C55E"
    }

    function _valueColor(state) {
        if (state === FlightHealthController.Critical) {
            return "#FEE2E2"
        }
        if (state === FlightHealthController.Warning) {
            return "#FDE68A"
        }
        return "#F9FAFB"
    }

    function _stateName(state) {
        if (state === FlightHealthController.Critical) {
            return qsTr("Critical")
        }
        if (state === FlightHealthController.Warning) {
            return qsTr("Warning")
        }
        return qsTr("OK")
    }

    component StatusDot: Rectangle {
        property int healthState: FlightHealthController.OK

        implicitWidth: root._dotSize
        implicitHeight: root._dotSize
        radius: width / 2
        color: root._dotColor(healthState)

        Behavior on color { ColorAnimation { duration: 180 } }

        SequentialAnimation on opacity {
            loops: Animation.Infinite
            running: healthState !== FlightHealthController.OK && root.visible
            NumberAnimation { to: 0.35; duration: 550; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0; duration: 550; easing.type: Easing.InOutSine }
            onRunningChanged: {
                if (!running) {
                    opacity = 1.0
                }
            }
        }
    }

    RowLayout {
        id:                 contentLayout
        anchors.fill:       parent
        anchors.leftMargin: root._hPadding
        anchors.rightMargin: root._hPadding
        anchors.topMargin:  root._vPadding
        anchors.bottomMargin: root._vPadding
        spacing:            root._segmentSpacing

        // Battery segment
        Rectangle {
            id:                 batterySegment
            Layout.alignment:   Qt.AlignVCenter
            implicitWidth:      batteryLayout.implicitWidth + (root._segmentHPadding * 2)
            implicitHeight:     batteryLayout.implicitHeight + (root._segmentVPadding * 2)
            radius:             root._segmentRadius
            color:              root._segmentColor(batteryState)

            readonly property int batteryState: root.controller
                                                ? root.controller.batteryState : FlightHealthController.OK
            readonly property real batteryPct: root.controller && root.controller.batteryAvailable
                                               ? Math.max(0, Math.min(100, Math.round(root.controller.batteryPercent)))
                                               : -1

            Behavior on color { ColorAnimation { duration: 180 } }

            RowLayout {
                id:                 batteryLayout
                anchors.centerIn:   parent
                spacing:            root._innerSpacing

                StatusDot {
                    healthState: batterySegment.batteryState
                }

                QGCLabel {
                    text:           qsTr("BAT")
                    color:          "#9CA3AF"
                    font.pointSize: root._labelPointSize
                    font.weight:    Font.Medium
                }

                QGCLabel {
                    text:           batterySegment.batteryPct >= 0
                                    ? batterySegment.batteryPct + "%" : "--%"
                    color:          root._valueColor(batterySegment.batteryState)
                    font.pointSize: root._valuePointSize
                    font.weight:    Font.DemiBold

                    Behavior on color { ColorAnimation { duration: 180 } }
                }

                // Compact battery fill gauge
                Rectangle {
                    Layout.alignment:   Qt.AlignVCenter
                    implicitWidth:      22
                    implicitHeight:     6
                    radius:             3
                    color:              Qt.rgba(1, 1, 1, 0.14)
                    visible:            batterySegment.batteryPct >= 0

                    Rectangle {
                        anchors.left:   parent.left
                        anchors.top:    parent.top
                        anchors.bottom: parent.bottom
                        width:          parent.width * (batterySegment.batteryPct / 100.0)
                        radius:         parent.radius
                        color:          root._dotColor(batterySegment.batteryState)

                        Behavior on width { NumberAnimation { duration: 200 } }
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                }
            }

            MouseArea {
                id:             batteryHover
                anchors.fill:   parent
                hoverEnabled:   true
                acceptedButtons: Qt.NoButton
            }

            ToolTip.visible: batteryHover.containsMouse
            ToolTip.delay:   300
            ToolTip.text:    batterySegment.batteryPct >= 0
                             ? qsTr("Battery: %1% (%2)\nWarning <= 30% • Critical < 15%")
                                   .arg(batterySegment.batteryPct)
                                   .arg(root._stateName(batterySegment.batteryState))
                             : qsTr("Battery telemetry unavailable")
        }

        Rectangle {
            Layout.alignment:       Qt.AlignVCenter
            Layout.preferredWidth:  1
            Layout.preferredHeight: contentLayout.height * 0.55
            color:                  Qt.rgba(1, 1, 1, 0.12)
        }

        // GPS segment
        Rectangle {
            id:                 gpsSegment
            Layout.alignment:   Qt.AlignVCenter
            implicitWidth:      gpsLayout.implicitWidth + (root._segmentHPadding * 2)
            implicitHeight:     gpsLayout.implicitHeight + (root._segmentVPadding * 2)
            radius:             root._segmentRadius
            color:              root._segmentColor(gpsState)

            readonly property int gpsState: root.controller
                                            ? root.controller.gpsState : FlightHealthController.OK
            readonly property int satCount: root.controller ? root.controller.gpsSatelliteCount : -1

            Behavior on color { ColorAnimation { duration: 180 } }

            RowLayout {
                id:                 gpsLayout
                anchors.centerIn:   parent
                spacing:            root._innerSpacing

                StatusDot {
                    healthState: gpsSegment.gpsState
                }

                QGCLabel {
                    text:           qsTr("GPS")
                    color:          "#9CA3AF"
                    font.pointSize: root._labelPointSize
                    font.weight:    Font.Medium
                }

                QGCLabel {
                    text:           gpsSegment.satCount >= 0
                                    ? qsTr("%1 sats").arg(gpsSegment.satCount) : "-- sats"
                    color:          root._valueColor(gpsSegment.gpsState)
                    font.pointSize: root._valuePointSize
                    font.weight:    Font.DemiBold

                    Behavior on color { ColorAnimation { duration: 180 } }
                }
            }

            MouseArea {
                id:             gpsHover
                anchors.fill:   parent
                hoverEnabled:   true
                acceptedButtons: Qt.NoButton
            }

            ToolTip.visible: gpsHover.containsMouse
            ToolTip.delay:   300
            ToolTip.text:    gpsSegment.satCount >= 0
                             ? qsTr("GPS Satellites: %1 (%2)\nWarning < 8 • Critical < 5")
                                   .arg(gpsSegment.satCount)
                                   .arg(root._stateName(gpsSegment.gpsState))
                             : qsTr("GPS telemetry unavailable")
        }

        Rectangle {
            Layout.alignment:       Qt.AlignVCenter
            Layout.preferredWidth:  1
            Layout.preferredHeight: contentLayout.height * 0.55
            color:                  Qt.rgba(1, 1, 1, 0.12)
        }

        // Link segment
        Rectangle {
            id:                 linkSegment
            Layout.alignment:   Qt.AlignVCenter
            implicitWidth:      linkLayout.implicitWidth + (root._segmentHPadding * 2)
            implicitHeight:     linkLayout.implicitHeight + (root._segmentVPadding * 2)
            radius:             root._segmentRadius
            color:              root._segmentColor(linkState)

            readonly property int linkState: root.controller
                                             ? root.controller.linkState : FlightHealthController.OK
            readonly property bool linkLost: root.controller ? root.controller.linkLost : false

            Behavior on color { ColorAnimation { duration: 180 } }

            RowLayout {
                id:                 linkLayout
                anchors.centerIn:   parent
                spacing:            root._innerSpacing

                StatusDot {
                    healthState: linkSegment.linkState
                }

                QGCLabel {
                    text:           qsTr("LINK")
                    color:          "#9CA3AF"
                    font.pointSize: root._labelPointSize
                    font.weight:    Font.Medium
                }

                QGCLabel {
                    text:           root.controller
                                    ? (linkSegment.linkLost ? qsTr("LOST") : qsTr("OK")) : "--"
                    color:          root._valueColor(linkSegment.linkState)
                    font.pointSize: root._valuePointSize
                    font.weight:    Font.DemiBold

                    Behavior on color { ColorAnimation { duration: 180 } }
                }
            }

            MouseArea {
                id:             linkHover
                anchors.fill:   parent
                hoverEnabled:   true
                acceptedButtons: Qt.NoButton
            }

            ToolTip.visible: linkHover.containsMouse
            ToolTip.delay:   300
            ToolTip.text:    linkSegment.linkLost
                             ? qsTr("MAVLink Telemetry: Lost (Critical)")
                             : qsTr("MAVLink Telemetry: Connected (OK)")
        }
    }
}
