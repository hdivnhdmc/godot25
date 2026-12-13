package com.fxnl.launcher

import org.json.JSONArray
import org.json.JSONObject

object BridgeResult {
    fun ok(data: Any? = null): String {
        val root = JSONObject()
        root.put("ok", true)
        root.put("error_code", JSONObject.NULL)
        root.put("error_message", JSONObject.NULL)
        when (data) {
            null -> root.put("data", JSONObject())
            is JSONObject, is JSONArray -> root.put("data", data)
            is Map<*, *> -> root.put("data", JSONObject(data))
            else -> root.put("data", data)
        }
        return root.toString()
    }

    fun error(code: String, message: String, details: JSONObject? = null): String {
        val root = JSONObject()
        root.put("ok", false)
        root.put("error_code", code)
        root.put("error_message", message)
        if (details != null) {
            root.put("details", details)
        }
        return root.toString()
    }
}
