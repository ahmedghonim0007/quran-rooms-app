package com.quranrooms.app

import android.content.Context
import android.util.AttributeSet
import android.widget.Chronometer
import android.widget.RemoteViews

/**
 * The countdown with Arabic-Indic digits, whatever language the phone is in.
 *
 * The strip shows «الصلاة القادمة» and its clock time in Arabic-Indic digits, so
 * the ticking countdown beside them must use the same digits; the system's
 * Chronometer would otherwise take the device locale and could print 1:12:40
 * next to ٤:٠٠ م in the same row.
 */
@RemoteViews.RemoteView
class ArChronometer @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = 0,
) : Chronometer(context, attrs, defStyleAttr) {

    override fun setText(text: CharSequence?, type: BufferType?) {
        super.setText(arabicDigits(text), type)
    }

    private fun arabicDigits(text: CharSequence?): CharSequence? {
        if (text == null) return null
        val b = StringBuilder(text.length)
        for (ch in text) {
            b.append(if (ch in '0'..'9') ('\u0660' + (ch - '0')) else ch)
        }
        return b.toString()
    }
}
