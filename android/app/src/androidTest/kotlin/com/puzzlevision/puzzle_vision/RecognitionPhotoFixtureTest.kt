package com.puzzlevision.puzzle_vision

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import java.io.FileOutputStream
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class RecognitionPhotoFixtureTest {
    private val fixtures = mutableListOf<File>()

    @After
    fun removeFixtures() {
        fixtures.forEach { it.delete() }
    }

    @Test
    fun recognizesSudokuFromShadedSkewedPhotoFixture() {
        val result = SudokuRecognizer().recognize(createFixture(wordSearch = false))

        assertEquals(9, result["rows"])
        assertEquals(9, result["columns"])
        assertEquals(81, (result["cells"] as List<*>).size)
        assertTrue((result["processingTimeMs"] as Double) > 0)
        assertTrue((result["imagePixels"] as Int) > 0)
    }

    @Test
    fun recognizesWordSearchWithListBesideGridInPhotoFixture() {
        val result = WordSearchRecognizer().recognize(createFixture(wordSearch = true))
        val words = result["words"] as List<*>

        assertEquals(8, result["rows"])
        assertEquals(8, result["columns"])
        assertTrue("The word-list region beside the grid was not detected.", words.isNotEmpty())
    }

    private fun createFixture(wordSearch: Boolean): File {
        val bitmap = Bitmap.createBitmap(1200, 1200, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.drawColor(Color.rgb(96, 96, 96))
        val page = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.rgb(246, 243, 232)
        }
        val pageBounds = RectF(70f, 50f, 1130f, 1150f)
        canvas.drawRoundRect(pageBounds, 18f, 18f, page)
        val lightFalloff = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                pageBounds.left,
                pageBounds.top,
                pageBounds.right,
                pageBounds.bottom,
                intArrayOf(Color.TRANSPARENT, Color.argb(45, 70, 60, 40)),
                null,
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRoundRect(pageBounds, 18f, 18f, lightFalloff)

        val gridSize = if (wordSearch) 8 else 9
        val gridLeft = if (wordSearch) 160f else 180f
        val gridTop = 170f
        val gridExtent = if (wordSearch) 720f else 810f
        val cell = gridExtent / gridSize

        canvas.save()
        canvas.skew(0.004f, 0.003f)
        val linePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.rgb(38, 38, 38)
            strokeWidth = 5f
            style = Paint.Style.STROKE
        }
        for (index in 0..gridSize) {
            val position = gridLeft + index * cell
            canvas.drawLine(position, gridTop, position, gridTop + gridExtent, linePaint)
            val horizontal = gridTop + index * cell
            canvas.drawLine(gridLeft, horizontal, gridLeft + gridExtent, horizontal, linePaint)
        }

        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.rgb(32, 32, 32)
            textSize = if (wordSearch) 48f else 52f
            typeface = Typeface.create("sans-serif", Typeface.BOLD)
            textAlign = Paint.Align.CENTER
        }
        val letters = "PUZZLEVISION"
        for (row in 0 until gridSize) {
            for (column in 0 until gridSize) {
                val value = if (wordSearch) {
                    letters[(row * gridSize + column) % letters.length]
                } else {
                    '1' + ((row * 3 + column * 5) % 9)
                }
                val baseline = gridTop + row * cell + cell * 0.67f
                canvas.drawText(
                    value.toString(),
                    gridLeft + column * cell + cell / 2f,
                    baseline,
                    textPaint
                )
            }
        }
        if (wordSearch) {
            textPaint.textAlign = Paint.Align.LEFT
            textPaint.textSize = 34f
            canvas.drawText("CAT", 930f, 480f, textPaint)
            canvas.drawText("DOG", 930f, 550f, textPaint)
        }
        canvas.restore()

        val file = File(
            InstrumentationRegistry.getInstrumentation().targetContext.cacheDir,
            "photo_fixture_${System.nanoTime()}.jpg"
        )
        FileOutputStream(file).use { output ->
            check(bitmap.compress(Bitmap.CompressFormat.JPEG, 86, output))
        }
        bitmap.recycle()
        fixtures.add(file)
        return file
    }
}
