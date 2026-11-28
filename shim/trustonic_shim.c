#include <stddef.h>
#include <stdlib.h>

/*
 * Compatibility shim for running stock Android 16 Trustonic TEE / KeyMint /
 * Gatekeeper binaries on older Android 12.1 (SHRP) and Android 14 (PBRP)
 * recovery ramdisks whose libc++.so and libbinder_ndk.so predate these symbols.
 */
__attribute__((visibility("default"), noreturn))
void _ZNSt3__122__libcpp_verbose_abortEPKcz(const char* format, ...) {
    (void)format;
    abort();
}

__attribute__((visibility("default")))
void AIBinder_Class_setTransactionCodeToFunctionNameMap(
        void* clazz, const char* const* map, size_t len) {
    (void)clazz;
    (void)map;
    (void)len;
}
