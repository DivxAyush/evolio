package com.trivon.evolio

import android.content.Context
import android.graphics.*
import org.json.JSONObject
import java.text.NumberFormat
import java.text.SimpleDateFormat
import java.util.*
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

data class WidgetWeekDay(
    val label: String,
    val done: Boolean,
    val isToday: Boolean
)

data class EvolioWidgetSnapshot(
    val loggedIn: Boolean,
    val isFreshDay: Boolean,
    val totalCount: Int,
    val completedCount: Int,
    val remainingCount: Int,
    val completionPct: Int,
    val streakDays: Int,
    val calories: Int,
    val targetCalories: Int,
    val todaySteps: Int,
    val todayDistanceMeters: Int,
    val weekDays: List<WidgetWeekDay>
)

object EvolioWidgetReader {
    private fun todayIso(): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    fun read(context: Context): EvolioWidgetSnapshot {
        val prefs = context.getSharedPreferences(
            RemainingTasksWidgetProvider.PREFS_NAME,
            Context.MODE_PRIVATE
        )
        val raw = prefs.getString(RemainingTasksWidgetProvider.KEY_PAYLOAD, null)
        val passiveSteps = try {
            PassiveStepCounter.getTodaySteps(context)
        } catch (_: Exception) {
            0
        }

        val defaultDays = listOf(
            WidgetWeekDay("S", true, false),
            WidgetWeekDay("M", true, false),
            WidgetWeekDay("T", true, false),
            WidgetWeekDay("W", true, false),
            WidgetWeekDay("T", false, true)
        )

        if (raw.isNullOrEmpty()) {
            return EvolioWidgetSnapshot(
                loggedIn = false,
                isFreshDay = false,
                totalCount = 0,
                completedCount = 0,
                remainingCount = 0,
                completionPct = 0,
                streakDays = 0,
                calories = 0,
                targetCalories = 2000,
                todaySteps = passiveSteps,
                todayDistanceMeters = (passiveSteps * 0.74).toInt(),
                weekDays = defaultDays
            )
        }

        return try {
            val obj = JSONObject(raw)
            val loggedIn = obj.optBoolean("loggedIn", false)
            val localDate = obj.optString("localDate", "")
            val isFreshDay = localDate.isNotEmpty() && localDate == todayIso()
            val payloadSteps = if (isFreshDay) obj.optInt("todaySteps", 0) else 0
            val steps = max(payloadSteps, passiveSteps)
            val payloadDist = if (isFreshDay) obj.optInt("todayDistanceMeters", 0) else 0
            val dist = if (payloadDist > 0) payloadDist else (steps * 0.74).toInt()

            val weekArr = obj.optJSONArray("weekDays")
            val parsedDays = mutableListOf<WidgetWeekDay>()
            if (weekArr != null && weekArr.length() > 0) {
                for (i in 0 until weekArr.length()) {
                    val d = weekArr.optJSONObject(i) ?: continue
                    parsedDays.add(
                        WidgetWeekDay(
                            label = d.optString("label", "D"),
                            done = d.optBoolean("done", false),
                            isToday = d.optBoolean("isToday", false)
                        )
                    )
                }
            }

            EvolioWidgetSnapshot(
                loggedIn = loggedIn,
                isFreshDay = isFreshDay,
                totalCount = if (loggedIn && isFreshDay) obj.optInt("totalCount", 0) else 0,
                completedCount = if (loggedIn && isFreshDay) obj.optInt("completedCount", 0) else 0,
                remainingCount = if (loggedIn && isFreshDay) obj.optInt("remainingCount", 0) else 0,
                completionPct = if (loggedIn && isFreshDay) obj.optInt("completionPercentage", 0).coerceIn(0, 100) else 0,
                streakDays = if (loggedIn) obj.optInt("streakDays", 0) else 0,
                calories = if (loggedIn && isFreshDay) obj.optInt("calories", 0) else 0,
                targetCalories = obj.optInt("targetCalories", 2000).coerceAtLeast(1),
                todaySteps = steps,
                todayDistanceMeters = dist,
                weekDays = if (parsedDays.isNotEmpty()) parsedDays else defaultDays
            )
        } catch (_: Exception) {
            EvolioWidgetSnapshot(
                loggedIn = false,
                isFreshDay = false,
                totalCount = 0,
                completedCount = 0,
                remainingCount = 0,
                completionPct = 0,
                streakDays = 0,
                calories = 0,
                targetCalories = 2000,
                todaySteps = passiveSteps,
                todayDistanceMeters = (passiveSteps * 0.74).toInt(),
                weekDays = defaultDays
            )
        }
    }
}

