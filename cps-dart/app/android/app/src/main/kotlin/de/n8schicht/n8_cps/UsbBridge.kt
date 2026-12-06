package de.n8schicht.n8_cps

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbDeviceConnection
import android.hardware.usb.UsbEndpoint
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

/**
 * USB-OTG fuer den OpenN8-CPS: CDC (Codeplug), HID (GD-77-Bootloader) und DFU (STM32-Bootloader).
 * Alle Transfers laufen auf einem eigenen Thread, die Antworten gehen auf dem Hauptthread zurueck.
 */
class UsbBridge(private val ctx: Context) : MethodChannel.MethodCallHandler {
    private val manager = ctx.getSystemService(Context.USB_SERVICE) as UsbManager
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val nextId = AtomicInteger(1)
    private val open = HashMap<Int, Conn>()

    private class Conn(
        val conn: UsbDeviceConnection,
        val iface: UsbInterface,
        val inEp: UsbEndpoint?,
        val outEp: UsbEndpoint?,
        val extra: UsbInterface?,
    ) {
        val pending = ByteArrayOutputStream()
    }

    private fun find(vid: Int, pid: Int): UsbDevice? =
        manager.deviceList.values.firstOrNull { it.vendorId == vid && it.productId == pid }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "list" -> {
                val vid = call.argument<Int>("vid")!!
                val pid = call.argument<Int>("pid")!!
                result.success(manager.deviceList.values.filter { it.vendorId == vid && it.productId == pid }
                    .map { it.deviceName })
            }
            "open" -> {
                val dev = find(call.argument<Int>("vid")!!, call.argument<Int>("pid")!!)
                if (dev == null) { result.success(null); return }
                withPermission(dev, { openDevice(dev, call.argument<String>("kind")!!, result) },
                    { result.error("perm", "USB-Zugriff wurde nicht erlaubt", null) })
            }
            else -> io.execute {
                try {
                    val r = transfer(call)
                    main.post { result.success(r) }
                } catch (e: Exception) {
                    main.post { result.error("usb", e.message ?: e.toString(), null) }
                }
            }
        }
    }

    private fun withPermission(dev: UsbDevice, ok: () -> Unit, denied: () -> Unit) {
        if (manager.hasPermission(dev)) { ok(); return }
        val action = "de.n8schicht.cps.USB_PERMISSION"
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(c: Context, i: Intent) {
                ctx.unregisterReceiver(this)
                if (i.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false)) ok() else denied()
            }
        }
        if (Build.VERSION.SDK_INT >= 33) {
            ctx.registerReceiver(receiver, IntentFilter(action), Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            ctx.registerReceiver(receiver, IntentFilter(action))
        }
        val flags = if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
        val intent = Intent(action).setPackage(ctx.packageName)
        manager.requestPermission(dev, PendingIntent.getBroadcast(ctx, 0, intent, flags))
    }

    private fun openDevice(dev: UsbDevice, kind: String, result: MethodChannel.Result) {
        io.execute {
            try {
                val conn = manager.openDevice(dev) ?: throw IllegalStateException("Gerät lässt sich nicht öffnen")
                val c = when (kind) {
                    "cdc" -> openCdc(dev, conn)
                    "hid" -> openPipes(dev.getInterface(0), conn, UsbConstants.USB_ENDPOINT_XFER_INT)
                    else -> {
                        val i = dev.getInterface(0)
                        if (!conn.claimInterface(i, true)) throw IllegalStateException("DFU-Schnittstelle belegt")
                        Conn(conn, i, null, null, null)
                    }
                }
                val id = nextId.getAndIncrement()
                synchronized(open) { open[id] = c }
                main.post { result.success(id) }
            } catch (e: Exception) {
                main.post { result.error("usb", e.message ?: e.toString(), null) }
            }
        }
    }

    private fun openPipes(i: UsbInterface, conn: UsbDeviceConnection, type: Int): Conn {
        if (!conn.claimInterface(i, true)) throw IllegalStateException("USB-Schnittstelle belegt")
        var inEp: UsbEndpoint? = null
        var outEp: UsbEndpoint? = null
        for (n in 0 until i.endpointCount) {
            val e = i.getEndpoint(n)
            if (e.type != type) continue
            if (e.direction == UsbConstants.USB_DIR_IN) inEp = e else outEp = e
        }
        return Conn(conn, i, inEp, outEp, null)
    }

    /** CDC-ACM: Datenschnittstelle (Bulk) holen, 115200 8N1 und DTR/RTS setzen. */
    private fun openCdc(dev: UsbDevice, conn: UsbDeviceConnection): Conn {
        var ctrl: UsbInterface? = null
        var data: UsbInterface? = null
        for (n in 0 until dev.interfaceCount) {
            val i = dev.getInterface(n)
            if (i.interfaceClass == UsbConstants.USB_CLASS_COMM && ctrl == null) ctrl = i
            if (i.interfaceClass == UsbConstants.USB_CLASS_CDC_DATA && data == null) data = i
        }
        val d = data ?: dev.getInterface(dev.interfaceCount - 1)
        val c = openPipes(d, conn, UsbConstants.USB_ENDPOINT_XFER_BULK)
        val ci = ctrl
        if (ci != null) {
            conn.claimInterface(ci, true)
            val coding = byteArrayOf(0x00, 0xC2.toByte(), 0x01, 0x00, 0, 0, 8) // 115200, 1 Stoppbit, keine Paritaet, 8 Bit
            conn.controlTransfer(0x21, 0x20, 0, ci.id, coding, coding.size, 1000)
            conn.controlTransfer(0x21, 0x22, 0x03, ci.id, null, 0, 1000)
        }
        return Conn(c.conn, c.iface, c.inEp, c.outEp, ci)
    }

    private fun get(call: MethodCall): Conn =
        synchronized(open) { open[call.argument<Int>("h")!!] } ?: throw IllegalStateException("USB-Verbindung ist geschlossen")

    private fun transfer(call: MethodCall): Any? {
        val c = get(call)
        when (call.method) {
            "write" -> {
                val data = call.argument<ByteArray>("data")!!
                val ep = c.outEp
                if (ep == null) {
                    // HID ohne OUT-Endpunkt: SET_REPORT (Ausgabebericht, ID im ersten Byte)
                    val id = data.firstOrNull()?.toInt()?.and(0xFF) ?: 0
                    val n = c.conn.controlTransfer(0x21, 0x09, 0x0200 or id, c.iface.id, data, data.size, 2000)
                    if (n < 0) throw IllegalStateException("Senden fehlgeschlagen")
                    return null
                }
                var off = 0
                while (off < data.size) {
                    val n = c.conn.bulkTransfer(ep, data, off, data.size - off, 2000)
                    if (n < 0) throw IllegalStateException("Senden fehlgeschlagen")
                    off += n
                }
                if (ep.type == UsbConstants.USB_ENDPOINT_XFER_BULK && data.size % ep.maxPacketSize == 0) {
                    c.conn.bulkTransfer(ep, ByteArray(0), 0, 200) // Nullpaket beendet die Uebertragung
                }
                return null
            }
            "read" -> {
                val want = call.argument<Int>("n")!!
                val deadline = System.currentTimeMillis() + call.argument<Int>("timeout")!!
                val ep = c.inEp ?: throw IllegalStateException("kein Empfangs-Endpunkt")
                val buf = ByteArray(maxOf(ep.maxPacketSize, 64))
                while (c.pending.size() < want) {
                    val left = (deadline - System.currentTimeMillis()).toInt()
                    if (left <= 0) break
                    val n = c.conn.bulkTransfer(ep, buf, buf.size, left)
                    if (n > 0) c.pending.write(buf, 0, n)
                }
                val all = c.pending.toByteArray()
                val take = minOf(want, all.size)
                c.pending.reset()
                if (all.size > take) c.pending.write(all, take, all.size - take)
                return all.copyOf(take)
            }
            "readPacket" -> {
                val ep = c.inEp ?: throw IllegalStateException("kein Empfangs-Endpunkt")
                val buf = ByteArray(maxOf(ep.maxPacketSize, 64))
                val n = c.conn.bulkTransfer(ep, buf, buf.size, call.argument<Int>("timeout")!!)
                return if (n > 0) buf.copyOf(n) else ByteArray(0)
            }
            "control" -> {
                val type = call.argument<Int>("type")!!
                val req = call.argument<Int>("request")!!
                val value = call.argument<Int>("value")!!
                val idx = c.iface.id
                return if (type and 0x80 != 0) {
                    val len = call.argument<Int>("length")!!
                    val buf = ByteArray(len)
                    val n = c.conn.controlTransfer(type, req, value, idx, buf, len, 5000)
                    if (n < 0) throw IllegalStateException("DFU: USB-Fehler")
                    buf.copyOf(n)
                } else {
                    val data = call.argument<ByteArray>("data")!!
                    val n = c.conn.controlTransfer(type, req, value, idx, data, data.size, 5000)
                    if (n < 0) throw IllegalStateException("DFU: USB-Fehler")
                    null
                }
            }
            "close" -> {
                synchronized(open) { open.remove(call.argument<Int>("h")!!) }
                c.extra?.let { c.conn.releaseInterface(it) }
                c.conn.releaseInterface(c.iface)
                c.conn.close()
                return null
            }
        }
        throw IllegalArgumentException("unbekannter Befehl ${call.method}")
    }

    fun closeAll() {
        synchronized(open) {
            open.values.forEach { runCatching { it.conn.close() } }
            open.clear()
        }
        io.shutdown()
    }
}
