package com.jamdesigns.scamshield

import java.io.ByteArrayOutputStream
import java.io.InputStream

internal class YahooMailFailure(val code: String) : Exception()

internal object YahooMailLimits {
    const val MAX_BYTES = 5 * 1024 * 1024

    fun original(input: InputStream, check: () -> Unit): ByteArray {
        val output = ByteArrayOutputStream()
        val buffer = ByteArray(16384)
        try {
            while (true) {
                check()
                val read = input.read(buffer)
                if (read < 0) break
                if (output.size() + read > MAX_BYTES) throw YahooMailFailure("original_too_large")
                output.write(buffer, 0, read)
            }
            check()
            if (output.size() == 0) throw YahooMailFailure("invalid_message")
            return output.toByteArray()
        } finally {
            buffer.fill(0)
            output.reset()
            output.close()
        }
    }
}
