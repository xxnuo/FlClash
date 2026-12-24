#include <dlfcn.h>
#include <jni.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef uint32_t (*hportal_abi_version_fn)(void);
typedef uint64_t (*hportal_start_fn)(const char* config_json, char** err_out);
typedef int32_t (*hportal_stop_fn)(uint64_t handle);
typedef char* (*hportal_get_state_fn)(uint64_t handle);
typedef int32_t (*hportal_dispatch_network_changed_fn)(uint64_t handle);
typedef char* (*hportal_call_shellapi_json_fn)(
    uint64_t handle,
    const char* full_method,
    const char* req_json,
    int32_t timeout_ms
);
typedef uint64_t (*hportal_subscribe_stream_fn)(
    uint64_t handle,
    const char* full_method,
    const char* req_json,
    char** err_out
);
typedef int32_t (*hportal_cancel_stream_fn)(uint64_t handle, uint64_t stream_id);
typedef char* (*hportal_poll_event_fn)(uint64_t handle, int32_t timeout_ms);
typedef int32_t (*hportal_resolve_event_fn)(
    uint64_t handle,
    uint64_t event_id,
    const char* result_json
);
typedef int32_t (*hportal_reject_event_fn)(
    uint64_t handle,
    uint64_t event_id,
    const char* err_json
);
typedef void (*hportal_free_str_fn)(char* ptr);

typedef struct {
    hportal_abi_version_fn abi_version;
    hportal_start_fn start;
    hportal_stop_fn stop;
    hportal_get_state_fn get_state;
    hportal_dispatch_network_changed_fn dispatch_network_changed;
    hportal_call_shellapi_json_fn call_shellapi_json;
    hportal_subscribe_stream_fn subscribe_stream;
    hportal_cancel_stream_fn cancel_stream;
    hportal_poll_event_fn poll_event;
    hportal_resolve_event_fn resolve_event;
    hportal_reject_event_fn reject_event;
    hportal_free_str_fn free_str;
} lzc_bridge_api_t;

static pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;
static void* g_lib_handle = NULL;
static int g_loaded = 0;
static lzc_bridge_api_t g_api;

#define HPORTAL_EXPECTED_ABI_VERSION 1u

static int ensure_loaded(char* err_buf, size_t err_cap) {
    pthread_mutex_lock(&g_lock);
    if (g_loaded) {
        pthread_mutex_unlock(&g_lock);
        return 1;
    }

    void* handle = dlopen("liblzc_bridge.so", RTLD_NOW | RTLD_LOCAL);
    if (handle == NULL) {
        if (err_buf != NULL && err_cap > 0) {
            snprintf(err_buf, err_cap, "liblzc_bridge.so not found");
        }
        pthread_mutex_unlock(&g_lock);
        return 0;
    }

    lzc_bridge_api_t api;
    memset(&api, 0, sizeof(api));

#define RESOLVE_SYM(field, sym_name, fn_type)                                      \
    do {                                                                           \
        api.field = (fn_type)dlsym(handle, sym_name);                              \
        if (api.field == NULL) {                                                   \
            if (err_buf != NULL && err_cap > 0) {                                  \
                snprintf(err_buf, err_cap, "liblzc_bridge.so missing %s", sym_name); \
            }                                                                      \
            dlclose(handle);                                                       \
            pthread_mutex_unlock(&g_lock);                                         \
            return 0;                                                              \
        }                                                                          \
    } while (0)

    RESOLVE_SYM(abi_version, "hportal_abi_version", hportal_abi_version_fn);
    RESOLVE_SYM(start, "hportal_start", hportal_start_fn);
    RESOLVE_SYM(stop, "hportal_stop", hportal_stop_fn);
    RESOLVE_SYM(get_state, "hportal_get_state", hportal_get_state_fn);
    RESOLVE_SYM(
        dispatch_network_changed,
        "hportal_dispatch_network_changed",
        hportal_dispatch_network_changed_fn
    );
    RESOLVE_SYM(
        call_shellapi_json,
        "hportal_call_shellapi_json",
        hportal_call_shellapi_json_fn
    );
    RESOLVE_SYM(
        subscribe_stream,
        "hportal_subscribe_stream",
        hportal_subscribe_stream_fn
    );
    RESOLVE_SYM(cancel_stream, "hportal_cancel_stream", hportal_cancel_stream_fn);
    RESOLVE_SYM(poll_event, "hportal_poll_event", hportal_poll_event_fn);
    RESOLVE_SYM(resolve_event, "hportal_resolve_event", hportal_resolve_event_fn);
    RESOLVE_SYM(reject_event, "hportal_reject_event", hportal_reject_event_fn);
    RESOLVE_SYM(free_str, "hportal_free_str", hportal_free_str_fn);

#undef RESOLVE_SYM

    g_api = api;
    g_lib_handle = handle;
    g_loaded = 1;
    pthread_mutex_unlock(&g_lock);
    return 1;
}

