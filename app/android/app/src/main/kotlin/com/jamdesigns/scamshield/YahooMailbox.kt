package com.jamdesigns.scamshield

import android.app.Activity
import android.os.Build
import com.sun.mail.imap.IMAPFolder
import com.sun.mail.imap.IMAPMessage
import com.sun.mail.imap.IMAPStore
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.Properties
import java.util.TimeZone
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import javax.mail.AuthenticationFailedException
import javax.mail.FetchProfile
import javax.mail.Folder
import javax.mail.Session
import javax.mail.UIDFolder

/** Fixed Yahoo TLS endpoint, XOAUTH2 only, read-only INBOX, no credential store.
 * Each operation has its own connection and drops credentials when it ends.
 * No debugging, protocol logger, SMTP, IDLE, discovery or password fallback.
 */
class YahooMailbox(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "com.jamdesigns.scamshield/yahoo_mailbox")
    private val io = Executors.newSingleThreadExecutor()
    private val closing = Executors.newSingleThreadExecutor()
    private val busy = AtomicBoolean(false)
    private val generation = AtomicLong(0)
    @Volatile private var disposed = false
    @Volatile private var activeStore: IMAPStore? = null

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "close") {
                cancel()
                result.success(null)
                return@setMethodCallHandler
            }
            if (call.method !in setOf("list", "original")) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val args = call.arguments as? Map<*, *>
            val email = args?.get("email") as? String
            val token = args?.get("accessToken") as? String
            if (disposed || email == null || email.length !in 3..320 ||
                !Regex("^[^\\s\\p{Cntrl}@]+@[^\\s\\p{Cntrl}@]+$").matches(email) ||
                token.isNullOrEmpty() || token.length > 16384 ||
                token.any { it.isISOControl() || it.isWhitespace() }
            ) {
                result.error("authorization_required", null, null)
                return@setMethodCallHandler
            }
            if (!busy.compareAndSet(false, true)) {
                result.error("mailbox_busy", null, null)
                return@setMethodCallHandler
            }
            val ticket = generation.get()
            io.execute {
                var store: IMAPStore? = null
                var value: Any? = null
                var failure: String? = null
                val deadline = System.nanoTime() + 40_000_000_000L
                fun check() {
                    if (disposed || generation.get() != ticket || System.nanoTime() > deadline) {
                        throw YahooMailFailure("connection_closed")
                    }
                }
                try {
                    check()
                    val properties = Properties().apply {
                        setProperty("mail.debug", "false")
                        setProperty("mail.debug.auth", "false")
                        setProperty("mail.imaps.ssl.checkserveridentity", "true")
                        setProperty("mail.imaps.ssl.protocols", if (Build.VERSION.SDK_INT >= 29) "TLSv1.2 TLSv1.3" else "TLSv1.2")
                        setProperty("mail.imaps.auth.mechanisms", "XOAUTH2")
                        setProperty("mail.imaps.auth.xoauth2.disable", "false")
                        setProperty("mail.imaps.auth.login.disable", "true")
                        setProperty("mail.imaps.auth.plain.disable", "true")
                        setProperty("mail.imaps.auth.ntlm.disable", "true")
                        setProperty("mail.imaps.auth.digest-md5.disable", "true")
                        setProperty("mail.imaps.connectiontimeout", "15000")
                        setProperty("mail.imaps.timeout", "15000")
                        setProperty("mail.imaps.writetimeout", "15000")
                        setProperty("mail.imaps.peek", "true")
                        setProperty("mail.imaps.partialfetch", "true")
                        setProperty("mail.imaps.fetchsize", "16384")
                        setProperty("mail.imaps.connectionpoolsize", "1")
                    }
                    val session = Session.getInstance(properties).apply { debug = false }
                    store = session.getStore("imaps") as IMAPStore
                    activeStore = store
                    check()
                    store.connect("imap.mail.yahoo.com", 993, email, token)
                    check()
                    store.id(mapOf("name" to "AI Scam Shield", "version" to "3.4.0",
                        "os" to "Android", "os-version" to Build.VERSION.RELEASE))
                    val folder = store.getFolder("INBOX") as IMAPFolder
                    folder.open(Folder.READ_ONLY)
                    check()
                    val validity = folder.uidValidity
                    if (validity !in 1..4294967295L) throw YahooMailFailure("invalid_cursor")
                    fun pair(raw: Any?, code: String): Pair<Long, Long> {
                        if (raw !is String || !Regex("^[0-9]{1,10}:[0-9]{1,10}$").matches(raw)) throw YahooMailFailure(code)
                        val parts = raw.split(':').map { it.toLong() }
                        if (parts[0] != validity || parts[1] !in 1..4294967295L) throw YahooMailFailure(code)
                        return parts[0] to parts[1]
                    }
                    if (call.method == "list") {
                        val cursor = args["cursor"]
                        val upper = if (cursor == null) folder.messageCount
                            else minOf(pair(cursor, "invalid_cursor").second, folder.messageCount.toLong()).toInt()
                        val lower = maxOf(1, upper - 9)
                        val rows = mutableListOf<Map<String, String>>()
                        if (upper > 0) {
                            val messages = folder.getMessages(lower, upper)
                            folder.fetch(messages, FetchProfile().apply {
                                add(UIDFolder.FetchProfileItem.UID)
                                add(FetchProfile.Item.SIZE)
                            })
                            for (message in messages.reversed()) {
                                check()
                                val uid = folder.getUID(message)
                                if (uid !in 1..4294967295L) continue
                                // Never fetch envelopes for an unbounded-size message.
                                val bounded = message.size in 1..MAX_BYTES
                                rows.add(mapOf("id" to "$validity:$uid",
                                    "subject" to (if (bounded) message.subject.orEmpty().take(4096) else ""),
                                    "from" to (if (bounded) message.from?.firstOrNull()?.toString().orEmpty().take(4096) else ""),
                                    "date" to (if (bounded) message.sentDate?.let { date ->
                                        SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.ROOT).apply {
                                            timeZone = TimeZone.getTimeZone("UTC")
                                        }.format(date)
                                    }.orEmpty() else "")))
                            }
                        }
                        value = mapOf("messages" to rows, "nextCursor" to if (lower > 1) "$validity:${lower - 1}" else null)
                    } else {
                        val uid = pair(args["id"], "invalid_message").second
                        val message = folder.getMessageByUID(uid) as? IMAPMessage ?: throw YahooMailFailure("invalid_message")
                        if (message.size > MAX_BYTES) throw YahooMailFailure("original_too_large")
                        message.setPeek(true)
                        value = message.mimeStream.use { YahooMailLimits.original(it, ::check) }
                    }
                    check()
                    folder.close(false)
                } catch (_: AuthenticationFailedException) {
                    failure = "authorization_required"
                } catch (error: YahooMailFailure) {
                    failure = error.code
                } catch (_: Exception) {
                    failure = "provider_unavailable"
                } finally {
                    runCatching { store?.close() }
                    if (activeStore === store) activeStore = null
                }
                activity.runOnUiThread {
                    busy.set(false)
                    if (disposed || generation.get() != ticket) {
                        (value as? ByteArray)?.fill(0)
                        result.error("connection_closed", null, null)
                    } else if (failure != null) result.error(failure, null, null)
                    else result.success(value)
                }
            }
        }
    }

    private fun cancel() {
        generation.incrementAndGet()
        val store = activeStore
        if (store != null) closing.execute { runCatching { store.close() } }
    }

    fun dispose() {
        disposed = true
        cancel()
        channel.setMethodCallHandler(null)
        io.shutdown()
        closing.shutdown()
    }

    companion object { const val MAX_BYTES = YahooMailLimits.MAX_BYTES }
}
