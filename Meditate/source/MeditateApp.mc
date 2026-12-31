using Toybox.Application as App;
using Toybox.WatchUi as Ui;
using Toybox.Graphics as Gfx;
using Toybox.System;

class MeditateApp extends App.AppBase {

    var heartbeatIntervalsSensor;

    function initialize() {
        AppBase.initialize();
    }

    // onStart() is called on application start up
    function onStart(state) {

        if (heartbeatIntervalsSensor==null) {
            heartbeatIntervalsSensor = new HrvAlgorithms.HeartbeatIntervalsSensor();	
        }

        // Ensure the heartbeat sensor is enabled and listening when app starts
        if (heartbeatIntervalsSensor != null) {
            heartbeatIntervalsSensor.enableHrSensor();
            heartbeatIntervalsSensor.start();
        }
    }
    // onStop() is called when your application is exiting
    function onStop(state) {
        // Disable and remove listeners for heatbeat sensor
        if (heartbeatIntervalsSensor!=null) {
            heartbeatIntervalsSensor.stop();
            heartbeatIntervalsSensor.disableHrSensor();
        }
    }

    // onInactive() is called when a watch with multitasking hides the app without closing it
    function onInactive(state) {
        if (heartbeatIntervalsSensor!=null) {
            heartbeatIntervalsSensor.suspendRetries();
        }
    }

    // onActive() is called when the app is visible again
    function onActive(state) {
        if (heartbeatIntervalsSensor!=null) {
            heartbeatIntervalsSensor.resumeRetries();
        }
    }

    // Return the initial view of your application here
    function getInitialView() {      
    	var sessionStorage = new SessionStorage();	          	
    	
    	var sessionPickerDelegate = new SessionPickerDelegate(sessionStorage, heartbeatIntervalsSensor);
    	
        return [ sessionPickerDelegate.createScreenPickerView(), sessionPickerDelegate ];
    }
}