static jstring utf8_to_jstring(JNIEnv* env, const char* str) {
    if (str == NULL) {
        return NULL;
    }
    size_t len = strlen(str);
    jbyteArray bytes = (*env)->NewByteArray(env, (jsize)len);
    if (bytes == NULL) {
        return NULL;
    }
    if (len > 0) {
        (*env)->SetByteArrayRegion(env, bytes, 0, (jsize)len, (const jbyte*)str);
    }
    jclass str_cls = (*env)->FindClass(env, "java/lang/String");
    jmethodID ctor = (*env)->GetMethodID(env, str_cls, "<init>", "([BLjava/lang/String;)V");
    jstring charset = (*env)->NewStringUTF(env, "UTF-8");
    jstring result = (jstring)(*env)->NewObject(env, str_cls, ctor, bytes, charset);
    (*env)->DeleteLocalRef(env, charset);
    (*env)->DeleteLocalRef(env, str_cls);
    (*env)->DeleteLocalRef(env, bytes);
    return result;
}

static void throw_illegal_state_jstring(JNIEnv* env, jstring message) {
    jclass ex_cls = (*env)->FindClass(env, "java/lang/IllegalStateException");
    if (ex_cls == NULL) {
        return;
    }
    if (message != NULL) {
        jmethodID ctor = (*env)->GetMethodID(env, ex_cls, "<init>", "(Ljava/lang/String;)V");
        if (ctor != NULL) {
            jthrowable ex = (jthrowable)(*env)->NewObject(env, ex_cls, ctor, message);
            if (ex != NULL) {
                (*env)->Throw(env, ex);
                (*env)->DeleteLocalRef(env, ex);
                (*env)->DeleteLocalRef(env, ex_cls);
                return;
            }
        }
    }
    (*env)->ThrowNew(env, ex_cls, "hportal native error");
    (*env)->DeleteLocalRef(env, ex_cls);
}

static void throw_illegal_state(JNIEnv* env, const char* utf8_msg) {
    jstring message = utf8_to_jstring(env, utf8_msg);
    throw_illegal_state_jstring(env, message);
    if (message != NULL) {
        (*env)->DeleteLocalRef(env, message);
    }
}

static char* jbytearray_to_cstr(JNIEnv* env, jbyteArray arr) {
    if (arr == NULL) {
        char* empty = (char*)malloc(1);
        if (empty != NULL) {
            empty[0] = '\0';
        }
        return empty;
    }
    jsize len = (*env)->GetArrayLength(env, arr);
    char* buf = (char*)malloc((size_t)len + 1);
    if (buf == NULL) {
        return NULL;
    }
    if (len > 0) {
        (*env)->GetByteArrayRegion(env, arr, 0, len, (jbyte*)buf);
    }
    buf[len] = '\0';
    return buf;
}

static jbyteArray cstr_to_jbytearray_and_free(JNIEnv* env, char* ptr) {
    if (ptr == NULL) {
        return NULL;
    }
    size_t len = strlen(ptr);
    jbyteArray out = (*env)->NewByteArray(env, (jsize)len);
    if (out != NULL && len > 0) {
        (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (const jbyte*)ptr);
    }
    g_api.free_str(ptr);
    return out;
}

