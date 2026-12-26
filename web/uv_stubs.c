/*
 * Minimal libuv fallbacks for the web link.
 *
 * Lean's wasm32 runtime references a handful of libuv entry points that are
 * not resolved by the other libraries in the prebuilt toolchain. They are
 * only used for temporary file/directory creation and error strings, none of
 * which the game relies on. The definitions are weak, so a real libuv.a
 * linked into the program would take precedence.
 */
#include <stddef.h>

__attribute__((weak)) const char *uv_strerror(int err) {
  (void)err;
  return "libuv error";
}

__attribute__((weak)) int uv_os_tmpdir(char *buffer, size_t *size) {
  static const char tmp[] = "/tmp";
  if (buffer == NULL || size == NULL) return -22; /* UV_EINVAL */
  if (*size <= sizeof(tmp) - 1) {
    *size = sizeof(tmp);
    return -34; /* UV_ENOBUFS */
  }
  for (size_t i = 0; i < sizeof(tmp); i++) buffer[i] = tmp[i];
  *size = sizeof(tmp) - 1;
  return 0;
}

__attribute__((weak)) int uv_fs_mkstemp(void *loop, void *req, const char *tpl, void *cb) {
  (void)loop; (void)req; (void)tpl; (void)cb;
  return -38; /* UV_ENOSYS */
}

__attribute__((weak)) int uv_fs_mkdtemp(void *loop, void *req, const char *tpl, void *cb) {
  (void)loop; (void)req; (void)tpl; (void)cb;
  return -38; /* UV_ENOSYS */
}
