// Our addition (not in Churchfront Screens): a small C face over the Syphon framework's own server and client classes, for a screen's
// picture handed to another program on this Mac. The framework itself is in Syphon/, unchanged (License.txt there).
#pragma once
#include <CoreVideo/CoreVideo.h>
#include <stdbool.h>

/// A picture source other programs can see, or NULL. Call from the main thread.
void *_Nullable syphon_open(const char *_Nonnull name);
/// Whether a program is taking the picture.
bool syphon_has_clients(void *_Nonnull server);
/// Copies a BGRA frame in and tells whoever takes it. Upright as Syphon has it (the first row at the bottom), or the other way round.
bool syphon_send(void *_Nonnull server, CVPixelBufferRef _Nonnull frame, bool topFirst);
void syphon_close(void *_Nonnull server);

/// For checks: whether a source with this name can be seen, and its newest picture (a retained IOSurface as the framework gives it).
void *_Nullable syphon_find(const char *_Nonnull name);
IOSurfaceRef _Nullable syphon_newest(void *_Nonnull client) CF_RETURNS_RETAINED;
void syphon_let_go(void *_Nonnull client);
