package com.zereboco.app.core.image

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import kotlin.math.min

/**
 * Prepara a foto de perfil antes de enviar: corta no centro (quadrada), reduz para 384 px, gira
 * conforme o EXIF e grava em JPEG pequeno. Uma foto de câmera (3-12 MB) vira ~30-60 KB: sobe
 * rápido em 3G e cabe no limite de 200 KB do servidor. Nunca carrega a foto inteira na memória
 * (lê primeiro só o tamanho e decodifica já reduzida).
 */
object AvatarImage {
    const val SIDE = 384
    const val MAX_BYTES = 150_000

    suspend fun prepare(context: Context, uri: Uri): ByteArray = withContext(Dispatchers.Default) {
        val resolver = context.contentResolver
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
            ?: throw IllegalArgumentException("Não foi possível abrir a foto.")
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) throw IllegalArgumentException("Essa foto não pôde ser lida.")

        val options = BitmapFactory.Options().apply { inSampleSize = sampleSize(bounds.outWidth, bounds.outHeight, SIDE) }
        val decoded = resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, options) }
            ?: throw IllegalArgumentException("Essa foto não pôde ser lida.")
        val degrees = resolver.openInputStream(uri)?.use { rotationOf(ExifInterface(it)) } ?: 0

        val square = squareCrop(decoded, degrees)
        if (square !== decoded) decoded.recycle()
        try {
            encode(square)
        } finally {
            square.recycle()
        }
    }

    /** Maior potência de 2 que ainda deixa o lado menor com pelo menos [target] px. */
    fun sampleSize(width: Int, height: Int, target: Int): Int {
        var sample = 1
        val shortSide = min(width, height)
        while (shortSide / (sample * 2) >= target) sample *= 2
        return sample
    }

    private fun rotationOf(exif: ExifInterface): Int = when (exif.getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)) {
        ExifInterface.ORIENTATION_ROTATE_90, ExifInterface.ORIENTATION_TRANSPOSE -> 90
        ExifInterface.ORIENTATION_ROTATE_180 -> 180
        ExifInterface.ORIENTATION_ROTATE_270, ExifInterface.ORIENTATION_TRANSVERSE -> 270
        else -> 0
    }

    private fun squareCrop(source: Bitmap, degrees: Int): Bitmap {
        val side = min(source.width, source.height)
        val scale = min(1f, SIDE.toFloat() / side)
        val matrix = Matrix().apply {
            postScale(scale, scale)
            if (degrees != 0) postRotate(degrees.toFloat())
        }
        return Bitmap.createBitmap(source, (source.width - side) / 2, (source.height - side) / 2, side, side, matrix, true)
    }

    private fun encode(bitmap: Bitmap): ByteArray {
        var quality = 85
        while (true) {
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
            if (out.size() <= MAX_BYTES || quality <= 40) return out.toByteArray()
            quality -= 15
        }
    }
}
