package com.athletiq.athletiq

import android.content.Context
import android.view.View
import android.view.ViewGroup
import androidx.camera.view.PreviewView
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/**
 * Creates the native CameraX PreviewView that Flutter embeds via
 * AndroidView(viewType: 'athletiq_camera_preview').
 */
class CameraPreviewFactory(
    private val controller: PoseCameraController,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    companion object {
        const val VIEW_TYPE = "athletiq_camera_preview"
    }

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val previewView = PreviewView(context).apply {
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
            )
            // TextureView-backed so it composes correctly inside Flutter.
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            // Centre-crop; Flutter's skeleton painter uses the same transform.
            scaleType = PreviewView.ScaleType.FILL_CENTER
        }
        controller.attachPreview(previewView)

        return object : PlatformView {
            override fun getView(): View = previewView
            override fun dispose() = controller.detachPreview(previewView)
        }
    }
}
