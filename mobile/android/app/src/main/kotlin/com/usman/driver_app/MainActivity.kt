
package com.usman.driver_app

import android.Manifest
import android.content.pm.PackageManager
import android.location.GnssMeasurementsEvent
import android.location.GnssStatus
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log

import androidx.core.app.ActivityCompat

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

class MainActivity : FlutterActivity() {

    companion object {
        private const val TAG = "SignalShieldGNSS"
        private const val CHANNEL_NAME = "signalshield/gnss_measurements"
    }

    private var eventSink: EventChannel.EventSink? = null
    private var locationManager: LocationManager? = null

    private var isGnssRegistered = false
    private var isGnssStatusRegistered = false
    private var isLocationUpdatesRequested = false

    private var satelliteCountUsedInFix = 0

    private val gnssStatusCallback =
        object : GnssStatus.Callback() {

            override fun onSatelliteStatusChanged(status: GnssStatus) {
                var usedInFixCount = 0

                for (index in 0 until status.satelliteCount) {
                    if (status.usedInFix(index)) {
                        usedInFixCount++
                    }
                }

                satelliteCountUsedInFix = usedInFixCount

                Log.d(
                    TAG,
                    "SATELLITES USED IN FIX: $satelliteCountUsedInFix / ${status.satelliteCount}"
                )

                runOnUiThread {
                    eventSink?.success(
                        mapOf(
                            "event_type" to "satellite_status",
                            "satellite_count" to satelliteCountUsedInFix,
                            "visible_satellite_count" to status.satelliteCount
                        )
                    )
                }
            }
        }

    private val locationListener = object : LocationListener {

        override fun onLocationChanged(location: Location) {

            // Monotonic timestamp belonging to this actual location fix.
            val locationElapsedRealtimeNanos =
                location.elapsedRealtimeNanos

            val locationData = mapOf(
                "event_type" to "location",

                "latitude" to location.latitude,
                "longitude" to location.longitude,

                "altitude" to if (location.hasAltitude()) {
                    location.altitude
                } else {
                    null
                },

                "horizontal_accuracy_m" to if (location.hasAccuracy()) {
                    location.accuracy.toDouble()
                } else {
                    null
                },

                "speed_mps" to if (location.hasSpeed()) {
                    location.speed.toDouble()
                } else {
                    null
                },

                "speed_accuracy_mps" to if (
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                    location.hasSpeedAccuracy()
                ) {
                    location.speedAccuracyMetersPerSecond.toDouble()
                } else {
                    null
                },

                "has_altitude" to location.hasAltitude(),

                "satellite_count" to satelliteCountUsedInFix,

                // Existing wall-clock timestamp.
                "timestamp_ms" to location.time,

                // New monotonic timestamp for matching measurement epochs.
                "elapsed_realtime_nanos" to locationElapsedRealtimeNanos
            )

            Log.d(
                TAG,
                "GPS LOCATION UPDATE: ${location.latitude}, ${location.longitude}"
            )

            runOnUiThread {
                eventSink?.success(locationData)
            }
        }

        @Deprecated("Deprecated in Java")
        override fun onStatusChanged(
            provider: String?,
            status: Int,
            extras: Bundle?
        ) {
            Log.d(TAG, "GPS STATUS CHANGED: $status")
        }

        override fun onProviderEnabled(provider: String) {
            Log.d(TAG, "GPS PROVIDER ENABLED")
        }

        override fun onProviderDisabled(provider: String) {
            Log.d(TAG, "GPS PROVIDER DISABLED")
        }
    }

    private val gnssCallback =
        object : GnssMeasurementsEvent.Callback() {

