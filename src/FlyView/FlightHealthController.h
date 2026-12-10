#pragma once

#include <QtCore/QList>
#include <QtCore/QMetaObject>
#include <QtCore/QObject>
#include <QtCore/QPointer>
#include <QtCore/QString>
#include <QtCore/QtNumeric>
#include <QtQmlIntegration/QtQmlIntegration>

class BatteryFactGroup;
class Fact;
class Vehicle;
class VehicleLinkManager;

/// Tracks battery, GPS and link health for the active vehicle and raises one
/// degradation alert whenever a metric moves into a worse health state.
///
/// Thresholds have no hysteresis: a metric that recovers above a boundary and
/// then falls back below it raises a new alert. This is intentional and keeps
/// the alert semantics simple; add hysteresis here if the UI proves too noisy.
class FlightHealthController : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(double batteryPercent READ batteryPercent NOTIFY batteryPercentChanged)
    Q_PROPERTY(bool batteryAvailable READ batteryAvailable NOTIFY batteryPercentChanged)
    Q_PROPERTY(HealthState batteryState READ batteryState NOTIFY batteryStateChanged)
    Q_PROPERTY(int gpsSatelliteCount READ gpsSatelliteCount NOTIFY gpsSatelliteCountChanged)
    Q_PROPERTY(HealthState gpsState READ gpsState NOTIFY gpsStateChanged)
    Q_PROPERTY(bool linkLost READ linkLost NOTIFY linkLostChanged)
    Q_PROPERTY(HealthState linkState READ linkState NOTIFY linkStateChanged)
    Q_PROPERTY(QString alertMessage READ alertMessage NOTIFY alertChanged)
    Q_PROPERTY(HealthState alertSeverity READ alertSeverity NOTIFY alertChanged)
    Q_PROPERTY(bool alertActive READ alertActive NOTIFY alertChanged)

public:
    enum HealthState
    {
        OK = 0,
        Warning = 1,
        Critical = 2,
    };
    Q_ENUM(HealthState)

    explicit FlightHealthController(QObject *parent = nullptr);

    double batteryPercent() const { return _batteryPercent; }
    bool batteryAvailable() const { return !qIsNaN(_batteryPercent); }
    HealthState batteryState() const { return _batteryState; }
    int gpsSatelliteCount() const { return _gpsSatelliteCount; }
    HealthState gpsState() const { return _gpsState; }
    bool linkLost() const { return _linkLost; }
    HealthState linkState() const { return _linkState; }
    QString alertMessage() const { return _alertMessage; }
    HealthState alertSeverity() const { return _alertSeverity; }
    bool alertActive() const { return _alertActive; }

    Q_INVOKABLE void dismissAlert();

signals:
    void batteryPercentChanged();
    void batteryStateChanged();
    void gpsSatelliteCountChanged();
    void gpsStateChanged();
    void linkLostChanged();
    void linkStateChanged();
    void alertChanged();
    void alertTriggered();

private:
    void _setActiveVehicle(Vehicle *vehicle);
    void _clearVehicleConnections();
    void _resetHealth();
    void _updateBatteryFact(bool allowAlert);
    void _updateBattery(bool allowAlert);
    void _updateGps(bool allowAlert);
    void _updateLink(bool allowAlert);
    void _applyBatteryState(HealthState newState, bool allowAlert);
    void _applyGpsState(HealthState newState, bool allowAlert);
    void _applyLinkState(HealthState newState, bool allowAlert);
    void _raiseAlert(const QString &message, HealthState severity);
    HealthState _batteryHealthState(double percent) const;
    HealthState _gpsHealthState(int count) const;
    QString _batteryAlertMessage(HealthState state) const;
    QString _gpsAlertMessage(HealthState state) const;

    Vehicle *_vehicle = nullptr;
    QPointer<BatteryFactGroup> _battery;
    Fact *_batteryPercentFact = nullptr;
    Fact *_gpsCountFact = nullptr;
    VehicleLinkManager *_linkManager = nullptr;

    QList<QMetaObject::Connection> _connections;
    QMetaObject::Connection _batteryConnection;

    double _batteryPercent = qQNaN();
    int _gpsSatelliteCount = -1;
    bool _linkLost = false;

    HealthState _batteryState = OK;
    HealthState _gpsState = OK;
    HealthState _linkState = OK;
    HealthState _lastBatteryState = OK;
    HealthState _lastGpsState = OK;
    HealthState _lastLinkState = OK;

    QString _alertMessage;
    HealthState _alertSeverity = OK;
    bool _alertActive = false;
};
