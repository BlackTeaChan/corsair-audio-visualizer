#include "Bridge.h"
#include <iCUESDK/iCUESDK.h>
#include <cstring>
#include <atomic>

static std::atomic<int> state{0};
static CorsairDeviceInfo target{};
static CorsairLedColor colors[512]{};
static int count;
static bool opened, painted;

static void changed(void *, const CorsairSessionStateChanged *event) {
    state.store(event->state);
}
int keyboardOpen() {
    if (opened) return 0;
    state = CSS_Connecting;
    auto err = CorsairConnect(changed, nullptr);
    opened = err == CE_Success;
    return err;
}
int keyboardScan(Lamp *out) {
    if (state != CSS_Connected) return -100 - state.load();
    CorsairDeviceInfo devices[64]{};
    CorsairDeviceFilter filter{CDT_Keyboard};
    int size = 0;
    auto result = CorsairGetDevices(&filter, 64, devices, &size);
    if (result) return -result;
    for (int i=0; i<size; ++i) {
        auto &d = devices[i];
        if (!strstr(d.model, "K70")) continue;
        CorsairLedPosition pos[512]{};
        int n = 0;
        result = CorsairGetLedPositions(d.id, 512, pos, &n);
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
    auto result = CorsairSetLedColors(target.id, count, colors);
    if (!result) painted = true;
    return result;
}
int keyboardRead(RGB *pixels) {
    if (!count) return -1;
    auto result = CorsairGetLedColors(target.id, count, colors);
    if (!result) {
        for (int i=0;i<count;i++) pixels[i]={colors[i].r,colors[i].g,colors[i].b};
    }
    return result;
}
void keyboardClear() {
    if (painted && state == CSS_Connected) {
        for(int i=0; i<count; ++i) colors[i].a=0;
        CorsairSetLedColors(target.id, count, colors);
    }
    painted = false;
}
void keyboardClose() {
    keyboardClear();
    if (opened) CorsairDisconnect();
    opened = false;
    count = 0;
}
