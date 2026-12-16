package com.example.baraka30

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.SurfaceTexture
import android.hardware.Camera
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Bundle
import android.view.*
import android.widget.*
import kotlin.math.*

/** Local viewfinder only. No recording, audio input, file output or network. */
@Suppress("DEPRECATION")
class QiblaCamera : Activity(), SensorEventListener, TextureView.SurfaceTextureListener {
    private lateinit var preview: TextureView
    private lateinit var guide: Guide
    private lateinit var sensors: SensorManager
    private var camera: Camera? = null
    private val matrix = FloatArray(9)
    private var declination = 0.0
    private var target = 0.0
    private var resumed = false
    private var am = false
    private val labels by lazy { PrayerWidget.labels(this) }
    private fun t(en:String,ethiopic:String) = labels.optString(en, if (am) ethiopic else en)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        am = intent.getBooleanExtra("am",false)
        target = intent.getDoubleExtra("bearing",Double.NaN)
        val lat = intent.getDoubleExtra("lat",Double.NaN)
        val lon = intent.getDoubleExtra("lon",Double.NaN)
        if(!target.isFinite() || lat !in -90.0..90.0 || lon !in -180.0..180.0) {
            finish()
            return
        }
        declination = GeomagneticField(lat.toFloat(),lon.toFloat(),0f,System.currentTimeMillis()).declination.toDouble()
        sensors = getSystemService(SENSOR_SERVICE) as SensorManager
        preview = TextureView(this).also { it.surfaceTextureListener=this }
        guide = Guide()
        val root = FrameLayout(this)
        root.setBackgroundColor(Color.rgb(7,19,44))
        root.addView(preview)
        root.addView(guide)
        val d=resources.displayMetrics.density
        root.addView(Button(this).apply {
            text=t("Close camera","ካሜራ ዝጋ")
            setOnClickListener { finish() }
        },FrameLayout.LayoutParams(-2,-2,Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply { bottomMargin=(48*d).toInt() })
        setContentView(root)
        if(checkSelfPermission(Manifest.permission.CAMERA)!=PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.CAMERA),88)
        }
    }

    override fun onRequestPermissionsResult(code:Int,permissions:Array<out String>,results:IntArray) {
        super.onRequestPermissionsResult(code,permissions,results)
        if(code!=88)return
        if(results.firstOrNull()==PackageManager.PERMISSION_GRANTED) start()
        else guide.show(t("Camera permission needed","የካሜራ ፈቃድ ያስፈልጋል"))
    }

    override fun onResume(){ super.onResume();resumed=true;if(::preview.isInitialized)start() }
    override fun onPause(){resumed=false;stop();super.onPause()}
    override fun onSurfaceTextureAvailable(s:SurfaceTexture,w:Int,h:Int)=start()
    override fun onSurfaceTextureDestroyed(s:SurfaceTexture):Boolean{stop();return true}
    override fun onSurfaceTextureUpdated(s:SurfaceTexture){}
    override fun onSurfaceTextureSizeChanged(s:SurfaceTexture,w:Int,h:Int){stop();start()}

    private fun start(){
        if(!resumed || camera!=null || !preview.isAvailable ||
            checkSelfPermission(Manifest.permission.CAMERA)!=PackageManager.PERMISSION_GRANTED)return
        try {
            val sensor=sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
                ?: sensors.getDefaultSensor(Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR)
            if(sensor==null || !sensors.registerListener(this,sensor,SensorManager.SENSOR_DELAY_UI)) {
                guide.show(t("Compass unavailable","ኮምፓስ አይገኝም"))
                return
            }
            val info=Camera.CameraInfo()
            val id=(0 until Camera.getNumberOfCameras()).first {
                Camera.getCameraInfo(it,info)
                info.facing==Camera.CameraInfo.CAMERA_FACING_BACK
            }
            val cam=Camera.open(id)
            camera=cam
            val angle=(info.orientation-windowManager.defaultDisplay.rotation*90+360)%360
            cam.setDisplayOrientation(angle)
            val params=cam.parameters
            val dims=params.previewSize
            val rotated=angle%180!=0
            val w=if(rotated)dims.height else dims.width
            val h=if(rotated)dims.width else dims.height
            val scale=max(preview.width.toFloat()/w,preview.height.toFloat()/h)
            preview.setTransform(Matrix().apply {
                setScale(w*scale/preview.width,h*scale/preview.height,preview.width/2f,preview.height/2f)
            })
            val fov=if(rotated)params.verticalViewAngle else params.horizontalViewAngle
            guide.focal=w*scale/2f/tan(Math.toRadians(fov.toDouble()/2)).toFloat()
            cam.setPreviewTexture(preview.surfaceTexture)
            cam.startPreview()
            guide.show(t("Finding north…","ሰሜንን በመፈለግ ላይ…"))
        } catch(_:Exception){
            stop()
            guide.show(t("Camera unavailable","ካሜራ አይገኝም"))
        }
    }

    private fun stop(){
        if(::sensors.isInitialized)sensors.unregisterListener(this)
        camera?.release()
        camera=null
        if(::guide.isInitialized)guide.removeCallbacks(expire)
    }
    private val expire=Runnable { guide.show(t("Waiting for compass","ኮምፓሱን በመጠበቅ ላይ")) }
    override fun onAccuracyChanged(sensor:Sensor?,accuracy:Int){}
    override fun onSensorChanged(event:SensorEvent){
        if(camera==null || !resumed)return
        guide.removeCallbacks(expire)
        guide.postDelayed(expire,2500)
        SensorManager.getRotationMatrixFromVector(matrix,event.values)
        // Rear optical axis is -Z. Project into world east/north, not device +Y.
        val up=when(windowManager.defaultDisplay.rotation){
            Surface.ROTATION_90 -> -matrix[6]
            Surface.ROTATION_180 -> -matrix[7]
            Surface.ROTATION_270 -> matrix[6]
            else -> matrix[7]
        }
        if(up<.95f) return guide.show(t("Hold phone upright","ስልኩን ቀጥ አድርገው ይያዙ"))
        val err=event.values.getOrNull(4) ?: -1f
        if(event.accuracy<SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM || err !in 0f..0.35f)
            return guide.show(t("Low accuracy · Calibrate","ኮምፓሱን ያስተካክሉ"))
        val heading=Math.toDegrees(atan2(-matrix[2].toDouble(),-matrix[5].toDouble()))+declination
        val delta=(target-heading+900)%360-180
        val label=if(abs(delta)<5 && err<=0.1746) t("Facing the Qibla","ወደ ቂብላ አቅጣጫ ነዎት")
          else if(abs(delta)<5) t("Check calibration","ኮምፓሱን ያረጋግጡ")
          else if(delta>0) t("Turn right","ወደ ቀኝ")+" "+abs(delta).roundToInt()+"°"
          else t("Turn left","ወደ ግራ")+" "+abs(delta).roundToInt()+"°"
        guide.show(label,delta)
    }

    private inner class Guide:View(this@QiblaCamera){
        val d=resources.displayMetrics.density
        val ink=Paint(Paint.ANTI_ALIAS_FLAG).apply{textAlign=Paint.Align.CENTER;textSize=18*d}
        var focal=0f
        var message=""
        var offset:Double?=null
        fun show(label:String,delta:Double?=null){
            message=label
            offset=delta
            if(contentDescription!=label)contentDescription=label
            invalidate()
        }
        override fun onDraw(c:Canvas){
            val x=width/2f
            val y=height/2f
            ink.color=Color.argb(210,7,19,44)
            c.drawRoundRect(12*d,54*d,width-12*d,119*d,20*d,20*d,ink)
            ink.color=Color.WHITE
            c.drawText(message,x,94*d,ink)
            val delta=offset ?:return
            ink.strokeWidth=2*d
            ink.setShadowLayer(4*d,0f,d,Color.BLACK)
            c.drawLine(x,y-74*d,x,y+74*d,ink)
            val limit=max(x-26*d,0f)
            val cx=x+(focal*tan(Math.toRadians(delta.coerceIn(-85.0,85.0))).toFloat()).coerceIn(-limit,limit)
            ink.color=Color.rgb(255,214,131)
            c.drawLine(cx,y-60*d,cx,y+60*d,ink)
            c.drawCircle(cx,y,22*d,ink)
            ink.color=Color.rgb(11,22,42)
            c.drawRect(cx-11*d,y-10*d,cx+11*d,y+10*d,ink)
            ink.color=Color.rgb(255,214,131)
            c.drawLine(cx-11*d,y-5*d,cx+11*d,y-5*d,ink)
        }
    }
}