JNIEXPORT jboolean JNICALL
Java_com_follow_clash_service_hportal_LzcBridgeJni_nativeIsAvailable(
    JNIEnv* env,
    jobject thiz
) {
    (void)env;
    (void)thiz;
    if (!ensure_loaded(NULL, 0)) {
        return JNI_FALSE;
    }
    return g_api.abi_version() == HPORTAL_EXPECTED_ABI_VERSION ? JNI_TRUE : JNI_FALSE;
}

JNIEXPORT jlong JNICALL
Java_com_follow_clash_service_hportal_LzcBridgeJni_nativeStart(
    JNIEnv* env,
    jobject thiz,
    jbyteArray config_json
) {
    (void)thiz;
    char load_err[256];
    if (!ensure_loaded(load_err, sizeof(load_err))) {
        throw_illegal_state(env, load_err);
        return 0;
    }
    uint32_t abi = g_api.abi_version();
    if (abi != HPORTAL_EXPECTED_ABI_VERSION) {
        char abi_err[96];
        snprintf(
            abi_err,
            sizeof(abi_err),
            "Unsupported hportal ABI version: %u (expected %u)",
            abi,
            HPORTAL_EXPECTED_ABI_VERSION
        );
        throw_illegal_state(env, abi_err);
        return 0;
    }
    char* cfg = jbytearray_to_cstr(env, config_json);
    if (cfg == NULL) {
        throw_illegal_state(env, "Out of memory");
        return 0;
    }
    char* err = NULL;
    uint64_t handle = g_api.start(cfg, &err);
    free(cfg);
    if (err != NULL) {
        jstring err_str = utf8_to_jstring(env, err);
        g_api.free_str(err);
        if (handle != 0) {
            g_api.stop(handle);
        }
        throw_illegal_state_jstring(env, err_str);
        if (err_str != NULL) {
            (*env)->DeleteLocalRef(env, err_str);
        }
        return 0;
    }
    if (handle == 0) {
        throw_illegal_state(env, "hportal_start returned handle 0");
        return 0;
    }
    return (jlong)handle;
}

JNIEXPORT jint JNICALL
Java_com_follow_clash_service_hportal_LzcBridgeJni_nativeStop(
    JNIEnv* env,
    jobject thiz,
    jlong handle
) {
    (void)env;
    (void)thiz;
    if (!g_loaded) {
        return -1;
    }
    return (jint)g_api.stop((uint64_t)handle);
}

JNIEXPORT jbyteArray JNICALL
Java_com_follow_clash_service_hportal_LzcBridgeJni_nativeGetState(
    JNIEnv* env,
    jobject thiz,
    jlong handle
) {
    (void)thiz;
    char load_err[256];
    if (!ensure_loaded(load_err, sizeof(load_err))) {
        throw_illegal_state(env, load_err);
        return NULL;
    }
    return cstr_to_jbytearray_and_free(env, g_api.get_state((uint64_t)handle));
}

JNIEXPORT jint JNICALL
Java_com_follow_clash_service_hportal_LzcBridgeJni_nativeDispatchNetworkChanged(
    JNIEnv* env,
    jobject thiz,
    jlong handle
) {
    (void)thiz;
    char load_err[256];
    if (!ensure_loaded(load_err, sizeof(load_err))) {
        throw_illegal_state(env, load_err);
        return -1;
    }
    return (jint)g_api.dispatch_network_changed((uint64_t)handle);
}

JNIEXPORT jbyteArray JNICALL
Java_com_follow_clash_service_hportal_LzcBridgeJni_nativeCallShellApi(
    JNIEnv* env,
    jobject thiz,
    jlong handle,
    jbyteArray full_method,
    jbyteArray req_json,
    jint timeout_ms
) {
    (void)thiz;
    char load_err[256];
    if (!ensure_loaded(load_err, sizeof(load_err))) {
        throw_illegal_state(env, load_err);
        return NULL;
    }
    char* method_c = jbytearray_to_cstr(env, full_method);
    char* req_c = jbytearray_to_cstr(env, req_json);
    if (method_c == NULL || req_c == NULL) {
        free(method_c);
        free(req_c);
        throw_illegal_state(env, "Out of memory");
        return NULL;
    }
    char* res = g_api.call_shellapi_json((uint64_t)handle, method_c, req_c, (int32_t)timeout_ms);
    free(method_c);
    free(req_c);
    return cstr_to_jbytearray_and_free(env, res);
}

