/*
 * Emscripten's GLFW port does not implement glfwGetError (a GLFW 3.4 API),
 * but Raylib.lean's FFI shim (built against raylib's bundled GLFW 3.4
 * headers) references it for error reporting. Always report "no error" so
 * the shim links; the game never calls the GLFW bindings that need it.
 */
int glfwGetError(const char **description) {
  if (description != 0) *description = 0;
  return 0; /* GLFW_NO_ERROR */
}