            override fun onGnssMeasurementsReceived(
                event: GnssMeasurementsEvent
            ) {

                // Capture the monotonic timestamp when this measurement
                // callback is received.
                val eventElapsedRealtimeNanos =
                    SystemClock.elapsedRealtimeNanos()

                Log.d(
                    TAG,
                    "MEASUREMENTS RECEIVED: ${event.measurements.size}"
                )

                Log.d(
                    TAG,
                    "RAW CALLBACK RECEIVED: ${event.measurements.size} measurements"
                )

                val clock = event.clock

                // Process every satellite measurement exactly once.
                val measurements = event.measurements.map { measurement ->

                    Log.d(
                        TAG,
                        """
                        SATELLITE MEASUREMENT:
                        svid=${measurement.svid}
                        constellation=${measurement.constellationType}
                        state=${measurement.state}
                        timeOffset=${measurement.timeOffsetNanos}
                        cn0=${measurement.cn0DbHz}
                        pseudorangeRate=${measurement.pseudorangeRateMetersPerSecond}
                        pseudorangeRateUncertainty=${measurement.pseudorangeRateUncertaintyMetersPerSecond}
                        adrState=${measurement.accumulatedDeltaRangeState}
                        adrMeters=${measurement.accumulatedDeltaRangeMeters}
                        adrUncertainty=${measurement.accumulatedDeltaRangeUncertaintyMeters}
                        carrierFrequency=${
                            if (
                                Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                measurement.hasCarrierFrequencyHz()
                            ) {
                                measurement.carrierFrequencyHz
                            } else {
                                null
                            }
                        }
                        receivedSvTime=${measurement.receivedSvTimeNanos}
                        receivedSvTimeUncertainty=${measurement.receivedSvTimeUncertaintyNanos}
                        multipathIndicator=${
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                measurement.multipathIndicator
                            } else {
                                null
                            }
                        }
                        """.trimIndent()
                    )

                    mapOf(
                        "svid" to measurement.svid,

                        "constellation_type" to
                                measurement.constellationType,

                        "time_offset_nanos" to
                                measurement.timeOffsetNanos,

                        "state" to
                                measurement.state,

                        "cn0_db_hz" to
                                measurement.cn0DbHz,

                        "pseudorange_rate_mps" to
                                measurement.pseudorangeRateMetersPerSecond,

                        "pseudorange_rate_uncertainty_mps" to
                                measurement.pseudorangeRateUncertaintyMetersPerSecond,

                        "accumulated_delta_range_state" to
                                measurement.accumulatedDeltaRangeState,

                        "accumulated_delta_range_m" to
                                measurement.accumulatedDeltaRangeMeters,

                        "accumulated_delta_range_uncertainty_m" to
                                measurement.accumulatedDeltaRangeUncertaintyMeters,

                        "carrier_frequency_hz" to
                                if (
                                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                    measurement.hasCarrierFrequencyHz()
                                ) {
                                    measurement.carrierFrequencyHz
                                } else {
                                    null
                                },

                        "received_sv_time_nanos" to
                                measurement.receivedSvTimeNanos,

                        "received_sv_time_uncertainty_nanos" to
                                measurement.receivedSvTimeUncertaintyNanos,

                        "multipath_indicator" to
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                    measurement.multipathIndicator
                                } else {
                                    null
                                }
                    )
                }

                // Receiver clock information.
                val clockData = mapOf(
                    "time_nanos" to clock.timeNanos,

                    "full_bias_nanos" to
                            if (clock.hasFullBiasNanos()) {
                                clock.fullBiasNanos
                            } else {
                                null
                            },

                    "bias_nanos" to
                            if (clock.hasBiasNanos()) {
                                clock.biasNanos
                            } else {
                                null
                            },

                    "drift_nanos_per_second" to
                            if (
                                Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                clock.hasDriftNanosPerSecond()
                            ) {
                                clock.driftNanosPerSecond
                            } else {
                                null
                            },

                    "hardware_clock_discontinuity_count" to
                            clock.hardwareClockDiscontinuityCount
                )

                // Complete raw measurement event sent to Flutter.
                val result = mapOf(
                    "event_type" to "measurements",

                    "elapsed_realtime_nanos" to
                            eventElapsedRealtimeNanos,

                    "clock" to clockData,

                    "measurement_count" to measurements.size,

                    "measurements" to measurements
                )

                runOnUiThread {
                    eventSink?.success(result)
                }
            }

