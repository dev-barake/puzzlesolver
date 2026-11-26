package com.puzzlevision.puzzle_vision

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Typeface
import java.io.File
import java.io.IOException
import android.os.Debug
import android.os.SystemClock
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

internal class SudokuRecognizer {
    companion object {
        private const val MAX_DIMENSION = 1024
        private const val CONFIDENT_MATCH = 0.52
        private const val TEMPLATE_WIDTH = 32
        private const val TEMPLATE_HEIGHT = 40

        private val templates: List<Pair<String, BooleanArray>> by lazy {
            val typefaces = listOf(
                Typeface.create("sans-serif", Typeface.NORMAL),
                Typeface.create("sans-serif", Typeface.BOLD),
                Typeface.create("serif", Typeface.NORMAL),
                Typeface.create("serif", Typeface.BOLD),
                Typeface.create("monospace", Typeface.NORMAL)
            )
            typefaces.flatMap { typeface ->
                (1..9).map { digit ->
                    val bitmap = Bitmap.createBitmap(
                        TEMPLATE_WIDTH, TEMPLATE_HEIGHT, Bitmap.Config.ARGB_8888
                    )
                    val canvas = Canvas(bitmap)
                    canvas.drawColor(Color.WHITE)
                    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        color = Color.BLACK
                        textSize = 34f
                        this.typeface = typeface
                        textAlign = Paint.Align.CENTER
                    }
                    val bounds = Rect()
                    paint.getTextBounds(digit.toString(), 0, 1, bounds)
                    val baseline = (TEMPLATE_HEIGHT - bounds.height()) / 2f - bounds.top
                    canvas.drawText(digit.toString(), TEMPLATE_WIDTH / 2f, baseline, paint)
                    val pixels = IntArray(TEMPLATE_WIDTH * TEMPLATE_HEIGHT)
                    bitmap.getPixels(
                        pixels, 0, TEMPLATE_WIDTH, 0, 0, TEMPLATE_WIDTH, TEMPLATE_HEIGHT
                    )
                    bitmap.recycle()
                    digit.toString() to BooleanArray(pixels.size) { index ->
                        Color.red(pixels[index]) < 220
                    }
                }
            }
        }
    }

    fun recognize(file: File): Map<String, Any> {
        val startedAt = SystemClock.elapsedRealtimeNanos()
        val heapBefore = Debug.getNativeHeapAllocatedSize()
        val bitmap = decode(file)
        try {
            val processed = ImagePreprocessor.process(bitmap)
            val binary = processed.binary
            val edges = processed.edges
            val horizontal = IntArray(bitmap.height)
            val vertical = IntArray(bitmap.width)
            for (y in 0 until bitmap.height) {
                for (x in 0 until bitmap.width) {
                    val index = y * bitmap.width + x
                    if (binary[index] || edges[index]) {
                        horizontal[y]++
                        vertical[x]++
                    }
                }
            }

            val horizontalLines = findGridLines(horizontal, bitmap.width)
            val verticalLines = findGridLines(vertical, bitmap.height)
            if (horizontalLines == null || verticalLines == null) {
                throw IOException(
                    "Could not confidently find the 9 by 9 grid. Crop or straighten the puzzle, then try again."
                )
            }

            val cells = ArrayList<Map<String, Any?>>(81)
            var recognizedDigitCount = 0
            var confidenceTotal = 0.0
            for (row in 0 until 9) {
                for (column in 0 until 9) {
                    val left = verticalLines[column]
                    val right = verticalLines[column + 1]
                    val top = horizontalLines[row]
                    val bottom = horizontalLines[row + 1]
                    val paddingX = max(2, ((right - left) * 0.17f).toInt())
                    val paddingY = max(2, ((bottom - top) * 0.17f).toInt())
                    val glyph = extractGlyph(
                        binary,
                        bitmap.width,
                        bitmap.height,
                        left + paddingX,
                        top + paddingY,
                        right - paddingX,
                        bottom - paddingY
                    )
                    val match = if (glyph == null) null else classify(glyph)
                    val confident = match != null &&
                        match.confidence >= CONFIDENT_MATCH &&
                        match.margin >= 0.018
                    if (confident) {
                        recognizedDigitCount++
                        confidenceTotal += match!!.confidence
                    } else if (match != null) {
                        confidenceTotal += match.confidence
                    }
                    cells.add(
                        mapOf(
                            "row" to row,
                            "column" to column,
                            "value" to if (confident) match!!.digit else null,
                            "candidate" to match?.digit,
                            "confidence" to (match?.confidence ?: 1.0),
                            "isUncertain" to (match != null && !confident),
                            "bounds" to listOf(
                                left.toDouble() / bitmap.width,
                                top.toDouble() / bitmap.height,
                                right.toDouble() / bitmap.width,
                                bottom.toDouble() / bitmap.height
                            )
                        )
                    )
                }
            }
            val detectedGlyphCount = cells.count { it["candidate"] != null }
            return mapOf(
                "rows" to 9,
                "columns" to 9,
                "bounds" to listOf(
                    verticalLines.first().toDouble() / bitmap.width,
                    horizontalLines.first().toDouble() / bitmap.height,
                    verticalLines.last().toDouble() / bitmap.width,
                    horizontalLines.last().toDouble() / bitmap.height
                ),
                "gridContour" to listOf(
                    listOf(
                        verticalLines.first().toDouble() / bitmap.width,
                        horizontalLines.first().toDouble() / bitmap.height
                    ),
                    listOf(
                        verticalLines.last().toDouble() / bitmap.width,
                        horizontalLines.first().toDouble() / bitmap.height
                    ),
                    listOf(
                        verticalLines.last().toDouble() / bitmap.width,
                        horizontalLines.last().toDouble() / bitmap.height
                    ),
                    listOf(
                        verticalLines.first().toDouble() / bitmap.width,
                        horizontalLines.last().toDouble() / bitmap.height
                    )
                ),
                "cells" to cells,
                "confidence" to if (detectedGlyphCount == 0) 0.0
                    else confidenceTotal / detectedGlyphCount,
                "recognizedDigits" to recognizedDigitCount,
                "uncertainDigits" to (detectedGlyphCount - recognizedDigitCount),
                "processingTimeMs" to
                    (SystemClock.elapsedRealtimeNanos() - startedAt) / 1_000_000.0,
                "heapUsedBeforeBytes" to heapBefore,
                "heapUsedAfterBytes" to Debug.getNativeHeapAllocatedSize(),
                "imagePixels" to bitmap.width * bitmap.height,
                "edgePixels" to edges.count { it }
            )
        } finally {
            bitmap.recycle()
        }
    }

    private fun decode(file: File): Bitmap {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.absolutePath, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            throw IOException("The selected file is not a supported image.")
        }
        var sampleSize = 1
        while (
            bounds.outWidth / sampleSize > MAX_DIMENSION ||
            bounds.outHeight / sampleSize > MAX_DIMENSION
        ) {
            sampleSize *= 2
        }
        return BitmapFactory.decodeFile(
            file.absolutePath,
            BitmapFactory.Options().apply { inSampleSize = sampleSize }
        ) ?: throw IOException("The image could not be decoded.")
    }

    private fun findGridLines(projection: IntArray, crossAxisSize: Int): IntArray? {
        val threshold = crossAxisSize * 0.36f
        val candidates = projection.indices.filter { projection[it] >= threshold }
        if (candidates.isEmpty()) return null

        val mergeGap = max(2, projection.size / 300)
        val groups = ArrayList<Int>()
        var groupEnd = candidates.first()
        var weightedTotal = projection[groupEnd] * groupEnd
        var weightTotal = projection[groupEnd]
        for (position in candidates.drop(1)) {
            if (position - groupEnd > mergeGap + 1) {
                groups.add(weightedTotal / weightTotal)
                weightedTotal = projection[position] * position
                weightTotal = projection[position]
            } else {
                weightedTotal += projection[position] * position
                weightTotal += projection[position]
            }
            groupEnd = position
        }
        groups.add(weightedTotal / weightTotal)
        if (groups.size < 10) return null

        var best: IntArray? = null
        var bestScore = Double.POSITIVE_INFINITY
        for (start in 0..groups.size - 10) {
            val window = groups.subList(start, start + 10)
            val gaps = (0 until 9).map { index ->
                (window[index + 1] - window[index]).toDouble()
            }
            val average = gaps.average()
            if (average <= 0) continue
            val variance = gaps.sumOf { (it - average) * (it - average) } / gaps.size
            val deviation = sqrt(variance) / average
            val coveragePenalty = 1.0 - (window.last() - window.first()).toDouble() /
                projection.size
            val score = deviation + coveragePenalty * 0.08
            if (score < bestScore) {
                bestScore = score
                best = window.toIntArray()
            }
        }
        val selected = best ?: return null
        if (selected.last() - selected.first() < projection.size * 0.42) return null
        return selected
    }

    private data class Glyph(
        val pixels: BooleanArray,
        val width: Int,
        val height: Int
    )

    private data class Match(
        val digit: String,
        val confidence: Double,
        val margin: Double
    )

    private fun extractGlyph(
        binary: BooleanArray,
        imageWidth: Int,
        imageHeight: Int,
        left: Int,
        top: Int,
        right: Int,
        bottom: Int
    ): Glyph? {
        val x0 = left.coerceIn(0, imageWidth - 1)
        val x1 = right.coerceIn(x0 + 1, imageWidth)
        val y0 = top.coerceIn(0, imageHeight - 1)
        val y1 = bottom.coerceIn(y0 + 1, imageHeight)
        val regionWidth = x1 - x0
        val regionHeight = y1 - y0
        val visited = BooleanArray(regionWidth * regionHeight)
        val queue = IntArray(visited.size)
        val foreground = ArrayList<Int>()

        for (y in 0 until regionHeight) {
            for (x in 0 until regionWidth) {
                val start = y * regionWidth + x
                if (visited[start] || !binary[(y0 + y) * imageWidth + x0 + x]) continue
                var head = 0
                var tail = 0
                queue[tail++] = start
                visited[start] = true
                val component = ArrayList<Int>()
                while (head < tail) {
                    val current = queue[head++]
                    component.add(current)
                    val currentX = current % regionWidth
                    val currentY = current / regionWidth
                    for (dy in -1..1) {
                        for (dx in -1..1) {
                            if (dx == 0 && dy == 0) continue
                            val nextX = currentX + dx
                            val nextY = currentY + dy
                            if (nextX !in 0 until regionWidth ||
                                nextY !in 0 until regionHeight) continue
                            val next = nextY * regionWidth + nextX
                            if (!visited[next] &&
                                binary[(y0 + nextY) * imageWidth + x0 + nextX]) {
                                visited[next] = true
                                queue[tail++] = next
                            }
                        }
                    }
                }
                if (component.size >= 3) foreground.addAll(component)
            }
        }

        if (foreground.size < regionWidth * regionHeight * 0.008) return null
        var minX = regionWidth
        var minY = regionHeight
        var maxX = -1
        var maxY = -1
        for (point in foreground) {
            val x = point % regionWidth
            val y = point / regionWidth
            minX = min(minX, x)
            minY = min(minY, y)
            maxX = max(maxX, x)
            maxY = max(maxY, y)
        }
        val glyphWidth = maxX - minX + 1
        val glyphHeight = maxY - minY + 1
        if (glyphWidth < 2 || glyphHeight < 4) return null
        val glyphPixels = BooleanArray(glyphWidth * glyphHeight)
        for (point in foreground) {
            val x = point % regionWidth - minX
            val y = point / regionWidth - minY
            glyphPixels[y * glyphWidth + x] = true
        }
        return Glyph(glyphPixels, glyphWidth, glyphHeight)
    }

    private fun classify(glyph: Glyph): Match {
        val normalized = normalize(glyph)
        val results = templates
            .map { (digit, template) -> digit to similarity(normalized, template) }
            .sortedByDescending { it.second }
        val best = results.first()
        val nextDifferentDigit = results.first { it.first != best.first }
        return Match(
            digit = best.first,
            confidence = best.second,
            margin = best.second - nextDifferentDigit.second
        )
    }

    private fun normalize(glyph: Glyph): BooleanArray {
        val output = BooleanArray(TEMPLATE_WIDTH * TEMPLATE_HEIGHT)
        val scale = min(
            (TEMPLATE_WIDTH - 4).toDouble() / glyph.width,
            (TEMPLATE_HEIGHT - 4).toDouble() / glyph.height
        )
        val scaledWidth = max(1, (glyph.width * scale).toInt())
        val scaledHeight = max(1, (glyph.height * scale).toInt())
        val offsetX = (TEMPLATE_WIDTH - scaledWidth) / 2
        val offsetY = (TEMPLATE_HEIGHT - scaledHeight) / 2
        for (y in 0 until scaledHeight) {
            val sourceY = min(glyph.height - 1, (y / scale).toInt())
            for (x in 0 until scaledWidth) {
                val sourceX = min(glyph.width - 1, (x / scale).toInt())
                output[(offsetY + y) * TEMPLATE_WIDTH + offsetX + x] =
                    glyph.pixels[sourceY * glyph.width + sourceX]
            }
        }
        return output
    }

    private fun similarity(first: BooleanArray, second: BooleanArray): Double {
        var firstCount = 0
        var secondCount = 0
        var intersection = 0
        for (index in first.indices) {
            if (first[index]) firstCount++
            if (second[index]) secondCount++
            if (first[index] && second[index]) intersection++
        }
        val denominator = firstCount + secondCount
        return if (denominator == 0) 0.0 else 2.0 * intersection / denominator
    }
}
