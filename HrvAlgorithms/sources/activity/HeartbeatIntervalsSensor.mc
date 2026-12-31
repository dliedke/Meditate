using Toybox.Activity;
using Toybox.Sensor;
using Toybox.Timer;

module HrvAlgorithms {
	module HeartbeatIntervalsSensorState {
		enum {
			Stopped = 0,
			Settling = 1,
			Listening = 2,
			SensorOff = 3
		}
	}

	// Some watches randomly deliver the heart rate without any beat-to-beat intervals and stay like that
	// until the app is reopened (issue #13). The cause is not documented. Requesting the intervals while the
	// sensor is still starting seems to trigger it, so every change to the sensor is followed by a pause,
	// and the request is repeated until the first heartbeat arrives.
	class HeartbeatIntervalsSensor {
		private const SessionSamplePeriodSeconds = 1;
		private const SettleTimeMs = 2000;
		
		// When the sensor works, the first heartbeat arrives 2 to 4 seconds after the request
		private const FirstHeartbeatTimeoutMs = 10000;
		private const QuickRetriesCount = 2;
		private const SlowRetryTimeoutMs = 60000;
		
		private var mState;
		private var mTimer;
		private var mRetriesCount;
		private var mAreRetriesSuspended;
		
		function initialize() {
			me.mState = HeartbeatIntervalsSensorState.Stopped;
			me.mTimer = new Timer.Timer();
			me.mRetriesCount = 0;
			me.mAreRetriesSuspended = false;
		}
		
		function enableHrSensor() {		
			// SENSOR_HEARTRATE is the type for chest straps, newer watches have another one for the wrist sensor.
			// setEnabledSensors turns off all types that are not listed, but some watches ignore the wrist type there.
			if (me.hasOnboardHrSensorType()) {
				Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE, Sensor.SENSOR_ONBOARD_HEARTRATE]);
				Sensor.enableSensorType(Sensor.SENSOR_ONBOARD_HEARTRATE);
			}
			else {
				Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE]);
			}
		}

		function disableHrSensor() {
			Sensor.setEnabledSensors([]);
			if (me.hasOnboardHrSensorType()) {
				Sensor.disableSensorType(Sensor.SENSOR_ONBOARD_HEARTRATE);
			}
		}
		
		private function hasOnboardHrSensorType() {
			return (Sensor has :enableSensorType) && (Sensor has :SENSOR_ONBOARD_HEARTRATE);
		}
		
		// The HR sensor has to be enabled before. Does nothing when already started.
		function start() {
			if (me.mState == HeartbeatIntervalsSensorState.Stopped) {
				me.mRetriesCount = 0;
				me.settle();
			}
		}
		
		private function settle() {
			me.mState = HeartbeatIntervalsSensorState.Settling;
			me.schedule(method(:onSettled), SettleTimeMs);
		}
		
		function onSettled() {
			me.mState = HeartbeatIntervalsSensorState.Listening;
			Sensor.registerSensorDataListener(method(:onSessionSensorData), {
				:period => SessionSamplePeriodSeconds, 				
				:heartBeatIntervals => {
			        :enabled => true
			    }
			});
			me.waitForFirstHeartbeat();
		}
		
		private function waitForFirstHeartbeat() {
			var timeoutMs = me.mRetriesCount <= QuickRetriesCount ? FirstHeartbeatTimeoutMs : SlowRetryTimeoutMs;
			me.schedule(method(:onNoHeartbeat), timeoutMs);
		}
		
		function onNoHeartbeat() {
			Sensor.unregisterSensorDataListener();
			me.mRetriesCount++;
			
			// Every second retry also turns the sensor off and on, but not while an activity records the heart rate
			if (me.mRetriesCount % 2 == 0 && !me.isActivityInProgress()) {
				me.mState = HeartbeatIntervalsSensorState.SensorOff;
				me.disableHrSensor();
				me.schedule(method(:onRestartSensor), SettleTimeMs);
			}
			else {
				me.settle();
			}
		}
		
		function onRestartSensor() {
			me.enableHrSensor();
			me.settle();
		}
		
		private function isActivityInProgress() {
			var activityInfo = Activity.getActivityInfo();
			return activityInfo != null && activityInfo.timerState != null 
				&& activityInfo.timerState != Activity.TIMER_STATE_OFF;
		}
		
		// Watches only offer three timers to the whole app, so all steps share a single one
		private function schedule(callback, timeoutMs) {
			me.mTimer.stop();
			if (!me.mAreRetriesSuspended) {
				me.mTimer.start(callback, timeoutMs, false);
			}
		}
		
		// Sensors can't be changed while the app is hidden
		function suspendRetries() {
			me.mAreRetriesSuspended = true;
			me.mTimer.stop();
		}
		
		// The watch turns the sensors off while the app is hidden, so the heartbeats could be missing again
		function resumeRetries() {
			me.mAreRetriesSuspended = false;
			if (me.mState == HeartbeatIntervalsSensorState.Settling) {
				me.settle();
			}
			else if (me.mState == HeartbeatIntervalsSensorState.Listening) {
				me.waitForFirstHeartbeat();
			}
			else if (me.mState == HeartbeatIntervalsSensorState.SensorOff) {
				me.onRestartSensor();
			}
		}
		
		function setOneSecBeatToBeatIntervalsSensorListener(listener) {
			me.mSensorListener = listener;
		}
		
		private var mSensorListener;
		
		function onSessionSensorData(sensorData) {
			if (me.mState != HeartbeatIntervalsSensorState.Listening 
				|| !(sensorData has :heartRateData) || sensorData.heartRateData == null) {
				return;			
			}		
			
			var heartBeatIntervals = sensorData.heartRateData.heartBeatIntervals;
			if (heartBeatIntervals == null) {
				heartBeatIntervals = [];
			}
			if (heartBeatIntervals.size() > 0) {
				me.mTimer.stop();
				me.mRetriesCount = 0;
			}
			if (me.mSensorListener != null) {
				me.mSensorListener.invoke(heartBeatIntervals);		
			}
		}		

		function stop() {
			me.mTimer.stop();
			if (me.mState == HeartbeatIntervalsSensorState.Listening) {
				Sensor.unregisterSensorDataListener();
			}
			else if (me.mState == HeartbeatIntervalsSensorState.SensorOff) {
				// Sessions without HRV still need the heart rate
				me.enableHrSensor();
			}
			me.mState = HeartbeatIntervalsSensorState.Stopped;
		}
	}
}