            override fun onStatusChanged(status: Int) {

                Log.d(
                    TAG,
                    "GNSS STATUS CHANGED: $status"
                )

                runOnUiThread {
                    eventSink?.success(
                        mapOf(
                            "event_type" to "status",
                            "status" to status
                        )
                    )
                }
            }
        }

    override fun configureFlutterEngine(
        flutterEngine: FlutterEngine
    ) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME
        ).setStreamHandler(

            object : EventChannel.StreamHandler {

                override fun onListen(
                    arguments: Any?,
                    events: EventChannel.EventSink
                ) {
                    eventSink = events
                    startGnssMeasurements()
                }

                override fun onCancel(arguments: Any?) {
                    stopGnssMeasurements()
                    eventSink = null
                }
            }
        )
    }

    private fun startGnssMeasurements() {

        if (isGnssRegistered) {
            Log.d(TAG, "GNSS CALLBACK ALREADY REGISTERED")
            return
        }

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) {
            sendChannelError(
                "UNSUPPORTED_ANDROID_VERSION",
                "Raw GNSS measurements require Android 7.0 or later."
            )
            return
        }

        if (
            ActivityCompat.checkSelfPermission(
                this,
                Manifest.permission.ACCESS_FINE_LOCATION
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            sendChannelError(
                "PERMISSION_DENIED",
                "Location permission is required for GNSS measurements."
            )
            return
        }

        try {

            locationManager =
                getSystemService(LOCATION_SERVICE) as LocationManager

            val manager = locationManager
                ?: throw IllegalStateException("LocationManager unavailable")

            if (!manager.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                sendChannelError(
                    "GPS_DISABLED",
                    "Please enable GPS location services."
                )
                return
            }

            val callbackHandler = Handler(Looper.getMainLooper())

            val registered =
                manager.registerGnssMeasurementsCallback(
                    gnssCallback,
                    callbackHandler
                )

            isGnssRegistered = registered

            Log.d(
                TAG,
                "GNSS CALLBACK REGISTRATION: $registered"
            )

            if (!registered) {
                sendChannelError(
                    "GNSS_REGISTRATION_FAILED",
                    "Android could not register the GNSS measurements callback."
                )
                return
            }

            val statusRegistered =
                manager.registerGnssStatusCallback(
                    gnssStatusCallback,
                    callbackHandler
                )

            isGnssStatusRegistered = statusRegistered

            Log.d(
                TAG,
                "GNSS STATUS CALLBACK REGISTRATION: $statusRegistered"
            )

            if (!statusRegistered) {
                Log.w(
                    TAG,
                    "Satellite status callback registration failed. " +
                            "Raw GNSS measurements will continue."
                )
            }

            manager.requestLocationUpdates(
                LocationManager.GPS_PROVIDER,
                1000L,
                0f,
                locationListener,
                Looper.getMainLooper()
            )

            isLocationUpdatesRequested = true

            Log.d(
                TAG,
                "GPS LOCATION UPDATES REQUESTED"
            )

        } catch (exception: SecurityException) {

            stopGnssMeasurements()

            sendChannelError(
                "PERMISSION_DENIED",
                exception.message ?: "Location permission was denied."
            )

        } catch (exception: Exception) {

            stopGnssMeasurements()

            Log.e(
                TAG,
                "GNSS START ERROR",
                exception
            )

            sendChannelError(
                "GNSS_ERROR",
                exception.message ?: "Unable to start GNSS measurements."
            )
        }
    }

    private fun sendChannelError(
        code: String,
        message: String
    ) {
        runOnUiThread {
            eventSink?.error(
                code,
                message,
                null
            )
        }
    }

    private fun stopGnssMeasurements() {

        try {

            if (isGnssRegistered) {
                locationManager?.unregisterGnssMeasurementsCallback(
                    gnssCallback
                )

                Log.d(TAG, "GNSS CALLBACK UNREGISTERED")
            }

            if (isGnssStatusRegistered) {
                locationManager?.unregisterGnssStatusCallback(
                    gnssStatusCallback
                )

                Log.d(TAG, "GNSS STATUS CALLBACK UNREGISTERED")
            }

            if (isLocationUpdatesRequested) {
                locationManager?.removeUpdates(locationListener)

                Log.d(TAG, "GPS LOCATION UPDATES STOPPED")
            }

        } catch (exception: Exception) {

            Log.e(
                TAG,
                "GNSS STOP ERROR",
                exception
            )

        } finally {

            isLocationUpdatesRequested = false
            isGnssRegistered = false
            isGnssStatusRegistered = false
            satelliteCountUsedInFix = 0
        }
    }

    override fun onDestroy() {
        stopGnssMeasurements()
        super.onDestroy()
    }
}
