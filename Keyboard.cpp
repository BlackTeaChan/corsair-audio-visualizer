#include "Bridge.h"
#include <iCUESDK/iCUESDK.h>
#include <cstring>
#include <atomic>

#ifdef K70_EXTERNAL_SDK
#include <dlfcn.h>
#endif

struct KeyboardAPI {
    decltype(&CorsairConnect) connect;
    decltype(&CorsairDisconnect) disconnect;
    decltype(&CorsairGetDevices) devices;
    decltype(&CorsairGetLedPositions) positions;
    decltype(&CorsairSetLedColors) set;
    decltype(&CorsairGetLedColors) get;
};

#ifdef K70_EXTERNAL_SDK
static KeyboardAPI api{};

// 只在校验完官方运行库后调用，成功时保持加载直到进程退出。
int keyboardLoad(const char *binary) {
    void *handle = dlopen(binary, RTLD_NOW | RTLD_LOCAL | RTLD_FIRST);
    if (!handle) return 0;
    KeyboardAPI candidate{
        reinterpret_cast<decltype(api.connect)>(dlsym(handle, "CorsairConnect")),
        reinterpret_cast<decltype(api.disconnect)>(dlsym(handle, "CorsairDisconnect")),
        reinterpret_cast<decltype(api.devices)>(dlsym(handle, "CorsairGetDevices")),
        reinterpret_cast<decltype(api.positions)>(dlsym(handle, "CorsairGetLedPositions")),
        reinterpret_cast<decltype(api.set)>(dlsym(handle, "CorsairSetLedColors")),
        reinterpret_cast<decltype(api.get)>(dlsym(handle, "CorsairGetLedColors")),
    };
    if (!candidate.connect || !candidate.disconnect || !candidate.devices ||
        !candidate.positions || !candidate.set || !candidate.get) {
        dlclose(handle);
        return 0;
    }
    api = candidate;
    return 1;
}
#else
static const KeyboardAPI api{
    CorsairConnect, CorsairDisconnect, CorsairGetDevices,
    CorsairGetLedPositions, CorsairSetLedColors, CorsairGetLedColors
};
#endif

static std::atomic<int> state{0};
static CorsairDeviceInfo target{};
static CorsairLedColor colors[512]{};
static int count;
static bool opened, painted;

static void changed(void *, const CorsairSessionStateChanged *event) {
    state.store(event->state);
}
int keyboardOpen() {
    if (!api.connect) return -1;
    if (opened) return 0;
    state = CSS_Connecting;
    auto err = api.connect(changed, nullptr);
    opened = err == CE_Success;
    return err;
}
int keyboardScan(Lamp *out) {
    if (state != CSS_Connected) return -100 - state.load();
    CorsairDeviceInfo devices[64]{};
    CorsairDeviceFilter filter{CDT_Keyboard};
    int size = 0;
    auto result = api.devices(&filter, 64, devices, &size);
    if (result) return -result;
    for (int i=0; i<size; ++i) {
        auto &d = devices[i];
        if (!strstr(d.model, "K70")) continue;
        CorsairLedPosition pos[512]{};
        int n = 0;
        result = api.positions(d.id, 512, pos, &n);
        if (result) return -result;
        if (n < 1) continue;
        target = d;
        count = n;
        for(int j=0; j<n; ++j) {
            out[j] = {pos[j].cx, pos[j].cy, pos[j].id};
            colors[j].id = pos[j].id;
        }
        return n;
    }
    return 0;
}
int keyboardDraw(const RGB *pixels) {
    if (!count || state != CSS_Connected) return CE_NotConnected;
    for(int i=0; i<count; ++i) {
        auto p = pixels[i];
        colors[i] = {colors[i].id, p.r,p.g,p.b,255};
    }
    auto result = api.set(target.id, count, colors);
    if (!result) painted = true;
    return result;
}
int keyboardRead(RGB *pixels) {
    if (!count) return -1;
    auto result = api.get(target.id, count, colors);
    if (!result) {
        for (int i=0;i<count;i++) pixels[i]={colors[i].r,colors[i].g,colors[i].b};
    }
    return result;
}
void keyboardClear() {
    if (painted && state == CSS_Connected) {
        for(int i=0; i<count; ++i) colors[i].a=0;
        api.set(target.id, count, colors);
    }
    painted = false;
}
void keyboardClose() {
    keyboardClear();
    if (opened) api.disconnect();
    opened = false;
    count = 0;
}
