package ir.roozehyar.roozehyar

import android.os.Handler
import android.os.Looper
import android.util.Base64
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import ir.cafebazaar.poolakey.Connection
import ir.cafebazaar.poolakey.ConnectionState
import ir.cafebazaar.poolakey.Payment
import ir.cafebazaar.poolakey.config.PaymentConfiguration
import ir.cafebazaar.poolakey.config.SecurityCheck
import ir.cafebazaar.poolakey.entity.PurchaseInfo
import ir.cafebazaar.poolakey.entity.PurchaseState
import ir.cafebazaar.poolakey.request.PurchaseRequest
import org.json.JSONObject
import java.security.KeyFactory
import java.security.Signature
import java.security.spec.X509EncodedKeySpec
import java.util.UUID

/**
 * Poolakey is kept behind a small typed Flutter boundary. Every entitlement
 * receipt is RSA checked, including cached receipts used while offline.
 * The four products must be paid, fixed-period subscriptions without a Bazaar
 * introductory trial. Roozehyar owns its one-time first-launch trial.
 */
class BazaarBillingBridge(
    private val activity: FlutterFragmentActivity,
    private val channel: MethodChannel,
) : MethodChannel.MethodCallHandler {
    private val handler = Handler(Looper.getMainLooper())
    private var payment: Payment? = null
    private var connection: Connection? = null
    private var connectionGeneration = 0
    private var rsaKey = ""
    private var productIds = emptySet<String>()
    private var disposed = false
    private val pending = mutableSetOf<Reply>()
    private var activePurchase: Reply? = null

    init {
        channel.setMethodCallHandler(this)
    }

    private inner class Reply(private val result: MethodChannel.Result) {
        private var completed = false
        private var checkoutStarted = false
        private val timeoutAction = Runnable {
            if (activePurchase === this) activePurchase = null
            error(
                "TIMEOUT",
                if (checkoutStarted) {
                    "پاسخ خرید از بازار دریافت نشد؛ اگر پرداخت کرده‌اید، بازیابی خرید را بزنید."
                } else {
                    "پاسخی از بازار دریافت نشد؛ دوباره تلاش کنید."
                },
            )
        }

        init {
            pending.add(this)
            handler.postDelayed(timeoutAction, 30000)
        }

        fun isActive(): Boolean = !completed

        fun waitForCheckout() {
            checkoutStarted = true
            handler.removeCallbacks(timeoutAction)
            // Give payment enough time while retaining a recovery path when
            // the receiver fallback or an activity result never responds.
            handler.postDelayed(timeoutAction, 10 * 60 * 1000L)
        }

        fun success(value: Any?) {
            if (completed) return
            completed = true
            if (activePurchase === this) activePurchase = null
            pending.remove(this)
            handler.removeCallbacks(timeoutAction)
            result.success(value)
        }

        fun error(code: String, message: String) {
            if (completed) return
            completed = true
            if (activePurchase === this) activePurchase = null
            pending.remove(this)
            handler.removeCallbacks(timeoutAction)
            result.error(code, message, null)
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (disposed) {
            result.error("UNAVAILABLE", "پرداخت بازار در دسترس نیست.", null)
            return
        }
        val reply = Reply(result)
        try {
            when (call.method) {
                "configure" -> configure(call, reply)
                "loadProducts" -> loadProducts(reply)
                "restore" -> restore(reply)
                "purchase" -> purchase(call.argument<String>("productId") ?: "", reply)
                "verifyCached" -> reply.success(verifyCached(call))
                "checkTrial" -> checkTrial(reply)
                "disconnect" -> {
                    disconnect()
                    reply.success(null)
                }
                else -> reply.error("UNKNOWN_METHOD", "عملیات پرداخت شناخته نشد.")
            }
        } catch (_: Exception) {
            reply.error("BILLING", "ارتباط با بازار برقرار نشد؛ دوباره تلاش کنید.")
        }
    }

    private fun configure(call: MethodCall, reply: Reply) {
        val key = call.argument<String>("rsaPublicKey")?.trim() ?: ""
        val ids = call.argument<List<String>>("productIds")?.map { it.trim() } ?: emptyList()
        if (key.isBlank() || ids.size != 4 || ids.any { it.isBlank() } || ids.toSet().size != 4) {
            reply.error("NOT_CONFIGURED", "خرید اشتراک پس از آماده‌سازی پرداخت بازار فعال می‌شود.")
            return
        }
        try {
            // Reject malformed keys before opening any checkout UI.
            KeyFactory.getInstance("RSA").generatePublic(
                X509EncodedKeySpec(Base64.decode(key, Base64.DEFAULT)),
            )
        } catch (_: Exception) {
            reply.error("INVALID_CONFIGURATION", "تنظیمات پرداخت بازار نیاز به تکمیل دارد.")
            return
        }
        if (rsaKey == key && productIds == ids.toSet() && connection?.getState() == ConnectionState.Connected) {
            reply.success(null)
            return
        }
        if (activePurchase != null) {
            reply.error("BUSY", "لطفاً تا پایان خرید فعلی صبر کنید.")
            return
        }
        disconnect()
        val generation = connectionGeneration
        rsaKey = key
        productIds = ids.toSet()
        val newPayment = Payment(
            activity,
            PaymentConfiguration(localSecurityCheck = SecurityCheck.Enable(key), shouldSupportSubscription = true),
        )
        payment = newPayment
        var startingConnection = true
        try {
            connection = newPayment.connect {
                connectionSucceed {
                    if (generation == connectionGeneration) reply.success(null)
                }
                connectionFailed {
                    // Poolakey can reject the service route synchronously here
                    // and still connect through its receiver fallback. Wait for
                    // that outcome (or our existing timeout) before failing.
                    if (!startingConnection && generation == connectionGeneration) {
                        reply.error("BAZAAR_UNAVAILABLE", "کافه‌بازار را نصب یا به‌روز کنید و دوباره تلاش کنید.")
                    }
                }
                disconnected {
                    if (generation != connectionGeneration) return@disconnected
                    connection = null
                    payment = null
                    pending.toList().forEach {
                        it.error("DISCONNECTED", "ارتباط با بازار قطع شد؛ دوباره تلاش کنید.")
                    }
                    activePurchase = null
                }
            }
        } finally {
            startingConnection = false
        }
    }

    private fun activePayment(reply: Reply): Payment? {
        val current = payment
        if (current == null || connection?.getState() != ConnectionState.Connected) {
            reply.error("DISCONNECTED", "ارتباط با بازار برقرار نیست؛ دوباره تلاش کنید.")
            return null
        }
        return current
    }

    private fun loadProducts(reply: Reply) {
        val current = activePayment(reply) ?: return
        current.getSubscriptionSkuDetails(productIds.toList()) {
            getSkuDetailsSucceed { products ->
                reply.success(products.filter { it.sku in productIds }.map {
                    mapOf("productId" to it.sku, "title" to it.title, "description" to it.description, "price" to it.price)
                })
            }
            getSkuDetailsFailed {
                reply.error("PRODUCTS_UNAVAILABLE", "پلن‌های بازار دریافت نشدند؛ دوباره تلاش کنید.")
            }
        }
    }

    private fun restore(reply: Reply) {
        val current = activePayment(reply) ?: return
        current.getSubscribedProducts {
            querySucceed { purchases ->
                try {
                    val accepted = purchases.filter {
                        it.productId in productIds && it.purchaseState == PurchaseState.PURCHASED
                    }.map { verifiedPurchase(it) }
                    reply.success(accepted)
                } catch (_: Exception) {
                    reply.error("INVALID_RECEIPT", "اعتبار اشتراک تأیید نشد؛ دوباره بررسی کنید.")
                }
            }
            queryFailed {
                reply.error("RESTORE_FAILED", "بررسی اشتراک‌های بازار انجام نشد؛ دوباره تلاش کنید.")
            }
        }
    }

    private fun purchase(productId: String, reply: Reply) {
        val current = activePayment(reply) ?: return
        if (productId !in productIds) {
            reply.error("INVALID_PRODUCT", "این پلن برای خرید در دسترس نیست.")
            return
        }
        if (activePurchase != null) {
            reply.error("BUSY", "لطفاً تا پایان خرید فعلی صبر کنید.")
            return
        }
        activePurchase = reply
        // The SDK has no signed trial/expiry marker. A configured Bazaar trial
        // would make a full-duration grant ambiguous, so stop before checkout.
        current.checkTrialSubscription {
            checkTrialSubscriptionSucceed { trial ->
                handler.post {
                    if (!reply.isActive() || activePurchase !== reply) return@post
                    if (trial.isAvailable && trial.trialPeriodDays > 0) {
                        activePurchase = null
                        reply.error("TRIAL_CONFIGURATION", "دوره رایگان این برنامه از اولین اجرا محاسبه می‌شود؛ تنظیمات پلن بازار نیاز به هماهنگی دارد.")
                    } else {
                        startPurchase(current, productId, reply)
                    }
                }
            }
            checkTrialSubscriptionFailed {
                handler.post {
                    if (!reply.isActive() || activePurchase !== reply) return@post
                    activePurchase = null
                    reply.error("TRIAL_CHECK_FAILED", "برای بررسی پلن خرید، کافه‌بازار را به‌روز کنید و دوباره تلاش کنید.")
                }
            }
        }
    }

    private fun startPurchase(current: Payment, productId: String, reply: Reply) {
        if (!reply.isActive()) {
            if (activePurchase === reply) activePurchase = null
            return
        }
        if (activity.isFinishing || activity.isDestroyed) {
            activePurchase = null
            reply.error("UNAVAILABLE", "برای خرید، برنامه را باز کنید و دوباره تلاش کنید.")
            return
        }
        reply.waitForCheckout()
        val payload = UUID.randomUUID().toString()
        try {
            current.subscribeProduct(
                activity.activityResultRegistry,
                PurchaseRequest(productId = productId, payload = payload),
            ) {
                purchaseSucceed { purchase ->
                    if (activePurchase === reply) activePurchase = null
                    try {
                        if (purchase.productId != productId || purchase.payload != payload) {
                            throw IllegalArgumentException("Unexpected checkout receipt")
                        }
                        reply.success(verifiedPurchase(purchase))
                    } catch (_: Exception) {
                        reply.error("INVALID_RECEIPT", "اعتبار خرید تأیید نشد؛ گزینه بازیابی خرید را بزنید.")
                    }
                }
                purchaseCanceled {
                    if (activePurchase === reply) activePurchase = null
                    reply.success(null)
                }
                purchaseFailed {
                    if (activePurchase === reply) activePurchase = null
                    reply.error("PURCHASE_FAILED", "خرید کامل نشد؛ در صورت پرداخت، بازیابی خرید را بزنید.")
                }
                failedToBeginFlow {
                    if (activePurchase === reply) activePurchase = null
                    reply.error("CHECKOUT_UNAVAILABLE", "صفحه پرداخت بازار باز نشد؛ دوباره تلاش کنید.")
                }
            }
        } catch (_: Exception) {
            if (activePurchase === reply) activePurchase = null
            reply.error("CHECKOUT_UNAVAILABLE", "صفحه پرداخت بازار باز نشد؛ دوباره تلاش کنید.")
        }
    }

    private fun verifiedPurchase(purchase: PurchaseInfo): Map<String, Any?> {
        require(purchase.packageName == activity.packageName)
        require(purchase.productId in productIds)
        require(purchase.purchaseState == PurchaseState.PURCHASED)
        require(purchase.purchaseToken.isNotBlank() && purchase.purchaseTime > 0)
        require(verifySignature(rsaKey, purchase.originalJson, purchase.dataSignature))
        return mapOf(
            "productId" to purchase.productId,
            "purchaseTime" to purchase.purchaseTime,
            "purchaseToken" to purchase.purchaseToken,
            "originalJson" to purchase.originalJson,
            "dataSignature" to purchase.dataSignature,
            "orderId" to purchase.orderId,
            "purchaseState" to purchase.purchaseState.name,
            "verified" to true,
            "isTrial" to false,
        )
    }

    private fun verifyCached(call: MethodCall): Boolean {
        return try {
            val key = call.argument<String>("rsaPublicKey") ?: return false
            val ids = call.argument<List<String>>("productIds")?.toSet() ?: return false
            if (ids.size != 4 || ids.any { it.isBlank() }) return false
            val receipt = call.argument<Map<String, Any?>>("receipt") ?: return false
            val original = receipt["originalJson"] as? String ?: return false
            val signature = receipt["dataSignature"] as? String ?: return false
            if (!verifySignature(key, original, signature)) return false
            val signed = JSONObject(original)
            // Compare every field used by Dart access decisions to the signed
            // source. An edited JSON cache is never accepted as an entitlement.
            val token = signed.optString("purchaseToken")
            val productId = signed.optString("productId")
            val time = signed.optLong("purchaseTime")
            signed.optString("packageName") == activity.packageName &&
                signed.optInt("purchaseState", -1) == 0 &&
                token.isNotBlank() && time > 0 && productId in ids &&
                productId == receipt["productId"] && token == receipt["purchaseToken"] &&
                time == (receipt["purchaseTime"] as? Number)?.toLong() &&
                signed.optString("orderId") == (receipt["orderId"] as? String ?: "") &&
                receipt["purchaseState"] == "PURCHASED" && receipt["isTrial"] == false &&
                receipt["expiresAtUtc"] == null
        } catch (_: Exception) {
            false
        }
    }

    private fun verifySignature(key: String, data: String, signature: String): Boolean {
        if (key.isBlank() || data.isBlank() || signature.isBlank()) return false
        val publicKey = KeyFactory.getInstance("RSA").generatePublic(
            X509EncodedKeySpec(Base64.decode(key, Base64.DEFAULT)),
        )
        return Signature.getInstance("SHA1withRSA").run {
            initVerify(publicKey)
            update(data.toByteArray(Charsets.UTF_8))
            verify(Base64.decode(signature, Base64.DEFAULT))
        }
    }

    private fun checkTrial(reply: Reply) {
        val current = activePayment(reply) ?: return
        current.checkTrialSubscription {
            checkTrialSubscriptionSucceed { trial ->
                handler.post {
                    reply.success(mapOf("isAvailable" to trial.isAvailable, "periodDays" to trial.trialPeriodDays))
                }
            }
            checkTrialSubscriptionFailed {
                handler.post { reply.error("TRIAL_CHECK_FAILED", "بررسی دوره رایگان بازار انجام نشد.") }
            }
        }
    }

    private fun disconnect() {
        // Poolakey invokes disconnected synchronously during disconnect(). An
        // old connection must not invalidate a new configure request.
        connectionGeneration++
        val old = connection
        connection = null
        payment = null
        old?.disconnect()
    }

    fun release() {
        disposed = true
        pending.toList().forEach { it.error("UNAVAILABLE", "پرداخت بازار بسته شد؛ دوباره تلاش کنید.") }
        activePurchase = null
        disconnect()
        channel.setMethodCallHandler(null)
    }
}
