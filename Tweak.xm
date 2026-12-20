#import <Foundation/Foundation.h>
#import <substrate.h>
#import <sys/sysctl.h>
#import <string.h>
#import <dlfcn.h>

// ===== sysctl / sysctlbyname: sembunyiin debugger & proc check =====
static int (*orig_sysctl)(int*, u_int, void*, size_t*, void*, size_t);
static int (*orig_sysctlbyname)(const char*, void*, size_t*, void*, size_t);

static int hook_sysctl(int* name, u_int nlen, void* oldp, size_t* oldlenp, void* newp, size_t newlen) {
    if (name && nlen >= 4 && name[0] == 1 && name[1] == 14) {
        if (oldp && oldlenp && *oldlenp >= sizeof(int)) {
            *(int*)oldp = 0;
            *oldlenp = sizeof(int);
            return 0;
        }
    }
    return orig_sysctl ? orig_sysctl(name, nlen, oldp, oldlenp, newp, newlen) : -1;
}

static int hook_sysctlbyname(const char* name, void* oldp, size_t* oldlenp, void* newp, size_t newlen) {
    if (name && (strstr(name, "proc") || strstr(name, "trace"))) {
        if (oldp && oldlenp && *oldlenp >= sizeof(int)) {
            *(int*)oldp = 0;
            *oldlenp = sizeof(int);
            return 0;
        }
    }
    return orig_sysctlbyname ? orig_sysctlbyname(name, oldp, oldlenp, newp, newlen) : -1;
}

// ===== TDataMaster =====
%hook TDataMasterApplication
- (void)reportEventWithSrcID:(int)sid eventName:(NSString*)name AndEventKVArray:(id)arr {}
- (id)createEventReporterWithSrcID:(int)sid andEventName:(NSString*)name { return nil; }
- (void)reportBinaryWithSrcID:(int)sid eventName:(NSString*)name data:(id)data andLen:(id)len {}
%end

// ===== MGPA / TuringShield =====
%hook MGPABeaconReport
+ (void)reportDataToTDM:(id)data params:(id)params {}
+ (BOOL)checkTDMAvailable { return NO; }
+ (void)reportNow:(id)a params:(id)b {}
+ (void)reportLater:(id)a params:(id)b {}
+ (void)reportVMPEvent:(id)a params:(id)b {}
%end

%hook MGPAPerformanceAdjuster
- (void)initMGPA {}
- (void)initSDK {}
%end

%hook MGPATuringShieldHelper
- (void)start {}
- (void)report {}
- (BOOL)isAvaiable { return NO; }
%end

%hook MGPADataRecorder
- (BOOL)isReportFuncOpen { return NO; }
- (BOOL)isTuringShieldFuncOpen { return NO; }
- (BOOL)isDebugMode { return NO; }
%end

// ===== DataDome =====
%hook DataDomeSDK
+ (void)setKey:(NSString*)key {}
%end

// ===== anogs (Tencent ACE) =====
static int (*orig_AnoSDKIoctl)(int, void*, void*);
static int hook_AnoSDKIoctl(int cmd, void* in, void* out) {
    return 0;
}

static void hook_anogs(void) {
    void *h = dlopen("@rpath/anogs.framework/anogs", RTLD_NOLOAD);
    if (!h) h = dlopen("anogs.framework/anogs", RTLD_NOLOAD);
    if (!h) return;
    void *init_fn = dlsym(h, "_AnoSDKInit");
    if (!init_fn) return;
    void *ioctl_fn = (void*)((uintptr_t)init_fn + (0xff4d4 - 0xff338));
    MSHookFunction(ioctl_fn, (void*)hook_AnoSDKIoctl, (void**)&orig_AnoSDKIoctl);
}

%ctor {
    @autoreleasepool {
        MSHookFunction((void*)sysctl, (void*)hook_sysctl, (void**)&orig_sysctl);
        MSHookFunction((void*)sysctlbyname, (void*)hook_sysctlbyname, (void**)&orig_sysctlbyname);
        hook_anogs();
    }
}
