package com.google.firebase.provider

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.net.Uri

/**
 * بديل مزوّد تهيئة Firebase عند غياب google-services.json.
 *
 * المانيفست يعطّل المزوّد صراحة في كل بناء حتى لا يهيأ Firebase
 * عند الإقلاع أبداً؛ وعند وجود ملف الإعداد تدخل النسخة الحقيقية
 * من تبعية firebase-messaging وتهيأ يدوياً عند تفعيل المستخدم
 * «المناسبات والتحديثات» أو وصول دفع فقط. بدونه تدخل هذه النسخة
 * الخاملة وحدها فلا يغيب مكوّن معلن في المانيفست ولا ينكسر
 * الإقلاع، ويبقى التطبيق كاملاً بالإشعارات المحلية.
 */
class FirebaseInitProvider : ContentProvider() {
    override fun onCreate(): Boolean = true

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor? = null

    override fun getType(uri: Uri): String? = null

    override fun insert(uri: Uri, values: ContentValues?): Uri? = null

    override fun delete(
        uri: Uri,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = 0

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = 0
}