JNIEXPORT jlong JNICALL
Java_com_follow_clash_service_hportal_LzcBridgeJni_nativeSubscribeStream(
    JNIEnv* env,
    jobject thiz,
    jlong handle,
    jbyteArray full_method,
    jbyteArray req_json
) {
    (void)thiz;
    char load_err[256];
    if (!ensure_loaded(load_err, sizeof(load_err))) {
        throw_illegal_state(env, load_err);
        return 0;
    }
    char* method_c = jbytearray_to_cstr(env, full_method);
    char* req_c = jbytearray_to_cstr(env, req_json);
    if (method_c == NULL || req_c == NULL) {
        free(method_c);
        free(req_c);
        throw_illegal_state(env, "Out of memory");
        return 0;
    }
    char* err = NULL;
    uint64_t stream_id = g_api.subscribe_stream((uint64_t)handle, method_c, req_c, &err);
    free(method_c);
    free(req_c);
    if (err != NULL) {
        jstring err_str = utf8_to_jstring(env, err);
        g_api.free_str(err);
        if (stream_id != 0) {
            g_api.cancel_stream((uint64_t)handle, stream_id);
        }
        throw_illegal_state_jstring(env, err_str);
        if (err_str != NULL) {
            (*env)->DeleteLocalRef(env, err_str);
        }
        return 0;
    }
    if (stream_id == 0) {
        throw_illegal_state(env, "hportal_subscribe_stream returned stream 0");
        return 0;
    }
    return (jlong)stream_id;
}

JNIEXPORT jint JNICALL
Java_com_follow_clash_service_hportal_LzcBridgeJni_nativeCancelStream(
    JNIEnv* env,
    jobject thiz,
    jlong handle,
    jlong stream_id
) {
    (void)thiz;
    char load_err[256];
    if (!ensure_loaded(load_err, sizeof(load_err))) {
        throw_illegal_state(env, load_err);
        return -1;
    }
    return (jint)g_api.cancel_stream((uint64_t)handle, (uint64_t)stream_id);
}

JNIEXPORT jbyteArray JNICALL
Java_com_follow_clash_service_hportal_LzcBridgeJni_nativePollEvent(
    JNIEnv* env,
    jobject thiz,
    jlong handle,
    jint timeout_ms
) {
    (void)thiz;
    if (!g_loaded) {
        return NULL;
    }
    return cstr_to_jbytearray_and_free(env, g_api.poll_event((uint64_t)handle, (int32_t)timeout_ms));
}

JNIEXPORT jint JNICALL
Java_com_follow_clash_service_hportal_LzcBridgeJni_nativeResolveEvent(
    JNIEnv* env,
    jobject thiz,
    jlong handle,
    jlong event_id,
    jbyteArray result_json
) {
    (void)thiz;
    char load_err[256];
    if (!ensure_loaded(load_err, sizeof(load_err))) {
        throw_illegal_state(env, load_err);
        return -1;
    }
    char* res_c = jbytearray_to_cstr(env, result_json);
    if (res_c == NULL) {
        throw_illegal_state(env, "Out of memory");
        return -1;
    }
    int32_t rc = g_api.resolve_event((uint64_t)handle, (uint64_t)event_id, res_c);
    free(res_c);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_follow_clash_service_hportal_LzcBridgeJni_nativeRejectEvent(
    JNIEnv* env,
    jobject thiz,
    jlong handle,
    jlong event_id,
    jbyteArray err_json
) {
    (void)thiz;
    char load_err[256];
    if (!ensure_loaded(load_err, sizeof(load_err))) {
        throw_illegal_state(env, load_err);
        return -1;
    }
    char* err_c = jbytearray_to_cstr(env, err_json);
    if (err_c == NULL) {
        throw_illegal_state(env, "Out of memory");
        return -1;
    }
    int32_t rc = g_api.reject_event((uint64_t)handle, (uint64_t)event_id, err_c);
    free(err_c);
    return (jint)rc;
}
