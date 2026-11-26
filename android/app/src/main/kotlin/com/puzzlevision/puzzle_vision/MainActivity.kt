package com.puzzlevision.puzzle_vision

import android.app.Activity
import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.ColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.Matrix
import android.graphics.Paint
import android.net.Uri
import android.os.Bundle
import android.provider.MediaStore
import androidx.core.content.FileProvider
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "puzzlevision/scanner"
        private const val CAMERA_REQUEST = 4101
        private const val GALLERY_REQUEST = 4102
        private const val CAMERA_PERMISSION_REQUEST = 4103
        private const val MAX_IMAGE_DIMENSION = 2048
    }

    private val imageExecutor = Executors.newSingleThreadExecutor()
    private var pendingImageResult: MethodChannel.Result? = null
    private var pendingCameraPermissionResult: MethodChannel.Result? = null
    private var cameraOutputFile: File? = null
    private lateinit var cameraPreviewFactory: CameraPreviewFactory

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        cameraPreviewFactory = CameraPreviewFactory(
            this,
            File(cacheDir, "captures"),
            imageExecutor
        ) { message ->
            channel.invokeMethod("cameraPreviewError", message)
        }
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "puzzlevision/cameraPreview",
            cameraPreviewFactory
        )
        channel
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPuzzleVisionDataPath" -> {
                        val directory = File(filesDir, "puzzlevision")
                        if (!directory.exists() && !directory.mkdirs()) {
                            result.error(
                                "storage_unavailable",
                                "Could not create local app storage.",
                                null
                            )
                        } else {
                            result.success(directory.absolutePath)
                        }
                    }
                    "clearPuzzleImageCache" -> {
                        clearPuzzleImages(result)
                    }
                    "clearPuzzleImagesAndCache" -> clearPuzzleImages(result)
                    "retainPuzzleImage" -> retainPuzzleImage(call, result)
                    "deletePuzzleImage" -> deletePuzzleImage(call, result)
                    "captureImage" -> launchCamera(result)
                    "requestCameraPermission" -> requestCameraPermission(result)
                    "takeEmbeddedPhoto" -> cameraPreviewFactory.takePicture(result)
                    "pickImage" -> launchGallery(result)
                    "rotateImage" -> transformImage(call, result) { bitmap ->
                        val matrix = Matrix().apply { postRotate(90f) }
                        Bitmap.createBitmap(
                            bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true
                        )
                    }
                    "enhanceImage" -> transformImage(call, result, ::enhance)
                    "perspective" -> transformImage(call, result) { bitmap ->
                        perspective(bitmap, call.argument("corners"))
                    }
                    "recognizeSudoku" -> recognizeSudoku(call, result)
                    "recognizeWordSearch" -> recognizeWordSearch(call, result)
                    "autoDetectPuzzle" -> autoDetectPuzzle(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestCameraPermission(result: MethodChannel.Result) {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        if (pendingCameraPermissionResult != null) {
            result.error("busy", "A camera permission request is already active.", null)
            return
        }
        pendingCameraPermissionResult = result
        requestPermissions(
            arrayOf(Manifest.permission.CAMERA),
            CAMERA_PERMISSION_REQUEST
        )
    }

    @Deprecated("The Flutter host uses the activity result callback.")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != CAMERA_PERMISSION_REQUEST) return
        val result = pendingCameraPermissionResult ?: return
        pendingCameraPermissionResult = null
        result.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
    }

    private fun autoDetectPuzzle(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result
    ) {
        val path = call.argument<String>("path")
        if (path == null) {
            result.error("invalid_image", "The image path is missing.", null)
            return
        }
        val source = try {
            File(path).canonicalFile
        } catch (error: IOException) {
            result.error("invalid_image", "The selected image path is invalid.", null)
            return
        }
        if (!isCachedFile(source)) {
            result.error("invalid_image", "The image is not available in app storage.", null)
            return
        }

        imageExecutor.execute {
            val startedAt = android.os.SystemClock.elapsedRealtimeNanos()
            val heapBefore = android.os.Debug.getNativeHeapAllocatedSize()
            var sudoku: Map<String, Any>? = null
            var wordSearch: Map<String, Any>? = null
            var sudokuError: Exception? = null
            var wordSearchError: Exception? = null
            try {
                sudoku = SudokuRecognizer().recognize(source)
            } catch (error: Exception) {
                sudokuError = error
            }
            try {
                wordSearch = WordSearchRecognizer().recognize(source)
            } catch (error: Exception) {
                wordSearchError = error
            }
            if (sudoku == null && wordSearch == null) {
                val message = listOfNotNull(
                    sudokuError?.message,
                    wordSearchError?.message
                ).distinct().joinToString(" ")
                runOnUiThread {
                    result.error(
                        "recognition_failed",
                        message.ifBlank { "Could not identify a puzzle grid." },
                        null
                    )
                }
                return@execute
            }

            val selectedType = inferPuzzleType(sudoku, wordSearch)
            val detection = when (selectedType) {
                "sudoku" -> sudoku
                "wordSearch" -> wordSearch
                else -> null
            }
            val response = mapOf(
                "type" to selectedType,
                "detection" to detection,
                "sudoku" to sudoku,
                "wordSearch" to wordSearch,
                "processingTimeMs" to
                    (android.os.SystemClock.elapsedRealtimeNanos() - startedAt) /
                        1_000_000.0,
                "heapUsedBeforeBytes" to heapBefore,
                "heapUsedAfterBytes" to android.os.Debug.getNativeHeapAllocatedSize()
            )
            runOnUiThread { result.success(response) }
        }
    }

    private fun inferPuzzleType(
        sudoku: Map<String, Any>?,
        wordSearch: Map<String, Any>?
    ): String {
        if (sudoku == null) return "wordSearch"
        if (wordSearch == null) return "sudoku"

        val digitCount = sudoku["recognizedDigits"] as? Int ?: 0
        val sudokuConfidence = sudoku["confidence"] as? Double ?: 0.0
        val letters = wordSearch["recognizedLetters"] as? Int ?: 0
        val rows = wordSearch["rows"] as? Int ?: 0
        val columns = wordSearch["columns"] as? Int ?: 0
        val words = (wordSearch["words"] as? List<*>)?.size ?: 0
        val sudokuEvidence = digitCount >= 12 && sudokuConfidence >= 0.35
        val wordSearchEvidence = words >= 2 ||
            (rows != 9 || columns != 9) && letters >= rows * columns / 2
        return when {
            sudokuEvidence && !wordSearchEvidence -> "sudoku"
            wordSearchEvidence && !sudokuEvidence -> "wordSearch"
            else -> "ambiguous"
        }
    }

    private fun recognizeSudoku(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result
    ) {
        val path = call.argument<String>("path")
        if (path == null) {
            result.error("invalid_image", "The image path is missing.", null)
            return
        }
        val source = File(path).canonicalFile
        if (!isCachedFile(source)) {
            result.error("invalid_image", "The image is not available in app storage.", null)
            return
        }

        imageExecutor.execute {
            try {
                val detection = SudokuRecognizer().recognize(source)
                runOnUiThread { result.success(detection) }
            } catch (error: Exception) {
                runOnUiThread {
                    result.error(
                        "recognition_failed",
                        error.message ?: "Could not recognize a Sudoku grid.",
                        null
                    )
                }
            }
        }
    }

    private fun recognizeWordSearch(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result
    ) {
        val path = call.argument<String>("path")
        if (path == null) {
            result.error("invalid_image", "The image path is missing.", null)
            return
        }
        val source = File(path).canonicalFile
        if (!isCachedFile(source)) {
            result.error("invalid_image", "The image is not available in app storage.", null)
            return
        }

        imageExecutor.execute {
            try {
                val detection = WordSearchRecognizer().recognize(source)
                runOnUiThread { result.success(detection) }
            } catch (error: Exception) {
                runOnUiThread {
                    result.error(
                        "recognition_failed",
                        error.message ?: "Could not recognize a Word Search grid.",
                        null
                    )
                }
            }
        }
    }

    private fun retainPuzzleImage(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result
    ) {
        val path = call.argument<String>("path")
        val id = call.argument<String>("id")
        if (path == null || id == null || !id.matches(Regex("[A-Za-z0-9_-]{1,80}"))) {
            result.error("invalid_image", "The image or record identifier is invalid.", null)
            return
        }
        val source = try {
            File(path).canonicalFile
        } catch (error: IOException) {
            result.error("invalid_image", "The selected image path is invalid.", null)
            return
        }
        if (!isCachedFile(source)) {
            result.error("invalid_image", "The image is not available in app storage.", null)
            return
        }
        imageExecutor.execute {
            try {
                val directory = File(filesDir, "puzzlevision/images")
                if (!directory.exists() && !directory.mkdirs()) {
                    throw IOException("Could not create persistent image storage.")
                }
                val destination = File(directory, "$id.img")
                source.copyTo(destination, overwrite = true)
                runOnUiThread { result.success(destination.canonicalPath) }
            } catch (error: Exception) {
                runOnUiThread {
                    result.error(
                        "image_retention_failed",
                        error.message ?: "Could not retain the original puzzle image.",
                        null
                    )
                }
            }
        }
    }

    private fun deletePuzzleImage(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result
    ) {
        val path = call.argument<String>("path")
        if (path == null) {
            result.error("invalid_image", "The retained image path is missing.", null)
            return
        }
        val image = try {
            File(path).canonicalFile
        } catch (error: IOException) {
            result.error("invalid_image", "The retained image path is invalid.", null)
            return
        }
        val imageDirectory = File(filesDir, "puzzlevision/images").canonicalFile
        if (image.parentFile != imageDirectory) {
            result.error("invalid_image", "The image is outside PuzzleVision storage.", null)
            return
        }
        imageExecutor.execute {
            val deleted = !image.exists() || image.delete()
            runOnUiThread {
                if (deleted) {
                    result.success(null)
                } else {
                    result.error(
                        "storage_cleanup_failed",
                        "Could not remove the saved image.",
                        null
                    )
                }
            }
        }
    }

    private fun clearPuzzleImages(result: MethodChannel.Result) {
        imageExecutor.execute {
            var removed = true
            listOf("captures", "imports", "edited").forEach { name ->
                val directory = File(cacheDir, name)
                if (directory.exists() && !directory.deleteRecursively()) removed = false
            }
            val persistentImages = File(filesDir, "puzzlevision/images")
            if (persistentImages.exists() && !persistentImages.deleteRecursively()) {
                removed = false
            }
            runOnUiThread {
                if (removed) {
                    result.success(null)
                } else {
                    result.error(
                        "storage_cleanup_failed",
                        "Could not remove all cached or retained puzzle images.",
                        null
                    )
                }
            }
        }
    }

    private fun launchCamera(result: MethodChannel.Result) {
        if (pendingImageResult != null) {
            result.error("busy", "Another image request is already active.", null)
            return
        }
        try {
            val directory = File(cacheDir, "captures")
            if (!directory.exists() && !directory.mkdirs()) {
                throw IOException("Could not create the camera output directory.")
            }
            val output = File.createTempFile("puzzle_", ".jpg", directory)
            val uri = FileProvider.getUriForFile(
                this, "$packageName.fileprovider", output
            )
            val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                putExtra(MediaStore.EXTRA_OUTPUT, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
            }
            pendingImageResult = result
            cameraOutputFile = output
            startActivityForResult(intent, CAMERA_REQUEST)
        } catch (error: Exception) {
            cameraOutputFile?.delete()
            cameraOutputFile = null
            result.error("camera_unavailable", error.message, null)
        }
    }

    private fun launchGallery(result: MethodChannel.Result) {
        if (pendingImageResult != null) {
            result.error("busy", "Another image request is already active.", null)
            return
        }
        try {
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "image/*"
            }
            pendingImageResult = result
            startActivityForResult(intent, GALLERY_REQUEST)
        } catch (error: Exception) {
            pendingImageResult = null
            result.error("gallery_unavailable", error.message, null)
        }
    }

    @Deprecated("The Flutter host uses the activity result callback.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != CAMERA_REQUEST && requestCode != GALLERY_REQUEST) return

        val result = pendingImageResult ?: return
        pendingImageResult = null

        if (resultCode != Activity.RESULT_OK) {
            cameraOutputFile?.delete()
            cameraOutputFile = null
            result.success(null)
            return
        }

        if (requestCode == CAMERA_REQUEST) {
            val output = cameraOutputFile
            cameraOutputFile = null
            if (output == null || !output.exists() || output.length() == 0L) {
                result.error("capture_failed", "The camera did not save an image.", null)
            } else {
                result.success(output.absolutePath)
            }
            return
        }

        val uri = data?.data
        if (uri == null) {
            result.error("image_unavailable", "No image was returned by the picker.", null)
            return
        }
        copyPickedImage(uri, result)
    }

    private fun copyPickedImage(uri: Uri, result: MethodChannel.Result) {
        imageExecutor.execute {
            try {
                val directory = File(cacheDir, "imports")
                if (!directory.exists() && !directory.mkdirs()) {
                    throw IOException("Could not create the image import directory.")
                }
                val destination = File.createTempFile("puzzle_", ".img", directory)
                contentResolver.openInputStream(uri).use { input ->
                    if (input == null) throw IOException("Could not read the selected image.")
                    FileOutputStream(destination).use { output -> input.copyTo(output) }
                }
                runOnUiThread { result.success(destination.absolutePath) }
            } catch (error: Exception) {
                runOnUiThread {
                    result.error("import_failed", error.message, null)
                }
            }
        }
    }

    private fun isCachedFile(file: File): Boolean {
        val cachePrefix = cacheDir.canonicalPath + File.separator
        return file.isFile && file.canonicalPath.startsWith(cachePrefix)
    }

    private fun transformImage(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result,
        operation: (Bitmap) -> Bitmap
    ) {
        val path = call.argument<String>("path")
        if (path == null) {
            result.error("invalid_image", "The image path is missing.", null)
            return
        }
        val source = File(path).canonicalFile
        if (!isCachedFile(source)) {
            result.error("invalid_image", "The image is not available in app storage.", null)
            return
        }

        imageExecutor.execute {
            var input: Bitmap? = null
            var output: Bitmap? = null
            try {
                input = decodeScaledBitmap(source)
                output = operation(input)
                val directory = File(cacheDir, "edited")
                if (!directory.exists() && !directory.mkdirs()) {
                    throw IOException("Could not create the edited image directory.")
                }
                val destination = File.createTempFile("puzzle_edit_", ".jpg", directory)
                FileOutputStream(destination).use { stream ->
                    if (!output.compress(Bitmap.CompressFormat.JPEG, 92, stream)) {
                        throw IOException("Could not save the edited image.")
                    }
                }
                runOnUiThread { result.success(destination.absolutePath) }
            } catch (error: Exception) {
                runOnUiThread { result.error("image_processing_failed", error.message, null) }
            } finally {
                if (output !== input) output?.recycle()
                input?.recycle()
            }
        }
    }

    private fun decodeScaledBitmap(
        file: File,
        maxDimension: Int = MAX_IMAGE_DIMENSION
    ): Bitmap {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.absolutePath, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            throw IOException("The selected file is not a supported image.")
        }
        var sampleSize = 1
        while (
            bounds.outWidth / sampleSize > maxDimension ||
            bounds.outHeight / sampleSize > maxDimension
        ) {
            sampleSize *= 2
        }
        val options = BitmapFactory.Options().apply { inSampleSize = sampleSize }
        return BitmapFactory.decodeFile(file.absolutePath, options)
            ?: throw IOException("The selected image could not be decoded.")
    }

    private fun enhance(bitmap: Bitmap): Bitmap {
        val colorMatrix = ColorMatrix().apply {
            setSaturation(0.25f)
            postConcat(
                ColorMatrix(
                    floatArrayOf(
                        1.2f, 0f, 0f, 0f, -24f,
                        0f, 1.2f, 0f, 0f, -24f,
                        0f, 0f, 1.2f, 0f, -24f,
                        0f, 0f, 0f, 1f, 0f
                    )
                )
            )
        }
        return Bitmap.createBitmap(bitmap.width, bitmap.height, Bitmap.Config.ARGB_8888)
            .also { enhanced ->
                val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    colorFilter = ColorMatrixColorFilter(colorMatrix)
                }
                Canvas(enhanced).drawBitmap(bitmap, 0f, 0f, paint)
            }
    }

    private fun perspective(bitmap: Bitmap, rawCorners: List<Number>?): Bitmap {
        if (rawCorners == null || rawCorners.size != 8) {
            throw IllegalArgumentException("Four normalized corner points are required.")
        }
        val corners = rawCorners.map { it.toFloat() }
        if (corners.any { it !in 0f..1f }) {
            throw IllegalArgumentException("Corner coordinates must be between zero and one.")
        }
        val source = FloatArray(8) { index ->
            corners[index] * if (index % 2 == 0) bitmap.width else bitmap.height
        }
        fun distance(ax: Float, ay: Float, bx: Float, by: Float): Float {
            val dx = bx - ax
            val dy = by - ay
            return kotlin.math.sqrt(dx * dx + dy * dy)
        }
        val width = (
            distance(source[0], source[1], source[2], source[3]) +
                distance(source[6], source[7], source[4], source[5])
            ) / 2f
        val height = (
            distance(source[0], source[1], source[6], source[7]) +
                distance(source[2], source[3], source[4], source[5])
            ) / 2f
        val outputWidth = width.toInt().coerceIn(1, MAX_IMAGE_DIMENSION)
        val outputHeight = height.toInt().coerceIn(1, MAX_IMAGE_DIMENSION)
        val destination = floatArrayOf(
            0f, 0f,
            outputWidth.toFloat(), 0f,
            outputWidth.toFloat(), outputHeight.toFloat(),
            0f, outputHeight.toFloat()
        )
        val matrix = Matrix()
        if (!matrix.setPolyToPoly(source, 0, destination, 0, 4)) {
            throw IllegalArgumentException("Those corner positions cannot be corrected.")
        }
        return Bitmap.createBitmap(outputWidth, outputHeight, Bitmap.Config.ARGB_8888)
            .also { transformed ->
                val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
                Canvas(transformed).drawBitmap(bitmap, matrix, paint)
            }
    }

    override fun onDestroy() {
        imageExecutor.shutdown()
        super.onDestroy()
    }
}
