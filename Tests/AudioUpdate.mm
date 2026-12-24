#import <AppKit/AppKit.h>
#include "Bridge.h"
#include <cmath>
#include <cstdio>
#include <unistd.h>

// 独立探针与正式程序共用音频入口，只向标准输出写采样计数。
int main() {
    @autoreleasepool {
        [NSApplication sharedApplication];
        int error = audioOpen();
        std::printf("build=%d pid=%d error=%d\n", PROBE_BUILD, getpid(), error);
        std::fflush(stdout);
        int buffers = 0, audible = 0;
        for (int i = 0; !error && i < 200; ++i) {
            @autoreleasepool {
                [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.04]];
                float block[2048];
                if (!audioRead(block)) continue;
                ++buffers;
                for (float sample : block) {
                    if (std::fabs(sample) > 0.0003f) {
                        ++audible;
                        break;
                    }
                }
            }
        }
        audioClose();
        std::printf("build=%d buffers=%d audible=%d\n", PROBE_BUILD, buffers, audible);
        return error || audible < 5 ? 1 : 0;
    }
}
