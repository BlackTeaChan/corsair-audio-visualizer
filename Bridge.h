#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct { double x, y; uint32_t id; } Lamp;
typedef struct { uint8_t r, g, b; } RGB;
#ifdef K70_EXTERNAL_SDK
int keyboardLoad(const char *binary);
#endif
int keyboardOpen(void);
int keyboardScan(Lamp *out);
int keyboardDraw(const RGB *pixels);
int keyboardRead(RGB *pixels);
void keyboardClear(void);
void keyboardClose(void);
int audioOpen(void);
void audioClose(void);
int audioRead(float *samples);
int audioChanged(void);
#ifdef __cplusplus
}
#endif
