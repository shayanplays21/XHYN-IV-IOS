// iOS implementation of Plume's Apple window helpers.
// The upstream macOS implementation imports AppKit and IOKit, neither of
// which exists in the iOS SDK. SDL3 supplies a UIWindow* on iOS.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

#include "plume_apple.h"

#include <cmath>

namespace plume {

RenderDeviceVendor getRenderDeviceVendor(uint64_t) {
    // iOS devices expose Apple GPUs through Metal.
    return RenderDeviceVendor::APPLE;
}

CocoaWindow::CocoaWindow(void* window)
    : windowHandle(window), cachedRefreshRate(60) {
    cachedAttributes = {0, 0, 0, 0};
    updateWindowAttributesInternal(true);
    updateRefreshRateInternal(true);
}

CocoaWindow::~CocoaWindow() = default;

void CocoaWindow::updateWindowAttributesInternal(bool forceSync) {
    auto updateBlock = ^{
        UIWindow* uiWindow = (__bridge UIWindow*)windowHandle;
        if (!uiWindow) {
            return;
        }

        const CGRect bounds = uiWindow.bounds;
        CGFloat scale = uiWindow.screen.nativeScale;
        if (scale <= 0.0) {
            scale = uiWindow.contentScaleFactor;
        }
        if (scale <= 0.0) {
            scale = 1.0;
        }

        std::lock_guard<std::mutex> lock(attributesMutex);
        cachedAttributes.x = 0;
        cachedAttributes.y = 0;
        cachedAttributes.width = static_cast<int>(std::lround(bounds.size.width * scale));
        cachedAttributes.height = static_cast<int>(std::lround(bounds.size.height * scale));
    };

    if ([NSThread isMainThread]) {
        updateBlock();
    } else if (forceSync) {
        dispatch_sync(dispatch_get_main_queue(), updateBlock);
    } else {
        dispatch_async(dispatch_get_main_queue(), updateBlock);
    }
}

void CocoaWindow::updateRefreshRateInternal(bool forceSync) {
    auto updateBlock = ^{
        UIWindow* uiWindow = (__bridge UIWindow*)windowHandle;
        UIScreen* screen = uiWindow.screen ?: UIScreen.mainScreen;
        const int refreshRate = static_cast<int>(screen.maximumFramesPerSecond);
        cachedRefreshRate.store(refreshRate > 0 ? refreshRate : 60);
    };

    if ([NSThread isMainThread]) {
        updateBlock();
    } else if (forceSync) {
        dispatch_sync(dispatch_get_main_queue(), updateBlock);
    } else {
        dispatch_async(dispatch_get_main_queue(), updateBlock);
    }
}

void CocoaWindow::getWindowAttributes(CocoaWindowAttributes* attributes) const {
    if (!attributes) {
        return;
    }
    const_cast<CocoaWindow*>(this)->updateWindowAttributesInternal(true);
    std::lock_guard<std::mutex> lock(attributesMutex);
    *attributes = cachedAttributes;
}

int CocoaWindow::getRefreshRate() const {
    const_cast<CocoaWindow*>(this)->updateRefreshRateInternal(true);
    return cachedRefreshRate.load();
}

void CocoaWindow::toggleFullscreen() {
    // iOS apps run full-screen; there is no windowed/fullscreen toggle.
}

}  // namespace plume
