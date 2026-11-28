package com.athletiq.athletiq

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.display.DisplayManager
import android.graphics.Bitmap
import android.graphics.Matrix
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.util.Size
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.framework.image.MPImage
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.core.Delegate
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.poselandmarker.PoseLandmarker
import com.google.mediapipe.tasks.vision.poselandmarker.PoseLandmarkerResult
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Owns the live camera + MediaPipe Pose Landmarker pipeline.
 *
 * Pipeline:
 *   CameraX Preview      -> PreviewView (embedded in Flutter as a platform view)
 *   CameraX ImageAnalysis -> RGBA bitmap -> rotated upright -> PoseLandmarker.detectAsync
 *   PoseLandmarker result -> compact Float64 arrays -> EventChannel -> Flutter
 *
 * Only landmarks cross the platform channel; raw frames never leave native code.
 * At most one inference is in flight at a time (frames arriving meanwhile are dropped),
 * and ImageAnalysis uses KEEP_ONLY_LATEST so the camera never queues stale frames.
 */
class PoseCameraController(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        private const val TAG = "PoseCameraController"
        const val METHOD_CHANNEL = "com.athletiq/pose_control"
        const val EVENT_CHANNEL = "com.athletiq/pose_landmarks"
        const val PERMISSION_REQUEST_CODE = 4021
        private const val MODEL_ASSET = "pose_landmarker_full.task"
        private const val NUM_LANDMARKS = 33

        // Frame size fed to MediaPipe. BlazePose resizes internally to 256x256,
        // so larger frames only add conversion cost.
        private val ANALYSIS_TARGET = Size(640, 480)
    }

    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    private val mainHandler = Handler(Looper.getMainLooper())

    /** Single background thread: model loading, frame conversion and inference submission. */
    private val analysisExecutor: ExecutorService = Executors.newSingleThreadExecutor()

    private var eventSink: EventChannel.EventSink? = null
    private var previewView: PreviewView? = null
    private var cameraProvider: ProcessCameraProvider? = null
    private var previewUseCase: Preview? = null
    private var analysisUseCase: ImageAnalysis? = null

    private val displayManager by lazy {
        activity.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
    }

    /**
     * MainActivity handles orientation changes itself (configChanges), so it is
     * not recreated on rotation. Without this listener the camera would keep its
     * initial rotation and MediaPipe would receive frames rotated by 90° after
     * the phone is turned to landscape (e.g. for push-ups).
     */
    private val displayListener = object : DisplayManager.DisplayListener {
        override fun onDisplayAdded(displayId: Int) {}
        override fun onDisplayRemoved(displayId: Int) {}
        override fun onDisplayChanged(displayId: Int) {
            val rotation = previewView?.display?.rotation ?: return
            previewUseCase?.targetRotation = rotation
            analysisUseCase?.targetRotation = rotation
        }
    }
    private var displayListenerRegistered = false
    private var pendingPermissionResult: MethodChannel.Result? = null

    @Volatile private var poseLandmarker: PoseLandmarker? = null
    @Volatile private var useFrontCamera = true
    @Volatile private var lastTimestampMs = 0L

    /** False while paused/stopped: frames are dropped without inference. */
    private val isAnalyzing = AtomicBoolean(false)

    /** Guards against overlapping inference calls. */
    private val inferenceInFlight = AtomicBoolean(false)

    private var detectionConfidence = 0.5f
    private var presenceConfidence = 0.5f
    private var trackingConfidence = 0.5f

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
    }

    // ─── Platform view hooks ──────────────────────────────────────────────────

    fun attachPreview(view: PreviewView) {
        previewView = view
    }

    fun detachPreview(view: PreviewView) {
        if (previewView === view) {
            stop()
            previewView = null
        }
    }

    // ─── MethodChannel ────────────────────────────────────────────────────────

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkCameraPermission" -> result.success(hasCameraPermission())
            "requestCameraPermission" -> requestCameraPermission(result)
            "startPoseDetection" -> {
                useFrontCamera = call.argument<String>("lensFacing") != "back"
                call.argument<Double>("minDetectionConfidence")?.let { detectionConfidence = it.toFloat() }
                call.argument<Double>("minPresenceConfidence")?.let { presenceConfidence = it.toFloat() }
                call.argument<Double>("minTrackingConfidence")?.let { trackingConfidence = it.toFloat() }
                start(result)
            }
            "stopPoseDetection" -> {
                stop()
                result.success(null)
            }
            "pauseAnalysis" -> {
                isAnalyzing.set(false)
                result.success(null)
            }
            "resumeAnalysis" -> {
                isAnalyzing.set(poseLandmarker != null)
                result.success(null)
            }
            "switchCamera" -> {
                useFrontCamera = !useFrontCamera
                val view = previewView
                if (view == null || poseLandmarker == null) {
                    result.success(mapOf("mirrored" to useFrontCamera))
                } else {
                    bindCamera(view, result)
                }
            }
            else -> result.notImplemented()
        }
    }

    // ─── EventChannel ─────────────────────────────────────────────────────────

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    // ─── Permissions ──────────────────────────────────────────────────────────

    private fun hasCameraPermission(): Boolean =
        ContextCompat.checkSelfPermission(activity, Manifest.permission.CAMERA) ==
            PackageManager.PERMISSION_GRANTED

    private fun requestCameraPermission(result: MethodChannel.Result) {
        if (hasCameraPermission()) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.error("PERMISSION_IN_PROGRESS", "A camera permission request is already running.", null)
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.CAMERA),
            PERMISSION_REQUEST_CODE,
        )
    }

    /** Forwarded from MainActivity.onRequestPermissionsResult. */
    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != PERMISSION_REQUEST_CODE) return
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingPermissionResult?.success(granted)
        pendingPermissionResult = null
    }

    // ─── Start / stop ─────────────────────────────────────────────────────────

    private fun start(result: MethodChannel.Result) {
        if (!hasCameraPermission()) {
            result.error("PERMISSION_DENIED", "Camera permission has not been granted.", null)
            return
        }
        val view = previewView
        if (view == null) {
            result.error("NO_PREVIEW", "Camera preview view has not been created yet.", null)
            return
        }

        // Model loading reads a ~9 MB asset; keep it off the UI thread.
        analysisExecutor.execute {
            try {
                poseLandmarker?.close()
                poseLandmarker = createPoseLandmarker()
            } catch (e: Exception) {
                Log.e(TAG, "Failed to load pose model", e)
                mainHandler.post {
                    result.error("MODEL_LOAD_FAILED", "Could not load $MODEL_ASSET: ${e.message}", null)
                }
                return@execute
            }
            mainHandler.post { bindCamera(view, result) }
        }
    }

    private fun createPoseLandmarker(): PoseLandmarker {
        val baseOptions = BaseOptions.builder()
            .setModelAssetPath(MODEL_ASSET)
            .setDelegate(Delegate.CPU)
            .build()
        val options = PoseLandmarker.PoseLandmarkerOptions.builder()
            .setBaseOptions(baseOptions)
            .setRunningMode(RunningMode.LIVE_STREAM)
            .setNumPoses(1)
            .setMinPoseDetectionConfidence(detectionConfidence)
            .setMinPosePresenceConfidence(presenceConfidence)
            .setMinTrackingConfidence(trackingConfidence)
            .setResultListener { result: PoseLandmarkerResult, input: MPImage -> onPoseResult(result, input) }
            .setErrorListener { error: RuntimeException -> onPoseError(error) }
            .build()
        return PoseLandmarker.createFromOptions(activity, options)
    }

    /** Must run on the main thread. Rebinding is also how the camera is switched. */
    private fun bindCamera(view: PreviewView, result: MethodChannel.Result) {
        val future = ProcessCameraProvider.getInstance(activity)
        future.addListener({
            try {
                val provider = future.get()
                cameraProvider = provider

                // Preview and analysis share a 4:3 aspect ratio so they cover the
                // same field of view; Flutter maps landmarks with the same
                // centre-crop ("cover") transform PreviewView.FILL_CENTER uses.
                val aspect = AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY
                val preview = Preview.Builder()
                    .setResolutionSelector(ResolutionSelector.Builder().setAspectRatioStrategy(aspect).build())
                    .build()
                    .also { it.setSurfaceProvider(view.surfaceProvider) }

                val analysis = ImageAnalysis.Builder()
                    .setResolutionSelector(
                        ResolutionSelector.Builder()
                            .setAspectRatioStrategy(aspect)
                            .setResolutionStrategy(
                                ResolutionStrategy(
                                    ANALYSIS_TARGET,
                                    ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                                )
                            )
                            .build()
                    )
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                    .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888)
                    .build()
                analysis.setAnalyzer(analysisExecutor) { proxy -> analyzeFrame(proxy) }

                var front = useFrontCamera
                if (front && !provider.hasCamera(CameraSelector.DEFAULT_FRONT_CAMERA)) front = false
                if (!front && !provider.hasCamera(CameraSelector.DEFAULT_BACK_CAMERA)) {
                    if (provider.hasCamera(CameraSelector.DEFAULT_FRONT_CAMERA)) front = true
                    else throw IllegalStateException("No camera available on this device.")
                }
                useFrontCamera = front
                val selector = if (front) CameraSelector.DEFAULT_FRONT_CAMERA else CameraSelector.DEFAULT_BACK_CAMERA

                view.display?.rotation?.let {
                    preview.targetRotation = it
                    analysis.targetRotation = it
                }

                provider.unbindAll()
                // Bound to the activity lifecycle: CameraX releases the camera when
                // the app goes to the background and reopens it on return.
                provider.bindToLifecycle(activity as LifecycleOwner, selector, preview, analysis)
                previewUseCase = preview
                analysisUseCase = analysis
                if (!displayListenerRegistered) {
                    displayManager.registerDisplayListener(displayListener, mainHandler)
                    displayListenerRegistered = true
                }

                inferenceInFlight.set(false)
                isAnalyzing.set(true)
                result.success(mapOf("mirrored" to front, "lensFacing" to if (front) "front" else "back"))
            } catch (e: Exception) {
                Log.e(TAG, "Camera bind failed", e)
                result.error("CAMERA_BIND_FAILED", e.message ?: "Unable to open the camera.", null)
            }
        }, ContextCompat.getMainExecutor(activity))
    }

    fun stop() {
        isAnalyzing.set(false)
        if (displayListenerRegistered) {
            displayManager.unregisterDisplayListener(displayListener)
            displayListenerRegistered = false
        }
        previewUseCase = null
        analysisUseCase = null
        try {
            cameraProvider?.unbindAll()
        } catch (e: Exception) {
            Log.w(TAG, "unbindAll failed", e)
        }
        // Close the model on the analysis thread so it can't race an in-progress frame.
        if (!analysisExecutor.isShutdown) {
            analysisExecutor.execute {
                poseLandmarker?.close()
                poseLandmarker = null
                inferenceInFlight.set(false)
            }
        }
    }

    fun dispose() {
        stop()
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        analysisExecutor.shutdown()
    }

    // ─── Frame processing (analysis thread) ──────────────────────────────────

    private fun analyzeFrame(proxy: ImageProxy) {
        val landmarker = poseLandmarker
        if (!isAnalyzing.get() || landmarker == null || !inferenceInFlight.compareAndSet(false, true)) {
            proxy.close()
            return
        }

        val bitmap: Bitmap
        val rotation: Int
        try {
            rotation = proxy.imageInfo.rotationDegrees
            bitmap = proxy.toBitmap()
        } catch (e: Exception) {
            inferenceInFlight.set(false)
            emitError("Frame conversion failed: ${e.message}")
            return
        } finally {
            proxy.close()
        }

        try {
            // Rotate to upright so landmark coordinates match what the user sees.
            // Mirroring for the front camera is applied in Flutter at draw time, so
            // MediaPipe's anatomical left/right labels stay correct.
            val upright = if (rotation != 0) {
                val m = Matrix().apply { postRotate(rotation.toFloat()) }
                Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, m, true)
            } else bitmap

            var ts = SystemClock.uptimeMillis()
            if (ts <= lastTimestampMs) ts = lastTimestampMs + 1 // MediaPipe needs strictly increasing timestamps
            lastTimestampMs = ts

            landmarker.detectAsync(BitmapImageBuilder(upright).build(), ts)
        } catch (e: Exception) {
            inferenceInFlight.set(false)
            emitError("Pose inference failed: ${e.message}")
        }
    }

    private fun onPoseResult(result: PoseLandmarkerResult, input: MPImage) {
        inferenceInFlight.set(false)
        if (!isAnalyzing.get()) return

        val now = SystemClock.uptimeMillis()
        val base = hashMapOf<String, Any>(
            "timestampMs" to result.timestampMs(),
            "inferenceMs" to (now - result.timestampMs()),
            "imageWidth" to input.width,
            "imageHeight" to input.height,
            "mirrored" to useFrontCamera,
        )

        val poses = result.landmarks()
        if (poses.isEmpty() || poses[0].size < NUM_LANDMARKS) {
            base["type"] = "noPose"
            emit(base)
            return
        }

        // Normalized image landmarks: [x, y, z, visibility, presence] * 33
        val norm = DoubleArray(NUM_LANDMARKS * 5)
        poses[0].forEachIndexed { i, lm ->
            if (i >= NUM_LANDMARKS) return@forEachIndexed
            val o = i * 5
            norm[o] = lm.x().toDouble()
            norm[o + 1] = lm.y().toDouble()
            norm[o + 2] = lm.z().toDouble()
            norm[o + 3] = lm.visibility().orElse(0f).toDouble()
            norm[o + 4] = lm.presence().orElse(0f).toDouble()
        }

        // World landmarks (metres, hip-centred). Used for joint angles because
        // they are not distorted by the image aspect ratio.
        val worldList = result.worldLandmarks()
        val world = DoubleArray(NUM_LANDMARKS * 3)
        if (worldList.isNotEmpty()) {
            worldList[0].forEachIndexed { i, lm ->
                if (i >= NUM_LANDMARKS) return@forEachIndexed
                val o = i * 3
                world[o] = lm.x().toDouble()
                world[o + 1] = lm.y().toDouble()
                world[o + 2] = lm.z().toDouble()
            }
        }

        base["type"] = "pose"
        base["landmarks"] = norm
        base["worldLandmarks"] = world
        emit(base)
    }

    private fun onPoseError(error: RuntimeException) {
        inferenceInFlight.set(false)
        Log.e(TAG, "MediaPipe error", error)
        emitError(error.message ?: "MediaPipe error")
    }

    private fun emitError(message: String) {
        emit(hashMapOf("type" to "error", "message" to message))
    }

    private fun emit(event: Map<String, Any>) {
        mainHandler.post { eventSink?.success(event) }
    }
}
