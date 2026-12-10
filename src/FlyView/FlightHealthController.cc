#include "FlightHealthController.h"

#include <QtCore/QAbstractItemModel>

#include <utility>

#include "Fact.h"
#include "FactGroups/BatteryFactGroupListModel.h"
#include "FactGroups/VehicleGPSFactGroup.h"
#include "MultiVehicleManager.h"
#include "QmlObjectListModel.h"
#include "Vehicle.h"
#include "VehicleLinkManager.h"

FlightHealthController::FlightHealthController(QObject *parent)
    : QObject(parent)
{
    MultiVehicleManager *multiVehicleManager = MultiVehicleManager::instance();
    connect(multiVehicleManager, &MultiVehicleManager::activeVehicleChanged,
            this, &FlightHealthController::_setActiveVehicle);
    _setActiveVehicle(multiVehicleManager->activeVehicle());
}

void FlightHealthController::dismissAlert()
{
    if (!_alertActive) {
        return;
    }

    _alertActive = false;
    emit alertChanged();
}

void FlightHealthController::_setActiveVehicle(Vehicle *vehicle)
{
    if (_vehicle == vehicle) {
        return;
    }

    _clearVehicleConnections();
    _vehicle = vehicle;
    _battery = nullptr;
    _resetHealth();

    if (!_vehicle) {
        return;
    }

    QmlObjectListModel *batteries = _vehicle->batteries();
    if (batteries) {
        _connections << connect(batteries, &QAbstractItemModel::rowsInserted,
                                this, [this] { _updateBatteryFact(true); });
        _connections << connect(batteries, &QAbstractItemModel::rowsRemoved,
                                this, [this] { _updateBatteryFact(true); });
    }
    _connections << connect(_vehicle, &QObject::destroyed,
                            this, [this] { _setActiveVehicle(nullptr); });

    _linkManager = _vehicle->vehicleLinkManager();
    if (_linkManager) {
        _connections << connect(_linkManager, &VehicleLinkManager::communicationLostChanged,
                                this, [this] { _updateLink(true); });
    }

    if (VehicleGPSFactGroup *gps = _vehicle->gpsFactGroup()) {
        _gpsCountFact = gps->count();
        _connections << connect(_gpsCountFact, &Fact::rawValueChanged,
                                this, [this] { _updateGps(true); });
    }

    // A valid battery already below a threshold should alert; an invalid -1/NaN value is not a degradation.
    _updateBatteryFact(true);
    _updateGps(false);
    _updateLink(false);
}

void FlightHealthController::_clearVehicleConnections()
{
    for (const QMetaObject::Connection &connection : std::as_const(_connections)) {
        disconnect(connection);
    }
    _connections.clear();

    if (_batteryConnection) {
        disconnect(_batteryConnection);
        _batteryConnection = QMetaObject::Connection();
    }

    _batteryPercentFact = nullptr;
    _gpsCountFact = nullptr;
    _linkManager = nullptr;
}

void FlightHealthController::_resetHealth()
{
    _batteryPercent = qQNaN();
    _gpsSatelliteCount = -1;
    _linkLost = false;
    _batteryState = OK;
    _gpsState = OK;
    _linkState = OK;
    _lastBatteryState = OK;
    _lastGpsState = OK;
    _lastLinkState = OK;
    _alertMessage.clear();
    _alertSeverity = OK;
    _alertActive = false;

    emit batteryPercentChanged();
    emit batteryStateChanged();
    emit gpsSatelliteCountChanged();
    emit gpsStateChanged();
    emit linkLostChanged();
    emit linkStateChanged();
    emit alertChanged();
}

void FlightHealthController::_updateBatteryFact(bool allowAlert)
{
    BatteryFactGroup *battery = nullptr;
    if (_vehicle && _vehicle->batteries() && _vehicle->batteries()->count() > 0) {
        battery = qobject_cast<BatteryFactGroup *>(_vehicle->batteries()->get(0));
    }

    // Re-bind when the group is inserted, removed or replaced. A removed group
    // leaves _battery null, so the null case must fall through and clear state.
    if (battery && battery == _battery) {
        return;
    }

    if (_batteryConnection) {
        disconnect(_batteryConnection);
        _batteryConnection = QMetaObject::Connection();
    }

    _battery = battery;
    _batteryPercentFact = battery ? battery->percentRemaining() : nullptr;
    if (_batteryPercentFact) {
        _batteryConnection = connect(_batteryPercentFact, &Fact::rawValueChanged,
                                     this, [this] { _updateBattery(true); });
    }

    _updateBattery(allowAlert);
}