object EvolioWidgetCanvas {

    private fun newAaPaint(): Paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)

    private fun drawRoundedCard(
        canvas: Canvas,
        w: Float,
        h: Float,
        radius: Float,
        shader: Shader
    ) {
        val paint = newAaPaint().apply { this.shader = shader }
        canvas.drawRoundRect(RectF(0f, 0f, w, h), radius, radius, paint)
    }

    private fun drawFlameIcon(canvas: Canvas, cx: Float, cy: Float, scale: Float, showAlert: Boolean) {
        val p = newAaPaint().apply {
            shader = LinearGradient(
                cx, cy - 18f * scale, cx, cy + 16f * scale,
                Color.parseColor("#FEF08A"),
                Color.parseColor("#F97316"),
                Shader.TileMode.CLAMP
            )
        }
        val path = Path().apply {
            moveTo(cx, cy - 18f * scale)
            cubicTo(
                cx + 10f * scale, cy - 7f * scale,
                cx + 14f * scale, cy + 2f * scale,
                cx + 11f * scale, cy + 10f * scale
            )
            cubicTo(
                cx + 8f * scale, cy + 17f * scale,
                cx - 8f * scale, cy + 17f * scale,
                cx - 11f * scale, cy + 10f * scale
            )
            cubicTo(
                cx - 14f * scale, cy + 3f * scale,
                cx - 8f * scale, cy - 5f * scale,
                cx - 5f * scale, cy - 9f * scale
            )
            cubicTo(
                cx - 3f * scale, cy - 3f * scale,
                cx - 1f * scale, cy - 11f * scale,
                cx, cy - 18f * scale
            )
            close()
        }
        canvas.drawPath(path, p)

        // Inner warm core
        val core = newAaPaint().apply { color = Color.parseColor("#FFFBEB") }
        canvas.drawCircle(cx, cy + 6f * scale, 4.5f * scale, core)

        if (showAlert) {
            val badgePaint = newAaPaint().apply { color = Color.parseColor("#FFF7ED") }
            val bx = cx + 9f * scale
            val by = cy + 10f * scale
            canvas.drawCircle(bx, by, 6.2f * scale, badgePaint)
            val txtPaint = newAaPaint().apply {
                color = Color.parseColor("#EA580C")
                textSize = 9.5f * scale
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                textAlign = Paint.Align.CENTER
            }
            canvas.drawText("!", bx, by + 3.4f * scale, txtPaint)
        }
    }

    /**
     * 1. Wide Streak & Mascot Face Card (4x2) — Inspired by screenshots 1, 2 & 5.
     */
    fun renderStreakMascotWide(data: EvolioWidgetSnapshot): Bitmap {
        val w = 560
        val h = 280
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val wf = w.toFloat()
        val hf = h.toFloat()

        val allDone = !data.loggedIn || data.totalCount == 0 || data.remainingCount == 0
        val bgShader = if (allDone) {
            LinearGradient(
                0f, 0f, wf, hf,
                intArrayOf(
                    Color.parseColor("#2E140B"),
                    Color.parseColor("#7C2D12"),
                    Color.parseColor("#D9531E")
                ),
                floatArrayOf(0f, 0.5f, 1f),
                Shader.TileMode.CLAMP
            )
        } else {
            LinearGradient(
                0f, 0f, wf, hf,
                intArrayOf(
                    Color.parseColor("#2E1065"),
                    Color.parseColor("#5B21B6"),
                    Color.parseColor("#6366F1")
                ),
                floatArrayOf(0f, 0.5f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        drawRoundedCard(canvas, wf, hf, 40f, bgShader)

        // Subtle glass border
        val borderPaint = newAaPaint().apply {
            style = Paint.Style.STROKE
            strokeWidth = 2f
            color = Color.argb(42, 255, 255, 255)
        }
        canvas.drawRoundRect(RectF(1f, 1f, wf - 1f, hf - 1f), 40f, 40f, borderPaint)

        // Top-left Flame + Streak Count
        val streakText = "${data.streakDays} ${if (data.streakDays == 1) "day" else "days"}"
        drawFlameIcon(canvas, 50f, 56f, 1.35f, showAlert = !allDone)

        val titlePaint = newAaPaint().apply {
            color = Color.WHITE
            textSize = 40f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        canvas.drawText(streakText, 82f, 69f, titlePaint)

        val subText = when {
            !data.loggedIn -> "Open Evolio to sync"
            data.remainingCount > 0 -> "${data.remainingCount} tasks waiting today"
            data.totalCount > 0 -> "Keep the flame lit!"
            else -> "Ready for today's goals"
        }
        val subPaint = newAaPaint().apply {
            color = Color.argb(215, 255, 255, 255)
            textSize = 21f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.NORMAL)
        }
        canvas.drawText(subText, 34f, 108f, subPaint)

        // 5-day weekday check-strip capsule (matching screenshot #2 & #5)
        val days = data.weekDays.take(5)
        val startX = 46f
        val stepX = 46f
        val labelY = 166f
        val circleY = 204f

        // Count consecutive done from left for pill stretch
        var consecutiveDone = 0
        for (d in days) {
            if (d.done) consecutiveDone++ else break
        }
        if (consecutiveDone > 0) {
            val pillLeft = startX - 20f
            val pillRight = startX + (consecutiveDone - 1) * stepX + 20f
            val pillPaint = newAaPaint().apply {
                color = if (allDone) Color.argb(72, 255, 255, 255) else Color.argb(65, 255, 255, 255)
            }
            canvas.drawRoundRect(
                RectF(pillLeft, circleY - 19f, pillRight, circleY + 19f),
                20f, 20f, pillPaint
            )
        }

        val dayLabelPaint = newAaPaint().apply {
            color = Color.argb(220, 255, 255, 255)
            textSize = 16f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            textAlign = Paint.Align.CENTER
        }
        val checkPaint = newAaPaint().apply {
            color = Color.WHITE
            style = Paint.Style.STROKE
            strokeWidth = 3.5f
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        for (i in days.indices) {
            val cx = startX + i * stepX
            canvas.drawText(days[i].label, cx, labelY, dayLabelPaint)
            if (days[i].done) {
                val cPaint = newAaPaint().apply {
                    color = Color.argb(40, 255, 255, 255)
                }
                canvas.drawCircle(cx, circleY, 13f, cPaint)
                val cp = Path().apply {
                    moveTo(cx - 6f, circleY + 0.5f)
                    lineTo(cx - 1.5f, circleY + 5f)
                    lineTo(cx + 6.5f, circleY - 4.5f)
                }
                canvas.drawPath(cp, checkPaint)
            } else {
                val emptyPaint = newAaPaint().apply {
                    color = Color.argb(75, 15, 23, 42)
                }
                canvas.drawCircle(cx, circleY, 15f, emptyPaint)
            }
        }

        // Right-side expressive Mascot Character Face
        canvas.save()
        canvas.clipPath(Path().apply { addRoundRect(RectF(0f, 0f, wf, hf), 40f, 40f, Path.Direction.CW) })
        if (allDone) {
            drawLanternOwlFace(canvas, wf - 122f, hf + 6f)
        } else {
            drawSleepyDeterminedMascot(canvas, wf - 122f, hf + 6f)
        }
        canvas.restore()

        return bmp
    }

    private fun drawLanternOwlFace(canvas: Canvas, cx: Float, bottomY: Float) {
        // Side wings
        val wingPaint = newAaPaint().apply { color = Color.parseColor("#084C61") }
        canvas.drawOval(RectF(cx - 102f, bottomY - 128f, cx - 20f, bottomY + 30f), wingPaint)
        canvas.drawOval(RectF(cx + 20f, bottomY - 128f, cx + 102f, bottomY + 30f), wingPaint)

        // Glowing antennas
        val stemPaint = newAaPaint().apply {
            color = Color.parseColor("#0E7490")
            strokeWidth = 9f
            strokeCap = Paint.Cap.ROUND
        }
        canvas.drawLine(cx - 32f, bottomY - 134f, cx - 50f, bottomY - 172f, stemPaint)
        canvas.drawLine(cx + 32f, bottomY - 134f, cx + 50f, bottomY - 172f, stemPaint)
        val orbGlow = newAaPaint().apply {
            shader = RadialGradient(
                cx - 50f, bottomY - 174f, 18f,
                intArrayOf(Color.parseColor("#FDE047"), Color.parseColor("#F97316"), Color.TRANSPARENT),
                floatArrayOf(0.25f, 0.55f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawCircle(cx - 50f, bottomY - 174f, 18f, orbGlow)
        val orbGlowR = newAaPaint().apply {
            shader = RadialGradient(
                cx + 50f, bottomY - 174f, 18f,
                intArrayOf(Color.parseColor("#FDE047"), Color.parseColor("#F97316"), Color.TRANSPARENT),
                floatArrayOf(0.25f, 0.55f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawCircle(cx + 50f, bottomY - 174f, 18f, orbGlowR)

        // Round head body
        val headPaint = newAaPaint().apply {
            shader = RadialGradient(
                cx, bottomY - 96f, 88f,
                intArrayOf(Color.parseColor("#22D3EE"), Color.parseColor("#0E7490"), Color.parseColor("#083344")),
                floatArrayOf(0f, 0.65f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawCircle(cx, bottomY - 72f, 76f, headPaint)

        // Eye beam rays
        val rayPaint = newAaPaint().apply {
            shader = LinearGradient(
                cx - 32f, bottomY - 82f, cx - 155f, bottomY - 150f,
                Color.argb(170, 255, 255, 255), Color.TRANSPARENT, Shader.TileMode.CLAMP
            )
            strokeWidth = 7f
            strokeCap = Paint.Cap.ROUND
        }
        canvas.drawLine(cx - 30f, bottomY - 82f, cx - 140f, bottomY - 142f, rayPaint)
        val rayPaintR = newAaPaint().apply {
            shader = LinearGradient(
                cx + 32f, bottomY - 82f, cx + 145f, bottomY - 145f,
                Color.argb(170, 255, 255, 255), Color.TRANSPARENT, Shader.TileMode.CLAMP
            )
            strokeWidth = 7f
            strokeCap = Paint.Cap.ROUND
        }
        canvas.drawLine(cx + 30f, bottomY - 82f, cx + 130f, bottomY - 138f, rayPaintR)

        // 4-point star sparkle eyes
        drawFourPointStar(canvas, cx - 28f, bottomY - 82f, 24f, Color.WHITE)
        drawFourPointStar(canvas, cx + 28f, bottomY - 82f, 24f, Color.WHITE)

        // Golden orange beak
        val beak = newAaPaint().apply { color = Color.parseColor("#F59E0B") }
        val beakPath = Path().apply {
            moveTo(cx - 10f, bottomY - 56f)
            lineTo(cx + 10f, bottomY - 56f)
            lineTo(cx, bottomY - 38f)
            close()
        }
        canvas.drawPath(beakPath, beak)
    }

    private fun drawFourPointStar(canvas: Canvas, cx: Float, cy: Float, r: Float, color: Int) {
        val glow = newAaPaint().apply {
            shader = RadialGradient(
                cx, cy, r * 1.15f,
                intArrayOf(Color.WHITE, Color.argb(140, 165, 243, 252), Color.TRANSPARENT),
                floatArrayOf(0.15f, 0.5f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawCircle(cx, cy, r * 1.15f, glow)
        val star = newAaPaint().apply { this.color = color }
        val p = Path().apply {
            moveTo(cx, cy - r)
            quadTo(cx + r * 0.16f, cy - r * 0.16f, cx + r, cy)
            quadTo(cx + r * 0.16f, cy + r * 0.16f, cx, cy + r)
            quadTo(cx - r * 0.16f, cy + r * 0.16f, cx - r, cy)
            quadTo(cx - r * 0.16f, cy - r * 0.16f, cx, cy - r)
            close()
        }
        canvas.drawPath(p, star)
    }

    private fun drawSleepyDeterminedMascot(canvas: Canvas, cx: Float, bottomY: Float) {
        // Lime body head (screenshot #5 homage)
        val bodyPaint = newAaPaint().apply {
            shader = LinearGradient(
                cx, bottomY - 145f, cx, bottomY,
                Color.parseColor("#A3E635"), Color.parseColor("#65A30D"), Shader.TileMode.CLAMP
            )
        }
        val bodyPath = Path().apply {
            moveTo(cx - 76f, bottomY)
            lineTo(cx - 72f, bottomY - 96f)
            quadTo(cx - 72f, bottomY - 138f, cx - 44f, bottomY - 122f)
            quadTo(cx, bottomY - 102f, cx + 44f, bottomY - 122f)
            quadTo(cx + 72f, bottomY - 138f, cx + 72f, bottomY - 96f)
            lineTo(cx + 76f, bottomY)
            close()
        }
        canvas.drawPath(bodyPath, bodyPaint)

        // Half-lidded determined eyes
        val eyeRing = newAaPaint().apply { color = Color.parseColor("#BEF264") }
        canvas.drawCircle(cx - 28f, bottomY - 66f, 22f, eyeRing)
        canvas.drawCircle(cx + 28f, bottomY - 66f, 22f, eyeRing)

        val whiteEye = newAaPaint().apply { color = Color.WHITE }
        canvas.drawCircle(cx - 26f, bottomY - 65f, 15f, whiteEye)
        canvas.drawCircle(cx + 28f, bottomY - 65f, 15f, whiteEye)

        val pupil = newAaPaint().apply { color = Color.parseColor("#18181B") }
        canvas.drawCircle(cx - 29f, bottomY - 64f, 8.5f, pupil)
        canvas.drawCircle(cx + 25f, bottomY - 64f, 8.5f, pupil)

        // Heavy eyelids looking at user
        val lid = newAaPaint().apply { color = Color.parseColor("#84CC16") }
        canvas.drawRect(RectF(cx - 48f, bottomY - 92f, cx - 4f, bottomY - 68f), lid)
        canvas.drawRect(RectF(cx + 6f, bottomY - 92f, cx + 48f, bottomY - 68f), lid)

        // Orange beak
        val beak = newAaPaint().apply { color = Color.parseColor("#F59E0B") }
        canvas.drawOval(RectF(cx - 9f, bottomY - 56f, cx + 11f, bottomY - 40f), beak)

        // Chin-resting wing on right
        val handPaint = newAaPaint().apply { color = Color.parseColor("#4D7C0F") }
        canvas.drawOval(RectF(cx + 22f, bottomY - 46f, cx + 82f, bottomY + 14f), handPaint)
    }

    /**
     * 2. Mini Square Streak Mascot (2x2) — Inspired by screenshots 1 (bottom), 3 & 6.
     */
    fun renderStreakMascotMini(data: EvolioWidgetSnapshot): Bitmap {
        val size = 340
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val sf = size.toFloat()

        val allDone = data.loggedIn && data.totalCount > 0 && data.remainingCount == 0
        if (allDone) {
            // Screenshot #6 homage: Vibrant purple + athletic headband lime mascot flexing!
            drawRoundedCard(
                canvas, sf, sf, 48f,
                LinearGradient(
                    0f, 0f, sf, sf,
                    Color.parseColor("#7E22CE"),
                    Color.parseColor("#A855F7"),
                    Shader.TileMode.CLAMP
                )
            )
            drawFlameIcon(canvas, 56f, 58f, 1.35f, showAlert = false)
            val numPaint = newAaPaint().apply {
                color = Color.WHITE
                textSize = 44f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            }
            canvas.drawText("${data.streakDays}", 88f, 72f, numPaint)

            val subPaint = newAaPaint().apply {
                color = Color.argb(225, 255, 255, 255)
                textSize = 20f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            }
            canvas.drawText("On fire today!", 36f, 108f, subPaint)

            // Cute flexing athletic lime mascot
            canvas.save()
            canvas.clipPath(Path().apply { addRoundRect(RectF(0f, 0f, sf, sf), 48f, 48f, Path.Direction.CW) })
            drawAthleticHeadbandMascot(canvas, sf * 0.5f, sf + 8f)
            canvas.restore()
        } else {
            // Screenshot #3 homage: Dark espresso card + glowing golden eyes beneath furrowed brows
            drawRoundedCard(
                canvas, sf, sf, 48f,
                LinearGradient(
                    0f, 0f, 0f, sf,
                    Color.parseColor("#1D0B05"),
                    Color.parseColor("#3B1508"),
                    Shader.TileMode.CLAMP
                )
            )
            drawFlameIcon(canvas, 56f, 58f, 1.35f, showAlert = true)
            val numPaint = newAaPaint().apply {
                color = Color.WHITE
                textSize = 44f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            }
            canvas.drawText("${data.streakDays}", 90f, 72f, numPaint)

            val subText = if (!data.loggedIn) "Tap to sync Evolio" else "Don't leave me dark"
            val subPaint = newAaPaint().apply {
                color = Color.argb(215, 254, 243, 199)
                textSize = 22f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.NORMAL)
            }
            canvas.drawText(subText, 32f, 112f, subPaint)

            // Glowing ember eyes peering from the shadow
            drawGlowingShadowEyes(canvas, sf)
        }

        return bmp
    }

    private fun drawGlowingShadowEyes(canvas: Canvas, sf: Float) {
        val leftCx = sf * 0.28f
        val rightCx = sf * 0.72f
        val eyeY = sf * 0.72f

        for (ex in floatArrayOf(leftCx, rightCx)) {
            val aura = newAaPaint().apply {
                shader = RadialGradient(
                    ex, eyeY, 64f,
                    intArrayOf(Color.argb(135, 251, 146, 60), Color.TRANSPARENT),
                    floatArrayOf(0.15f, 1f),
                    Shader.TileMode.CLAMP
                )
            }
            canvas.drawCircle(ex, eyeY, 64f, aura)

            val eyePaint = newAaPaint().apply {
                shader = RadialGradient(
                    ex, eyeY - 4f, 44f,
                    intArrayOf(Color.parseColor("#FEF08A"), Color.parseColor("#F97316"), Color.parseColor("#9A3412")),
                    floatArrayOf(0.1f, 0.65f, 1f),
                    Shader.TileMode.CLAMP
                )
            }
            canvas.drawOval(RectF(ex - 42f, eyeY - 26f, ex + 42f, eyeY + 28f), eyePaint)
        }

        // Dark expressive furrowed brows covering top of glowing eyes
        val browPaint = newAaPaint().apply {
            color = Color.parseColor("#1D0B05")
            strokeWidth = 30f
            strokeCap = Paint.Cap.ROUND
        }
        canvas.drawLine(leftCx - 54f, eyeY - 36f, leftCx + 42f, eyeY - 14f, browPaint)
        canvas.drawLine(rightCx + 54f, eyeY - 36f, rightCx - 42f, eyeY - 14f, browPaint)
    }

    private fun drawAthleticHeadbandMascot(canvas: Canvas, cx: Float, bottomY: Float) {
        // Flexing arm on right
        val armPaint = newAaPaint().apply { color = Color.parseColor("#84CC16") }
        canvas.drawOval(RectF(cx + 52f, bottomY - 125f, cx + 114f, bottomY - 40f), armPaint)
        canvas.drawCircle(cx + 88f, bottomY - 122f, 26f, armPaint)

        // Head & body
        val bodyPaint = newAaPaint().apply {
            shader = LinearGradient(
                cx, bottomY - 175f, cx, bottomY,
                Color.parseColor("#BEF264"), Color.parseColor("#65A30D"), Shader.TileMode.CLAMP
            )
        }
        val bodyPath = Path().apply {
            moveTo(cx - 90f, bottomY)
            lineTo(cx - 84f, bottomY - 115f)
            quadTo(cx - 80f, bottomY - 165f, cx - 44f, bottomY - 146f)
            quadTo(cx, bottomY - 128f, cx + 44f, bottomY - 146f)
            quadTo(cx + 80f, bottomY - 165f, cx + 84f, bottomY - 115f)
            lineTo(cx + 90f, bottomY)
            close()
        }
        canvas.drawPath(bodyPath, bodyPaint)

        // Electric cyan sweatband
        val bandPaint = newAaPaint().apply {
            color = Color.parseColor("#22D3EE")
            strokeWidth = 22f
            strokeCap = Paint.Cap.ROUND
        }
        canvas.drawLine(cx - 76f, bottomY - 122f, cx + 76f, bottomY - 110f, bandPaint)

        // Happy sparkling eyes
        val whiteEye = newAaPaint().apply { color = Color.WHITE }
        canvas.drawCircle(cx - 32f, bottomY - 76f, 20f, whiteEye)
        canvas.drawCircle(cx + 32f, bottomY - 74f, 20f, whiteEye)
        val pupil = newAaPaint().apply { color = Color.parseColor("#18181B") }
        canvas.drawCircle(cx - 28f, bottomY - 76f, 10f, pupil)
        canvas.drawCircle(cx + 34f, bottomY - 74f, 10f, pupil)
        canvas.drawCircle(cx - 24f, bottomY - 80f, 3.5f, whiteEye)
        canvas.drawCircle(cx + 38f, bottomY - 78f, 3.5f, whiteEye)

        // Cheerful beak
        val beak = newAaPaint().apply { color = Color.parseColor("#F59E0B") }
        val bp = Path().apply {
            moveTo(cx - 12f, bottomY - 62f)
            lineTo(cx + 12f, bottomY - 62f)
            lineTo(cx, bottomY - 40f)
            close()
        }
        canvas.drawPath(bp, beak)
    }

    /**
     * 3. Energy + Steps + Distance Ring Wide Card (4x2) — Inspired by screenshot #4 top.
     */
    fun renderEnergyStepsRingWide(data: EvolioWidgetSnapshot): Bitmap {
        val w = 560
        val h = 280
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val wf = w.toFloat()
        val hf = h.toFloat()

        drawRoundedCard(
            canvas, wf, hf, 42f,
            LinearGradient(
                0f, 0f, wf, hf,
                Color.parseColor("#111114"), Color.parseColor("#18181D"), Shader.TileMode.CLAMP
            )
        )
        val borderPaint = newAaPaint().apply {
            style = Paint.Style.STROKE
            strokeWidth = 2f
            color = Color.argb(30, 255, 255, 255)
        }
        canvas.drawRoundRect(RectF(1f, 1f, wf - 1f, hf - 1f), 42f, 42f, borderPaint)

        // Left thick glowing progress ring
        val ratio = (data.calories.toFloat() / data.targetCalories.toFloat()).coerceIn(0.06f, 1f)
        drawFitnessRing(canvas, cx = 136f, cy = hf / 2f, radius = 84f, stroke = 34f, progress = ratio)

        // Right telemetry column
        val colX = 276f
        val labelPaint = newAaPaint().apply {
            color = Color.argb(175, 255, 255, 255)
            textSize = 16f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            letterSpacing = 0.08f
        }
        val orangePaint = newAaPaint().apply {
            color = Color.parseColor("#FF5E3A")
            textSize = 36f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val targetPaint = newAaPaint().apply {
            color = Color.parseColor("#FF5E3A")
            textSize = 20f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val whiteValPaint = newAaPaint().apply {
            color = Color.WHITE
            textSize = 34f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val unitPaint = newAaPaint().apply {
            color = Color.argb(215, 255, 255, 255)
            textSize = 18f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }

        // ENERGY
        canvas.drawText("ENERGY", colX, 58f, labelPaint)
        val calStr = "${data.calories}"
        canvas.drawText(calStr, colX, 98f, orangePaint)
        val calWidth = orangePaint.measureText(calStr)
        canvas.drawText("/${data.targetCalories} KCAL", colX + calWidth + 4f, 96f, targetPaint)

        // STEPS
        canvas.drawText("STEPS", colX, 136f, labelPaint)
        val stepsFormatted = NumberFormat.getNumberInstance(Locale.US).format(data.todaySteps)
        canvas.drawText(stepsFormatted, colX, 174f, whiteValPaint)

        // DISTANCE
        canvas.drawText("DISTANCE", colX, 212f, labelPaint)
        val kmStr = String.format(Locale.US, "%.1f", data.todayDistanceMeters / 1000.0)
        canvas.drawText(kmStr, colX, 250f, whiteValPaint)
        val kmWidth = whiteValPaint.measureText(kmStr)
        canvas.drawText("KM", colX + kmWidth + 4f, 248f, unitPaint)

        return bmp
    }

    /**
     * 4. Mini Energy Ring Card (2x2) — Inspired by screenshot #4 bottom-left.
     */
    fun renderEnergyRingMini(data: EvolioWidgetSnapshot): Bitmap {
        val size = 340
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val sf = size.toFloat()

        drawRoundedCard(
            canvas, sf, sf, 48f,
            LinearGradient(
                0f, 0f, sf, sf,
                Color.parseColor("#111114"), Color.parseColor("#18181D"), Shader.TileMode.CLAMP
            )
        )
        val ratio = (data.calories.toFloat() / data.targetCalories.toFloat()).coerceIn(0.06f, 1f)
        drawFitnessRing(canvas, cx = 112f, cy = 116f, radius = 64f, stroke = 28f, progress = ratio)

        val labelPaint = newAaPaint().apply {
            color = Color.argb(175, 255, 255, 255)
            textSize = 18f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            letterSpacing = 0.08f
        }
        canvas.drawText("ENERGY", 34f, 244f, labelPaint)

        val orangePaint = newAaPaint().apply {
            color = Color.parseColor("#FF5E3A")
            textSize = 42f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val calStr = "${data.calories}"
        canvas.drawText(calStr, 34f, 294f, orangePaint)
        val calWidth = orangePaint.measureText(calStr)

        val targetPaint = newAaPaint().apply {
            color = Color.parseColor("#FF5E3A")
            textSize = 22f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        canvas.drawText("/${data.targetCalories} KCAL", 38f + calWidth, 292f, targetPaint)

        return bmp
    }

    /**
     * 5. Quick Start Run Mini Card (2x2) — Inspired by screenshot #4 bottom-right.
     */
    fun renderQuickRunMini(data: EvolioWidgetSnapshot): Bitmap {
        val size = 340
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val sf = size.toFloat()

        drawRoundedCard(
            canvas, sf, sf, 48f,
            LinearGradient(
                0f, 0f, sf, sf,
                Color.parseColor("#043934"), Color.parseColor("#064E46"), Shader.TileMode.CLAMP
            )
        )

        val mintColor = Color.parseColor("#10F5C4")
        drawRunnerGlyph(canvas, 66f, 92f, 1.5f, mintColor)

        val titlePaint = newAaPaint().apply {
            color = Color.WHITE
            textSize = 36f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        canvas.drawText("Start Run", 36f, 248f, titlePaint)

        // Small play dot + Start session
        val dotPaint = newAaPaint().apply { color = mintColor }
        canvas.drawCircle(48f, 286f, 12f, dotPaint)
        val tri = newAaPaint().apply { color = Color.parseColor("#043934") }
        val tp = Path().apply {
            moveTo(45f, 280f)
            lineTo(54f, 286f)
            lineTo(45f, 292f)
            close()
        }
        canvas.drawPath(tp, tri)

        val subPaint = newAaPaint().apply {
            color = mintColor
            textSize = 23f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val distLabel = if (data.todayDistanceMeters > 0) {
            "${String.format(Locale.US, "%.1f", data.todayDistanceMeters / 1000.0)} km today"
        } else {
            "Start session"
        }
        canvas.drawText(distLabel, 72f, 294f, subPaint)

        return bmp
    }

    private fun drawFitnessRing(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        radius: Float,
        stroke: Float,
        progress: Float
    ) {
        val trackGlow = newAaPaint().apply {
            shader = RadialGradient(
                cx, cy, radius + stroke,
                intArrayOf(Color.argb(40, 255, 94, 58), Color.TRANSPARENT),
                floatArrayOf(0.55f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawCircle(cx, cy, radius + stroke, trackGlow)

        val trackPaint = newAaPaint().apply {
            style = Paint.Style.STROKE
            strokeWidth = stroke
            color = Color.parseColor("#382018")
        }
        canvas.drawCircle(cx, cy, radius, trackPaint)

        val sweep = (360f * progress).coerceIn(18f, 360f)
        val arcPaint = newAaPaint().apply {
            style = Paint.Style.STROKE
            strokeWidth = stroke
            strokeCap = Paint.Cap.ROUND
            color = Color.parseColor("#FF5E3A")
        }
        val rect = RectF(cx - radius, cy - radius, cx + radius, cy + radius)
        canvas.drawArc(rect, -90f, sweep, false, arcPaint)

        // 12 o'clock badge circle with right arrow
        val bx = cx
        val by = cy - radius
        val badgeRadius = stroke * 0.48f
        val ringOutline = newAaPaint().apply { color = Color.parseColor("#111114") }
        canvas.drawCircle(bx, by, badgeRadius + 2.5f, ringOutline)
        val badgeFill = newAaPaint().apply { color = Color.parseColor("#FF5E3A") }
        canvas.drawCircle(bx, by, badgeRadius, badgeFill)

        val arrowPaint = newAaPaint().apply {
            color = Color.parseColor("#111114")
            style = Paint.Style.STROKE
            strokeWidth = 3.2f
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        val ap = Path().apply {
            moveTo(bx - 6f, by)
            lineTo(bx + 6f, by)
            moveTo(bx + 2f, by - 4f)
            lineTo(bx + 6f, by)
            lineTo(bx + 2f, by + 4f)
        }
        canvas.drawPath(ap, arrowPaint)
    }

    private fun drawRunnerGlyph(canvas: Canvas, cx: Float, cy: Float, s: Float, color: Int) {
        val p = newAaPaint().apply { this.color = color }
        canvas.drawCircle(cx + 6f * s, cy - 18f * s, 5.5f * s, p)
        val strokeP = newAaPaint().apply {
            this.color = color
            style = Paint.Style.STROKE
            strokeWidth = 5f * s
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        val path = Path().apply {
            // torso
            moveTo(cx + 3f * s, cy - 10f * s)
            lineTo(cx - 2f * s, cy + 5f * s)
            // front leg
            lineTo(cx + 10f * s, cy + 16f * s)
            lineTo(cx + 6f * s, cy + 28f * s)
            // back leg
            moveTo(cx - 2f * s, cy + 5f * s)
            lineTo(cx - 12f * s, cy + 16f * s)
            lineTo(cx - 18f * s, cy + 22f * s)
            // arms
            moveTo(cx - 10f * s, cy - 4f * s)
            lineTo(cx + 2f * s, cy - 7f * s)
            lineTo(cx + 14f * s, cy - 1f * s)
        }
        canvas.drawPath(path, strokeP)
    }
}
