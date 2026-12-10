import QtQuick
import QtQuick.Layouts

import QGroundControl
import QGroundControl.Controls

/// Clean, compact avionics toast for flight health degradation alerts.
/// Auto-hides after 10 s and restarts that timer whenever a new alert arrives.
Rectangle {
    id: root

    property var controller: null

    readonly property bool _isCritical: controller && controller.alertSeverity === FlightHealthController.Critical
    readonly property color _severityColor: _isCritical ? "#EF4444" : "#F59E0B"
    readonly property bool _active: controller ? controller.alertActive : false

    opacity:            _active ? 1.0 : 0.0
    visible:            opacity > 0.0
    implicitWidth:      contentLayout.implicitWidth + 20
    implicitHeight:     contentLayout.implicitHeight + 20
    width:              implicitWidth
    height:             implicitHeight
    color:              Qt.rgba(0.08, 0.09, 0.11, 0.92)
    radius:             6
    border.width:       1
    border.color:       _severityColor

    Behavior on opacity {
        NumberAnimation { duration: 180; easing.type: Easing.InOutQuad }
    }

    RowLayout {
        id:                 contentLayout
        anchors.fill:       parent
        anchors.margins:    10
        spacing:            10

        Rectangle {
            Layout.alignment:   Qt.AlignVCenter
            implicitWidth:      badgeLabel.implicitWidth + 10
            implicitHeight:     badgeLabel.implicitHeight + 4
            radius:             4
            color:              root._severityColor

            QGCLabel {
                id:                 badgeLabel
                anchors.centerIn:   parent
                text:               root._isCritical ? qsTr("CRIT") : qsTr("WARN")
                color:              "#111827"
                font.bold:          true
                font.pointSize:     ScreenTools.smallFontPointSize
            }
        }

        QGCLabel {
            Layout.fillWidth:       true
            Layout.alignment:       Qt.AlignVCenter
            text:                   root.controller ? root.controller.alertMessage : ""
            color:                  "#F9FAFB"
            font.bold:              true
            font.pointSize:         ScreenTools.defaultFontPointSize
            wrapMode:               Text.WordWrap
        }

        Rectangle {
            id:                 dismissButton
            Layout.alignment:   Qt.AlignVCenter
            implicitWidth:      24
            implicitHeight:     24
            radius:             4
            color:              dismissArea.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"

            Behavior on color { ColorAnimation { duration: 120 } }

            QGCLabel {
                anchors.centerIn:   parent
                text:               "×"
                color:              dismissArea.containsMouse ? "#FFFFFF" : "#9CA3AF"
                font.bold:          true
                font.pointSize:     ScreenTools.defaultFontPointSize * 1.15
            }

            MouseArea {
                id:             dismissArea
                anchors.fill:   parent
                hoverEnabled:   true
                cursorShape:    Qt.PointingHandCursor
                onClicked:      if (root.controller) root.controller.dismissAlert()
            }
        }
    }

    Timer {
        id:         autoHideTimer
        interval:   10000
        running:    root._active
        repeat:     false
        onTriggered: if (root.controller) root.controller.dismissAlert()
    }

    Connections {
        target: root.controller

        function onAlertTriggered() {
            autoHideTimer.restart()
        }
    }
}