void FlightHealthController::_updateBattery(bool allowAlert)
{
    double percent = qQNaN();
    if (_batteryPercentFact) {
        bool ok = false;
        const double rawValue = _batteryPercentFact->rawValue().toDouble(&ok);
        if (ok && !qIsNaN(rawValue) && rawValue >= 0.0) {
            percent = rawValue;
        }
    }

    if (percent != _batteryPercent && !(qIsNaN(percent) && qIsNaN(_batteryPercent))) {
        _batteryPercent = percent;
        emit batteryPercentChanged();
    }

    _applyBatteryState(_batteryHealthState(percent), allowAlert);
}

void FlightHealthController::_updateGps(bool allowAlert)
{
    int count = -1;
    if (_gpsCountFact) {
        bool ok = false;
        const int rawValue = _gpsCountFact->rawValue().toInt(&ok);
        if (ok) {
            count = rawValue;
        }
    }

    if (count != _gpsSatelliteCount) {
        _gpsSatelliteCount = count;
        emit gpsSatelliteCountChanged();
    }

    _applyGpsState(_gpsHealthState(count), allowAlert);
}

void FlightHealthController::_updateLink(bool allowAlert)
{
    const bool lost = _linkManager && _linkManager->communicationLost();
    if (lost != _linkLost) {
        _linkLost = lost;
        emit linkLostChanged();
    }

    _applyLinkState(lost ? Critical : OK, allowAlert);
}

void FlightHealthController::_applyBatteryState(HealthState newState, bool allowAlert)
{
    if (newState != _batteryState) {
        _batteryState = newState;
        emit batteryStateChanged();
    }

    if (allowAlert && newState > _lastBatteryState) {
        _raiseAlert(_batteryAlertMessage(newState), newState);
    }
    _lastBatteryState = newState;
}

void FlightHealthController::_applyGpsState(HealthState newState, bool allowAlert)
{
    if (newState != _gpsState) {
        _gpsState = newState;
        emit gpsStateChanged();
    }

    if (allowAlert && newState > _lastGpsState) {
        _raiseAlert(_gpsAlertMessage(newState), newState);
    }
    _lastGpsState = newState;
}

void FlightHealthController::_applyLinkState(HealthState newState, bool allowAlert)
{
    if (newState != _linkState) {
        _linkState = newState;
        emit linkStateChanged();
    }

    if (allowAlert && newState > _lastLinkState) {
        _raiseAlert(tr("Link Lost: Communication with vehicle lost"), newState);
    }
    _lastLinkState = newState;
}

void FlightHealthController::_raiseAlert(const QString &message, HealthState severity)
{
    _alertMessage = message;
    _alertSeverity = severity;
    _alertActive = true;
    emit alertChanged();
    emit alertTriggered();
}

FlightHealthController::HealthState FlightHealthController::_batteryHealthState(double percent) const
{
    if (qIsNaN(percent) || percent < 0.0) {
        return OK;
    }
    if (percent < 15.0) {
        return Critical;
    }
    if (percent <= 30.0) {
        return Warning;
    }
    return OK;
}

FlightHealthController::HealthState FlightHealthController::_gpsHealthState(int count) const
{
    if (count < 0) {
        return OK;
    }
    if (count < 5) {
        return Critical;
    }
    if (count < 8) {
        return Warning;
    }
    return OK;
}

QString FlightHealthController::_batteryAlertMessage(HealthState state) const
{
    if (state == Critical) {
        return tr("Battery Critical: %1%").arg(qRound(_batteryPercent));
    }
    return tr("Battery Warning: %1%").arg(qRound(_batteryPercent));
}

QString FlightHealthController::_gpsAlertMessage(HealthState state) const
{
    if (state == Critical) {
        return tr("GPS Critical: %1 satellites").arg(_gpsSatelliteCount);
    }
    return tr("GPS Warning: %1 satellites").arg(_gpsSatelliteCount);
}
