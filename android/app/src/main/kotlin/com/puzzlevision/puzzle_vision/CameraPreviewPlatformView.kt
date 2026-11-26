package com.puzzlevision.puzzle_vision

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.hardware.Camera
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.View
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.File
import java.io.IOException
import java.util.concurrent.Executor

@Suppress("DEPRECATION")
internal class CameraPreviewFactory(
    private val activity: Activity,
    private val captureDirectory: File,
    private val imageExecutor: Executor,
    private val reportError: (String) -> Unit
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    private var activeView: CameraPreviewPlatformView? = null

    override fun create(
        context: android.content.Context,
        viewId: Int,
        args: Any?
    ): PlatformView {
        return CameraPreviewPlatformView(
            activity,
            captureDirectory,
            imageExecutor,
            reportError,
            onCreated = { view -> activeView = view },
            onDisposed = ::clear
        )
    }

    fun takePicture(result: MethodChannel.Result) {
        val view = activeView
        if (view == null) {
            result.error("camera_unavailable", "The camera preview is not ready.", null)
        } else {
            view.takePicture(result)
        }
    }

    fun clear(view: CameraPreviewPlatformView) {
        if (activeView === view) activeView = null
    }
}

@Suppress("DEPRECATION")
internal class CameraPreviewPlatformView(
    private val activity: Activity,
    private val captureDirectory: File,
    private val imageExecutor: Executor,
    private val reportError: (String) -> Unit,
    onCreated: (CameraPreviewPlatformView) -> Unit,
    private val onDisposed: (CameraPreviewPlatformView) -> Unit
) : PlatformView, SurfaceHolder.Callback {
    private val preview = SurfaceView(activity)
    private var camera: Camera? = null
    private var disposed = false

    init {
        preview.holder.addCallback(this)
        preview.keepScreenOn = true
        onCreated(this)
    }

    override fun getView(): View = preview

    override fun surfaceCreated(holder: SurfaceHolder) {
        if (ContextCompat.checkSelfPermission(
                activity,
                Manifest.permission.CAMERA
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            reportError("Camera permission is required to show the preview.")
            return
        }
        var openedCamera: Camera? = null
        try {
            val activeCamera = Camera.open()
            openedCamera = activeCamera
            activeCamera.setDisplayOrientation(90)
            activeCamera.parameters = activeCamera.parameters.apply {
                if (supportedFocusModes.contains(Camera.Parameters.FOCUS_MODE_CONTINUOUS_PICTURE)) {
                    focusMode = Camera.Parameters.FOCUS_MODE_CONTINUOUS_PICTURE
                }
                setRotation(90)
            }
            activeCamera.setPreviewDisplay(holder)
            activeCamera.startPreview()
            camera = activeCamera
        } catch (error: Exception) {
            openedCamera?.release()
            camera = null
            reportError(error.message ?: "Could not open the device camera.")
        }
    }

    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
        val activeCamera = camera ?: return
        try {
            activeCamera.stopPreview()
            activeCamera.setPreviewDisplay(holder)
            activeCamera.startPreview()
        } catch (error: Exception) {
            reportError(error.message ?: "Could not refresh the camera preview.")
        }
    }

    override fun surfaceDestroyed(holder: SurfaceHolder) {
        releaseCamera()
    }

    fun takePicture(result: MethodChannel.Result) {
        val activeCamera = camera
        if (activeCamera == null) {
            result.error("camera_unavailable", "The camera preview is not ready.", null)
            return
        }
        try {
            activeCamera.takePicture(null, null) { bytes, capturedCamera ->
                imageExecutor.execute {
                    try {
                        if (!captureDirectory.exists() && !captureDirectory.mkdirs()) {
                            throw IOException("Could not create the camera output directory.")
                        }
                        val output = File.createTempFile("puzzle_", ".jpg", captureDirectory)
                        output.writeBytes(bytes)
                        activity.runOnUiThread {
                            if (!disposed) {
                                try {
                                    capturedCamera.startPreview()
                                } catch (error: Exception) {
                                    reportError(
                                        error.message ?: "The camera preview could not restart."
                                    )
                                }
                            }
                            result.success(output.absolutePath)
                        }
                    } catch (error: Exception) {
                        activity.runOnUiThread {
                            if (!disposed) {
                                try {
                                    capturedCamera.startPreview()
                                } catch (_: Exception) {
                                    reportError("The camera preview could not restart.")
                                }
                            }
                            result.error(
                                "capture_failed",
                                error.message ?: "Could not save the camera image.",
                                null
                            )
                        }
                    }
                }
            }
        } catch (error: Exception) {
            result.error(
                "capture_failed",
                error.message ?: "Could not capture the camera image.",
                null
            )
        }
    }

    override fun dispose() {
        disposed = true
        preview.holder.removeCallback(this)
        preview.keepScreenOn = false
        releaseCamera()
        onDisposed(this)
    }

    private fun releaseCamera() {
        camera?.run {
            try {
                stopPreview()
            } catch (_: Exception) {
                reportError("The camera preview did not stop cleanly.")
            }
            release()
        }
        camera = null
    }
}
