package com.jamdesigns.scamshield

import org.junit.Assert.*
import org.junit.Test
import java.io.ByteArrayInputStream
import java.io.InputStream

class YahooMailLimitsTest {
    @Test fun preservesEveryOctetAtTheSizeLimit() {
        val bytes = ByteArray(YahooMailLimits.MAX_BYTES) { (it % 256).toByte() }
        val copy = YahooMailLimits.original(ByteArrayInputStream(bytes)) {}
        assertArrayEquals(bytes, copy)
    }

    @Test fun rejectsOversizeWithoutReadingAnUnboundedStream() {
        var read = 0
        val infinite = object : InputStream() {
            override fun read(): Int { read++; return 65 }
            override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
                read += length
                buffer.fill(65, offset, offset + length)
                return length
            }
        }
        val failure = assertThrows(YahooMailFailure::class.java) {
            YahooMailLimits.original(infinite) {}
        }
        assertEquals("original_too_large", failure.code)
        assertTrue(read <= YahooMailLimits.MAX_BYTES + 16384)
    }

    @Test fun rejectsEmptyAndHonorsCancellationBeforeReading() {
        assertEquals("invalid_message", assertThrows(YahooMailFailure::class.java) {
            YahooMailLimits.original(ByteArrayInputStream(byteArrayOf())) {}
        }.code)
        var reads = 0
        val stream = object : InputStream() {
            override fun read(): Int { reads++; return 65 }
        }
        assertEquals("connection_closed", assertThrows(YahooMailFailure::class.java) {
            YahooMailLimits.original(stream) { throw YahooMailFailure("connection_closed") }
        }.code)
        assertEquals(0, reads)
    }
}
