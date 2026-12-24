#import <Foundation/Foundation.h>
#import <CoreAudio/CoreAudio.h>
#import <CoreAudio/AudioHardwareTapping.h>
#import <CoreAudio/CATapDescription.h>
#include "Bridge.h"
#include <atomic>
#include <cmath>

// 仅保存最近约 170 毫秒的单声道，音频线程不分配内存、不等待 UI。
static std::atomic<float> ring[8192];
static std::atomic<uint64_t> cursor{0};
static uint64_t previous = 0;
static AudioObjectID tap=0, aggregate=0, output=0;
static AudioDeviceIOProcID token=nullptr;
static int rate=0;

static AudioObjectID currentOutput(){
    AudioObjectPropertyAddress addr{kAudioHardwarePropertyDefaultOutputDevice,kAudioObjectPropertyScopeGlobal,0};
    AudioObjectID dev=0;
    UInt32 bytes=sizeof(dev);
    AudioObjectGetPropertyData(kAudioObjectSystemObject,&addr,0,nullptr,&bytes,&dev);
    return dev;
}
int audioChanged() {
    return output != currentOutput();
}
static OSStatus receive(AudioObjectID, const AudioTimeStamp*,const AudioBufferList *list,
                        const AudioTimeStamp*, AudioBufferList*,const AudioTimeStamp*,void*) {
    if(!list || !list->mNumberBuffers) return noErr;
    auto &first = list->mBuffers[0];
    if(!first.mData || first.mNumberChannels==0) return noErr;
    auto stride = first.mNumberChannels;
    auto left = static_cast<float*>(first.mData);
    auto right = stride>1 ? left+1 : left;
    if(stride==1 && list->mNumberBuffers>1 && list->mBuffers[1].mData &&
       list->mBuffers[1].mDataByteSize>=first.mDataByteSize)
        right=static_cast<float*>(list->mBuffers[1].mData);
    auto pos=cursor.load(std::memory_order_relaxed);
    for(UInt32 i=0;i<first.mDataByteSize/sizeof(float);i+=stride){
        float sample=(left[i]+right[i])*0.5f;
        ring[pos++ & 8191].store(std::isfinite(sample)?sample:0,std::memory_order_relaxed);
    }
    cursor.store(pos,std::memory_order_release);
    return noErr;
}
void audioClose() {
    if(token) {
        AudioDeviceStop(aggregate,token);
        AudioDeviceDestroyIOProcID(aggregate,token);
        token=nullptr;
    }
    if(aggregate) AudioHardwareDestroyAggregateDevice(aggregate);
    if(tap) AudioHardwareDestroyProcessTap(tap);
    tap=aggregate=output=rate=0;
    previous=0;
    cursor=0;
    for(auto &v:ring) v.store(0,std::memory_order_relaxed);
}
int audioOpen() {
    audioClose();
    output=currentOutput();
    CATapDescription *desc=[[CATapDescription alloc] initStereoGlobalTapButExcludeProcesses:@[]];
    desc.name=@"K70 Pulse";
    desc.privateTap=YES;
    desc.muteBehavior=CATapUnmuted;
    OSStatus err=AudioHardwareCreateProcessTap(desc,&tap);
    if(err) return err;
    NSDictionary *settings=@{
        @kAudioAggregateDeviceNameKey:@"K70 Pulse",
        @kAudioAggregateDeviceUIDKey:NSUUID.UUID.UUIDString,
        @kAudioAggregateDeviceIsPrivateKey:@YES,
        @kAudioAggregateDeviceTapAutoStartKey:@YES,
        @kAudioAggregateDeviceTapListKey:@[@{
            @kAudioSubTapUIDKey:desc.UUID.UUIDString,
            @kAudioSubTapDriftCompensationKey:@YES
        }]
    };
    err=AudioHardwareCreateAggregateDevice((__bridge CFDictionaryRef)settings,&aggregate);
    if(err) {audioClose(); return err;}
    AudioObjectPropertyAddress addr{kAudioDevicePropertyStreamFormat,kAudioDevicePropertyScopeInput,0};
    AudioStreamBasicDescription fmt{};
    UInt32 size=sizeof(fmt);
    err=AudioObjectGetPropertyData(aggregate,&addr,0,nullptr,&size,&fmt);
    if(err || fmt.mBitsPerChannel!=32 || !(fmt.mFormatFlags & kAudioFormatFlagIsFloat) || fmt.mSampleRate<8000){
        audioClose();
        return err ? err : -9001;
    }
    rate=(int)fmt.mSampleRate;
    err=AudioDeviceCreateIOProcID(aggregate,receive,nullptr,&token);
    if(!err) err=AudioDeviceStart(aggregate,token);
    if(err) audioClose();
    return err;
}
int audioRead(float *samples) {
    uint64_t pos=cursor.load(std::memory_order_acquire);
    if(pos==previous) return 0;
    previous=pos;
    for(int i=0;i<2048;i++) samples[i]=ring[(pos+i-2048)&8191].load(std::memory_order_relaxed);
    return rate;
}
