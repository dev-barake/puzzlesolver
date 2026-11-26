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
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt
import android.os.Debug
import android.os.SystemClock

internal class WordSearchRecognizer {
    companion object {
        private const val MAX_DIMENSION = 1024
        private const val TEMPLATE_WIDTH = 32
        private const val TEMPLATE_HEIGHT = 40
        private const val CONFIDENT_LETTER = 0.48

        private val templates: List<Pair<String, BooleanArray>> by lazy {
            val typefaces = listOf(
                Typeface.create("sans-serif", Typeface.NORMAL),
                Typeface.create("sans-serif", Typeface.BOLD),
                Typeface.create("serif", Typeface.NORMAL),
                Typeface.create("serif", Typeface.BOLD),
                Typeface.create("monospace", Typeface.BOLD)
            )
            typefaces.flatMap { typeface ->
                ('A'..'Z').map { letter ->
                    val bitmap = Bitmap.createBitmap(
                        TEMPLATE_WIDTH, TEMPLATE_HEIGHT, Bitmap.Config.ARGB_8888
                    )
                    val canvas = Canvas(bitmap)
                    canvas.drawColor(Color.WHITE)
                    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        color = Color.BLACK
                        textSize = 31f
                        this.typeface = typeface
                        textAlign = Paint.Align.CENTER
                    }
                    val text = letter.toString()
                    val bounds = Rect()
                    paint.getTextBounds(text, 0, text.length, bounds)
                    val baseline = (TEMPLATE_HEIGHT - bounds.height()) / 2f - bounds.top
                    canvas.drawText(text, TEMPLATE_WIDTH / 2f, baseline, paint)
                    val pixels = IntArray(TEMPLATE_WIDTH * TEMPLATE_HEIGHT)
                    bitmap.getPixels(
                        pixels, 0, TEMPLATE_WIDTH, 0, 0, TEMPLATE_WIDTH, TEMPLATE_HEIGHT
                    )
                    bitmap.recycle()
                    letter.toString() to BooleanArray(pixels.size) { index ->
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
            val horizontalProjection = IntArray(bitmap.height)
            val verticalProjection = IntArray(bitmap.width)
            for (y in 0 until bitmap.height) {
                for (x in 0 until bitmap.width) {
                    val index = y * bitmap.width + x
                    if (binary[index] || edges[index]) {
                        horizontalProjection[y]++
                        verticalProjection[x]++
                    }
                }
            }

            val rowLines = findGridLines(horizontalProjection, bitmap.width)
                ?: throw IOException(
                    "Could not confidently find the letter-grid rows. Crop or straighten the puzzle, then try again."
                )
            val columnLines = findGridLines(verticalProjection, bitmap.height)
                ?: throw IOException(
                    "Could not confidently find the letter-grid columns. Crop or straighten the puzzle, then try again."
                )
            val rows = rowLines.size - 1
            val columns = columnLines.size - 1
            if (rows !in 3..20 || columns !in 3..20) {
                throw IOException("The detected grid must have 3 to 20 rows and columns.")
            }

            val cells = ArrayList<Map<String, Any?>>(rows * columns)
            var confidentLetters = 0
            var confidenceTotal = 0.0
            for (row in 0 until rows) {
                for (column in 0 until columns) {
                    val left = columnLines[column]
                    val right = columnLines[column + 1]
                    val top = rowLines[row]
                    val bottom = rowLines[row + 1]
                    val paddingX = max(2, ((right - left) * 0.2f).toInt())
                    val paddingY = max(2, ((bottom - top) * 0.2f).toInt())
                    val glyph = extractGlyph(
                        binary, bitmap.width, bitmap.height,
                        left + paddingX, top + paddingY,
                        right - paddingX, bottom - paddingY
                    )
                    val match = glyph?.let(::classify)
                    val accepted = match != null &&
                        match.confidence >= CONFIDENT_LETTER &&
                        match.margin >= 0.012
                    if (accepted) confidentLetters++
                    confidenceTotal += match?.confidence ?: 0.0
                    cells.add(
                        mapOf(
                            "row" to row,
                            "column" to column,
                            "value" to if (accepted) match!!.letter else null,
                            "candidate" to match?.letter,
                            "confidence" to (match?.confidence ?: 0.0),
                            "isUncertain" to (match == null || !accepted),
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
            val words = detectWordList(
                binary,
                bitmap.width,
                bitmap.height,
                columnLines.first(),
                rowLines.first(),
                columnLines.last(),
                rowLines.last()
            )
            return mapOf(
                "rows" to rows,
                "columns" to columns,
                "bounds" to listOf(
                    columnLines.first().toDouble() / bitmap.width,
                    rowLines.first().toDouble() / bitmap.height,
                    columnLines.last().toDouble() / bitmap.width,
                    rowLines.last().toDouble() / bitmap.height
                ),
                "gridContour" to listOf(
                    listOf(
                        columnLines.first().toDouble() / bitmap.width,
                        rowLines.first().toDouble() / bitmap.height
                    ),
                    listOf(
                        columnLines.last().toDouble() / bitmap.width,
                        rowLines.first().toDouble() / bitmap.height
                    ),
                    listOf(
                        columnLines.last().toDouble() / bitmap.width,
                        rowLines.last().toDouble() / bitmap.height
                    ),
                    listOf(
                        columnLines.first().toDouble() / bitmap.width,
                        rowLines.last().toDouble() / bitmap.height
                    )
                ),
                "cells" to cells,
                "words" to words,
                "confidence" to confidenceTotal / cells.size,
                "recognizedLetters" to confidentLetters,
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
        val threshold = crossAxisSize * 0.32f
        val candidates = projection.indices.filter { projection[it] >= threshold }
        if (candidates.isEmpty()) return null
        val mergeGap = max(2, projection.size / 300)
        val groups = ArrayList<Int>()
        var lastPosition = candidates.first()
        var weightedTotal = projection[lastPosition] * lastPosition
        var weightTotal = projection[lastPosition]
        for (position in candidates.drop(1)) {
            if (position - lastPosition > mergeGap + 1) {
                groups.add(weightedTotal / weightTotal)
                weightedTotal = projection[position] * position
                weightTotal = projection[position]
            } else {
                weightedTotal += projection[position] * position
                weightTotal += projection[position]
            }
            lastPosition = position
        }
        groups.add(weightedTotal / weightTotal)

        var best: IntArray? = null
        var bestScore = Double.POSITIVE_INFINITY
        for (intervals in 3..20) {
            val lineCount = intervals + 1
            if (groups.size < lineCount) continue
            for (start in 0..groups.size - lineCount) {
                val sequence = groups.subList(start, start + lineCount)
                val gaps = (0 until intervals)
                    .map { (sequence[it + 1] - sequence[it]).toDouble() }
                val average = gaps.average()
                if (average < projection.size * 0.018) continue
                val variance = gaps.sumOf { (it - average) * (it - average) } /
                    gaps.size
                val irregularity = sqrt(variance) / average
                val coverage = (sequence.last() - sequence.first()).toDouble() /
                    projection.size
                if (coverage < 0.25) continue
                val score = irregularity + (1 - coverage) * 0.16
                if (score < bestScore) {
                    bestScore = score
                    best = sequence.toIntArray()
                }
            }
        }
        val selected = best ?: return null
        if (selected.last() - selected.first() < projection.size * 0.25) return null
        val averageGap = (selected.last() - selected.first()).toDouble() /
            (selected.size - 1)
        for (index in 0 until selected.size - 1) {
            val gap = selected[index + 1] - selected[index]
            if (abs(gap - averageGap) > averageGap * 0.45) return null
        }
        return selected
    }

    private data class Component(
        val left: Int,
        val top: Int,
        val right: Int,
        val bottom: Int,
        val area: Int
    )

    private data class LetterMatch(
        val letter: String,
        val confidence: Double,
        val margin: Double
    )

    private fun components(
        binary: BooleanArray,
        imageWidth: Int,
        imageHeight: Int,
        left: Int,
        top: Int,
        right: Int,
        bottom: Int
    ): List<Component> {
        val x0 = left.coerceIn(0, imageWidth - 1)
        val x1 = right.coerceIn(x0 + 1, imageWidth)
        val y0 = top.coerceIn(0, imageHeight - 1)
        val y1 = bottom.coerceIn(y0 + 1, imageHeight)
        val width = x1 - x0
        val height = y1 - y0
        val visited = BooleanArray(width * height)
        val queue = IntArray(visited.size)
        val results = ArrayList<Component>()
        for (y in 0 until height) {
            for (x in 0 until width) {
                val start = y * width + x
                if (visited[start] || !binary[(y0 + y) * imageWidth + x0 + x]) continue
                var head = 0
                var tail = 0
                queue[tail++] = start
                visited[start] = true
                var minX = x
                var minY = y
                var maxX = x
                var maxY = y
                while (head < tail) {
                    val current = queue[head++]
                    val currentX = current % width
                    val currentY = current / width
                    minX = min(minX, currentX)
                    minY = min(minY, currentY)
                    maxX = max(maxX, currentX)
                    maxY = max(maxY, currentY)
                    for (dy in -1..1) {
                        for (dx in -1..1) {
                            if (dx == 0 && dy == 0) continue
                            val nextX = currentX + dx
                            val nextY = currentY + dy
                            if (nextX !in 0 until width ||
                                nextY !in 0 until height) continue
                            val next = nextY * width + nextX
                            if (!visited[next] &&
                                binary[(y0 + nextY) * imageWidth + x0 + nextX]) {
                                visited[next] = true
                                queue[tail++] = next
                            }
                        }
                    }
                }
                val componentWidth = maxX - minX + 1
                val componentHeight = maxY - minY + 1
                if (tail >= 3 && componentWidth >= 2 && componentHeight >= 4) {
                    results.add(
                        Component(
                            x0 + minX, y0 + minY, x0 + maxX + 1,
                            y0 + maxY + 1, tail
                        )
                    )
                }
            }
        }
        return results
    }

    private fun extractGlyph(
        binary: BooleanArray,
        imageWidth: Int,
        imageHeight: Int,
        left: Int,
        top: Int,
        right: Int,
        bottom: Int
    ): BooleanArray? {
        val parts = components(binary, imageWidth, imageHeight, left, top, right, bottom)
        if (parts.isEmpty()) return null
        val minX = parts.minOf { it.left }
        val minY = parts.minOf { it.top }
        val maxX = parts.maxOf { it.right }
        val maxY = parts.maxOf { it.bottom }
        val width = maxX - minX
        val height = maxY - minY
        if (width < 2 || height < 4) return null
        val glyph = BooleanArray(width * height)
        for (y in minY until maxY) {
            for (x in minX until maxX) {
                glyph[(y - minY) * width + x - minX] =
                    binary[y * imageWidth + x]
            }
        }
        return normalize(glyph, width, height)
    }

    private fun normalize(glyph: BooleanArray, width: Int, height: Int): BooleanArray {
        val output = BooleanArray(TEMPLATE_WIDTH * TEMPLATE_HEIGHT)
        val scale = min(
            (TEMPLATE_WIDTH - 4).toDouble() / width,
            (TEMPLATE_HEIGHT - 4).toDouble() / height
        )
        val scaledWidth = max(1, (width * scale).toInt())
        val scaledHeight = max(1, (height * scale).toInt())
        val offsetX = (TEMPLATE_WIDTH - scaledWidth) / 2
        val offsetY = (TEMPLATE_HEIGHT - scaledHeight) / 2
        for (y in 0 until scaledHeight) {
            val sourceY = min(height - 1, (y / scale).toInt())
            for (x in 0 until scaledWidth) {
                val sourceX = min(width - 1, (x / scale).toInt())
                output[(offsetY + y) * TEMPLATE_WIDTH + offsetX + x] =
                    glyph[sourceY * width + sourceX]
            }
        }
        return output
    }

    private fun classify(glyph: BooleanArray): LetterMatch {
        val scored = templates
            .map { (letter, template) -> letter to similarity(glyph, template) }
            .sortedByDescending { it.second }
        val best = scored.first()
        val runnerUp = scored.first { it.first != best.first }
        return LetterMatch(
            best.first, best.second, best.second - runnerUp.second
        )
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

    private fun detectWordList(
        binary: BooleanArray,
        width: Int,
        height: Int,
        gridLeft: Int,
        gridTop: Int,
        gridRight: Int,
        gridBottom: Int
    ): List<Map<String, Any>> {
        val recognized = ArrayList<Map<String, Any>>()
        val glyphs = components(binary, width, height, 0, 0, width, height)
            .filter { glyph ->
                glyph.right <= gridLeft || glyph.left >= gridRight ||
                    glyph.bottom <= gridTop || glyph.top >= gridBottom
            }
        if (glyphs.isEmpty()) return recognized
        val medianHeight = glyphs.map { it.bottom - it.top }.sorted()
            .let { it[it.size / 2] }
        val lines = ArrayList<MutableList<Component>>()
        for (glyph in glyphs.sortedBy { (it.top + it.bottom) / 2 }) {
            val center = (glyph.top + glyph.bottom) / 2
            val line = lines.firstOrNull { existing ->
                val meanCenter = existing.map { (it.top + it.bottom) / 2 }
                    .average()
                abs(meanCenter - center) <= medianHeight * 0.55
            }
            if (line == null) lines.add(mutableListOf(glyph)) else line.add(glyph)
        }
        for (line in lines) {
            val sorted = line.sortedBy { it.left }
            val letters = StringBuilder()
            var confidenceSum = 0.0
            var count = 0
            var lastRight: Int? = null
            fun finishWord() {
                if (letters.length in 2..18) {
                    val confidence = confidenceSum / max(1, count)
                    recognized.add(
                        mapOf(
                            "value" to letters.toString(),
                            "confidence" to confidence,
                            "isUncertain" to (confidence < 0.48)
                        )
                    )
                }
                letters.clear()
                confidenceSum = 0.0
                count = 0
            }
            for (glyph in sorted) {
                val previousRight = lastRight
                if (previousRight != null &&
                    glyph.left - previousRight > medianHeight * 0.72) {
                    finishWord()
                }
                val glyphPixels = extractGlyph(
                    binary, width, height,
                    glyph.left, glyph.top, glyph.right, glyph.bottom
                )
                val match = glyphPixels?.let(::classify)
                if (match == null || match.confidence < 0.25) {
                    finishWord()
                } else {
                    letters.append(match.letter)
                    confidenceSum += match.confidence
                    count++
                }
                lastRight = glyph.right
            }
            finishWord()
        }
        return recognized
            .distinctBy { it["value"] }
            .take(30)
    }
}
