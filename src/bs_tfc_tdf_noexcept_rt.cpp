// Minimal no-exceptions C++ runtime overrides for bs-tfc-tdf CPU runtime.
// All translation units in libbs_tfc_tdf_cpu.so are built with -fno-exceptions -fno-rtti.
// Providing local non-throwing operator new/delete and aborting ABI exception hooks
// prevents precompiled static libc++ / libc++abi objects from pulling in
// cxa_exception, cxa_personality, fallback_malloc, emutls, and libunwind.

#include <cstddef>
#include <cstdlib>
#include <exception>
#include <new>

namespace {

inline void* AllocChecked(std::size_t size) noexcept {
  const std::size_t n = size == 0 ? 1 : size;
  void* p = std::malloc(n);
  if (!p) {
    std::abort();
  }
  return p;
}

inline void* AllocNoThrow(std::size_t size) noexcept {
  const std::size_t n = size == 0 ? 1 : size;
  return std::malloc(n);
}

inline void* AllocAlignedNoThrow(std::size_t size, std::size_t align) noexcept {
  const std::size_t n = size == 0 ? 1 : size;
  std::size_t a = align < sizeof(void*) ? sizeof(void*) : align;
  void* p = nullptr;
  if (posix_memalign(&p, a, n) != 0) {
    return nullptr;
  }
  return p;
}

inline void* AllocAlignedChecked(std::size_t size, std::size_t align) noexcept {
  void* p = AllocAlignedNoThrow(size, align);
  if (!p) {
    std::abort();
  }
  return p;
}

}  // namespace

void* operator new(std::size_t size) { return AllocChecked(size); }
void* operator new[](std::size_t size) { return AllocChecked(size); }
void* operator new(std::size_t size, const std::nothrow_t&) noexcept {
  return AllocNoThrow(size);
}
void* operator new[](std::size_t size, const std::nothrow_t&) noexcept {
  return AllocNoThrow(size);
}
void* operator new(std::size_t size, std::align_val_t al) {
  return AllocAlignedChecked(size, static_cast<std::size_t>(al));
}
void* operator new[](std::size_t size, std::align_val_t al) {
  return AllocAlignedChecked(size, static_cast<std::size_t>(al));
}
void* operator new(std::size_t size, std::align_val_t al,
                   const std::nothrow_t&) noexcept {
  return AllocAlignedNoThrow(size, static_cast<std::size_t>(al));
}
void* operator new[](std::size_t size, std::align_val_t al,
                     const std::nothrow_t&) noexcept {
  return AllocAlignedNoThrow(size, static_cast<std::size_t>(al));
}

void operator delete(void* ptr) noexcept { std::free(ptr); }
void operator delete[](void* ptr) noexcept { std::free(ptr); }
void operator delete(void* ptr, std::size_t) noexcept { std::free(ptr); }
void operator delete[](void* ptr, std::size_t) noexcept { std::free(ptr); }
void operator delete(void* ptr, const std::nothrow_t&) noexcept { std::free(ptr); }
void operator delete[](void* ptr, const std::nothrow_t&) noexcept { std::free(ptr); }
void operator delete(void* ptr, std::align_val_t) noexcept { std::free(ptr); }
void operator delete[](void* ptr, std::align_val_t) noexcept { std::free(ptr); }
void operator delete(void* ptr, std::size_t, std::align_val_t) noexcept {
  std::free(ptr);
}
void operator delete[](void* ptr, std::size_t, std::align_val_t) noexcept {
  std::free(ptr);
}
void operator delete(void* ptr, std::align_val_t, const std::nothrow_t&) noexcept {
  std::free(ptr);
}
void operator delete[](void* ptr, std::align_val_t,
                       const std::nothrow_t&) noexcept {
  std::free(ptr);
}

namespace std {
const nothrow_t nothrow{};
new_handler get_new_handler() noexcept { return nullptr; }
new_handler set_new_handler(new_handler) noexcept { return nullptr; }
[[noreturn]] void terminate() noexcept { std::abort(); }
terminate_handler get_terminate() noexcept { return &terminate; }
terminate_handler set_terminate(terminate_handler) noexcept { return &terminate; }
}  // namespace std

extern "C" {

[[noreturn]] void __cxa_pure_virtual() { std::abort(); }
[[noreturn]] void __cxa_deleted_virtual() { std::abort(); }
[[noreturn]] void __cxa_throw(void*, void*, void (*)(void*)) { std::abort(); }
[[noreturn]] void __cxa_rethrow() { std::abort(); }
void* __cxa_allocate_exception(std::size_t) noexcept { std::abort(); }
void __cxa_free_exception(void*) noexcept { std::abort(); }
void* __cxa_begin_catch(void*) noexcept { std::abort(); }
void __cxa_end_catch() { std::abort(); }
[[noreturn]] void __cxa_bad_cast() { std::abort(); }
[[noreturn]] void __cxa_bad_typeid() { std::abort(); }
[[noreturn]] void __cxa_throw_bad_array_new_length() { std::abort(); }
[[noreturn]] void _Unwind_Resume(void*) { std::abort(); }
int __gxx_personality_v0() { std::abort(); }

#if defined(__arm__)
void __aeabi_unwind_cpp_pr0() { std::abort(); }
void __aeabi_unwind_cpp_pr1() { std::abort(); }
void __aeabi_unwind_cpp_pr2() { std::abort(); }
[[noreturn]] void __cxa_end_cleanup() { std::abort(); }
#endif

}  // extern "C"
