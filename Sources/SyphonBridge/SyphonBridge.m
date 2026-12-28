#import <Cocoa/Cocoa.h>
#import <IOSurface/IOSurface.h>
#import "include/SyphonBridge.h"
#import "Syphon/SyphonServerBase.h"
#import "Syphon/SyphonClientBase.h"
#import "Syphon/SyphonServerDirectory.h"

// Named for subclasses in SyphonSubclassing.h, which wants the framework installed as a framework; the same words here.
@interface SyphonServerBase (Ours)
- (IOSurfaceRef)newSurfaceForWidth:(size_t)width height:(size_t)height options:(nullable NSDictionary<NSString *, id> *)options;
- (void)publish;
@end
@interface SyphonClientBase (Ours)
- (IOSurfaceRef)newSurface;
@end

void *syphon_open(const char *name) {
    SyphonServerBase *s = [[SyphonServerBase alloc] initWithName:[NSString stringWithUTF8String:name] options:nil];
    return s ? (void *)CFBridgingRetain(s) : NULL;
}
bool syphon_has_clients(void *server) { return ((__bridge SyphonServerBase *)server).hasClients; }

bool syphon_send(void *server, CVPixelBufferRef frame, bool topFirst) {
    SyphonServerBase *s = (__bridge SyphonServerBase *)server;
    size_t w = CVPixelBufferGetWidth(frame), h = CVPixelBufferGetHeight(frame);
    IOSurfaceRef to = [s newSurfaceForWidth:w height:h options:nil];
    if (!to) return false;
    bool ok = false;
    if (CVPixelBufferLockBaseAddress(frame, kCVPixelBufferLock_ReadOnly) == kCVReturnSuccess) {
        if (IOSurfaceLock(to, 0, NULL) == kIOReturnSuccess) {
            const uint8_t *a = CVPixelBufferGetBaseAddress(frame); uint8_t *b = IOSurfaceGetBaseAddress(to);
            size_t ra = CVPixelBufferGetBytesPerRow(frame), rb = IOSurfaceGetBytesPerRow(to), n = MIN(MIN(ra, rb), w * 4);
            for (size_t y = 0; y < h; y++) memcpy(b + (topFirst ? y : h - 1 - y) * rb, a + y * ra, n);
            IOSurfaceUnlock(to, 0, NULL); ok = true;
        }
        CVPixelBufferUnlockBaseAddress(frame, kCVPixelBufferLock_ReadOnly);
    }
    CFRelease(to);
    if (ok) [s publish];
    return ok;
}
void syphon_close(void *server) { SyphonServerBase *s = CFBridgingRelease(server); [s stop]; }

void *syphon_find(const char *name) {
    NSString *want = [NSString stringWithUTF8String:name];
    for (NSDictionary *d in [SyphonServerDirectory sharedDirectory].servers) {
        if ([d[SyphonServerDescriptionNameKey] isEqual:want]) {
            SyphonClientBase *c = [[SyphonClientBase alloc] initWithServerDescription:d options:nil newFrameHandler:nil];
            return c.isValid ? (void *)CFBridgingRetain(c) : NULL;
        }
    }
    return NULL;
}
IOSurfaceRef syphon_newest(void *client) { return [(__bridge SyphonClientBase *)client newSurface]; }
void syphon_let_go(void *client) { SyphonClientBase *c = CFBridgingRelease(client); [c stop]; }
