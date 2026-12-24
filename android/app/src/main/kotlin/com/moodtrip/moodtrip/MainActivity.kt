package com.moodtrip.moodtrip

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

// Capteur de luminosité ambiante (TYPE_LIGHT) exposé à Flutter via un EventChannel.
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "moodtrip/light")
            .setStreamHandler(object : EventChannel.StreamHandler {
                private var listener: SensorEventListener? = null
                override fun onListen(args: Any?, events: EventChannel.EventSink?) {
                    val sensor = sm.getDefaultSensor(Sensor.TYPE_LIGHT)
                    if (sensor == null) {
                        events?.error("NO_SENSOR", "Capteur de luminosité absent", null)
                        return
                    }
                    listener = object : SensorEventListener {
                        override fun onSensorChanged(e: SensorEvent) {
                            events?.success(e.values[0].toDouble())
                        }
                        override fun onAccuracyChanged(s: Sensor?, a: Int) {}
                    }
                    sm.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_NORMAL)
                }
                override fun onCancel(args: Any?) {
                    listener?.let { sm.unregisterListener(it) }
                    listener = null
                }
            })
    }
}
