package com.athletiq.athletiq

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var poseController: PoseCameraController? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val controller = PoseCameraController(this, flutterEngine.dartExecutor.binaryMessenger)
        poseController = controller
        flutterEngine.platformViewsController.registry
            .registerViewFactory(CameraPreviewFactory.VIEW_TYPE, CameraPreviewFactory(controller))
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        poseController?.dispose()
        poseController = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        poseController?.onRequestPermissionsResult(requestCode, grantResults)
    }
}
