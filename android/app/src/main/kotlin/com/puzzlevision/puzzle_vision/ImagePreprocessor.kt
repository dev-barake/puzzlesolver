package com.puzzlevision.puzzle_vision

import android.graphics.Bitmap
import android.graphics.Color
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

internal data class ProcessedImage(
    val binary: BooleanArray,
    val edges: BooleanArray,
    val width: Int,
    val height: Int
)

internal object ImagePreprocessor {
    fun process(bitmap: Bitmap): ProcessedImage {
        val width = bitmap.width
        val height = bitmap.height
        val pixels = IntArray(width * height)
        bitmap.getPixels(pixels, 0, width, 0, 0, width, height)
        val grayscale = IntArray(pixels.size) { index ->
            val color = pixels[index]
            (Color.red(color) * 299 + Color.green(color) * 587 +
                Color.blue(color) * 114) / 1000
        }
        val denoised = boxBlur(grayscale, width, height)
        val binary = adaptiveThreshold(denoised, width, height)
        val edges = sobelEdges(denoised, width, height)
        return ProcessedImage(binary, edges, width, height)
    }

    private fun boxBlur(source: IntArray, width: Int, height: Int): IntArray {
        val result = IntArray(source.size)
        for (y in 0 until height) {
            for (x in 0 until width) {
                var total = 0
                var count = 0
                for (offsetY in -1..1) {
                    val sampleY = y + offsetY
                    if (sampleY !in 0 until height) continue
                    for (offsetX in -1..1) {
                        val sampleX = x + offsetX
                        if (sampleX !in 0 until width) continue
                        total += source[sampleY * width + sampleX]
                        count++
                    }
                }
                result[y * width + x] = total / count
            }
        }
        return result
    }

    private fun adaptiveThreshold(
        grayscale: IntArray,
        width: Int,
        height: Int
    ): BooleanArray {
        val integralWidth = width + 1
        val integral = IntArray(integralWidth * (height + 1))
        for (y in 1..height) {
            var rowTotal = 0
            for (x in 1..width) {
                rowTotal += grayscale[(y - 1) * width + x - 1]
                integral[y * integralWidth + x] =
                    integral[(y - 1) * integralWidth + x] + rowTotal
            }
        }
        val radius = max(8, min(width, height) / 40)
        return BooleanArray(grayscale.size) { index ->
            val x = index % width
            val y = index / width
            val left = max(0, x - radius)
            val right = min(width - 1, x + radius)
            val top = max(0, y - radius)
            val bottom = min(height - 1, y + radius)
            val area = (right - left + 1) * (bottom - top + 1)
            val sum = integral[(bottom + 1) * integralWidth + right + 1] -
                integral[top * integralWidth + right + 1] -
                integral[(bottom + 1) * integralWidth + left] +
                integral[top * integralWidth + left]
            grayscale[index] < sum / area - 12
        }
    }

    private fun sobelEdges(
        grayscale: IntArray,
        width: Int,
        height: Int
    ): BooleanArray {
        val edges = BooleanArray(grayscale.size)
        for (y in 1 until height - 1) {
            for (x in 1 until width - 1) {
                val topLeft = grayscale[(y - 1) * width + x - 1]
                val top = grayscale[(y - 1) * width + x]
                val topRight = grayscale[(y - 1) * width + x + 1]
                val left = grayscale[y * width + x - 1]
                val right = grayscale[y * width + x + 1]
                val bottomLeft = grayscale[(y + 1) * width + x - 1]
                val bottom = grayscale[(y + 1) * width + x]
                val bottomRight = grayscale[(y + 1) * width + x + 1]
                val gradientX = -topLeft + topRight - 2 * left + 2 * right -
                    bottomLeft + bottomRight
                val gradientY = -topLeft - 2 * top - topRight + bottomLeft +
                    2 * bottom + bottomRight
                edges[y * width + x] =
                    abs(gradientX) + abs(gradientY) >= 300
            }
        }
        return edges
    }
}
