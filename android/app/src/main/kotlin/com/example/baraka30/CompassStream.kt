package com.example.baraka30

import android.app.Activity
import android.content.Context
import android.hardware.*
import android.view.Surface
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import kotlin.math.abs

/** Only active while the compass screen subscribes in the foreground. */
class CompassStream(private val activity: Activity, messenger: BinaryMessenger) :
    EventChannel.StreamHandler, SensorEventListener {
    private val channel = EventChannel(messenger, "baraka30/compass")
    private val manager = activity.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var output: EventChannel.EventSink? = null
    private var declination = 0.0
    private val matrix = FloatArray(9)
    private val mapped = FloatArray(9)
    private val angles = FloatArray(3)
    private var last = 0L

    init { channel.setStreamHandler(this) }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        onCancel(null)
        val point = arguments as? List<*>
        val lat = (point?.getOrNull(0) as? Number)?.toFloat()
        val lon = (point?.getOrNull(1) as? Number)?.toFloat()
        if (lat == null || lon == null || lat !in -90f..90f || lon !in -180f..180f) {
            events.error("location", "Invalid location", null)
            return
        }
        val sensor = manager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
            ?: manager.getDefaultSensor(Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR)
        declination = GeomagneticField(lat, lon, 0f, System.currentTimeMillis()).declination.toDouble()
        output = events
        last = 0
        if (sensor == null || !manager.registerListener(this,sensor,SensorManager.SENSOR_DELAY_UI)) {
            events.error("unavailable","No compatible compass",null)
            onCancel(null)
        }
    }
    override fun onCancel(arguments: Any?) {
        manager.unregisterListener(this)
        output = null
    }
    fun close() { onCancel(null); channel.setStreamHandler(null) }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
    @Suppress("DEPRECATION")
    override fun onSensorChanged(event: SensorEvent) {
        if (event.timestamp-last < 100000000L) return
        last = event.timestamp
        SensorManager.getRotationMatrixFromVector(matrix,event.values)
        val axes = when(activity.windowManager.defaultDisplay.rotation) {
            Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
            Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
            Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
            else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
        }
        SensorManager.remapCoordinateSystem(matrix,axes.first,axes.second,mapped)
        SensorManager.getOrientation(mapped,angles)
        val bearing = (Math.toDegrees(angles[0].toDouble())+declination+360.0)%360.0
        val flat = abs(angles[1]) < .35 && abs(angles[2]) < .35
        val reliable = event.accuracy >= SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM
        // Android reports radians, with -1 when no estimate is available.
        val error = event.values.getOrNull(4)?.takeIf { it >= 0f }
            ?.let { Math.toDegrees(it.toDouble()) }
        output?.success(listOf(bearing, flat, reliable, error))
    }
}
